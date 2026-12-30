; Copyright (c) 2026 David Lucius Severus

(include "../programs/subst/subst-rules.sl")

(theorem subst-last () (== i64 (subst-allowed 5 5 1 0 0) 1) (refl))
(theorem subst-past () (== i64 (subst-allowed 6 5 1 0 0) 0) (refl))
(theorem subst-current () (== i64 (subst-allowed 5 5 5 1 1) 0) (refl))
(theorem subst-delete () (== i64 (subst-allowed 5 5 1 1 1) 1) (refl))
(theorem subst-duplicate () (== i64 (subst-allowed 5 5 1 1 0) 0) (refl))
(theorem subst-exact () (== i64 (subst-fits 63) 1) (refl))
(theorem subst-too-long () (== i64 (subst-fits 64) 0) (refl))
(theorem subst-root () (== i64 (subst-above 1 12 12 1) 1) (refl))
(theorem subst-child () (== i64 (subst-above 1 12 15 1) 0) (refl))
(subst-allowed 5 5 1 0 0)
