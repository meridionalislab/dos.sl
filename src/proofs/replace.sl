; Copyright (c) 2026 David Lucius Severus

(include "../programs/replace/replace-rules.sl")
(include "../kernel/calendar.sl")

; the final two-second tick of 2043 and the first tick of 2044
; straddle the sign bit of a packed 32-bit fat timestamp.
(defn rp-before () i64 0x7f9fbf7d)
(defn rp-after () i64 0x80210000)
(defn rp-valid ((stamp i64)) i64
  (and (valid-date (+ 1980 (ash stamp -25)) (& (ash stamp -21) 15) (& (ash stamp -16) 31))
       (valid-time (& (ash stamp -11) 31) (& (ash stamp -5) 63) (* 2 (& stamp 31)) 0)))
(theorem replace-dates () (== i64 (and (rp-valid (rp-before)) (rp-valid (rp-after))) 1) (refl))
(theorem replace-equal () (== i64 (replace-selected 16 (rp-before) (rp-before)) 0) (refl))
(theorem replace-next-day () (== i64 (replace-selected 16 (rp-after) (rp-before)) 1) (refl))
(theorem replace-next-tick () (== i64 (replace-selected 16 (+ (rp-after) 1) (rp-after)) 1) (refl))

; enumerate all six switches. /a conflicts only with /s and /u.
; an older source is eligible precisely when /u is absent.
(defn rp-mode ((flags i64)) i64
  (let ((add (% flags 2)) (sub (% (/ flags 8) 2)) (update (% (/ flags 16) 2)))
    (and (= (/= (replace-conflict flags) 0) (and add (or sub update)))
         (= (replace-selected flags (rp-before) (rp-after)) (= update 0))
         (= (replace-selected flags (rp-before) (rp-before)) (= update 0))
         (= (replace-selected flags (rp-after) (rp-before)) 1))))
(defn rp-bits ((test (forall ((x i64)) i64))) (forall ((x i64)) i64)
  (lambda ((x i64)) (and (test (* x 2)) (test (+ (* x 2) 1)))))
(theorem replace-modes () (== i64
  ((rp-bits (rp-bits (rp-bits (rp-bits (rp-bits (rp-bits rp-mode)))))) 0) 1) (refl))
(replace-selected 16 (rp-after) (rp-before))
