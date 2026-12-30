; Copyright (c) 2026 David Lucius Severus

; each job handle refers to a system slot or the closed sentinel
(defn table-index ((index i64) (limit i64)) i64
  (? (< index 0) -1 (? (>= index limit) -1 index)))
(defn share-count ((old i64) (delta i64)) i64
  (? (< (+ old delta) 0) 0 (+ old delta)))
(defn seek-offset ((high i64) (low i64)) i64
  (+ (* (? (< high 32768) high (- high 65536)) 65536) low))
(defn stream-size ((p i64) (n i64) (end i64)) i64
  (? (<= n 0) 0 (? (>= p end) 0 (? (> n (- end p)) (- end p) n))))
; seek returns the low two words of the sum
(defn seek-position ((base i64) (offset i64)) i64
  (% (+ 4294967296 (+ base offset)) 4294967296))
(defn job-size ((n i64)) i64
  (? (= n 65535) -1 (? (< n 20) 20 n)))
(defn job-shadow ((p i64)) i64 (+ 0xe00000 (- p 0x800000)))
(defn share-cell ((s i64)) i64 (+ 0x921000 (* s 4)))

; bios/sysinit1 defaults files to eight independent system file slots.
(defn files-valid ((n i64)) i64 (and (>= n 8) (<= n 255)))
(defn standard-slot ((h i64) (input i64) (output i64)) i64
  (cond ((= h 0) (? input 3 1))
        ((= h 1) (? output (? input 4 3) 1))
        ((= h 2) 1) ((= h 3) 0) (t 2)))
