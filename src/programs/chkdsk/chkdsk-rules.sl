; Copyright (c) 2026 David Lucius Severus

; chkparse accepts one positional argument and each switch once.
(defn chk-switch ((c i64)) i64 (? (= c 86) 1 (? (= c 70) 2 0)))
(defn chk-category ((attr i64)) i64
  (cond ((& attr 16) 1) ((& attr 10) 0) (t 2)))
(defn chk-head ((id i64) (limit i64)) i64 (and (>= id 2) (< id limit)))
(defn chk-break ((cluster i64) (link i64)) i64 (? (= (+ cluster 1) link) 0 1))
; counts can exceed 65535 on the larger volumes. keep two full-width
; counters in one scalar while traversing the directory.
(defn chk-increment ((units i64)) i64 (+ (* units 4294967296) 1))
(defn chk-count ((pair i64)) i64 (% pair 4294967296))
(defn chk-units ((pair i64)) i64 (/ pair 4294967296))

; chkdsk distinguishes a reserved fat12 value from the eight eof values.
(defn chk-eof ((bits i64) (link i64)) i64 (>= link (? (= bits 12) 4088 65528)))
; bit 1 requests changes, bit 4 protects an ambiguous volume, bit 5
; selects the silent validation pass. bit 6 defers edits during a prompt.
(defn chk-write ((flags i64)) i64 (= (& flags 114) 2))
(defn chk-resolvable ((directory i64) (error i64)) i64
  (? directory (= error -5) (and (< error 0) (/= error -4))))
(defn chk-digit ((number i64) (i i64)) i64
  (+ 48 (% (/ number (cond ((= i 0) 1000) ((= i 1) 100) ((= i 2) 10) (t 1))) 10)))
