; Copyright (c) 2026 David Lucius Severus

; bios coordinates use row in the high byte and column in the low byte
(defn bios-cell ((dx i64)) i64
  (? (>= (/ dx 256) 25) -1
    (? (>= (% dx 256) 80) -1 (+ (* 80 (/ dx 256)) (% dx 256)))))
(defn bios-position ((cell i64)) i64 (+ (* 256 (/ cell 80)) (% cell 80)))
(defn bios-page ((page i64)) i64 (+ 0x8b8000 (* (% page 8) 4096)))
(defn bios-line ((i i64) (height i64) (amount i64) (down i64)) i64
  (? (= amount 0) -1
    (? (= down 0) (? (>= (+ i amount) height) -1 (+ i amount))
      (? (< (- i amount) 0) -1 (- i amount)))))
(defn bios-row ((step i64) (height i64) (down i64)) i64
  (? (= down 0) step (- (- height step) 1)))
