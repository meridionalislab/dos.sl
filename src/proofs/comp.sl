; Copyright (c) 2026 David Lucius Severus

(include "../programs/comp/comp-rules.sl")

(theorem comp-empty () (== i64 (comp-window 0) 0) (refl))
(theorem comp-tail () (== i64 (comp-window 61439) 61439) (refl))
(theorem comp-full () (== i64 (comp-window 61440) 61440) (refl))
(theorem comp-over () (== i64 (comp-window 61441) 61440) (refl))
(theorem comp-continue () (== i64 (comp-stop 9) 0) (refl))
(theorem comp-tenth () (== i64 (comp-stop 10) 1) (refl))
(theorem comp-first-file ((x i64) (y i64)) (== i64 (comp-marker 61439 x y) x) (refl))
(theorem comp-no-marker ((x i64) (y i64)) (== i64 (comp-marker 61440 x y) 0) (refl))
(theorem comp-second-file ((x i64) (y i64)) (== i64 (comp-marker 61441 x y) y) (refl))
(theorem comp-swap-back ((x i64) (y i64)) (== i64 (comp-marker 122881 x y) x) (refl))
(theorem comp-yes () (== i64 (comp-answer 89) 1) (refl))
(theorem comp-no () (== i64 (comp-answer 78) 0) (refl))
(theorem comp-invalid () (== i64 (comp-answer 10) -1) (refl))

; enumerate the reachable mismatch counts so an eleventh increment is impossible
(inductive Cap () (-> (i64) Prop)
  (level0 () (Cap 0))
  (level1 () (Cap 1))
  (level2 () (Cap 2))
  (level3 () (Cap 3))
  (level4 () (Cap 4))
  (level5 () (Cap 5))
  (level6 () (Cap 6))
  (level7 () (Cap 7))
  (level8 () (Cap 8))
  (level9 () (Cap 9))
  (level10 () (Cap 10)))

; the last branch would require an equality between one and zero
(lemma step-limit ((n i64) (old (Cap n)) (more (== i64 (comp-stop n) 0)))
  (Cap (+ n 1))
  ((match old (in (Cap k)) (return (forall ((go (== i64 (comp-stop k) 0))) (Cap (+ k 1))))
    ((level0) (lambda ((go (== i64 0 0))) (level1)))
    ((level1) (lambda ((go (== i64 0 0))) (level2)))
    ((level2) (lambda ((go (== i64 0 0))) (level3)))
    ((level3) (lambda ((go (== i64 0 0))) (level4)))
    ((level4) (lambda ((go (== i64 0 0))) (level5)))
    ((level5) (lambda ((go (== i64 0 0))) (level6)))
    ((level6) (lambda ((go (== i64 0 0))) (level7)))
    ((level7) (lambda ((go (== i64 0 0))) (level8)))
    ((level8) (lambda ((go (== i64 0 0))) (level9)))
    ((level9) (lambda ((go (== i64 0 0))) (level10)))
    ((level10) (lambda ((go (== i64 1 0))) (match go (return (Cap 11))))))
   more))

; record mismatches and block boundaries in the type of the trace.
; the byte comparison itself is outside this count model.
(inductive Events ()
  (empty-scan)
  (boundary ((prior Events (erased))))
  (different ((prior Events (erased)))))
(inductive Scan () (-> (Events i64) Prop)
  (start () (Scan (empty-scan) 0))
  (resume ((n i64) (events Events) (prior (Scan events n)) (ready (== i64 (comp-stop n) 0)))
    (Scan (boundary events) n))
  (mismatch ((n i64) (events Events) (prior (Scan events n)) (ready (== i64 (comp-stop n) 0)))
    (Scan (different events) (+ n 1))))

(theorem mismatch-bound ((events Events) (total i64) (trace (Scan events total))) (Cap total)
  (match trace (in (Scan history i)) (return (Cap i))
    ((start) (level0))
    ((resume n prev prior ready) (mismatch-bound prev n prior))
    ((mismatch n prev prior ready) (step-limit n (mismatch-bound prev n prior) ready))))

; no constructor of the count bound can produce 11.
(theorem no-eleventh ((events Events) (trace (Scan events 11))) False
  (match (mismatch-bound events 11 trace) (return False)))

(theorem two-blocks () (Scan (different (boundary (different (empty-scan)))) 2)
  (mismatch 1 (boundary (different (empty-scan)))
    (resume 1 (different (empty-scan)) (mismatch 0 (empty-scan) (start) (refl)) (refl))
    (refl)))
(comp-stop 10)
