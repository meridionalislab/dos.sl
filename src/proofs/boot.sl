; Copyright (c) 2026 David Lucius Severus

; BUG: the original boot driver drops cylinder bit ten without setting carry
; model the two divisions and the byte shift in the packed bios request
(defn div-overflow ((sector i64)) i64 (? (>= (/ sector 65536) 17) 1 0))
(defn cylinder ((sector i64)) i64 (/ (/ sector 17) 4))
(defn head ((sector i64)) i64 (% (/ sector 17) 4))
(defn packed-cx ((sector i64)) i64
  (let ((c (cylinder sector)))
    (+ (* 256 (% c 256)) (+ (% (* 64 (/ c 256)) 256) (+ 1 (% sector 17))))))
(theorem last-cylinder () (== i64 (cylinder 69631) 1023) (refl))
(theorem no-carry () (== i64 (div-overflow 69632) 0) (refl))
(theorem one-cylinder-too-far () (== i64 (cylinder 69632) 1024) (refl))
(theorem wrapped-track () (== i64 (packed-cx 69632) (packed-cx 0)) (refl))
(theorem wrapped-head () (== i64 (head 69632) (head 0)) (refl))
(packed-cx 69632)
