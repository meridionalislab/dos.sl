; Copyright (c) 2026 David Lucius Severus

; Prove room by subtraction only after validating the start of the span.
(defn cpu-span ((p i64) (n i64)) i64
  (and (>= p 0x800000) (< p 0x900000) (>= n 0) (<= n (- 0x900000 p))))

; each physical address starts with a word segment and a word offset
; their sum can cross the end of the guest bus at most once
(defn cpu-bus ((address i64)) i64
  (? (< address 0x900000) address (- address 0x100000)))

(defn cpu-word ((value i64)) i64 (% (+ 65536 (% value 65536)) 65536))
(defn cpu-physical ((segment i64) (offset i64)) i64
  (cpu-bus (+ 0x800000 (+ (* (cpu-word segment) 16) (cpu-word offset)))))

; index pairs with bp use ss and direct displacements use ds
(defn cpu-default-segment ((mode i64) (rm i64)) i64
  (? (= rm 2) 10
    (? (= rm 3) 10
      (? (= rm 6) (? (= mode 0) 11 10) 11))))

; wide is zero for byte operands and one for words
(defn cpu-mask ((wide i64)) i64 (? (= wide 0) 255 65535))

; shift the signed range to start at zero, wrap, then shift it back.
(defn cpu-signed ((value i64) (wide i64)) i64
  (? (= wide 0)
    (- (% (+ 384 (% value 256)) 256) 128)
    (- (% (+ 98304 (% value 65536)) 65536) 32768)))

; the fault sentinel lies outside the signed and unsigned result ranges
(defn cpu-narrow ((value i64) (limit i64) (signed i64)) i64
  (? (= signed 0)
    (? (< value 0) 65536 (? (< value limit) value 65536))
    (? (< value (- 0 (/ limit 2))) 65536 (? (< value (/ limit 2)) value 65536))))

; a quotient outside the destination range leaves both registers untouched
(defn cpu-quotient ((dividend i64) (divisor i64) (wide i64) (signed i64)) i64
  (? (= divisor 0) 65536
    (? (< dividend -2147483648) 65536
      (? (> dividend 4294967295) 65536
        (cpu-narrow (/ dividend divisor) (+ 1 (cpu-mask wide)) signed)))))

; the counter has already been decremented for this iteration
; cmps and scas also consult the zero flag
(defn cpu-repeat-more ((kind i64) (cx i64) (rep i64) (zero i64)) i64
  (? (= cx 0) 0
    (let ((match-flag (? (= rep 0xf3) (? (= zero 0) 0 1) (? (= zero 0) 1 0))))
      (? (= kind 6) match-flag (? (= kind 14) match-flag 1)))))

; reduce both inputs before addition so the sum stays in range for every signed value
(defn cpu-advance ((offset i64) (stride i64)) i64
  (% (+ (+ 131072 (% offset 65536)) (% stride 65536)) 65536))

(defn cpu-stride ((wide i64) (direction i64)) i64
  (? (= direction 0) (? (= wide 0) 1 2) (? (= wide 0) -1 -2)))

; only the sign extended word determines the two operand multiply flags
(defn cpu-product-flags ((value i64)) i64
  (? (< value -32768) 0x801 (? (> value 32767) 0x801 0)))

(defn cpu-in-bounds ((value i64) (low i64) (high i64)) i64
  (? (< value low) 0 (? (> value high) 0 1)))

; the vector table is in the first kilobyte of guest memory
(defn cpu-vector ((number i64)) i64
  (+ 0x800000 (* 4 (% (+ 256 (% number 256)) 256))))

; negative register bit offsets address words below the effective address
(defn cpu-bit-word ((index i64)) i64
  (? (< index 0) (- -1 (/ (- -1 index) 16)) (/ index 16)))

(defn cpu-bit-position ((index i64)) i64
  (% (+ 16 (% index 16)) 16))

; the unassigned cell reads as an open bus and ignores writes
; one index register selects thirty two crtc cells
(defn cpu-port-cell ((port i64) (selector i64)) i64
  (? (= port 0x21) 1
    (? (= port 0xa1) 2
      (? (= port 0x61) 3
        (? (= port 0x3d4) 4
          (? (= port 0x3d5) (+ 5 (% (+ 32 (% selector 32)) 32)) 0))))))

; the low bit of each condition code inverts the paired predicate
; short branches, near branches and setcc test the same flags.
(defn cpu-predicate ((pair i64) (flags i64)) i64
  (let ((carry (% flags 2)) (parity (% (/ flags 4) 2))
        (zero (% (/ flags 64) 2)) (sign (% (/ flags 128) 2))
        (overflow (% (/ flags 2048) 2)))
    (? (= pair 0) overflow
      (? (= pair 1) carry
        (? (= pair 2) zero
          (? (= pair 3) (? (= carry 0) zero 1)
            (? (= pair 4) sign
              (? (= pair 5) parity
                (? (= sign overflow) (? (= pair 6) 0 zero) 1)))))))))

(defn cpu-condition ((code i64) (flags i64)) i64
  (let ((op (% (+ 16 (% code 16)) 16))
        (status (% (+ 4096 (% flags 4096)) 4096)))
    (% (+ (% op 2) (cpu-predicate (/ op 2) status)) 2)))

; the sum of the shifted bytes has the same parity as the sum of their low bits
(defn cpu-parity ((value i64)) i64
  (let ((byte (% (+ 256 (% value 256)) 256)))
    (? (= (% (+ (+ (+ byte (/ byte 2)) (+ (/ byte 4) (/ byte 8)))
                 (+ (+ (/ byte 16) (/ byte 32)) (+ (/ byte 64) (/ byte 128)))) 2) 0) 4 0)))

; callers supply the truncated result and its sign threshold
(defn cpu-szp ((value i64) (threshold i64)) i64
  (+ (+ (? (= value 0) 64 0) (? (< value threshold) 0 128)) (cpu-parity value)))
