; Copyright (c) 2026 David Lucius Severus

; the larger input buffer holds fifteen blocks of four kib
(defn comp-window ((bytes i64)) i64 (? (> bytes 61440) 61440 bytes))
(defn comp-stop ((count i64)) i64 (? (>= count 10) 1 0))

; the original swaps the two files after every full buffer
; only a partial read can supply a final marker
(defn comp-marker ((bytes i64) (first i64) (second i64)) i64
  (? (= (% bytes 61440) 0) 0
    (? (= (% (/ bytes 61440) 2) 0) first second)))

(defn comp-answer ((letter i64)) i64
  (? (= letter 89) 1 (? (= letter 78) 0 -1)))
