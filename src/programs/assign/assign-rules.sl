; Copyright (c) 2026 David Lucius Severus

; assgmain stores one based drive numbers at psp offset 103h.
; the two floppy letters occupy the low and high byte of the first word.
(defn assign-pair ((table i64) (source i64) (target i64)) i64
  (? (= source 1) (+ (& table 0xff00) target)
    (+ (& table 255) (* 256 target))))
; a candidate map holds one byte per supported physical drive.
(defn assign-update ((table i64) (source i64) (target i64)) i64
  (? (<= source 2) (+ (& table 0xffff0000) (assign-pair table source target))
    (+ (& table 65535) (* 65536 (assign-pair (/ table 65536) (- source 2) target)))))
(defn assign-level ((resident i64) (changed i64)) i64
  (? resident (? changed 2 255) 1))
(defn assign-reply ((resident i64) (op i64)) i64
  (? resident (? (< op 2) 255 op) op))
