; Copyright (c) 2026 David Lucius Severus

; sort reserves the first 256 bytes of the segment and the first length word
(defn sort-room ((used i64)) i64 (- 65278 used))
(defn sort-column ((column i64)) i64
  (? (= column 0) 2 (% (+ column 1) 65536)))
(defn sort-width ((length i64) (column i64)) i64
  (? (<= length column) 256 (- length column)))

; ascending order keeps ties and reverse order reverses them too
(defn sort-position ((index i64) (count i64) (reverse i64)) i64
  (? (= reverse 0) index (- (- count 1) index)))
