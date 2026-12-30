; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft dos 4.00 smartdrive 2.10. the windows build accepts
; one cache size and the optional /a switch.
(static smart-title (Str 48) "\r\nMicrosoft SMARTDrive Disk Cache v2.10\r\n")
(static smart-bad (Str 40) "SMARTDrive : Invalid parameter\r\n")
(static smart-ems (Str 56) "SMARTDrive : Expanded Memory Manager not present\r\n")
(static smart-missing (Str 48) "SMARTDrive : No hard drives on system\r\n")
(static smart-size (Str 24) "    Cache size: ")
(static smart-memory (Str 56) "K in Extended Memory\r\n    Room for ")
(static smart-room (Str 40) " tracks of 63 sectors each\r\n")

; TODO: allocate the /a cache from expanded memory when emm386 is
; active. this path still reports that the memory manager is absent.
(type smart-parse (-> (i64 i64 i64) (<?> i64)))
(fn smart-parse (p kb ems)
  (let ((c (rd p)))
    (cond ((= c 0) (? ems (<-> 2) (<+> (? kb kb 256))))
          ((or (space-byte c) (= c 44)) (musttail smart-parse (+ p 1) kb ems))
          ((and (= c 47) (not ems) (= (fold-case (rd (+ p 1))) 65))
           (musttail smart-parse (+ p 2) kb 1))
          ((or kb (< c 48) (> c 57)) (<-> 1))
          (t (let* ((end (do ((i p (+ i 1))) ((or (< (rd i) 48) (> (rd i) 57)) i)))
                    (n (do ((i p (+ i 1)) (v 0 (& (+ (* v 10) (- (rd i) 48)) 65535)))
                            ((= i end) v))))
               (? (smart-size-ok n) (musttail smart-parse end n ems) (<-> 1)))))))

; only a mounted 512-byte fixed medium has a bios hard-disk number.
; never derive an extent from a bpb that a guest could have rewritten.
(fn smart-fixed ((id i64)) -> i64
  (let ((base (* id (fat-base))) (row (+ 0x9e5100 (* id 64))))
    (? (and (mounted-volume id) (= (rd32 (+ row 4)) 512) (= (rd (+ base 21)) 248)) base 0)))
(type smart-present (-> (i64) (<?> i64)))
(fn smart-present (kb)
  (? (or (fixed-io 0 0 0) (smart-fixed 1) (smart-fixed 2)) (<+> kb) (<-> 3)))

(fn smart-install ((options i64)) -> i64
  (say smart-title)
  (match (>>= (smart-parse options 0 0) smart-present)
    ((<-> err) (case err (2 (say smart-ems)) (3 (say smart-missing)) (otherwise (say smart-bad))))
    ((<+> kb)
      (let ((a (smart-fixed 1)) (b (smart-fixed 2)) (lines (smart-tracks kb)))
        (zero-bytes 0x9ec000 48) (smart-clear) (wr32 0x9ec030 (fixed-io 0 0 0))
        (wr 0x9ec002 1) (wr16 0x9ec004 1092) (wr 0x9ec008 1)
        (wr32 0x9ec028 (? a a b)) (wr32 0x9ec02c (? a b 0))
        (wr16 0x9ec01a lines)
        (say smart-size) (decimal kb 0 0) (say smart-memory)
        (decimal lines 0 0) (say smart-room))))
  0)

; list of lists, character header after nul. keep the driver's real
; controls private even if a program edits its copy of the chain.
(fn smart-header ((next i64)) -> i64
  (? (not (smart-active)) next
    (progn
      (wr32 0x800dc0 next) (wr16 0x800dc4 0xc800) (wr32 0x800dc6 0)
      (copy-bytes 0x800dca (addr device-smart) 8) 0x00dc0000)))

; each newly loaded character driver heads the chain following nul.
(fn resident-header ((next i64)) -> i64
  (cond ((not (ems-active)) (smart-header next))
        ((rd 0x3810518) (ems-header (smart-header next)))
        (t (smart-header (ems-header next)))))

; the released binary leaves the four statistics counters and dirty
; count at zero even after cached bios reads and writes. the final six
; bytes are reserved for ems page counts. short status reads copy nothing.
(fn smart-write ((op i64) (n i64) (value i64)) -> i64
  (let* ((lo (& value 255)) (result (smart-control op n lo))
         (sync (? (and (> result 0) (smart-flush op lo)) (disk-commit) 0)))
    (when (and (> result 0) (= sync 0))
      (case op
        (1 (smart-clear))
        (2 (smart-clear) (wr 0x9ec002 0))
        (3 (wr 0x9ec002 1))
        (4 (wr (+ 0x9ec000 (& (ash value -1) 1)) (& value 1)))
        (5 (wr16 0x9ec004 value))
        (6 (wr 0x9ec006 1) (wr16 0x9ec01e (rd16 0x9ec01c)))
        (7 (wr 0x9ec006 0) (wr16 0x9ec01e 0))
        (8 (wr 0x9ec007 value))
        (9 (zero-bytes 0x9ec00a 16))
        (10 (wr 0x9ec008 value))
        (otherwise 0)))
    (cond ((< sync 0) sync) ((> result 0) n) (t result))))

(fn smart-ioctl ((al i64) (n i64) (p i64)) -> i64
  (cond ((= al 2) (cond ((< n 40) 0) ((not (guest-span p 40)) -5)
                         (t (copy-bytes p 0x9ec000 40))))
        ((not (guest-span p (fat-lesser n 3))) -5)
        (t (smart-write (rd p) n (cond ((> n 2) (rd16 (+ p 1))) ((= n 2) (rd (+ p 1))) (t 0))))))

; only the explicitly enabled primary slave needs a separate data
; buffer. use four 512-byte lines and a bypass slot for disabled caching
; or a miss when all tracks are locked. separate its track identifiers
; from the addresses of a and b. a failed transfer publishes no key.
(fn smart-raw-slot ((lba i64)) -> i64
  (? (= (rd 0x9ec002) 0) 0
    (let* ((tag (smart-track (+ 0x40000000 (* (/ lba 63) 32256))))
           (used (rd16 0x9ec01c)))
      (? (< (smart-find tag 0 used) used) (+ 1 (& lba 3)) 0))))

(fn smart-sector ((op i64) (lba i64) (buf i64)) -> i64
  (let* ((slot (smart-raw-slot lba)) (p (+ 0x9ec600 (* slot 512)))
         (tag (+ 0x9ec500 (* slot 4))) (key (+ lba 1))
         (hit (and (= op 2) slot (= (rd32 tag) key))))
    (when (= op 3) (copy-bytes p buf 512))
    (unless hit (wr32 tag 0))
    (? (or hit (fixed-io (+ 2 op) lba slot))
      (progn
        (when slot (wr32 tag key))
        (when (= op 2) (copy-bytes buf p 512)) 1)
      0)))

(fn smart-raw ((op i64) (lba i64) (buf i64) (count i64)) -> i64
  (cond ((= count 0) (? (= op 3) (fixed-io 3 0 0) 1))
        ((smart-sector op lba buf) (musttail smart-raw op (+ lba 1) (+ buf 512) (- count 1)))
        (t 0)))

; a 16-head qemu fixed disk uses 63 sectors per track. validate chs, the
; complete transfer and es:bx before admitting any track or moving data.
(fn smart-bios-result ((error i64) (al i64)) -> i64
  (cpu-set 0 (+ (* error 256) al)) (cpu-flags 1 (/= error 0)))

(fn smart-bios () -> i64
  (declare (noinline))
  (block done
    (auto dx (cpu-get 2)) (auto index (- (& dx 255) 128))
    (auto sectors (rd32 0x9ec030)) (auto drive (- index (/= sectors 0)))
    (when (or (not (smart-active)) (< index 0) (> drive 1)) (return done (smart-bios-result 1 0)))
    (auto raw (< drive 0))
    (auto base (? raw 0 (rd32 (+ 0x9ec028 (* drive 4)))))
    (auto unit (/ base (fat-base)))
    (when (and (not raw) (or (= base 0) (/= base (smart-fixed unit))))
      (return done (smart-bios-result 1 0)))
    (auto limit (? raw sectors (rd32 (+ 0x9e5108 (* unit 64)))))
    (auto ax (cpu-get 0)) (auto op (ash ax -8))
    (when (= op 0) (return done (smart-bios-result 0 0)))
    (when (= op 8)
      (let ((last (/ (- limit 1) 1008)))
        (cpu-set 1 (| (* 256 last) 63 (& (ash last -2) 192))))
      (cpu-set 2 (+ 0x0f00 (/= sectors 0) (/= (rd32 0x9ec028) 0) (/= (rd32 0x9ec02c) 0)))
      (return done (smart-bios-result 0 0)))
    (when (or (< op 2) (> op 4)) (return done (smart-bios-result 1 0)))
    (auto cx (cpu-get 1)) (auto count (& ax 255))
    (auto cyl (+ (ash cx -8) (* 4 (& cx 192))))
    (auto lba (smart-lba cyl (ash dx -8) (& cx 63)))
    (unless (smart-range lba count limit) (return done (smart-bios-result 4 0)))
    (when (= op 4) (return done (smart-bios-result 0 count)))
    (auto buf (cpu-address (cpu-get 8) (cpu-get 3))) (auto n (* count 512))
    (unless (guest-span buf n) (return done (smart-bios-result 9 0)))
    (when raw
      (return done (? (smart-raw op lba buf count) (smart-bios-result 0 count)
                     (progn (smart-clear) (smart-bios-result 0x20 0)))))
    (auto disk (smart-window (+ base (* lba 512)) n))
    (? (= op 3) (progn (fast-purge) (copy-bytes disk buf n)) (copy-bytes buf disk n))
    (smart-bios-result 0 count)))
