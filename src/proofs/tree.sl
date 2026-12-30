; Copyright (c) 2026 David Lucius Severus

(include "../programs/tree/tree-rules.sl")

(theorem tree-last-level () (== i64 (tree-room 31) 1) (refl))
(theorem tree-depth-limit () (== i64 (tree-room 32) 0) (refl))
(theorem tree-last-column () (== i64 (tree-column 32) 128) (refl))
(theorem tree-ascii-tee () (== i64 (tree-branch 1 1) 43) (refl))
(theorem tree-ascii-elbow () (== i64 (tree-branch 1 0) 92) (refl))
(theorem tree-ascii-edge () (== i64 (tree-dash 1) 45) (refl))
(theorem tree-ascii-bar () (== i64 (tree-stem 1 1) 124) (refl))
(theorem tree-graphic-tee () (== i64 (tree-branch 0 1) 195) (refl))
(theorem tree-graphic-elbow () (== i64 (tree-branch 0 0) 192) (refl))
(theorem tree-graphic-edge () (== i64 (tree-dash 0) 196) (refl))
(theorem tree-graphic-bar () (== i64 (tree-stem 0 1) 179) (refl))
(theorem tree-end-stem ((ascii i64)) (== i64 (tree-stem ascii 0) 32) (refl))
(theorem tree-ignore-dot () (== i64 (tree-directory 16 46) 0) (refl))
(theorem tree-ignore-hidden ((first i64)) (== i64 (tree-directory 18 first) 0) (refl))
(theorem tree-show-directory () (== i64 (tree-directory 16 65) 1) (refl))

; allow a four byte prefix and thirteen padded name bytes at the deepest level
(theorem tree-last-name () (== i64 (+ (tree-column 32) 4 13) 145) (refl))
(theorem tree-last-nul () (== i64 (< (+ (tree-column 32) 4 13) 148) 1) (refl))
(tree-column 1)
