; Copyright (c) 2026 David Lucius Severus

; even an omitted filename consumes its position in the argument list
(defn filename-room ((count i64)) i64 (? (< count 2) 1 0))
(defn filename-error ((first i64) (keyword i64) (count i64)) i64
  (cond ((= first 47) 1) (keyword 2) ((= (filename-room count) 0) 3)
        ((or (= first 34) (= first 43) (= first 59)) 4) (t 0)))
(defn filename-separator ((c i64) (adjacent i64) (semi i64)) i64
  (? (= c 44) 1 (? (= c 59) (or adjacent semi) (? (= c 43) adjacent 0))))
