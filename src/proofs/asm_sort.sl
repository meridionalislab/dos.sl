; Copyright (c) 2026 David Lucius Severus

; model of the layout and merge choices in asm/sort.sl. the shared
; sort-room rule supplies the native limit for comparison.
(include "../programs/sort/sort-rules.sl")

; the input length must leave room for the extra byte on unterminated input
(defn sort-limit ((bytes i64)) i64
  (let ((end (+ 0x1410002 bytes))) (? (< end 0x141ff00) end 0)))
(defn sort-key-end ((end i64)) i64 (+ end 65536))
(defn sort-index-end ((base i64) (count i64)) i64 (+ base (* 4 count)))
; each complete line consumes a pair of bytes before the final record
(defn sort-records ((n i64)) i64 (+ 1 (/ n 2)))
(theorem sort-max-lines () (== i64 (sort-records (- (sort-limit 65277) 0x1410002)) 32639) (refl))
(theorem sort-max-entries () (== i64 (sort-index-end 0x1430000 (sort-records 65277)) 0x144fdfc) (refl))
(theorem sort-longest () (== i64 (sort-limit 65277) 0x141feff) (refl))
(theorem sort-reject-full () (== i64 (sort-limit 65278) 0) (refl))
(theorem sort-blank-start ()
  (== i64 (sort-key-end (+ (sort-limit 65277) 1)) 0x142ff00) (refl))
(theorem sort-blank-end () (== i64 (+ 0x142ff00 256) 0x1430000) (refl))
(theorem sort-first-table () (== i64 (sort-index-end 0x1430000 32768) 0x1450000) (refl))
(theorem sort-second-table () (== i64 (sort-index-end 0x1450000 32768) 0x1470000) (refl))

; clip a run endpoint and choose between two already compared keys.
(defn sort-bound ((start i64) (width i64) (end i64)) i64
  (? (> (+ start width) end) end (+ start width)))
(defn sort-pick ((left i64) (right i64) (a i64) (b i64)) i64
  (? (<= left right) a b))
(theorem sort-run-complete () (== i64 (sort-bound 4 8 16) 12) (refl))
(theorem sort-run-short () (== i64 (sort-bound 12 8 16) 16) (refl))
(theorem sort-run-empty () (== i64 (sort-bound 16 8 16) 16) (refl))
(theorem sort-left-tie ((a i64) (b i64)) (== i64 (sort-pick 65 65 a b) a) (refl))
(theorem sort-left-first ((a i64) (b i64)) (== i64 (sort-pick 65 66 a b) a) (refl))
(theorem sort-right-first ((a i64) (b i64)) (== i64 (sort-pick 66 65 a b) b) (refl))

; for any two keys, keep the complete record from the winning side.
(theorem sort-choose-left ((x i64) (y i64) (a i64) (b i64) (wins (== i64 1 (<= x y))))
  (== i64 a (sort-pick x y a b))
  (match wins (in (== _ _ flag)) (return (== i64 a (? flag a b))) ((refl) (refl))))
(theorem sort-choose-right ((x i64) (y i64) (a i64) (b i64) (wins (== i64 0 (<= x y))))
  (== i64 b (sort-pick x y a b))
  (match wins (in (== _ _ flag)) (return (== i64 b (? flag a b))) ((refl) (refl))))

; merge two sorted runs of length two. the low bits name the original
; position. strict order on the whole record therefore checks stable
; order on keys, including ties between runs.
(defn sort-member ((x i64) (a i64) (b i64) (c i64) (d i64)) i64
  (or (= x a) (= x b) (= x c) (= x d)))
(defn sort-two-runs ((a i64) (b i64) (c i64) (d i64)) i64
  (let* ((first (sort-pick (/ a 4) (/ c 4) a c))
         (x (? (= first a) b a)) (y (? (= first c) d c))
         (second (sort-pick (/ x 4) (/ y 4) x y))
         (third (cond ((= second b) c) ((= second d) a)
                      (t (sort-pick (/ b 4) (/ d 4) b d))))
         (last (cond ((= second b) d) ((= second d) b)
                     (t (sort-pick (/ b 4) (/ d 4) d b)))))
    (and (< first second) (< second third) (< third last)
         (sort-member a first second third last) (sort-member b first second third last)
         (sort-member c first second third last) (sort-member d first second third last))))

; four two-bit weights give 256 combinations, including 100 pairs
; of sorted runs. also check all byte ties and both sides of the
; input limit. this checks the model independently of assembly execution.
(defn sort-case ((n i64)) i64
  (let* ((a (& n 3)) (b (& (ash n -2) 3)) (c (& (ash n -4) 3))
         (d (ash n -6)) (size (+ 65150 n)))
    (and (= (sort-pick n n 0 1) 0)
         (= (sort-limit size) (? (> (sort-room size) 0) (+ 0x1410002 size) 0))
         (or (> a b) (> c d)
             (sort-two-runs (* 4 a) (+ (* 4 b) 1) (+ (* 4 c) 2) (+ (* 4 d) 3))))))
(defn sort-cases ((left Nat) (n i64)) i64
  (match left
    ((O) 1)
    ((S k) (and (sort-case n) (sort-cases k (+ n 1))))))
(theorem sort-merge-cases ()
  (== i64 (and (sort-cases 128 0) (sort-cases 128 128)) 1) (refl))
(sort-pick 65 65 1 2)
