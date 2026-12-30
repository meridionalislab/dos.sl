; Copyright (c) 2026 David Lucius Severus

; a guest supplies a 128-byte destination, including the final zero.
(defn name-fits ((length i64)) i64 (and (>= length 0) (< length 128)))
(defn name-indexed ((digit i64) (limit i64)) i64 (and (>= digit 49) (<= digit (+ 48 limit))))
(defn name-boundary ((c i64)) i64 (or (= c 0) (= c 92)))
(defn name-error ((more i64)) i64 (? more -3 -2))

; $rename tests the current directory and drive before the first search.
(defn move-error ((current i64) (source i64) (dest i64)) i64
  (cond (current 16) ((/= source dest) 17) (t 0)))
