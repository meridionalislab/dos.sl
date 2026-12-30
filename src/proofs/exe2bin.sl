; Copyright (c) 2026 David Lucius Severus

(include "../programs/exe2bin/exe2bin-rules.sl")

(theorem e2b-short-header () (== i64 (e2b-header-pages 2) 1) (refl))
(theorem e2b-full-header () (== i64 (e2b-header-pages 32) 1) (refl))
(theorem e2b-long-header () (== i64 (e2b-header-pages 33) 2) (refl))
(theorem e2b-max-header () (== i64 (e2b-pages 4064 128) 1) (refl))
(theorem e2b-header-overflow () (== i64 (e2b-pages 4065 129) -1) (refl))
(theorem e2b-missing-page () (== i64 (e2b-pages 33 1) -1) (refl))
(theorem e2b-last-page () (== i64 (e2b-pages 32 128) 127) (refl))
(theorem e2b-overflow () (== i64 (e2b-pages 32 129) -1) (refl))
(theorem e2b-entire-page () (== i64 (e2b-size 127 0 0) 65024) (refl))
(theorem e2b-partial-page () (== i64 (e2b-size 2 3 0) 515) (refl))
(theorem e2b-strip-prefix () (== i64 (e2b-size 1 260 256) 4) (refl))
(theorem e2b-flat ((count i64)) (== i64 (e2b-entry 0 count) 1) (refl))
(theorem e2b-com () (== i64 (e2b-entry 256 0) 1) (refl))
(theorem e2b-com-fixup () (== i64 (e2b-entry 256 1) 0) (refl))
(theorem e2b-bad-ip ((count i64)) (== i64 (e2b-entry 1 count) 0) (refl))
(theorem e2b-last-word () (== i64 (e2b-target 1 3 21) 19) (refl))
(theorem e2b-partial-word () (== i64 (e2b-target 1 3 20) -1) (refl))
(theorem e2b-wrap () (== i64 (e2b-relocate 65535 1) 0) (refl))

; model validation as a left fold over the relocation records.
; a rejected record keeps the result zero even if the remaining
; targets are valid. file writes are outside this validation model.
(defn e2b-next ((ready i64) (target i64)) i64
  (? (= ready 0) 0 (? (< target 0) 0 1)))

(inductive Relocations ()
  (no-fixups)
  (fixup ((seg i64) (off i64) (more Relocations (erased)))))
(inductive Fixups ((size i64)) (-> (Relocations i64 i64) Prop)
  (finish ((ready i64)) (Fixups size (no-fixups) ready ready))
  (record ((ready i64) (seg i64) (off i64) (end i64)
    (more Relocations)
    (tail (Fixups size more (e2b-next ready (e2b-target seg off size)) end)))
    (Fixups size (fixup seg off more) ready end)))

(theorem no-recovery ((size i64) (table Relocations) (ready i64) (out i64)
    (trace (Fixups size table ready out)) (blocked (== i64 0 ready)))
  (== i64 0 out)
  ((match trace (in (Fixups _ rows i j))
    (return (forall ((rejected (== i64 0 i))) (== i64 0 j)))
    ((finish i) (lambda ((p (== i64 0 i))) p))
    ((record i seg off j more rest)
      (lambda ((p (== i64 0 i)))
        (no-recovery size more (e2b-next i (e2b-target seg off size)) j rest
          (match p (in (== _ _ flag))
            (return (== i64 0 (e2b-next flag (e2b-target seg off size))))
            ((refl) (refl)))))))
   blocked))

; branch on the second byte so a one byte suffix cannot hold a relocation
(theorem outside-image ((seg i64) (off i64) (size i64)
    (bad (== i64 0 (< (+ (+ (* seg 16) off) 1) size))))
  (== i64 -1 (e2b-target seg off size))
  (match bad (in (== _ _ flag))
    (return (== i64 -1 (? flag (+ (* seg 16) off) -1))) ((refl) (refl))))
(theorem inside-image ((seg i64) (off i64) (size i64)
    (good (== i64 1 (< (+ (+ (* seg 16) off) 1) size))))
  (== i64 (+ (* seg 16) off) (e2b-target seg off size))
  (match good (in (== _ _ flag))
    (return (== i64 (+ (* seg 16) off) (? flag (+ (* seg 16) off) -1))) ((refl) (refl))))

(theorem refuse-target ((size i64) (seg i64) (off i64) (more Relocations) (out i64)
    (bad (== i64 -1 (e2b-target seg off size)))
    (suffix (Fixups size more (e2b-next 1 (e2b-target seg off size)) out)))
  (== i64 0 out)
  (no-recovery size more (e2b-next 1 (e2b-target seg off size)) out suffix
    (match bad (in (== _ _ pos))
      (return (== i64 0 (e2b-next 1 pos))) ((refl) (refl)))))

(theorem reject-partial-word ((more Relocations) (out i64)
    (suffix (Fixups 20 more (e2b-next 1 (e2b-target 1 3 20)) out)))
  (== i64 0 out) (refuse-target 20 1 3 more out (outside-image 1 3 20 (refl)) suffix))

(theorem invalid-before-valid () (Fixups 20 (fixup 1 3 (fixup 0 0 (no-fixups))) 1 0)
  (record 1 1 3 0 (fixup 0 0 (no-fixups)) (record 0 0 0 0 (no-fixups) (finish 0))))
(theorem valid-last-word () (Fixups 20 (fixup 1 2 (no-fixups)) 1 1)
  (record 1 1 2 1 (no-fixups) (finish 1)))
(e2b-size 2 3 0)
