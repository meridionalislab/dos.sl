; Copyright (c) 2026 David Lucius Severus

; bit order follows the six aliases in ibm and microsoft's replacep.h.
(defn replace-switch ((key i64)) i64
  (cond ((= key 65) 1) ((= key 80) 2) ((= key 82) 4)
        ((= key 83) 8) ((= key 85) 16) ((= key 87) 32) (t 0)))
(defn replace-conflict ((flags i64)) i64
  (and (& flags 1) (& flags 24)))

; compare packed unsigned fat date and time together. equal times never
; qualify for /u, including the two second rounding interval.
(defn replace-selected ((flags i64) (source i64) (target i64)) i64
  (or (= (& flags 16) 0) (> source target)))
