; Copyright (c) 2026 David Lucius Severus

; each component needs a separator and at least one character
(defn tree-column ((depth i64)) i64 (* depth 4))
(defn tree-room ((depth i64)) i64 (? (< depth 32) 1 0))
(defn tree-branch ((ascii i64) (more i64)) i64
  (? (= ascii 0) (? (= more 0) 192 195) (? (= more 0) 92 43)))
(defn tree-dash ((ascii i64)) i64 (? (= ascii 0) 196 45))
(defn tree-stem ((ascii i64) (more i64)) i64
  (? (= more 0) 32 (? (= ascii 0) 179 124)))

; only the directory attribute alone selects a branch
(defn tree-directory ((attr i64) (first i64)) i64
  (? (= attr 16) (? (= first 46) 0 1) 0))
