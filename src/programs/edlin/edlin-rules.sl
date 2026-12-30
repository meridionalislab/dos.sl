; Copyright (c) 2026 David Lucius Severus

; the already written prefix remains in memory until e. only the remaining
; records can be addressed, relative to the first unwritten line.
(defn ed-state ((start i64) (end i64) (line i64)) i64
  (| (ash line 32) (ash (- start 0xa00000) 16) (- end 0xa00000)))
(defn ed-begin ((s i64)) i64 (+ 0xa00000 (& (ash s -16) 65535)))
(defn ed-end ((s i64)) i64 (+ 0xa00000 (& s 65535)))
(defn ed-current ((s i64)) i64 (ash s -32))
(defn ed-at ((s i64) (line i64)) i64 (ed-state (ed-begin s) (ed-end s) line))
(defn ed-default ((v i64) (fallback i64)) i64 (? v v fallback))
(defn ed-relative ((here i64) (delta i64)) i64
  (? (>= delta here) 1 (- here delta)))
