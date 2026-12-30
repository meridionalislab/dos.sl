; Copyright (c) 2026 David Lucius Severus

(include "../programs/graftabl/graft-rules.sl")

(theorem graft-absent () (== i64 (graft-status 0) 2) (refl))
(theorem graft-custom () (== i64 (graft-status -1) 2) (refl))
(theorem graft-active () (== i64 (graft-status 437) 1) (refl))
(theorem graft-initial () (== i64 (graft-installed 0) 0) (refl))
(theorem graft-repair () (== i64 (graft-installed -1) 1) (refl))
(theorem graft-reload () (== i64 (graft-installed 850) 1) (refl))
(theorem graft-us ((p i64)) (== i64 (graft-next p 437) 437) (refl))
(theorem graft-ml ((p i64)) (== i64 (graft-next p 850) 850) (refl))
(theorem graft-po ((p i64)) (== i64 (graft-next p 860) 860) (refl))
(theorem graft-cf ((p i64)) (== i64 (graft-next p 863) 863) (refl))
(theorem graft-no ((p i64)) (== i64 (graft-next p 865) 865) (refl))
(theorem graft-unknown ((p i64)) (== i64 (graft-next p 864) p) (refl))
(theorem graft-mail-low () (== i64 (graft-segment-slot 65533) 65535) (refl))
(theorem graft-mail-zero () (== i64 (graft-segment-slot 65534) 0) (refl))
(theorem graft-mail-one () (== i64 (graft-segment-slot 65535) 1) (refl))

; every byte request leaves the reserved range and the absent handler unchanged
(defn graft-check ((op i64)) i64
  (and (= (graft-reply 0 op) op) (= (graft-locator 0 op) 0)
       (= (graft-reply 1 op) (? (> op 247) op 255))
       (= (graft-locator 1 op) (= op 1))))
(defn graft-halves ((test (forall ((x i64)) i64))) (forall ((x i64)) i64)
  (lambda ((x i64)) (and (test (* x 2)) (test (+ (* x 2) 1)))))
(theorem graft-functions () (== i64
  ((graft-halves (graft-halves (graft-halves (graft-halves
    (graft-halves (graft-halves (graft-halves (graft-halves graft-check)))))))) 0) 1) (refl))

; ten binary choices span every decimal operand of at most three digits
(defn graft-selection ((x i64)) i64
  (= (graft-page x)
     (? (or (= x 437) (= x 850) (= x 860) (= x 863) (= x 865)) x 0)))
(theorem graft-positions () (== i64
  ((graft-halves (graft-halves (graft-halves (graft-halves (graft-halves
    (graft-halves (graft-halves (graft-halves (graft-halves (graft-halves graft-selection)))))))))) 0) 1) (refl))

(theorem graft-rom-low () (== i64 (graft-rom 0xbffff) 0) (refl))
(theorem graft-rom-first () (== i64 (graft-rom 0xc0000) 1) (refl))
(theorem graft-rom-last () (== i64 (graft-rom 0xcfc00) 1) (refl))
(theorem graft-rom-over () (== i64 (graft-rom 0xcfc01) 0) (refl))

; an observation is any request which does not select a replacement table
(inductive Queries () (-> (i64 i64) Prop)
  (stop ((p i64)) (Queries p p))
  (query ((p i64) (op i64) (q i64) (quiet (== i64 0 (graft-page op)))
          (rest (Queries (graft-next p op) q)))
    (Queries p q)))

(lemma keep-page ((p i64) (op i64) (quiet (== i64 0 (graft-page op))))
  (== i64 p (graft-next p op))
  (match quiet (in (== _ _ page))
    (return (== i64 p (? page op p))) ((refl) (refl))))

; compose the equality of each observation with the remainder of the trace
(lemma join-page ((p i64) (q i64) (r i64) (first (== i64 p q)) (last (== i64 q r)))
  (== i64 p r)
  (match last (in (== _ _ end)) (return (== i64 p end)) ((refl) first)))

(theorem queries-preserve ((p i64) (q i64) (trace (Queries p q)))
  (== i64 p q)
  (match trace (in (Queries a b)) (return (== i64 a b))
    ((stop a) (refl))
    ((query a op b quiet rest)
      (join-page a (graft-next a op) b (keep-page a op quiet)
        (queries-preserve (graft-next a op) b rest)))))

(theorem graft-observations ((p i64)) (Queries p p)
  (query p 0 p (refl) (query p 1 p (refl) (query p -1 p (refl) (stop p)))))

(graft-next 437 863)
