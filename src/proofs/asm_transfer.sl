; Copyright (c) 2026 David Lucius Severus

; Model the register and repeat rules of asm/strings.sl. The opcode
; selects the width and DF selects the direction on every iteration.
(defn transfer-stride ((kind i64) (flags i64)) i64
  (let ((width (+ 1 (& kind 1)))) (? (& flags 0x400) (- 0 width) width)))
(defn transfer-step ((index i64) (stride i64)) i64
  (% (+ 65536 (+ index stride)) 65536))
; remove the width bit before testing the operation family
(defn transfer-family ((opcode i64)) i64 (& opcode 0xfe))
(defn transfer-source ((kind i64) (si i64) (flags i64)) i64
  (? (= (transfer-family kind) 0xaa) si
    (? (= (transfer-family kind) 0xae) si (transfer-step si (transfer-stride kind flags)))))
(defn transfer-dest ((kind i64) (di i64) (flags i64)) i64
  (? (= (transfer-family kind) 0xac) di (transfer-step di (transfer-stride kind flags))))
(defn transfer-again ((kind i64) (prefix i64) (left i64) (zero i64)) i64
  (? (= prefix 0) 0
    (? (= left 0) 0
      (? (= (% (transfer-family kind) 8) 6) (? (= (% prefix 2) zero) 1 0) 1))))
(defn transfer-address ((segment i64) (offset i64)) i64
  (+ 0x600000 (% (+ (* 16 segment) offset) 0x100000)))
(defn transfer-second ((address i64)) i64
  (+ 0x600000 (% (+ 1 address) 0x100000)))
(defn mapper-entry ((pc i64)) i64
  (? (< pc 0x601020) 0 (? (< pc 0x60102c) 1 0)))
(defn transfer-status ((old i64) (arithmetic i64)) i64
  (| (& old 0xf72a) (& arithmetic 0x8d5)))

(theorem stos-preserves-si ((si i64) (flags i64))
  (== i64 (transfer-source 0xaa si flags) si) (refl))
(theorem scas-preserves-si ((si i64) (flags i64))
  (== i64 (transfer-source 0xae si flags) si) (refl))
(theorem lods-preserves-di ((di i64) (flags i64))
  (== i64 (transfer-dest 0xac di flags) di) (refl))
(theorem movs-source ((si i64) (flags i64))
  (== i64 (transfer-source 0xa4 si flags) (transfer-step si (? (& flags 0x400) -1 1))) (refl))
(theorem cmps-dest ((di i64) (flags i64))
  (== i64 (transfer-dest 0xa6 di flags) (transfer-step di (? (& flags 0x400) -1 1))) (refl))
(theorem word-store-index ((si i64)) (== i64 (transfer-source 0xab si 0) si) (refl))
(theorem word-load-index ((di i64)) (== i64 (transfer-dest 0xad di 0x400) di) (refl))
(theorem word-scan-index ((si i64)) (== i64 (transfer-source 0xaf si 0x400) si) (refl))
(theorem word-compare-stop () (== i64 (transfer-again 0xa7 0xf3 1 0) 0) (refl))
(theorem word-scan-stop () (== i64 (transfer-again 0xaf 0xf2 1 1) 0) (refl))
(theorem last-byte-up () (== i64 (transfer-source 0xac 65535 0x202) 0) (refl))
(theorem first-word-down () (== i64 (transfer-dest 0xaf 0 0x400) 65534) (refl))
(theorem repeat-none ((kind i64) (left i64) (zero i64))
  (== i64 (transfer-again kind 0 left zero) 0) (refl))
(theorem repeat-complete ((kind i64) (zero i64))
  (== i64 (transfer-again kind 0xf3 0 zero) 0) (refl))
(theorem compare-last () (== i64 (transfer-again 0xa6 0xf3 1 0) 0) (refl))
(theorem compare-next () (== i64 (transfer-again 0xa6 0xf3 1 1) 1) (refl))
(theorem scan-last () (== i64 (transfer-again 0xae 0xf2 1 1) 0) (refl))
(theorem scan-next () (== i64 (transfer-again 0xae 0xf2 1 0) 1) (refl))
(theorem store-next ((zero i64)) (== i64 (transfer-again 0xaa 0xf3 1 zero) 1) (refl))
(theorem last-bus-word () (== i64 (transfer-address 65535 15) 0x6fffff) (refl))
(theorem wrapped-high () (== i64 (transfer-second (transfer-address 65535 15)) 0x600000) (refl))
(theorem high-alias () (== i64 (transfer-address 65535 65535) 0x60ffef) (refl))
(theorem before-mapper () (== i64 (mapper-entry 0x60101f) 0) (refl))
(theorem enter-mapper () (== i64 (mapper-entry (transfer-address 256 32)) 1) (refl))
(theorem leave-mapper () (== i64 (mapper-entry 0x60102b) 1) (refl))
(theorem after-mapper () (== i64 (mapper-entry 0x60102c) 0) (refl))
(theorem preserve-control () (== i64 (transfer-status 0xffff 0) 0xf72a) (refl))
(theorem arithmetic-only () (== i64 (transfer-status 0 0xffff) 0x8d5) (refl))

; a repeat step consumes a nonzero counter
(defn transfer-ready ((n i64)) i64 (? (> n 0) (? (< n 65536) 1 0) 0))
(theorem transfer-empty () (== i64 (transfer-ready 0) 0) (refl))
(theorem transfer-last () (== i64 (transfer-ready 65535) 1) (refl))
(theorem transfer-too-large () (== i64 (transfer-ready 65536) 0) (refl))
(theorem enter-prefix () (== i64 (transfer-address 0x1000 0x50) 0x610050) (refl))
(theorem far-return-stack () (== i64 (transfer-step (transfer-step 65530 4) 2) 0) (refl))
(theorem push-stack () (== i64 (transfer-step 65534 -2) 65532) (refl))
(theorem country-payload ()
  (== i64 (transfer-address 0x2000 (transfer-step 65533 3)) 0x620000) (refl))

; Only REP string operations consume CX. The first iteration depends on
; CX alone. Each later one must also satisfy the last comparison. The
; comparison result is an input because the model omits operand memory.
(defn repeat-enabled ((kind i64) (prefix i64) (cx i64)) i64
  (and (>= kind 0xa4) (<= kind 0xaf) (/= (transfer-family kind) 0xa8)
       (or (= prefix 0xf2) (= prefix 0xf3)) (transfer-ready cx)))
(defn repeat-next ((kind i64) (prefix i64) (cx i64) (zero i64)) i64
  (transfer-again kind prefix (transfer-step cx -1) (& zero 1)))
(theorem no-count () (== i64 (repeat-enabled 0xa4 0xf3 0) 0) (refl))
(theorem no-prefix () (== i64 (repeat-enabled 0xa4 0 1) 0) (refl))
(theorem no-accumulator-test () (== i64 (repeat-enabled 0xa9 0xf3 1) 0) (refl))

; The last field records whether another iteration may start. A pause
; preserves it, so joining two traces cannot restart a completed REP.
(inductive Snapshot () (registers ((si i64) (di i64) (cx i64) (more i64))))
(inductive Transfers ((kind i64) (flags i64) (prefix i64)) (-> (Snapshot Snapshot) Prop)
  (paused ((s Snapshot)) (Transfers kind flags prefix s s))
  (stepped ((s i64) (d i64) (n i64) (zero i64) (end Snapshot)
    (ready (== i64 (repeat-enabled kind prefix n) 1))
    (tail (Transfers kind flags prefix
      (registers (transfer-source kind s flags) (transfer-dest kind d flags)
                 (transfer-step n -1) (repeat-next kind prefix n zero)) end)))
    (Transfers kind flags prefix (registers s d n 1) end)))

(theorem resume-transfer ((kind i64) (flags i64) (prefix i64)
    (s Snapshot) (tgt Snapshot) (end Snapshot)
    (first (Transfers kind flags prefix s tgt)) (last (Transfers kind flags prefix tgt end)))
  (Transfers kind flags prefix s end)
  ((match first (in (Transfers _ _ _ i j))
    (return (forall ((later (Transfers kind flags prefix j end))) (Transfers kind flags prefix i end)))
    ((paused i) (lambda ((rest (Transfers kind flags prefix i end))) rest))
    ((stepped x y z zero j ready tail)
      (lambda ((rest (Transfers kind flags prefix j end)))
        (stepped x y z zero end ready
          (resume-transfer kind flags prefix
            (registers (transfer-source kind x flags) (transfer-dest kind y flags)
                       (transfer-step z -1) (repeat-next kind prefix z zero))
            j end tail rest)))))
   last))

(theorem stopped-transfer ((kind i64) (flags i64) (prefix i64)
    (s i64) (d i64) (n i64) (end Snapshot)
    (trace (Transfers kind flags prefix (registers s d n 0) end)))
  (== Snapshot (registers s d n 0) end)
  (match trace (in (Transfers _ _ _ a b)) (return (== Snapshot a b))
    ((paused i) (refl))))

; Byte and word moves start from the same registers with DF set.
(theorem two-moves () (Transfers 0xa5 0x400 0xf3 (registers 0 1 2 1) (registers 65532 65533 0 0))
  (resume-transfer 0xa5 0x400 0xf3 (registers 0 1 2 1) (registers 65534 65535 1 1) (registers 65532 65533 0 0)
    (stepped 0 1 2 0 (registers 65534 65535 1 1) (refl) (paused (registers 65534 65535 1 1)))
    (stepped 65534 65535 1 0 (registers 65532 65533 0 0) (refl) (paused (registers 65532 65533 0 0)))))
(theorem two-byte-moves () (Transfers 0xa4 0x400 0xf3 (registers 0 1 2 1) (registers 65534 65535 0 0))
  (stepped 0 1 2 0 (registers 65534 65535 0 0) (refl)
    (stepped 65535 0 1 0 (registers 65534 65535 0 0) (refl) (paused (registers 65534 65535 0 0)))))

; REPE stops at the first mismatch. REPNE stops at the first match.
(theorem compare-mismatch () (Transfers 0xa6 0 0xf3 (registers 1 2 3 1) (registers 2 3 2 0))
  (stepped 1 2 3 0 (registers 2 3 2 0) (refl) (paused (registers 2 3 2 0))))
(theorem scan-match () (Transfers 0xaf 0 0xf2 (registers 1 2 3 1) (registers 1 6 1 0))
  (stepped 1 2 3 0 (registers 1 6 1 0) (refl)
    (stepped 1 4 2 1 (registers 1 6 1 0) (refl) (paused (registers 1 6 1 0)))))

; chain two equalities to carry a register value across successive steps.
(lemma equal-chain ((a i64) (b i64) (c i64) (p (== i64 a b)) (q (== i64 b c)))
  (== i64 a c)
  (match q (in (== _ _ n)) (return (== i64 a n)) ((refl) p)))

(theorem source-invariant ((kind i64) (flags i64) (prefix i64) (a Snapshot) (b Snapshot)
    (law (forall ((u i64)) (== i64 u (transfer-source kind u flags))))
    (trace (Transfers kind flags prefix a b)))
  (== i64 (match a ((registers si di cx more) si))
          (match b ((registers si di cx more) si)))
  (match trace (in (Transfers _ _ _ i j))
    (return (== i64 (match i ((registers si di cx more) si))
                    (match j ((registers si di cx more) si))))
    ((paused i) (refl))
    ((stepped x y z zero j ready tail)
      (equal-chain x (transfer-source kind x flags) (match j ((registers si di cx more) si))
        (law x)
        (source-invariant kind flags prefix
          (registers (transfer-source kind x flags) (transfer-dest kind y flags)
                     (transfer-step z -1) (repeat-next kind prefix z zero))
          j law tail)))))

(theorem dest-invariant ((kind i64) (flags i64) (prefix i64) (a Snapshot) (b Snapshot)
    (law (forall ((u i64)) (== i64 u (transfer-dest kind u flags))))
    (trace (Transfers kind flags prefix a b)))
  (== i64 (match a ((registers si di cx more) di))
          (match b ((registers si di cx more) di)))
  (match trace (in (Transfers _ _ _ i j))
    (return (== i64 (match i ((registers si di cx more) di))
                    (match j ((registers si di cx more) di))))
    ((paused i) (refl))
    ((stepped x y z zero j ready tail)
      (equal-chain y (transfer-dest kind y flags) (match j ((registers si di cx more) di))
        (law y)
        (dest-invariant kind flags prefix
          (registers (transfer-source kind x flags) (transfer-dest kind y flags)
                     (transfer-step z -1) (repeat-next kind prefix z zero))
          j law tail)))))

(theorem stores-keep-source ((flags i64) (prefix i64) (a Snapshot) (b Snapshot) (trace (Transfers 0xaa flags prefix a b)))
  (== i64 (match a ((registers si di cx more) si)) (match b ((registers si di cx more) si)))
  (source-invariant 0xaa flags prefix a b (lambda ((u i64)) (refl)) trace))
(theorem word-stores-keep-source ((flags i64) (prefix i64) (a Snapshot) (b Snapshot) (trace (Transfers 0xab flags prefix a b)))
  (== i64 (match a ((registers si di cx more) si)) (match b ((registers si di cx more) si)))
  (source-invariant 0xab flags prefix a b (lambda ((u i64)) (refl)) trace))
(theorem scans-keep-source ((flags i64) (prefix i64) (a Snapshot) (b Snapshot) (trace (Transfers 0xae flags prefix a b)))
  (== i64 (match a ((registers si di cx more) si)) (match b ((registers si di cx more) si)))
  (source-invariant 0xae flags prefix a b (lambda ((u i64)) (refl)) trace))
(theorem word-scans-keep-source ((flags i64) (prefix i64) (a Snapshot) (b Snapshot) (trace (Transfers 0xaf flags prefix a b)))
  (== i64 (match a ((registers si di cx more) si)) (match b ((registers si di cx more) si)))
  (source-invariant 0xaf flags prefix a b (lambda ((u i64)) (refl)) trace))
(theorem loads-keep-dest ((flags i64) (prefix i64) (a Snapshot) (b Snapshot) (trace (Transfers 0xac flags prefix a b)))
  (== i64 (match a ((registers si di cx more) di)) (match b ((registers si di cx more) di)))
  (dest-invariant 0xac flags prefix a b (lambda ((u i64)) (refl)) trace))
(theorem word-loads-keep-dest ((flags i64) (prefix i64) (a Snapshot) (b Snapshot) (trace (Transfers 0xad flags prefix a b)))
  (== i64 (match a ((registers si di cx more) di)) (match b ((registers si di cx more) di)))
  (dest-invariant 0xad flags prefix a b (lambda ((u i64)) (refl)) trace))
(transfer-step 0 -2)
