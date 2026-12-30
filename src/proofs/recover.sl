; Copyright (c) 2026 David Lucius Severus

(include "../programs/bits/recover-rules.sl")

; check every short read from zero through 1023 bytes
; of a two-sector allocation unit. the short unit can never underflow.
(defn rec-short ((n i64)) i64
  (and (= (rec-credit n 1024 1) n) (= (rec-credit n 1024 0) 0)
       (= (rec-remaining n 1024) 0)
       (= (+ (rec-credit n 512 1) (rec-remaining n 512)) n)))
(defn rec-bits ((test (forall ((x i64)) i64))) (forall ((x i64)) i64)
  (lambda ((x i64)) (and (test (* x 2)) (test (+ (* x 2) 1)))))
(theorem rec-partials () (== i64
  ((rec-bits (rec-bits (rec-bits (rec-bits (rec-bits
    (rec-bits (rec-bits (rec-bits (rec-bits (rec-bits rec-short)))))))))) 0) 1) (refl))
(theorem rec-large () (== i64 (rec-remaining 67584 1024) 66560) (refl))
(theorem rec-reserved () (== i64 (rec-unit 1 8000) 0) (refl))
(theorem rec-last () (== i64 (rec-unit 7999 8000) 1) (refl))
(theorem rec-past-end () (== i64 (rec-unit 8000 8000) 0) (refl))
(theorem rec-exact () (== i64 (rec-fits 224 224) 1) (refl))
(theorem rec-overflow () (== i64 (rec-fits 225 224) 0) (refl))
(theorem rec-max-name () (== i64 (rec-fits 10000 12000) 0) (refl))
(theorem rec-hundreds () (== i64 (rec-digit 2837 100) 56) (refl))
(theorem rec-fat12 () (== i64 (rec-bad-link 12) 4087) (refl))
(theorem rec-fat16 () (== i64 (rec-bad-link 16) 65527) (refl))
(rec-unit 2 2849)
