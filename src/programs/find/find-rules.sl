; Copyright (c) 2026 David Lucius Severus

; BUG: dos find clears only the low byte of each counter between files.
; keep the high bytes so the next file starts with the same counts as dos.
(defn find-reset ((count i64)) i64 (* 256 (/ count 256)))
(defn find-counters ((line i64) (hits i64)) i64
  (+ (* 65536 (% line 65536)) (% hits 65536)))
(defn find-line-number ((state i64)) i64 (/ state 65536))
(defn find-hit-count ((state i64)) i64 (% state 65536))
(defn find-next ((state i64) (hit i64)) i64
  (find-counters (+ (find-line-number state) 1) (+ (find-hit-count state) hit)))
(defn find-new-file ((state i64)) i64
  (find-counters (find-reset (find-line-number state)) (find-reset (find-hit-count state))))

; only a full block with a complete line can leave bytes for the next read
(defn find-consumed ((bytes i64) (last-lf i64)) i64
  (? (= bytes 4096) (? (> last-lf 0) last-lf bytes) bytes))
