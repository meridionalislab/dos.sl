; Copyright (c) 2026 David Lucius Severus

; dos tracks the column separately from the hardware cursor
(defn tab-width ((column i64)) i64 (- 8 (% column 8)))
(defn text-column ((column i64) (c i64)) i64
  (? (= c 13) 0
    (? (= c 8) (% (+ column 255) 256)
      (? (= c 9) (% (+ column (tab-width column)) 256)
        (? (< c 32) column (? (= c 127) column (% (+ column 1) 256)))))))
(defn line-room ((limit i64) (used i64)) i64
  (? (< (+ used 1) limit) 1 0))
