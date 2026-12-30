; Copyright (c) 2026 David Lucius Severus

(include "../programs/edlin/edlin-rules.sl")

; the first unwritten line starts at offset 3 in this packed state.
(defn ed-probe () i64 (ed-state 0xa00003 0xa0fffe 4097))
(theorem ed-prefix () (== i64 (ed-begin (ed-probe)) 0xa00003) (refl))
(theorem ed-written () (== i64 (ed-end (ed-probe)) 0xa0fffe) (refl))
(theorem ed-line () (== i64 (ed-current (ed-probe)) 4097) (refl))
(theorem ed-focus () (== i64 (ed-at (ed-probe) 2) (ed-state 0xa00003 0xa0fffe 2)) (refl))

; given the next line address, W moves the start, keeps the end and
; resets the current line. finding that address belongs to the editor.
(theorem ed-advance-prefix ()
  (== i64 (ed-state 0xa00102 (ed-end (ed-probe)) 1) 0x10102fffe) (refl))

; exercise every high byte of the prefix with both low and high
; line numbers. changing focus must preserve the two byte offsets.
(defn ed-roundtrip ((start i64) (end i64) (line i64)) i64
  (let* ((state (ed-state start end line)) (reset (ed-at state 1)))
    (and (= (ed-begin state) start) (= (ed-end state) end)
         (= (ed-current state) line)
         (= (ed-begin reset) start) (= (ed-end reset) end)
         (= (ed-current reset) 1))))
(defn ed-prefixes ((count Nat) (p i64)) i64
  (match count
    ((O) 1)
    ((S k)
      (and (ed-roundtrip p (+ p 3) 2)
           (ed-roundtrip (+ p 1) 0xa0fffe 65535)
           (ed-prefixes k (+ p 256))))))
(theorem ed-offsets ()
  (== i64 (and (ed-prefixes 128 0xa00000) (ed-prefixes 128 0xa08000)) 1) (refl))
(theorem ed-first () (== i64 (ed-relative 7 7) 1) (refl))
(theorem ed-before () (== i64 (ed-relative 7 9) 1) (refl))
(theorem ed-back () (== i64 (ed-relative 7 5) 2) (refl))
(theorem ed-here () (== i64 (ed-default 0 42) 42) (refl))
(ed-probe)
