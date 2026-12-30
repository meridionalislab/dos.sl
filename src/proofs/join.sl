; Copyright (c) 2026 David Lucius Severus

(include "../programs/join/join-rules.sl")
(theorem join-last () (== i64 (join-source-ok 2 2 1 0 0) 1) (refl))
(theorem join-current () (== i64 (join-source-ok 2 2 2 0 0) 0) (refl))
(theorem join-alias () (== i64 (join-source-ok 2 2 1 1 0) 0) (refl))
(theorem join-twice () (== i64 (join-source-ok 2 2 1 0 1) 0) (refl))
(theorem join-same () (== i64 (join-target-ok 1 1 2 8) 0) (refl))
(theorem join-root () (== i64 (join-target-ok 2 1 2 3) 0) (refl))
(theorem join-long () (== i64 (join-target-ok 2 1 2 67) 0) (refl))
(theorem join-shortest () (== i64 (join-target-ok 2 1 2 4) 1) (refl))
(theorem join-longest () (== i64 (join-target-ok 1 2 2 66) 1) (refl))

; check both drive directions for every width of a 127-byte command.
(defn join-widths ((left Nat) (n i64)) i64
  (match left
    ((O) 1)
    ((S k)
      (let ((valid (and (>= n 4) (<= n 66))))
        (and (= (join-target-ok 2 1 2 n) valid)
             (= (join-target-ok 1 2 2 n) valid)
             (= (join-target-ok 1 1 2 n) 0)
             (= (join-target-ok 2 2 2 n) 0)
             (= (join-target-ok 1 0 2 n) 0)
             (= (join-target-ok 1 3 2 n) 0)
             (join-widths k (+ n 1)))))))
(theorem join-targets () (== i64 (join-widths 128 0) 1) (refl))
(theorem join-other () (== i64 (join-cross 42 1 2 42) 0) (refl))
(theorem join-empty () (== i64 (join-cross 0 1 1 0) 0) (refl))
(theorem join-here () (== i64 (join-cross 42 1 1 42) 1) (refl))
(theorem join-hidden () (== i64 (join-file 34) 0) (refl))
(theorem join-archive () (== i64 (join-file 32) 1) (refl))
(join-source-ok 2 2 1 0 0)
