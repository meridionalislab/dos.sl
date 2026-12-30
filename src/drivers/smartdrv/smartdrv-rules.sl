; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft smartdrive 2.10. dos parses the cache size as a word.
(defn smart-size-ok ((kb i64)) i64 (and (>= kb 128) (<= kb 8192)))
(defn smart-tracks ((kb i64)) i64 (/ (* kb 2) 63))
(defn smart-control ((op i64) (n i64) (value i64)) i64
  ; the driver fetches the opcode even on a zero-length write.
  (cond ((> op 10) -5)
        ((= op 5) (? (< n 3) 0 1))
        ((or (= op 4) (= op 8) (= op 10))
          (? (or (< n 2) (> value (? (= op 4) 3 1))) 0 1))
        (t 1)))
(defn smart-flush ((op i64) (value i64)) i64
  (or (<= op 2) (= op 6) (and (= op 4) (>= value 2))))
; clamp the replacement index to the last unlocked line on a full miss.
(defn smart-slot ((found i64) (capacity i64)) i64
  (? (< found capacity) found (- capacity 1)))
(defn smart-lba ((cylinder i64) (head i64) (sector i64)) i64
  (? (or (> head 15) (< sector 1) (> sector 63)) -1
    (+ (* (+ (* cylinder 16) head) 63) (- sector 1))))
(defn smart-range ((lba i64) (count i64) (limit i64)) i64
  (and (>= lba 0) (> count 0) (< count 128) (<= (+ lba count) limit)))
