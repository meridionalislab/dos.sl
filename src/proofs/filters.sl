; Copyright (c) 2026 David Lucius Severus

(include "../programs/find/find-rules.sl")
(include "../programs/sort/sort-rules.sl")

(theorem find-count-one ()
  (== i64 (find-hit-count (find-next (find-counters 0 0) 1)) 1) (refl))
(theorem find-skip-line ()
  (== i64 (find-next (find-counters 9 3) 0) (find-counters 10 3)) (refl))
(theorem find-count-wrap ()
  (== i64 (find-next (find-counters 65535 65535) 1) 0) (refl))
(theorem find-line-wrap ()
  (== i64 (find-next (find-counters 65535 3) 1) 4) (refl))
(theorem find-keep-high-bytes ()
  (== i64 (find-new-file (find-counters 511 300)) (find-counters 256 256)) (refl))
(theorem find-partial-read ((last-lf i64))
  (== i64 (find-consumed 4095 last-lf) 4095) (refl))
(theorem find-full-read () (== i64 (find-consumed 4096 128) 128) (refl))
(theorem find-long-line () (== i64 (find-consumed 4096 0) 4096) (refl))

(theorem sort-last-byte () (== i64 (sort-room 65277) 1) (refl))
(theorem sort-full-buffer () (== i64 (sort-room 65278) 0) (refl))
(theorem sort-first-column () (== i64 (sort-column 0) (sort-column 1)) (refl))
(theorem sort-wrap-column () (== i64 (sort-column 65535) 0) (refl))
(theorem sort-short-key () (== i64 (sort-width 4 (sort-column 3)) 256) (refl))
(theorem sort-last-key () (== i64 (sort-width 4 (sort-column 2)) 1) (refl))
; these equations describe the output traversal of an existing index.
(theorem sort-forward-index ((n i64) (i i64))
  (== i64 (sort-position i n 0) i) (refl))
(theorem sort-reverse-first () (== i64 (sort-position 0 32768 1) 32767) (refl))
(theorem sort-reverse-last () (== i64 (sort-position 32767 32768 1) 0) (refl))

; reversal is an in-range involution for every index in these tables.
; applying it a second time recovers the original position, so distinct
; positions cannot collapse into one.
(defn sort-indices ((left Nat) (n i64) (i i64)) i64
  (match left
    ((O) 1)
    ((S k)
      (let ((j (sort-position i n 1)))
        (and (>= j 0) (< j n) (= (+ i j) (- n 1))
             (= (sort-position j n 1) i)
             (sort-indices k n (+ i 1)))))))
(defn sort-counts ((left Nat) (n i64)) i64
  (match left
    ((O) 1)
    ((S k) (and (sort-indices (S k) n 0) (sort-counts k (- n 1))))))
(theorem sort-small-tables () (== i64 (sort-counts 24 24) 1) (refl))

(find-hit-count (find-next (find-counters 100 41) 1))
