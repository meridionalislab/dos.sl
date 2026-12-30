; Copyright (c) 2026 David Lucius Severus

; dos/macro.asm handles 5f07h and 5f08h locally before the resident.
(defn ifs-local ((op i64)) i64 (or (= op 7) (= op 8)))
(defn ifs-error ((installed i64)) i64 (? installed 50 1))
(defn ifs-slot ((id i64) (last i64) (physical i64) (alias i64)) i64
  (and (> id 0) (<= id last) (or (<= id physical) alias)))
(defn ifs-names ((n i64)) i64 (and (>= n 0) (<= n 255)))
; idispatch restores the caller's saved ax before ifsinstall changes al.
(defn ifs-reply ((saved i64)) i64 (+ (& saved 0xff00) 255))
