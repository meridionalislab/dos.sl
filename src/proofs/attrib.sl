; Copyright (c) 2026 David Lucius Severus

(include "../programs/attrib/attrib-rules.sl")

(theorem attrib-read-only () (== i64 (attrib-update 32 1 0) 33) (refl))
(theorem attrib-archive () (== i64 (attrib-update 1 32 0) 33) (refl))
(theorem attrib-clear-read-only () (== i64 (attrib-update 33 0 1) 32) (refl))
(theorem attrib-clear-archive () (== i64 (attrib-update 33 0 32) 1) (refl))
(theorem attrib-swap () (== i64 (attrib-update 1 32 1) 32) (refl))
(theorem attrib-preserve () (== i64 (attrib-update 255 0 33) 222) (refl))
(theorem attrib-last-child () (== i64 (attrib-child 114 12) 127) (refl))
(theorem attrib-too-long () (== i64 (attrib-child 115 12) 0) (refl))

; check every preexisting attribute byte under each legal pair of masks
(defn edit-ok ((old i64) (plus i64) (minus i64)) i64
  (let ((next (attrib-update old plus minus)))
    (and (= (& next 222) (& old 222))
         (= (& next plus) plus) (= (& next minus) 0)
         (= (& next (! (| plus minus))) (& old (! (| plus minus))))
         (= (attrib-update next plus minus) next))))

(defn edits ((b i64)) i64
  (and (edit-ok b 0 0) (edit-ok b 0 1) (edit-ok b 0 32) (edit-ok b 0 33)
       (edit-ok b 1 0) (edit-ok b 1 32) (edit-ok b 32 0) (edit-ok b 32 1)
       (edit-ok b 33 0)))

; one application extends each prefix with both possible bit values
(defn branches ((test (forall ((x i64)) i64))) (forall ((x i64)) i64)
  (lambda ((x i64)) (and (test (* x 2)) (test (+ (* x 2) 1)))))

(theorem attrib-byte () (== i64
  ((branches (branches (branches (branches
    (branches (branches (branches (branches edits)))))))) 0) 1) (refl))
(attrib-update 1 32 1)
