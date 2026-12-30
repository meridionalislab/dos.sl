; Copyright (c) 2026 David Lucius Severus

(include "../programs/more/more-rules.sl")

(theorem first-column () (== i64 (more-step 257 8 80) 257) (refl))
(theorem last-column () (== i64 (more-step 335 65 80) 336) (refl))
(theorem wrap-column () (== i64 (more-step 336 65 80) 513) (refl))
(theorem narrow-column () (== i64 (more-step 296 65 40) 513) (refl))
(theorem more-tab () (== i64 (more-step 264 9 80) 265) (refl))
(theorem more-home () (== i64 (more-step 331 13 80) 257) (refl))
(theorem more-down () (== i64 (more-step 331 10 80) 587) (refl))
(theorem more-bell () (== i64 (more-step 331 7 80) 331) (refl))
(theorem more-last-line () (== i64 (more-stop 6224) 0) (refl))
(theorem more-first-pause () (== i64 (more-stop 6401) 1) (refl))
(theorem more-next-page () (== i64 (more-resume (more-step 6224 32 80)) 257) (refl))
(more-step 257 65 80)
