; Copyright (c) 2026 David Lucius Severus

(include "../programs/bits/label-rules.sl")

(theorem label-empty () (== i64 (label-width 0) 0) (refl))
(theorem label-boundary () (== i64 (label-width 11) 11) (refl))
(theorem label-truncate () (== i64 (label-width 12) 11) (refl))
(theorem label-entire-input () (== i64 (label-width 127) 11) (refl))
(theorem label-space () (== i64 (label-invalid 32 1) 0) (refl))
(theorem label-dot () (== i64 (label-invalid 46 0) 1) (refl))
(theorem label-slash () (== i64 (label-invalid 47 0) 1) (refl))
(theorem label-backslash () (== i64 (label-invalid 92 0) 1) (refl))
(theorem label-file-rules ((bad i64)) (== i64 (label-invalid 45 bad) bad) (refl))
(theorem label-escape () (== i64 (label-display 0 5) 229) (refl))
(theorem label-rest ((c i64)) (== i64 (label-display 1 c) c) (refl))
(theorem label-new ((n i64)) (== i64 (label-confirm 0 n) 0) (refl))
(theorem label-replace () (== i64 (label-confirm 1 11) 0) (refl))
(theorem label-delete () (== i64 (label-confirm 1 0) 1) (refl))
(theorem label-yes () (== i64 (label-answer 89) 1) (refl))
(theorem label-no () (== i64 (label-answer 78) 0) (refl))
(theorem label-retry () (== i64 (label-answer 13) -1) (refl))

(label-width 12)
