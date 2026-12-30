; Copyright (c) 2026 David Lucius Severus

; NOTE: defn lets the checker evaluate the same rules the kernel calls.
; (? test yes no) evaluates only the selected branch. zero is false.
(defn fold-case ((c i64)) i64 (? (< c 97) c (? (> c 122) c (- c 32))))
(defn row-home ((cell i64)) i64 (* 80 (/ cell 80)))
(defn after-scroll ((cell i64)) i64 (? (< cell 2000) cell (- cell 80)))
(defn tail-size ((n i64)) i64 (? (> n 126) 126 n))
(defn paragraphs ((n i64)) i64 (/ (+ n 15) 16))
(defn program-end ((base i64) (bytes i64) (extra i64)) i64
  (+ (+ base (paragraphs bytes)) extra))
(defn mcb-next ((segment i64) (size i64)) i64 (+ (+ segment 1) size))
(defn mcb-remainder ((available i64) (used i64)) i64 (- (- available used) 1))
(defn child-frame ((depth i64)) i64 (+ 0x980000 (* 512 depth)))
; setmem caps the grant before subtracting the 16 paragraphs of the psp.
; for a full psp the far call at offset 5 reaches guest address 000c0h.
(defn prefix-span ((base i64) (end i64)) i64
  (let ((n (& (- end base) 65535))) (- (? (< n 4095) n 4095) 16)))
(defn prefix-offset ((span i64)) i64 (& (* span 16) 65535))
(defn prefix-segment ((span i64)) i64 (& (- 12 span) 65535))
(defn prefix-record ((seg i64)) i64 (+ 0x5b0000 (* 4 seg)))
(defn prefix-fits ((seg i64)) i64 (<= seg 0x9ff0))
; proc keeps at least six paragraphs, including the psp call stubs.
(defn keep-size ((n i64)) i64 (? (< n 6) 6 n))
; a local dirty sft goes through closeentry. in the us floppy driver
; that path leaves 05h in al. clean files and devices return immediately.
(defn commit-ax ((al i64) (status i64)) i64 (+ 0x6800 (? (& status 0xc0) al 5)))
(defn stack-top ((span i64)) i64 (? (>= span 4096) 65534 (- (* span 16) 2)))
(defn mz-short ((pages i64) (n i64)) i64 (? (>= (- (* pages 512) n) 512) 1 0))
(defn mz-image-end ((n i64) (pages i64)) i64
  (? (< n (* pages 512)) n (* pages 512)))
; store 14 batch frames below the guest bus and 15 above the job table shadow.
(defn batch-frame ((depth i64)) i64
  (? (< depth 14) (+ 0x710000 (* 0x11000 depth))
    (+ 0xf00000 (* 0x11000 (- depth 14)))))
(defn mz-origin ((seg i64) (ceiling i64) (span i64) (limit i64)) i64
  (? (= limit 0) (- ceiling (paragraphs span)) (+ seg 16)))
