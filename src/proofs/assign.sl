; Copyright (c) 2026 David Lucius Severus

(include "../programs/bits/drive-rules.sl")
(include "../programs/assign/assign-rules.sl")

; all possible pairs on the two floppy letters, including repeated sources
(theorem assign-identity-a () (== i64 (assign-pair 0x0201 1 1) 0x0201) (refl))
(theorem assign-identity-b () (== i64 (assign-pair 0x0201 2 2) 0x0201) (refl))
(theorem assign-alias () (== i64 (assign-pair 0x0201 2 1) 0x0101) (refl))
(theorem assign-swap () (== i64 (assign-pair (assign-pair 0x0201 1 2) 2 1) 0x0102) (refl))
(theorem assign-overwrite () (== i64 (assign-pair (assign-pair 0x0201 2 1) 2 2) 0x0201) (refl))
(theorem assign-absent () (== i64 (assign-level 0 0) 1) (refl))
(theorem assign-unchanged () (== i64 (assign-level 1 0) 255) (refl))
(theorem assign-changed () (== i64 (assign-level 1 1) 2) (refl))

; cover every input byte in the drive decoder and multiplex dispatcher
(defn assign-byte ((n i64)) i64
  (and (= (assign-letter n) (? (and (> n 64) (< n 91)) (- n 64) 0))
       (= (assign-reply 0 n) n)
       (= (assign-reply 1 n) (? (or (= n 0) (= n 1)) 255 n))))
(defn both-bits ((test (forall ((x i64)) i64))) (forall ((x i64)) i64)
  (lambda ((x i64)) (and (test (* x 2)) (test (+ (* x 2) 1)))))
(theorem assign-bytes () (== i64
  ((both-bits (both-bits (both-bits (both-bits
    (both-bits (both-bits (both-bits (both-bits assign-byte)))))))) 0) 1) (refl))

(theorem assign-ram () (== i64 (assign-update 0x04030201 3 4) 0x04040201) (refl))
(theorem assign-keep-ram () (== i64 (assign-update 0x03040201 2 3) 0x03040301) (refl))
(assign-pair 0x0201 2 1)
