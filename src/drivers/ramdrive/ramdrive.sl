; Copyright (c) 2026 David Lucius Severus

; ramdrive.sys 2.12 block devices from config.sys. keep each allocation
; private to one boot and publish its drive only after validating the bpb.
(include "ramdrive-rules.sl")
(static ram-header (Str 56) "\r\nMicrosoft RAMDrive version 2.12 virtual disk ")
(static ram-bad (Str 32) "RAMDrive: Invalid parameter\r\n")
(static ram-short (Str 40) "RAMDrive: Insufficient memory\r\n")
(static ram-ems (Str 56) "RAMDrive: Expanded Memory Manager not present\r\n")
(static ram-large (Str 80) "\r\nSector size too large in file RAMDRIVE.SYS\r\nError in CONFIG.SYS line ")
(static ram-size (Str 24) "    Disk size: ")
(static ram-sector (Str 24) "k\r\n    Sector size: ")
(static ram-unit (Str 32) " bytes\r\n    Allocation unit: ")
(static ram-root (Str 40) " sectors\r\n    Directory entries: ")
(static ram-oem (Str 12) "RDV 1.20")
(static ram-label (Str 12) "MS-RAMDRIVE")
(static ram-used i64 (declare (mutable)) 0)
(fn ram-low () -> i64 (/ (- (* 64 (conventional-kib)) conventional-top) 64))
(deftype RamRequest () (sum (RamDisk i64 i64 i64 i64)))

; preserve the first invalid field. the memory switch may occur between
; any two numbers and does not advance the positional argument index.
(type ram-parse (-> (i64 i64 i64 i64 i64 i64) (<?> RamRequest)))
(fn ram-parse (p field kb width entries mode)
  (let ((c (rd p)))
    (cond ((= c 0) (<+> (variant RamDisk kb width entries mode)))
          ((ram-space c) (musttail ram-parse (+ p 1) field kb width entries mode))
          ((and (= c 47) (= mode 0))
            (case (fold-case (rd (+ p 1)))
              (69 (musttail ram-parse (+ p 2) field kb width entries 1))
              (65 (musttail ram-parse (+ p 2) field kb width entries 2))
              (otherwise (<-> 1))))
          ((or (< c 48) (> c 57) (> field 2)) (<-> 1))
          (t (let* ((end (do ((i p (+ i 1))) ((or (< (rd i) 48) (> (rd i) 57)) i)))
                    (n (do ((i p (+ i 1)) (v 0 (& (+ (* v 10) (- (rd i) 48)) 65535)))
                            ((= i end) v))))
               (cond ((and (= field 0) (ram-size-ok n)) (musttail ram-parse end 1 n width entries mode))
                     ((and (= field 1) (ram-width-ok n)) (musttail ram-parse end 2 kb n entries mode))
                     ((and (= field 2) (ram-entries-ok n)) (musttail ram-parse end 3 kb width n mode))
                     (t (<-> 1))))))))

; reserve the last 51 kib of the 576 kib transient arena for commands.
; the original 525 kib conventional request reaches autoexec on the test pc.
(type ram-check (-> (i64 i64 RamRequest) (<?> RamRequest)))
(fn ram-check (slots low request)
  (match request
    ((RamDisk kb width entries mode)
      ; diagnose an absent expanded memory manager before capacity.
      (let* ((expanded (= mode 2)) (absent (and expanded (not (ems-active))))
             (size (? (and expanded (not absent)) (ram-expanded kb (ems-free)) kb)))
        (let ((kind (the (<?> i64) (? absent (<-> 2) (<+> mode))))
              (capacity (the (<?> i64)
                          (? (or (<= slots 0) (= size 0) (and (= mode 0) (> (+ size low) 525)))
                            (<-> 3) (<+> size)))))
          (<*> (<$> (lambda (memory) (lambda (n) (variant RamDisk n width entries memory)))
                    kind)
               capacity))))))

; the fat size depends on the number of data clusters and vice versa.
; iterate the two fields together, with the original 64 iteration bound.
(deftype RamGeometry () (sum (RamLayout i64 i64 i64 i64 i64 i64 i64)))
(fn ram-fit ((kb i64) (width i64) (entries i64) (mode i64) (total i64)
             (span i64) (stride i64) (left i64)) -> RamGeometry
  (let* ((root (ram-round (* entries 32) width)) (data (- total root stride 1))
         (unit (ram-span data)) (table (ram-stride (/ data unit) width)))
    (? (or (= left 1) (and (= span unit) (= stride table)))
      (variant RamLayout kb width entries mode total unit table)
      (musttail ram-fit kb width entries mode total unit table (- left 1)))))
(fn ram-layout ((request RamRequest)) -> RamGeometry
  (match request
    ((RamDisk kb width entries mode)
      (let ((total (/ (* kb 1024) width)))
        (ram-fit kb width (ram-entries total width entries) mode total 0 1 64)))))

(fn ram-format ((base i64) (total i64) (width i64) (entries i64) (unit i64) (table i64)) -> i64
  (let* ((bytes (* total width)) (fat (+ base width)) (root (+ fat (* table width))))
    (zero-bytes base bytes)
    (wr16 base 0x1deb) (wr (+ base 2) 0x90) (copy-bytes (+ base 3) (addr ram-oem) 8)
    (wr16 (+ base 11) width) (wr (+ base 13) unit) (wr16 (+ base 14) 1)
    (wr (+ base 16) 1) (wr16 (+ base 17) entries) (wr16 (+ base 19) total)
    (wr (+ base 21) 248) (wr16 (+ base 22) table)
    (wr16 (+ base 24) 1) (wr16 (+ base 26) 1)
    (wr (+ base 30) (case width (128 6) (256 7) (otherwise 8)))
    (wr16 (+ base 31) 0xfeeb)
    (dotimes (i 95) (wr (+ base 33 i) 65))
    (wr fat 248) (wr16 (+ fat 1) 65535)
    (copy-bytes root (addr ram-label) 11) (wr (+ root 11) 8)
    (wr16 (+ root 22) 0xc000) (wr16 (+ root 24) 0x0ac9)
    (fat-geometry base bytes)))

(fn ram-start ((id i64) (line i64) (layout RamGeometry)) -> i64
  (match layout
    ((RamLayout kb width entries mode total unit table)
      (say ram-size) (decimal kb 0 0) (say ram-sector) (decimal width 0 0)
      (say ram-unit) (decimal unit 0 0) (say ram-root) (decimal entries 0 0) (crlf)
      (cond ((> width 512) (say ram-large) (decimal line 0 0) (crlf))
            ((ram-format (+ 0x3000000 (* ram-used 0x400000)) total width entries unit table)
              (when (= mode 2) (ems-disk ram-used kb))
              (wr (+ 0x9e53c0 id) (+ 3 ram-used))
              (wr (+ 0x9e53e3 ram-used) id)
              (fat-cache (+ 0x9e5100 (* (+ 3 ram-used) 64)))
              (set physical-count id) (set volume-id id)
              (set ram-used (+ ram-used 1))
              (when (= mode 0) (set conventional-top (- conventional-top (* kb 64))))
              (fat-choose 1))
            (t (say ram-short))))))

(fn ram-install ((p i64) (line i64)) -> i64
  (declare (noinline))
  (let* ((id (next-block)) (slots (? (> id 26) 0 (- (rd32 0x9e5300) ram-used))))
    (say ram-header) (emit-char (+ 64 id)) (emit-char 58) (crlf)
    (match (<$> ram-layout (>>= (ram-parse p 0 64 512 64 0) (partial ram-check slots (ram-low))))
      ((<-> err) (case err (1 (say ram-bad)) (2 (say ram-ems)) (otherwise (say ram-short))))
      ((<+> layout) (ram-start id line layout)))))
