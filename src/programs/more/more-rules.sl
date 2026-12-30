; Copyright (c) 2026 David Lucius Severus

; each page starts at row one column one
; keep the two counters in separate bytes across input buffers
(defn more-step ((pos i64) (c i64) (width i64)) i64
  (let ((col (% pos 256)) (row (* 256 (/ pos 256))))
    (? (= c 13) (+ row 1)
      (? (= c 10) (+ pos 256)
        (? (= c 8) (? (= col 1) pos (- pos 1))
          (? (= c 9) (+ row (+ (* 8 (/ (+ col 7) 8)) 1))
            (? (< c 32) pos (? (>= col width) (+ row 257) (+ pos 1)))))))))
(defn more-stop ((pos i64)) i64 (? (>= pos 6400) 1 0))
(defn more-resume ((pos i64)) i64 (? (= (more-stop pos) 1) 257 pos))
