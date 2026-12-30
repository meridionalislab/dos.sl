; Copyright (c) 2026 David Lucius Severus

(include "sectors.sl")
(include "../../boot-rules.sl")
(static drive-sectors i64 (declare (mutable)) 0)
(static secondary-sectors i64 (declare (mutable)) 0)
(fn disk-secondary () -> i64
  (declare (used) (link-name "disk_secondary")) secondary-sectors)
; a and optional b are the masters on the two legacy ide channels.
; each channel has an isolated live volume, shadow and pending write set.
(fn ata-wait ((bus i64) (wanted i64)) -> i64
  (block done
    (unless (pio-bus bus) (return done 0))
    (dotimes (i 1000000)
      (let ((s (ata-state (port-io (->i64 (? (= bus 0x1f0)
                    (x86::in8 0x1f7) (x86::in8 0x177)))))))
        (when (< s 0) (return done 0))
        (when (= s wanted) (return done 1))))
    0))

; the two command blocks use literal ports. the settling reads must
; follow device selection and precede the first task register write.
(macro pio-command (syntax-rules ()
  ((_ device alt count low mid high command lba code)
    (port-io
      (x86::out8 device 0xe0)
      (dotimes (i 4) (x86::in8 alt))
      (x86::out8 count 1)
      (x86::out8 low (->u8 (& lba 255)))
      (x86::out8 mid (->u8 (ash lba -8)))
      (x86::out8 high 0)
      (x86::out8 command (->u8 code))))))
(fn ata-command ((bus i64) (code i64) (lba i64)) -> i64
  (? (not (pio-request bus code lba)) 0
    (progn
      (? (= bus 0x1f0)
        (pio-command 0x1f6 0x3f6 0x1f2 0x1f3 0x1f4 0x1f5 0x1f7 lba code)
        (pio-command 0x176 0x376 0x172 0x173 0x174 0x175 0x177 lba code))
      (ata-wait bus (? (= code 0xe7) 1 2)))))
(fn ata-read ((bus i64) (code i64) (lba i64) (p i64)) -> i64
  (block done
    (unless (and (pio-destination bus code lba p) (ata-command bus code lba)) (return done 0))
    (dotimes (i 256)
      (auto k (+ (* lba 256) i))
      (when (or (< k 0) (>= k 2097152)) (return done 0))
      (auto word (port-io (? (= bus 0x1f0) (x86::in16 0x1f0) (x86::in16 0x170))))
      (cond ((or (= code 0xec) (= p 0x9dfe00)) (wr16 (+ p (* i 2)) (->i64 word)))
            ((= bus 0x1f0) (region-at primary-live u16 k word) 0)
            (t (region-at secondary-live u16 k word) 0)))
    (ata-wait bus 1)))
(fn ata-write ((bus i64) (lba i64)) -> i64
  (? (or (not (pio-request bus 0x30 lba))
          (>= lba (? (= bus 0x1f0) drive-sectors secondary-sectors))
          (not (ata-command bus 0x30 lba))) 0
    (let ((p (pio-live bus lba)))
      (dotimes (i 256)
        (auto word (->u16 (rd16 (+ p (* i 2)))))
        (port-io (? (= bus 0x1f0) (x86::out16 0x1f0 word) (x86::out16 0x170 word))))
      (ata-wait bus 1))))
; Only complete, validated sectors reach the shadow. The aligned windows
; do not overlap. Preserve byte order within each word.
(fn save-sectors ((bus i64) (first i64) (count i64)) -> i64
  (block done
    (unless (and (pio-bus bus) (>= first 0) (< first 8192) (>= count 0)
                 (<= count (- 8192 first))) (return done 0))
    (dotimes (i (* count 64))
      (auto k (+ (* first 64) i))
      (when (or (< k 0) (>= k 524288)) (return done 0))
      (? (= bus 0x1f0)
        (region-at primary-shadow u64 k (region-at primary-live u64 k))
        (region-at secondary-shadow u64 k (region-at secondary-live u64 k))))
    1))
(fn ata-load-device ((bus i64)) -> i64
  (block done
    (auto saved (pio-saved bus 0))
    (unless (ata-read bus 0xec 0 saved) (return done 0))
    (let ((count (sector-count (rd32 (+ saved 120)))))
      (dotimes (i count)
        (unless (ata-read bus 0x20 i (pio-live bus i)) (return done 0)))
      (? (save-sectors bus 0 count) count 0))))
(include "fixed.sl")
(fn ata-load ((mode i64)) -> i64
  (set drive-sectors (ata-load-device 0x1f0))
  (when (and drive-sectors (= (& mode 3) 2))
    (set secondary-sectors (ata-load-device 0x170)))
  (when (and drive-sectors (& mode 4)) (fixed-identify))
  (* drive-sectors 512))
; compare whole sectors to cover direct stores to fat and directory entries.
(fn sector-changed ((bus i64) (lba i64)) -> i64
  (block done
    (when (or (not (pio-bus bus)) (< lba 0) (>= lba 8192)) (return done 1))
    (dotimes (i 64)
      (auto k (+ (* lba 64) i))
      (when (or (< k 0) (>= k 524288)) (return done 1))
      (when (? (= bus 0x1f0)
              (/= (region-at primary-live u64 k) (region-at primary-shadow u64 k))
              (/= (region-at secondary-live u64 k) (region-at secondary-shadow u64 k)))
        (return done 1)))
    0))
; WARNING: a failed command can still write some sectors. retry them
; even if the guest restores the bytes from the last successful flush.
(static attempted (Array u8 16384) (declare (mutable)))
(fn submit-sector ((bus i64) (lba i64)) -> i64
  (block done
    (unless (pio-request bus 0x30 lba) (return done -29))
    (auto index (pio-index bus lba))
    (when (or (< index 0) (>= index 16384)) (return done -29))
    (? (sector-pending (->i64 (at attempted index)) (sector-changed bus lba))
      (progn
        (at attempted index (->u8 1))
        (? (ata-write bus lba) 1 -29))
      0)))
(fn ata-save ((bus i64) (count i64)) -> i64
  (block done
    (when (or (not (pio-bus bus)) (< count 0) (> count 8192)
              (/= count (? (= bus 0x1f0) drive-sectors secondary-sectors))) (return done 0))
    (let ((pending
            (do ((i 0 (+ i 1)) (dirty 0 (let ((result (submit-sector bus i)))
                 (? (< result 0) (return done 0) (| dirty result)))))
                ((>= i count) dirty))))
      (when pending
        (when (< (sector-confirm pending (ata-command bus 0xe7 0)) 0) (return done 0))
        (dotimes (i count)
          (auto index (pio-index bus i))
          (when (or (< index 0) (>= index 16384)) (return done 0))
          (when (at attempted index)
            (unless (save-sectors bus i 1) (return done 0))
            (at attempted index (->u8 0)))))
      1)))
(fn secondary-commit () -> i64
  (declare (used) (link-name "secondary_commit"))
  (? (and secondary-sectors (= (ata-save 0x170 secondary-sectors) 0)) -29 0))
; ERROR: report e3 on the serial port and return dos write fault 29.
; the or expression skips the second drive if the first write fails.
(fn disk-commit () -> i64
  (declare (used) (link-name "disk_commit"))
  (? (or (and drive-sectors (= (ata-save 0x1f0 drive-sectors) 0))
          (< (secondary-commit) 0))
    (progn (serial-send 69) (serial-send 51) (serial-send 13) (serial-send 10) -29)
    0))
; require a separate boot option before probing or writing either disk.
(fn ata-requested ((info i64)) -> i64
  (? (or (< info 256) (> info 0x1ffffe0) (/= (& (rd32 info) 5) 5) (and (& (rd32 info) 8) (rd32 (+ info 20)))
          (not (disk-memory (rd32 (+ info 8))))) 0
    (let ((p (rd32 (+ info 16))))
      (block done
        (unless (boot-span (rd32 (+ info 8)) p 4096) (return done 0))
        (dotimes (i 4096)
          (when (= (rd (+ p i)) 0)
            (auto limit (+ p i))
            (auto fixed (and (>= i 14) (= (rd16 (- limit 6)) 0x662d)
                             (= (rd32 (- limit 4)) 0x64657869)))
            (auto end (? fixed (- limit 6) limit))
            (auto pair (and (>= (- end p) 13) (= (rd (- end 5)) 45)
                            (= (rd32 (- end 4)) 0x72696170)))
            (auto tail (? pair (- end 5) end))
            (return done
              (cond ((or (< (- tail p) 8) (/= (rd32 (- tail 8)) 0x736f6420)
                         (/= (rd32 (- tail 4)) 0x6f69702d)) 0)
                    ((and fixed (< (rd32 (+ info 8)) 58368)) 0)
                    ((and pair (< (rd32 (+ info 8)) 48128)) 0)
                    (t (+ (? pair 2 1) (? fixed 4 0)))))))
        0))))
; recover checks a mounted allocation unit without changing its cached
; contents. confirm a repeatable, sector-local fault before reporting zero.
; a failed controller or a changed medium must abort the whole operation.
(fn ata-probe-sector ((lba i64)) -> i64
  (let ((p 0x9dfe00))
    (cond ((ata-read 0x1f0 0x20 lba p) 1)
          ((or (sector-changed 0x1f0 lba) (not (ata-read 0x1f0 0x20 0 p))) -1)
          (t (block done
               (dotimes (i 512)
                 (unless (= (rd (+ p i)) (rd (+ (sector-shadow 0) i))) (return done -1)))
               (? (ata-read 0x1f0 0x20 lba p) 1 0))))))
(fn disk-probe ((base i64) (size i64)) -> i64
  (declare (used) (link-name "disk_probe"))
  (block done
    (when (or (< base 0x1000000) (> base 0x1400000) (<= size 0)
              (> size (- 0x1400000 base)) (& (| base size) 511))
      (return done -1))
    (unless drive-sectors (return done 1))
    (auto first (/ (- base 0x1000000) 512))
    (auto count (/ size 512))
    (when (> (+ first count) drive-sectors) (return done -1))
    (dotimes (i count)
      (auto ok (ata-probe-sector (+ first i)))
      (unless (= ok 1) (return done ok)))
    1))
