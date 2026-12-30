; Copyright (c) 2026 David Lucius Severus

; fat12 and fat16 reserve the value immediately below the eof range
; for an unreadable allocation unit.
(defn rec-bad-link ((bits i64)) i64 (? (= bits 12) 0xff7 0xfff7))
(defn rec-unit ((id i64) (limit i64)) i64 (and (>= id 2) (< id limit)))
(defn rec-span ((left i64) (size i64)) i64 (? (< left size) left size))
(defn rec-remaining ((left i64) (size i64)) i64 (- left (rec-span left size)))
(defn rec-credit ((left i64) (size i64) (ok i64)) i64
  (? ok (rec-span left size) 0))
(defn rec-fits ((count i64) (slots i64)) i64 (and (<= count slots) (< count 10000)))
(defn rec-digit ((count i64) (place i64)) i64 (+ 48 (% (/ count place) 10)))
