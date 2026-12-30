; Copyright (c) 2026 David Lucius Severus

(include "../drivers/keyboard/keyb-rules.sl")

(theorem kb-directory-end () (== i64 (kb-records 28 36 244) 1) (refl))
(theorem kb-directory-short () (== i64 (kb-records 28 36 243) 0) (refl))
(theorem kb-first-install () (== i64 (kb-end-offset 400 650 350 65535) 0x1684) (refl))
(theorem kb-reload () (== i64 (kb-end-offset 400 650 350 0x1684) 65535) (refl))
(theorem kb-no-room () (== i64 (kb-end-offset 400 651 350 0x1684) 0) (refl))
(theorem kb-regenerate () (== i64 (kb-character 128 21 122) 0x157a) (refl))
(theorem kb-suppress () (== i64 (kb-character 32 21 122) 122) (refl))
(theorem kb-ignore () (== i64 (kb-character 128 21 255) -1) (refl))
(theorem kb-nested () (== i64 (kb-branch 0 1 1) 2) (refl))
(theorem kb-and () (== i64 (kb-branch 1 1 1) 1) (refl))
(theorem kb-skip-else () (== i64 (kb-branch 2 2 0) 2) (refl))
(theorem kb-take-else () (== i64 (kb-branch 2 1 0) 0) (refl))
(theorem kb-end-if () (== i64 (kb-branch 3 2 0) 1) (refl))

(kb-records 28 36 244)
