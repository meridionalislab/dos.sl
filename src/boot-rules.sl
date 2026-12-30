; Copyright (c) 2026 David Lucius Severus

; multiboot reports contiguous kib above 1 mib. end addresses are exclusive.
(defn boot-fits ((upper i64) (end i64)) i64
  (and (disk-memory upper) (<= end 0x6000000) (<= end (+ 0x100000 (* upper 1024)))))
; qemu places the descriptors and option string just above the kernel.
; check the whole access against both the page map and the ram reported.
(defn boot-span ((upper i64) (p i64) (n i64)) i64
  (and (>= p 256) (boot-fits upper (+ p n))))
; low wrappers load below the 16 mib volume. the native image and its
; module share the 64 to 96 mib window, above the dos work areas.
(defn boot-module ((upper i64) (kernel i64) (start i64) (end i64)) i64
  (and (>= start kernel) (>= (- end start) 512) (<= (- end start) 0x400000)
       (boot-fits upper end)
       (? (<= kernel 0x400000) (<= end 0x1000000)
         (and (>= kernel 0x4000000) (<= kernel 0x5800000)))))

; complete 16 kib frames only. reclaim the multiboot module after the
; copy. start above both the native stack and the fixed dos work areas.
(defn boot-ems-high ((end i64)) i64
  (? (< end 0x4000000) 4096 (/ (+ end 16383) 16384)))
(defn boot-ems-spare ((end i64)) i64 (? (< end 0x4000000) 0 192))
(defn boot-ems-count ((upper i64) (end i64)) i64
  (let* ((pages (/ (+ upper 1024) 16))
         (limit (? (> pages 6144) 6144 pages))
         (high (boot-ems-high end))
         (available (+ (+ 432 (boot-ems-spare end)) (? (> limit high) (- limit high) 0))))
    (cond ((<= limit 3664) 0) ((< limit 4096) (- limit 3664))
          ((> available 2048) 2048) (t available))))
(defn boot-ems-index ((n i64) (end i64)) i64
  ; 57.25 to 64 mib in both ports. native also owns 29 to 32 mib.
  (cond ((< n 432) (+ 3664 n))
        ((< n (+ 432 (boot-ems-spare end))) (+ 1856 (- n 432)))
        (t (+ (boot-ems-high end) (- (- n 432) (boot-ems-spare end))))))
