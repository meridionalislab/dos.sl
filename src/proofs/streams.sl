; Copyright (c) 2026 David Lucius Severus

(include "../kernel/fs/handle-rules.sl")

; each read records its length and whether it used the duplicate.
; a single cursor advances by the bytes returned by the shared rule.
(inductive History ()
  (empty)
  (request ((before History (erased)) (copy Bool) (n i64))))
(defn read-next ((end i64) (p i64) (n i64)) i64 (+ p (stream-size p n end)))
(inductive Reads ((end i64)) (-> (History History i64 i64) Prop)
  (idle ((h History) (p i64)) (Reads end h h p p))
  (consume ((h History) (r History) (p i64) (q i64) (copy Bool) (n i64)
            (prior (Reads end h r p q)))
    (Reads end h (request r copy n) p (read-next end q n))))

; concatenate two runs when both their histories and their cursors meet.
(theorem resume-reads ((end i64) (h History) (mid History) (last History)
    (p i64) (q i64) (r i64) (prefix (Reads end h mid p q)) (suffix (Reads end mid last q r)))
  (Reads end h last p r)
  ((match suffix (in (Reads _ u v x y))
    (return (forall ((before (Reads end h u p x))) (Reads end h v p y)))
    ((idle u x) (lambda ((before (Reads end h u p x))) before))
    ((consume u v x y copy n prior)
      (lambda ((before (Reads end h u p x)))
        (consume h v p y copy n (resume-reads end h u v p x y before prior)))))
   prefix))

; model the two views of a successfully duplicated handle. each reader
; uses its own observed cursor and publishes the result to both views.
(inductive Aliases ((end i64) (p i64)) (-> (History i64 i64) Prop)
  (duplicate () (Aliases end p (empty) p p))
  (via-first ((h History) (a i64) (b i64) (n i64) (prior (Aliases end p h a b)))
    (Aliases end p (request h (false) n) (read-next end a n) (read-next end a n)))
  (via-copy ((h History) (a i64) (b i64) (n i64) (prior (Aliases end p h a b)))
    (Aliases end p (request h (true) n) (read-next end b n) (read-next end b n))))

; every interleaving agrees with a single cursor for the same requests.
; the model assumes successful lookup and excludes seeks and file changes.
(theorem shared-reads ((end i64) (p i64) (h History) (a i64) (b i64)
                      (trace (Aliases end p h a b)))
  (/\ (Reads end (empty) h p a) (== i64 a b))
  (match trace (in (Aliases _ _ events x y))
    (return (/\ (Reads end (empty) events p x) (== i64 x y)))
    ((duplicate) (conj (idle (empty) p) (refl)))
    ((via-first prev x y n prior)
      (match (shared-reads end p prev x y prior)
        ((conj prefix same)
          (conj (consume (empty) prev p x (false) n prefix) (refl)))))
    ((via-copy prev x y n prior)
      (match (shared-reads end p prev x y prior)
        ((conj prefix same)
          (conj (consume (empty) prev p y (true) n
                  (match same (in (== _ _ pos))
                    (return (Reads end (empty) prev p pos)) ((refl) prefix)))
                (refl)))))))

(theorem read-limit () (Reads 9 (empty) (request (request (empty) (false) 4) (true) 6) 2 9)
  (resume-reads 9 (empty) (request (empty) (false) 4)
    (request (request (empty) (false) 4) (true) 6) 2 6 9
    (consume (empty) (empty) 2 2 (false) 4 (idle (empty) 2))
    (consume (request (empty) (false) 4) (request (empty) (false) 4) 6 6 (true) 6
      (idle (request (empty) (false) 4) 6))))
(theorem shared-limit () (Aliases 9 2 (request (request (empty) (false) 4) (true) 6) 9 9)
  (via-copy (request (empty) (false) 4) 6 6 6 (via-first (empty) 2 2 4 (duplicate))))
(theorem no-negative-read ((p i64) (n i64) (end i64) (nonpositive (== i64 1 (<= n 0))))
  (== i64 0 (stream-size p n end))
  (match nonpositive (in (== _ _ flag))
    (return (== i64 0 (let ((room (- end p)))
      (? flag 0 (? (>= p end) 0 (? (> n room) room n))))))
    ((refl) (refl))))
(theorem no-empty-read ((p i64) (end i64))
  (== i64 (stream-size p 0 end) 0) (refl))
(stream-size 0 1 1)
