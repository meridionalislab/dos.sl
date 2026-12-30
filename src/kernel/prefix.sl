; Copyright (c) 2026 David Lucius Severus

; dos/misc setmem initializes the same psp fields on both paths.
; preserve the fourth byte of the int 21h / retf entry and the tail.
(fn prefix-header ((p i64) (seg i64) (end i64)) -> i64
  (let* ((span (prefix-span seg end)) (off (prefix-offset span)))
    (wr16 p 0x20cd) (wr16 (+ p 2) end)
    (wr (+ p 5) 0x9a) (wr16 (+ p 6) off) (wr16 (+ p 8) (prefix-segment span))
    (copy-bytes (+ p 10) 0x800088 12)
    (wr16 (+ p 50) 20) (wr16 (+ p 52) 24) (wr16 (+ p 54) seg)
    (wr32 (+ p 56) 0xffffffff)
    (wr16 (+ p 80) 0x21cd) (wr (+ p 82) 0xcb) off))

; 26h takes the caller's cs and copies public file numbers verbatim.
; 55h uses the current psp and duplicates only inheritable handles.
; stage the input before publishing a possibly overlapping prefix.
(fn create-psp ((child i64) (seg i64)) -> i64
  (let* ((p 0x5f0000) (base (? child psp (cpu-get 9))))
    (dotimes (i 256) (wr (+ p i) (cpu-byte (cpu-address base i))))
    (let* ((end (? child (cpu-get 6) (rd16 (+ p 2))))
           (off (rd16 (+ p 52))) (table (rd16 (+ p 54))))
      (dotimes (h 20)
        (wr (+ p 24 h) (? child (slot h) (cpu-byte (cpu-address table (+ off h))))))
      (when child (wr16 (+ p 22) psp))
      (set-al (prefix-header p seg end)))
    (dotimes (i 256) (cpu-put-byte (cpu-address seg i) (rd (+ p i))))
    (when (and child (prefix-fits seg))
      (set psp seg) (set job-limit 20) (set job-table (cpu-address seg 24))
      (inherit-jobs (+ p 24))) 0))

; disp save_world has nine registers below the interrupt frame.
; dos also returns through this image, leaving its results in place.
(fn dos-frame () -> i64
  (declare (noinline))
  (let ((ss (cpu-get 10)) (sp (& (- (cpu-get 4) 24) 65535)))
    (dotimes (i 12)
      (let ((reg (case i (0 0) (1 3) (2 1) (3 2) (4 6) (5 7)
                     (6 5) (7 11) (8 8) (9 12) (10 9) (otherwise 13))))
        (cpu-write (cpu-address ss (+ sp (* 2 i))) 1 (cpu-get reg))))
    sp))
; fast iret paths leave the pointer from the previous call untouched.
(fn dos-stack ((op i64)) -> i64
  (case op
    ((0x33 0x50 0x51 0x62 0x64) 0)
    (otherwise
      (when (<= op 0x6c)
        (cpu-write (cpu-address psp 46) 1 (dos-frame))
        (cpu-write (cpu-address psp 48) 1 (cpu-get 10)))
      (<= op 0x6c))))
