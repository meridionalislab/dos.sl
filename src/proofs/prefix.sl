; Copyright (c) 2026 David Lucius Severus

(include "../kernel/rules.sl")
(include "../kernel/cpu/cpu-rules.sl")

; setmem caps the grant at 0fffh paragraphs before subtracting the psp.
; check the encoded offset and the address reached by the far call at psp:5.
(defn prefix-call-ok ((grant i64)) i64
  (let* ((span (prefix-span 0x1000 (+ 0x1000 grant)))
         (offset (prefix-offset span)))
    (and (= offset (? (> grant 4095) 0xfef0 (* 16 (- grant 16))))
         (= (cpu-physical (prefix-segment span) offset) 0x8000c0))))

; two nested counts cover 4096 grants without a deep recursive call.
; start at one psp and include the first 16 grants above the cap.
(defn prefix-run ((count Nat) (grant i64)) i64
  (match count
    ((O) 1)
    ((S n) (and (prefix-call-ok grant) (prefix-run n (+ grant 1))))))
(defn prefix-blocks ((count Nat) (grant i64)) i64
  (match count
    ((O) 1)
    ((S n) (and (prefix-run 64 grant) (prefix-blocks n (+ grant 64))))))
(theorem prefix-call-range () (== i64 (prefix-blocks 64 16) 1) (refl))

; setmem subtracts two 16-bit segments before it caps the result.
; a lower end segment wraps to a large grant. a grant shorter than
; the psp wraps the offset instead and moves the target up by 64 kib.
(theorem prefix-wrap-grant () (== i64 (prefix-span 0x9ff0 0x1000) 4079) (refl))
(theorem prefix-short-offset () (== i64 (prefix-offset (prefix-span 0x1000 0x100f)) 0xfff0) (refl))
(theorem prefix-short-call ()
  (== i64 (let ((span (prefix-span 0x1000 0x100f)))
            (cpu-physical (prefix-segment span) (prefix-offset span))) 0x8100c0) (refl))
(prefix-call-ok 4096)
