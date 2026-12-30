; Copyright (c) 2026 David Lucius Severus

(include "cooked-rules.sl")

; character calls expand tabs even when a file receives the output
; handle writes retain the original bytes
(fn cooked-byte ((c i64)) -> i64
  (let ((column dos-column))
    (set dos-column (text-column column c))
    (? (= c 9) (progn (dotimes (i (tab-width column)) (dos-put 1 32)) 32)
      (progn (dos-put 1 c) c))))

; leave one byte for the carriage return and skip an initial line feed
; pass the new length to the next iteration without updating the guest count
(fn buffered-key ((p i64) (limit i64) (n i64) (c i64)) -> i64
  (cond ((= c 10) (cooked-byte 13) (cooked-byte 10) n)
        ((= c 27) (cooked-byte 92) (cooked-byte 13) (cooked-byte 10) 0)
        ((or (= c 8) (= c 127))
          (? (= n 0) 0 (progn (cooked-byte 8) (cooked-byte 32) (cooked-byte 8) (- n 1))))
        ((not (line-room limit n)) (cooked-byte 7) n)
        (t (wr (+ p n) c)
           (? (and (< c 32) (/= c 9)) (progn (cooked-byte 94) (cooked-byte (+ c 64)))
             (cooked-byte c))
           (+ n 1))))
(fn buffered-line ((p i64) (limit i64)) -> i64
  (declare (noinline))
  (do ((n 0 (buffered-key p limit n c))
       (c (let ((first (dos-get 0 1))) (? (= first 10) (dos-get 0 1) first)) (dos-get 0 1)))
      ((or (= c 13) (= c 3) (< c 0))
       (let ((used (? (= c 3) 0 n))) (cooked-byte 13) (wr (+ p used) 13) used))))
