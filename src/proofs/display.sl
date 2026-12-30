; Copyright (c) 2026 David Lucius Severus

(include "../kernel/cpu/bios-rules.sl")

; enumerate every legal position on an eighty column text page
(defn columns ((n Nat) (cell i64)) i64
  (match n
    ((O) 1)
    ((S k)
     (? (= (bios-cell (bios-position cell)) cell)
       (columns k (+ cell 1)) 0))))
(defn rows ((n Nat) (cell i64)) i64
  (match n
    ((O) 1)
    ((S k) (? (= (columns 20 cell) 1) (rows k (+ cell 20)) 0))))
(theorem page-roundtrip () (== i64 (rows 100 0) 1) (refl))
(bios-cell 0x184f)
