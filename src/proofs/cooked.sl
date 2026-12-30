; Copyright (c) 2026 David Lucius Severus

(include "../drivers/console/cooked-rules.sl")

(theorem tab-first () (== i64 (tab-width 0) 8) (refl))
(theorem tab-last () (== i64 (tab-width 255) 1) (refl))
(theorem tab-wrap () (== i64 (text-column 252 9) 0) (refl))
(theorem tab-aligned () (== i64 (text-column 8 9) 16) (refl))
(theorem return-home ((col i64)) (== i64 (text-column col 13) 0) (refl))
(theorem line-stays ((col i64)) (== i64 (text-column col 10) col) (refl))
(theorem rubout-stays ((col i64)) (== i64 (text-column col 127) col) (refl))
(theorem bell-stays ((col i64)) (== i64 (text-column col 7) col) (refl))
(theorem wrap-back () (== i64 (text-column 0 8) 255) (refl))
(theorem wrap-forward () (== i64 (text-column 255 32) 0) (refl))
(theorem empty-line () (== i64 (line-room 1 0) 0) (refl))
(theorem last-input () (== i64 (line-room 255 253) 1) (refl))
(theorem reserve-return () (== i64 (line-room 255 254) 0) (refl))
(line-room 2 0)
