; Copyright (c) 2026 David Lucius Severus

(include "../../src/kernel/cpu/cpu-rules.sl")

; Composition of a fixed number of index updates. This part is an
; arithmetic identity and has no instruction or repeat-count guard.
(defn cpu-iterations ((prefix Nat) (suffix Nat)) Nat
  (match prefix
    ((O) suffix)
    ((S k) (S (cpu-iterations k suffix)))))

(defn cpu-trace ((steps Nat) (offset i64) (stride i64)) i64
  (match steps
    ((O) offset)
    ((S k) (cpu-advance (cpu-trace k offset stride) stride))))

(lemma cpu-step-equal ((x i64) (y i64) (stride i64) (p (== i64 x y)))
  (== i64 (cpu-advance x stride) (cpu-advance y stride))
  (match p (in (== _ _ n))
    (return (== i64 (cpu-advance x stride) (cpu-advance n stride)))
    ((refl) (refl))))

(theorem cpu-resume-index ((later Nat) (earlier Nat) (offset i64) (stride i64))
  (== i64 (cpu-trace (cpu-iterations later earlier) offset stride)
          (cpu-trace later (cpu-trace earlier offset stride) stride))
  (match later (as n)
    (return (== i64 (cpu-trace (cpu-iterations n earlier) offset stride)
                    (cpu-trace n (cpu-trace earlier offset stride) stride)))
    ((O) (refl))
    ((S k)
      (cpu-step-equal (cpu-trace (cpu-iterations k earlier) offset stride)
                      (cpu-trace k (cpu-trace earlier offset stride) stride)
                      stride (cpu-resume-index k earlier offset stride)))))

; REP MOVS uses only CX to decide whether another move is due. Apply
; that test to the remaining count before consuming each budget unit.
; The state covers SI, DI and CX. Memory effects are outside this model.
(defn cpu-move-step ((offset i64) (cx i64) (step i64)) i64
  (? (cpu-repeat-more 4 cx 0xf3 0) (cpu-advance offset step) offset))
(defn cpu-remaining ((budget Nat) (cx i64)) i64
  (match budget
    ((O) cx)
    ((S k) (let ((n (cpu-remaining k cx))) (cpu-move-step n n -1)))))
(defn cpu-after ((budget Nat) (index i64) (cx i64) (step i64)) i64
  (match budget
    ((O) index)
    ((S k) (cpu-move-step (cpu-after k index cx step) (cpu-remaining k cx) step))))
(defn cpu-moves ((budget Nat) (opcode i64) (flags i64) (index i64) (cx i64)) i64
  (cpu-after budget index cx (cpu-stride (& opcode 1) (& flags 0x400))))

; A resumed move needs the same index and the same remaining count.
(lemma cpu-move-equal ((x i64) (y i64) (a i64) (b i64) (step i64)
    (p (== i64 x y)) (q (== i64 a b)))
  (== i64 (cpu-move-step x a step) (cpu-move-step y b step))
  (match p (in (== _ _ m))
    (return (== i64 (cpu-move-step x a step) (cpu-move-step m b step)))
    ((refl)
      (match q (in (== _ _ n))
        (return (== i64 (cpu-move-step x a step) (cpu-move-step x n step)))
        ((refl) (refl))))))
(theorem cpu-resume-cx ((later Nat) (earlier Nat) (cx i64))
  (== i64 (cpu-remaining (cpu-iterations later earlier) cx)
          (cpu-remaining later (cpu-remaining earlier cx)))
  (match later (as n)
    (return (== i64 (cpu-remaining (cpu-iterations n earlier) cx)
                    (cpu-remaining n (cpu-remaining earlier cx))))
    ((O) (refl))
    ((S k)
      (cpu-move-equal (cpu-remaining (cpu-iterations k earlier) cx)
                      (cpu-remaining k (cpu-remaining earlier cx))
                      (cpu-remaining (cpu-iterations k earlier) cx)
                      (cpu-remaining k (cpu-remaining earlier cx)) -1
                      (cpu-resume-cx k earlier cx) (cpu-resume-cx k earlier cx)))))

; This covers both SI and DI, including a budget that exhausts CX.
(theorem cpu-resume-movs ((later Nat) (earlier Nat) (index i64) (cx i64) (step i64))
  (== i64 (cpu-after (cpu-iterations later earlier) index cx step)
          (cpu-after later (cpu-after earlier index cx step) (cpu-remaining earlier cx) step))
  (match later (as n)
    (return (== i64 (cpu-after (cpu-iterations n earlier) index cx step)
                    (cpu-after n (cpu-after earlier index cx step) (cpu-remaining earlier cx) step)))
    ((O) (refl))
    ((S k)
      (cpu-move-equal (cpu-after (cpu-iterations k earlier) index cx step)
                      (cpu-after k (cpu-after earlier index cx step) (cpu-remaining earlier cx) step)
                      (cpu-remaining (cpu-iterations k earlier) cx)
                      (cpu-remaining k (cpu-remaining earlier cx)) step
                      (cpu-resume-movs k earlier index cx step) (cpu-resume-cx k earlier cx)))))

(theorem cpu-empty-cx ((budget Nat)) (== i64 (cpu-remaining budget 0) 0)
  (match budget (as n) (return (== i64 (cpu-remaining n 0) 0))
    ((O) (refl))
    ((S k) (cpu-move-equal (cpu-remaining k 0) 0 (cpu-remaining k 0) 0 -1
                            (cpu-empty-cx k) (cpu-empty-cx k)))))
(theorem cpu-empty-movs ((budget Nat) (index i64) (step i64))
  (== i64 (cpu-after budget index 0 step) index)
  (match budget (as n) (return (== i64 (cpu-after n index 0 step) index))
    ((O) (refl))
    ((S k) (cpu-move-equal (cpu-after k index 0 step) index (cpu-remaining k 0) 0 step
                            (cpu-empty-movs k index step) (cpu-empty-cx k)))))

; Once an earlier run consumes the last count, extra budget cannot
; change either index. Use the actual opcode width and direction bit.
(lemma cpu-finished-index ((budget Nat) (index i64) (step i64) (cx i64)
    (done (== i64 0 cx))) (== i64 (cpu-after budget index cx step) index)
  (match done (in (== _ _ n)) (return (== i64 (cpu-after budget index n step) index))
    ((refl) (cpu-empty-movs budget index step))))
(lemma cpu-same-end ((a i64) (b i64) (c i64) (p (== i64 a b)) (q (== i64 b c)))
  (== i64 a c)
  (match q (in (== _ _ n)) (return (== i64 a n)) ((refl) p)))
(theorem cpu-movs-complete ((extra Nat) (earlier Nat) (opcode i64) (flags i64)
    (index i64) (cx i64) (done (== i64 0 (cpu-remaining earlier cx))))
  (== i64 (cpu-moves (cpu-iterations extra earlier) opcode flags index cx)
          (cpu-moves earlier opcode flags index cx))
  (let ((step (cpu-stride (& opcode 1) (& flags 0x400)))
        (end (cpu-moves earlier opcode flags index cx)))
    (cpu-same-end (cpu-moves (cpu-iterations extra earlier) opcode flags index cx)
                  (cpu-after extra end (cpu-remaining earlier cx) step) end
                  (cpu-resume-movs extra earlier index cx step)
                  (cpu-finished-index extra end step (cpu-remaining earlier cx) done))))
(theorem cpu-last-move ((extra Nat) (index i64) (opcode i64) (flags i64))
  (== i64 (cpu-moves (cpu-iterations extra 1) opcode flags index 1)
          (cpu-advance index (cpu-stride (& opcode 1) (& flags 0x400))))
  (cpu-movs-complete extra 1 opcode flags index 1 (refl)))

(theorem cpu-stack-interrupt () (== i64 (cpu-trace 3 4 -2) 65534) (refl))
(theorem cpu-stack-return () (== i64 (cpu-trace 3 65534 2) 4) (refl))
(theorem cpu-movsb-backward ()
  (== i64 (and (= (cpu-moves 5 0xa4 0x400 0 2) 65534) (= (cpu-moves 5 0xa4 0x400 1 2) 65535)
               (= (cpu-remaining 5 2) 0)) 1) (refl))
(theorem cpu-movsw-backward ()
  (== i64 (and (= (cpu-moves 2 0xa5 0x400 0 2) 65532) (= (cpu-moves 2 0xa5 0x400 1 2) 65533)
               (= (cpu-remaining 2 2) 0)) 1) (refl))
(theorem cpu-movsw-forward ()
  (== i64 (and (= (cpu-moves 1 0xa5 0x202 65535 3) 1) (= (cpu-moves 1 0xa5 0x202 65534 3) 0)
               (= (cpu-remaining 1 3) 2)) 1) (refl))
(theorem cpu-movs-reverse () (== i64 (cpu-moves 12 0xa5 0x400 4 12) 65516) (refl))
(cpu-advance 40 2)
