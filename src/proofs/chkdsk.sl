; Copyright (c) 2026 David Lucius Severus

(include "../programs/chkdsk/chkdsk-rules.sl")

; chkproc chooses directories first. the hidden and volume bits then
; select the hidden count. the system bit alone leaves an ordinary file.
(defn chk-byte ((b i64)) i64
  (let ((dir (% (/ b 16) 2)) (vol (% (/ b 8) 2)) (hidden (% (/ b 2) 2)))
    (and (= (chk-category b) (? dir 1 (? (or vol hidden) 0 2)))
         (= (chk-switch b) (+ (= b 86) (* 2 (= b 70)))))))
(defn chk-bits ((test (forall ((x i64)) i64))) (forall ((x i64)) i64)
  (lambda ((x i64)) (and (test (* x 2)) (test (+ (* x 2) 1)))))
(theorem chk-all-bytes () (== i64
  ((chk-bits (chk-bits (chk-bits (chk-bits
    (chk-bits (chk-bits (chk-bits (chk-bits chk-byte)))))))) 0) 1) (refl))

(theorem chk-reserved () (== i64 (chk-head 1 2849) 0) (refl))
(theorem chk-first-unit () (== i64 (chk-head 2 2849) 1) (refl))
(theorem chk-last-unit () (== i64 (chk-head 8096 8097) 1) (refl))
(theorem chk-end-unit () (== i64 (chk-head 8097 8097) 0) (refl))

; use enough empty files to overflow a sixteen-bit count.
(defn chk-sample () i64 (+ (* 65535 (chk-increment 0)) (chk-increment 8095)))
(theorem chk-many-files () (== i64 (chk-count (chk-sample)) 65536) (refl))
(theorem chk-many-units () (== i64 (chk-units (chk-sample)) 8095) (refl))
(theorem chk-single-run () (== i64 (chk-break 15 16) 0) (refl))
(theorem chk-fragmented () (== i64 (+ 1 (chk-break 15 17) (chk-break 17 16)) 3) (refl))
(theorem chk-media-marker () (== i64 (chk-eof 12 4080) 0) (refl))
(theorem chk-bad-sector () (== i64 (chk-eof 16 65527) 0) (refl))
(theorem chk-inspection () (== i64 (+ (chk-write 34) (chk-write 18)) 0) (refl))
(theorem chk-publish () (== i64 (chk-write 7) 1) (refl))
(theorem chk-crosslink () (== i64 (+ (chk-resolvable 1 -2) (chk-resolvable 0 2)) 0) (refl))
(theorem chk-orphan-digits () (== i64 (chk-digit 1234 1) 50) (refl))
(theorem chk-defer () (== i64 (chk-write 66) 0) (refl))
(chk-category 18)
