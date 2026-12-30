; Copyright (c) 2026 David Lucius Severus

; Count allocations for a new file in asm/files.sl. The model tracks
; cluster counts only. Chain contents and writes need separate checks.
(defn count-units ((n Nat) (rest Nat)) Nat
  (match n ((O) rest) ((S k) (S (count-units k rest)))))
(defn reserve ((needed Nat) (used Nat)) Nat
  (match needed ((O) used) ((S k) (reserve k (S used)))))
(lemma same-step ((a Nat) (b Nat) (p (== Nat a b))) (== Nat (S a) (S b))
  (match p (in (== _ _ n)) (return (== Nat (S a) (S n))) ((refl) (refl))))
(lemma same-end ((a Nat) (b Nat) (c Nat) (p (== Nat a b)) (q (== Nat b c)))
  (== Nat a c)
  (match q (in (== _ _ n)) (return (== Nat a n)) ((refl) p)))
(lemma unit-transfer ((used Nat) (left Nat))
  (== Nat (S (count-units used left)) (count-units used (S left)))
  (match used (as n)
    (return (== Nat (S (count-units n left)) (count-units n (S left))))
    ((O) (refl))
    ((S k) (same-step (S (count-units k left)) (count-units k (S left))
                      (unit-transfer k left)))))

; A successful reservation has a request, initial free count and remainder.
; A nonempty request consumes one free cluster before the next step.
(inductive Reservation () (-> (Nat Nat Nat) Prop)
  (done ((free Nat)) (Reservation 0 free free))
  (claim ((n Nat) (free Nat) (left Nat) (tail (Reservation n free left)))
    (Reservation (S n) (S free) left)))

(theorem reserve-conserves ((needed Nat) (used Nat) (free Nat) (left Nat)
    (trace (Reservation needed free left)))
  (== Nat (count-units (reserve needed used) left) (count-units used free))
  (match trace (in (Reservation n start rest))
    (return (== Nat (count-units (reserve n used) rest) (count-units used start)))
    ((done available) (refl))
    ((claim k available rest tail)
      (same-end (count-units (reserve k (S used)) rest)
                (count-units (S used) available)
                (count-units used (S available))
                (reserve-conserves k (S used) available rest tail)
                (unit-transfer used available)))))

(theorem reserve-exact ((needed Nat) (free Nat) (left Nat)
    (trace (Reservation needed free left)))
  (== Nat (count-units needed left) free)
  (match trace (in (Reservation n start rest))
    (return (== Nat (count-units n rest) start))
    ((done available) (refl))
    ((claim k available rest tail)
      (same-step (count-units k rest) available (reserve-exact k available rest tail)))))

(theorem no-free-cluster ((n Nat) (left Nat) (trace (Reservation (S n) 0 left))) False
  (match trace (return False)))

; A full subdirectory consumes its extension before the file data.
(theorem extend-directory ((needed Nat) (used Nat) (free Nat) (left Nat)
    (file (Reservation needed free left)))
  (== Nat (count-units (reserve needed (S used)) left) (count-units used (S free)))
  (reserve-conserves (S needed) used (S free) left (claim needed free left file)))
(theorem last-two-clusters () (Reservation 2 2 0)
  (claim 1 1 0 (claim 0 0 0 (done 0))))
(theorem directory-one-short ((left Nat) (trace (Reservation 3 2 left))) False
  (match (reserve-exact 3 2 left trace) (return False)))

(reserve 2 3)
