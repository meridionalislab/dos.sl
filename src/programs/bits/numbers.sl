; Copyright (c) 2026 David Lucius Severus

(fn hex-word ((n i64)) -> i64
  (dotimes (i 4)
    (let ((c (& 15 (ash n (- (* i 4) 12)))))
      (emit-char (+ c (? (> c 9) 55 48)))))
  0)

; print the offset and both bytes without leading zeros
(fn hex-integer ((value i64)) -> i64
  (when (>= value 16) (hex-integer (/ value 16)))
  (let ((digit (% value 16))) (emit-char (+ digit (? (< digit 10) 48 55)))))

(fn parse-number ((s i64)) -> i64
  (do ((p s (+ p 1)) (n 0 (+ (* 10 n) (- (rd p) 48))))
      ((or (< (rd p) 48) (> (rd p) 57) (> n 65535)) n)))

(fn digits-end ((p i64)) -> i64
  (do ((i p (+ i 1))) ((or (< (rd i) 48) (> (rd i) 57)) i)))

(fn decimal-row ((n i64) (message i64)) -> i64
  (decimal n 10 32) (write-str message))
