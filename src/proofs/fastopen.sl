; Copyright (c) 2026 David Lucius Severus

(include "../programs/fastopen/fast-rules.sl")

(theorem fast-open-size () (== i64 (fast-names (fast-default)) 48) (refl))
(theorem fast-seek-size () (== i64 (fast-extents (fast-default)) 48) (refl))
(theorem fast-min () (== i64 (fast-count 9 0) 0) (refl))
(theorem fast-min-run () (== i64 (fast-count 9 1) 12) (refl))
(theorem fast-ten () (== i64 (fast-count 10 1) 10) (refl))
(theorem fast-largest () (== i64 (fast-count 999 0) 999) (refl))
(theorem fast-overflow () (== i64 (fast-count 1000 1) 0) (refl))
(theorem fast-low-word () (== i64 (fast-count 65546 0) 10) (refl))
(theorem fast-name-limit () (== i64 (fast-slot 0x9c0000 999) 0x9c3e70) (refl))
(theorem fast-run-limit () (== i64 (fast-slot 0x9c4000 999) 0x9c7e70) (refl))
(theorem fast-prior () (== i64 (fast-cluster 8 11 95 7) 0) (refl))
(theorem fast-inside () (== i64 (fast-cluster 8 11 95 10) 97) (refl))
(theorem fast-beyond () (== i64 (fast-cluster 8 11 95 11) 0) (refl))
(theorem fast-room () (== i64 (fast-ems-error (fast-pair 224 14) 1) 14) (refl))
(theorem fast-no-room () (== i64 (fast-ems-error (fast-pair 224 15) 1) 16) (refl))

(fast-default)
