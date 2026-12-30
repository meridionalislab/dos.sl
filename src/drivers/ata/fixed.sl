; Copyright (c) 2026 David Lucius Severus

; an explicitly requested fixed image occupies the primary ide slave.
; never cache it as an a or b fat volume. return to the primary master
; after every transfer, including controller failures.
(static fixed-sectors i64 (declare (mutable)) 0)
(fn fixed-switch ((drive i64)) -> i64
  (port-io
    (x86::out8 0x1f6 (->u8 drive))
    (dotimes (i 4) (x86::in8 0x3f6)))
  1)
(fn fixed-transfer ((code i64) (lba i64) (p i64)) -> i64
  (block done
    (unless (fixed-request code lba p fixed-sectors) (return done 0))
    (fixed-switch 0xf0)
    (port-io
      (x86::out8 0x1f2 1)
      (x86::out8 0x1f3 (->u8 (& lba 255)))
      (x86::out8 0x1f4 (->u8 (& (ash lba -8) 255)))
      (x86::out8 0x1f5 (->u8 (ash lba -16)))
      (x86::out8 0x1f7 (->u8 code)))
    (auto ok
      (cond ((= code 0xe7) (ata-wait 0x1f0 1))
            ((not (ata-wait 0x1f0 2)) 0)
            (t (dotimes (i 256)
                 (auto dst (+ p (* 2 i)))
                 (? (= code 0x30)
                   (progn (port-io (x86::out16 0x1f0 (->u16 (rd16 dst)))) 0)
                   (wr16 dst (port-io (->i64 (x86::in16 0x1f0))))))
               (ata-wait 0x1f0 1))))
    (fixed-switch 0xe0)
    ok))
(fn fixed-identify () -> i64
  (when (fixed-transfer 0xec 0 0x3800000)
    (auto sectors (rd32 0x3800078))
    (when (and (>= sectors 4096) (<= sectors 1032192))
      (set fixed-sectors sectors)))
  fixed-sectors)

; operation zero reports capacity. one and two transfer a single
; checked sector. three flushes the slave's write cache. operations
; four and five transfer one sector in smartdrive's private window.
; slot zero is the uncached path and slots one to four are data lines.
(fn fixed-io ((op i64) (lba i64) (slot i64)) -> i64
  (declare (used) (link-name "fixed_io"))
  (cond ((= op 0) fixed-sectors)
        ((or (<= fixed-sectors 0) (< slot 0) (>= slot 32) (< lba 0) (>= lba fixed-sectors)) 0)
        ((= op 3) (fixed-transfer 0xe7 0 0))
        ((and (or (= op 4) (= op 5)) (<= slot 4))
         (fixed-transfer (? (= op 4) 0x20 0x30) lba (+ 0x9ec600 (* slot 512))))
        ((or (= op 1) (= op 2))
         ; a partition editor can change a cached sector outside int 13h.
         (when (= op 2) (zero-bytes 0x9ec500 20))
         (fixed-transfer (? (= op 1) 0x20 0x30) lba (+ 0x3800000 (* slot 512))))
        (t 0)))
