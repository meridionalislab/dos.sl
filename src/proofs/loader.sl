; Copyright (c) 2026 David Lucius Severus

(include "../kernel/rules.sl")

; The Nat identity accounts for a paragraph between two spans. It
; assumes both sizes. The checks below compute the sizes with the
; kernel's fixed-width rules and verify where each header ends up.
(defn advance ((n Nat) (base Nat)) Nat
  (match n ((O) base) ((S k) (S (advance k base)))))
(lemma lift ((a Nat) (b Nat) (p (== Nat a b))) (== Nat (S a) (S b))
  (match p (in (== _ _ n)) (return (== Nat (S a) (S n))) ((refl) (refl))))
(theorem split-conserves ((left Nat) (right Nat) (base Nat))
  (== Nat (advance (advance left (S right)) base)
          (advance left (S (advance right base))))
  (match left (as n)
    (return (== Nat (advance (advance n (S right)) base)
                    (advance n (S (advance right base)))))
    ((O) (refl))
    ((S k) (lift (advance (advance k (S right)) base)
                 (advance k (S (advance right base))) (split-conserves k right base)))))

; An exact fit leaves no second header. For a split, check the header
; address, the paragraph it consumes and the unchanged end of the block.
(defn split-ok ((base i64) (size i64) (used i64)) i64
  (let* ((next (mcb-next base used)) (rest (mcb-remainder size used)))
    (and (>= used 0) (< used size) (>= rest 0)
         (= next (+ base 1 used)) (= (+ used 1 rest) size)
         (= (mcb-next next rest) (mcb-next base size)))))
(defn check-span ((n Nat) (base i64) (size i64) (k i64)) i64
  (match n
    ((O) 1)
    ((S rest) (and (split-ok base size k) (check-span rest base size (+ k 1))))))
(theorem mcb-page () (== i64 (check-span 32 0x0fff 0x9000 0) 1) (refl))
(theorem mcb-end () (== i64 (check-span 32 0x0fff 0x9000 0x8fe0) 1) (refl))
(theorem mcb-interior () (== i64 (check-span 32 0x0fff 0x9000 0x100) 1) (refl))
(theorem mcb-middle () (== i64 (check-span 32 0x0fff 0x9000 0x47f0) 1) (refl))
; Check every possible split of a small block at a different base.
(theorem mcb-small () (== i64 (check-span 47 0x25a3 47 0) 1) (refl))
(theorem mcb-no-split () (== i64 (split-ok 0x25a3 47 47) 0) (refl))
(theorem mcb-exact () (== i64 (mcb-next 0x0fff 0x9000) 0xa000) (refl))
(theorem mcb-empty () (== i64 (mcb-remainder 0x9000 0x8fff) 0) (refl))

(theorem keep-minimum () (== i64 (keep-size 5) 6) (refl))
(theorem keep-request () (== i64 (keep-size 32) 32) (refl))
(theorem keep-rounding () (== i64 (keep-size (paragraphs 65535)) 4096) (refl))
(theorem clean-commit () (== i64 (commit-ax 0x88 0x40) 0x6888) (refl))
(theorem device-commit () (== i64 (commit-ax 0x42 0x80) 0x6842) (refl))
(theorem dirty-commit () (== i64 (commit-ax 0x88 0) 0x6805) (refl))

(theorem prefix-cap () (== i64 (prefix-span 0x1000 0xa000) 4079) (refl))
(theorem prefix-small () (== i64 (prefix-span 0x1600 0x1723) 275) (refl))
(theorem prefix-call () (== i64 (prefix-offset 275) 0x1130) (refl))
(theorem prefix-target () (== i64 (prefix-segment 275) 0xfef9) (refl))
(theorem prefix-last () (== i64 (prefix-record 65535) 0x5efffc) (refl))
(theorem prefix-high () (== i64 (prefix-fits 0x9ff0) 1) (refl))
(theorem prefix-over () (== i64 (prefix-fits 0x9ff1) 0) (refl))

; every possible last page size includes exactly its occupied paragraphs
(defn check-rounding ((n Nat) (k i64)) i64
  (match n
    ((O) 1)
    ((S rest)
      (let ((bytes (mz-image-end (? (= k 0) 1024 (+ 512 k)) 2)))
        (? (= (mz-short 2 bytes) 0)
          (? (>= (* 16 (paragraphs bytes)) (? (= k 0) 1024 (+ 512 k)))
            (? (< (* 16 (paragraphs bytes)) (+ (? (= k 0) 1024 (+ 512 k)) 16))
              (check-rounding rest (+ k 1)) 0) 0) 0)))))
(defn pages ((n Nat) (k i64)) i64
  (match n
    ((O) 1)
    ((S rest) (? (= (check-rounding 16 k) 1) (pages rest (+ k 16)) 0))))
(theorem mz-rounding () (== i64 (pages 32 0) 1) (refl))
; count the remaining space for the carriage return in the process prefix
(defn check-input ((n Nat) (k i64)) i64
  (match n
    ((O) 1)
    ((S rest)
      (let ((upper (? (> k 96) (? (< k 123) (+ 65 (- k 97)) k) k)))
        (? (= (tail-size k) (? (< k 127) k 126))
          (? (= (fold-case k) upper)
            (? (< (+ 129 (tail-size k)) 256)
              (check-input rest (+ k 1)) 0) 0) 0)))))
(defn input-rows ((n Nat) (k i64)) i64
  (match n
    ((O) 1)
    ((S rest) (? (= (check-input 16 k) 1) (input-rows rest (+ k 16)) 0))))
(theorem tail-and-case () (== i64 (input-rows 16 0) 1) (refl))
(program-end 16 400 1)
