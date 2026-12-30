; Copyright (c) 2026 David Lucius Severus

(include "../kernel/calendar.sl")
(include "../programs/xcopy/xcopy-rules.sl")

; /d admits the cutoff day itself. the flag byte must not change its date.
(theorem xc-first-day () (== i64 (xcopy-date 1980 1 1) 33) (refl))
(theorem xc-leap () (== i64 (xcopy-date 2000 2 29) 10333) (refl))
(theorem xc-no-leap () (== i64 (xcopy-date 1999 2 29) 0) (refl))
(theorem xc-cutoff () (== i64 (xcopy-selected (+ (* 33 256) 115) 0 33) 1) (refl))
(theorem xc-older () (== i64
  (xcopy-selected (* (xcopy-date 1980 1 2) 256) 32 (xcopy-date 1980 1 1)) 0) (refl))
(theorem xc-archive () (== i64 (xcopy-selected 4 1 33) 0) (refl))
(theorem xc-marked () (== i64 (xcopy-selected 8 33 33) 1) (refl))
(theorem xc-last-m () (== i64 (xcopy-add 23 8) 27) (refl))
(theorem xc-last-a () (== i64 (xcopy-add 27 4) 23) (refl))
(theorem xc-retains-m () (== i64 (xcopy-add 8 64) 72) (refl))

; exercise every seven-bit switch combination at a leap day cutoff.
; a marked file qualifies on or after the cutoff, regardless of /a and /m.
(defn xc-switches ((left Nat) (bits i64)) i64
  (match left
    ((O) 1)
    ((S k)
      (let* ((date (xcopy-date 2000 2 29)) (flags (+ (* date 256) bits)))
        (and (= (xcopy-selected flags 32 (xcopy-date 2000 2 28)) 0)
             (= (xcopy-selected flags 32 date) 1)
             (= (xcopy-selected flags 32 (xcopy-date 2000 3 1)) 1)
             (= (xcopy-selected flags 0 date) (= (% (/ bits 4) 4) 0))
             (= (/ (xcopy-add flags 4) 256) date)
             (= (/ (xcopy-add flags 8) 256) date)
             (xc-switches k (+ bits 1)))))))
(theorem xc-switch-dates () (== i64 (xc-switches 128 0) 1) (refl))
(xcopy-selected 4 33 33)
