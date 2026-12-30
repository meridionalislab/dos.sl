; Copyright (c) 2026 David Lucius Severus

; cursor parameters start at one and zero denotes the default
(defn ansi-columns ((narrow i64)) i64 (? (= narrow 0) 80 40))
(defn ansi-count ((n i64)) i64 (? (= n 0) 1 n))
(defn ansi-clip ((value i64) (size i64)) i64
  (? (< value 0) 0 (? (< value size) value (- size 1))))
(defn ansi-cell ((width i64) (row i64) (col i64)) i64
  (+ (* width (ansi-clip row 25)) (ansi-clip col width)))
(defn ansi-position ((width i64) (old i64) (row i64) (col i64)) i64
  (? (> row 25) old (ansi-cell width (- (ansi-count row) 1) (- (ansi-count col) 1))))

; the adapter scrolls one row if the next cell is past the bottom
(defn ansi-advance ((width i64) (wrap i64) (cell i64)) i64
  (? (= wrap 0) (? (= (% (+ cell 1) width) 0) cell (+ cell 1)) (+ cell 1)))
(defn ansi-scroll ((width i64) (cell i64)) i64
  (? (< cell (* width 25)) cell (- cell width)))
(defn ansi-digit ((value i64) (digit i64)) i64 (% (+ (* value 10) digit) 256))

; keep a trailing slot after the last key record
(defn ansi-record-end ((used i64) (size i64) (key i64)) i64
  (? (<= size key) used
    (let ((end (+ used (+ size 1)))) (? (< end 400) end used))))

; vga numbers the primary colours blue green red
(defn ansi-colour ((n i64)) i64
  (+ (+ (* (% n 2) 4) (* (% (/ n 2) 2) 2)) (/ n 4)))
(defn ansi-flags ((attr i64)) i64 (+ (* (/ attr 128) 128) (* (% (/ attr 8) 2) 8)))
(defn ansi-style ((attr i64) (code i64)) i64
  (? (= code 0) 7
    (? (= code 1) (+ (* (/ attr 16) 16) (+ 8 (% attr 8)))
      (? (= code 4) (+ (* (/ attr 8) 8) 1)
        (? (= code 5) (+ 128 (% attr 128))
          (? (= code 7) (+ (ansi-flags attr) 112)
            (? (= code 8) (ansi-flags attr) attr)))))))
(defn ansi-attribute ((attr i64) (code i64)) i64
  (? (< code 30) (ansi-style attr code)
    (? (< code 38) (+ (* (/ attr 8) 8) (ansi-colour (- code 30)))
      (? (< code 40) attr
        (? (< code 48)
          (+ (+ (* (/ attr 128) 128) (% attr 16)) (* 16 (ansi-colour (- code 40))))
          attr)))))
