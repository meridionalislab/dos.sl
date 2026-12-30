; Copyright (c) 2026 David Lucius Severus

; the converter reads whole header pages even for a shorter paragraph count
(defn e2b-header-pages ((paras i64)) i64 (/ (+ paras 31) 32))
(defn e2b-pages ((paras i64) (pages i64)) i64
  (let ((header (e2b-header-pages paras)))
    (? (> header 127) -1
      (? (< pages header) -1
        (? (>= (- pages header) 128) -1 (- pages header))))))

; both the module size and each relocation sum are words
(defn e2b-size ((pages i64) (last i64) (ip i64)) i64
  (let ((size (? (= last 0) (* pages 512) (+ (* (- pages 1) 512) last))))
    (% (+ 65536 (- size ip)) 65536)))
(defn e2b-entry ((ip i64) (count i64)) i64
  (? (= ip 0) 1 (? (= ip 256) (? (= count 0) 1 0) 0)))
(defn e2b-target ((seg i64) (offset i64) (bytes i64)) i64
  (let ((pos (+ (* seg 16) offset)))
    (? (< (+ pos 1) bytes) pos -1)))
(defn e2b-relocate ((word i64) (base i64)) i64 (% (+ word base) 65536))
