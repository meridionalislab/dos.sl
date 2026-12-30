; Copyright (c) 2026 David Lucius Severus

; real mode additions that retain word operands and addresses
; enter copies the parent display before installing the new frame
(fn cpu-enter () -> i64
  (auto allocation (cpu-immediate 1))
  (auto level (& (cpu-fetch) 31))
  (auto bp (cpu-get 5))
  (cpu-push bp)
  (auto frame (cpu-get 4))
  (when level
    (dotimes (index (- level 1))
      (auto source (cpu-address (cpu-get 10) (- bp (* 2 (+ 1 index)))))
      (cpu-push (cpu-read source 1)))
    (cpu-push frame))
  (cpu-set 5 frame)
  (cpu-set 4 (cpu-advance (cpu-get 4) (- allocation)))
  (cpu-continue))

; a bounds fault points to the failed instruction
(fn cpu-bound ((prefix i64) (start i64)) -> i64
  (auto modrm (cpu-fetch))
  (auto rm (cpu-operand modrm prefix))
  (? (< rm 8) -1
    (let ((value (cpu-signed (cpu-get (cpu-reg modrm)) 1))
          (lower (cpu-signed (cpu-read rm 1) 1))
          (upper (cpu-signed (cpu-read (cpu-bus (+ rm 2)) 1) 1)))
      (? (cpu-in-bounds value lower upper) (cpu-continue)
        (progn (cpu-set 12 start) 5)))))

(fn cpu-imul ((op i64) (prefix i64)) -> i64
  (auto modrm (cpu-fetch))
  (auto reg (cpu-reg modrm))
  (auto source (cpu-signed (cpu-load (cpu-operand modrm prefix) 1) 1))
  (auto factor
    (case op
      (0x69 (cpu-signed (cpu-immediate 1) 1))
      (0x6b (cpu-signed (cpu-fetch) 0))
      (otherwise (cpu-signed (cpu-get reg) 1))))
  (auto value (* source factor))
  (cpu-set reg value)
  (cpu-flags 0x801 (cpu-product-flags value)))

(fn cpu-bit-scan ((op i64) (prefix i64)) -> i64
  (auto modrm (cpu-fetch))
  (auto bits (cpu-load (cpu-operand modrm prefix) 1))
  (? (= bits 0) (cpu-flags 64 64)
    (let ((back (& op 1)))
      (auto position
        (do ((i (? back 15 0) (+ i (? back -1 1))))
          ((& bits (ash 1 i)) i)))
      (cpu-set (cpu-reg modrm) position)
      (cpu-flags 64 0))))

; register indices into a memory bit string have signed word displacement
; immediate indices select within the word named by the instruction
(fn cpu-bit-test ((op i64) (prefix i64)) -> i64
  (auto modrm (cpu-fetch))
  (auto reg (cpu-reg modrm))
  (auto index (cpu-signed (cpu-get reg) 1))
  (auto rm (cpu-indexed modrm prefix (? (= op 0xba) 0 (* 2 (cpu-bit-word index)))))
  (auto bit (? (= op 0xba) (& (cpu-fetch) 15) (cpu-bit-position index)))
  (auto kind (? (= op 0xba) (- reg 4) (& (ash op -3) 3)))
  (auto mask (ash 1 bit))
  (auto value (cpu-load rm 1))
  (? (< kind 0) -1
    (progn
      (cpu-flags 1 (? (& mask value) 1 0))
      (case kind
        (0 (cpu-continue))
        (1 (cpu-store rm 1 (| value mask)))
        (2 (cpu-store rm 1 (& value (! mask))))
        (otherwise (cpu-store rm 1 (^ value mask)))))))

; rotate the concatenated words to keep counts above sixteen deterministic
(fn cpu-double-shift ((op i64) (prefix i64)) -> i64
  (auto modrm (cpu-fetch))
  (auto rm (cpu-operand modrm prefix))
  (auto source (cpu-get (cpu-reg modrm)))
  (auto original (cpu-load rm 1))
  (auto count (& (? (& op 1) (cpu-get 1) (cpu-fetch)) 31))
  (when count
    (auto right (& op 8))
    (auto pair (? right (| (ash source 16) original) (| (ash original 16) source)))
    (auto left (? right (- 32 count) count))
    (auto rotated (| (ash pair left) (ash pair (- left 32))))
    (auto value (& (? right rotated (ash rotated -16)) 65535))
    (auto carry (? (& pair (ash 1 (? right (- count 1) (- 32 count)))) 1 0))
    (auto overflow (? (& (^ original value) 32768) 2048 0))
    (cpu-flags 0x8c5 (| carry overflow (cpu-szp value 32768)))
    (cpu-store rm 1 value))
  (cpu-continue))

; use the two byte map for real mode conditional branches and word operations
(fn cpu-extended ((prefix i64)) -> i64
  (declare (noinline))
  (auto op (cpu-fetch))
  (cond
    ((and (>= op 0x80) (< op 0x90))
      (auto displacement (cpu-immediate 1))
      (? (cpu-condition op (cpu-get 13)) (cpu-relative displacement) (cpu-continue)))
    ((and (>= op 0x90) (< op 0xa0))
      (cpu-store (cpu-operand (cpu-fetch) prefix) 0 (cpu-condition op (cpu-get 13))))
    (otherwise
      (case op
        ((0xa0 0xa8) (cpu-push (cpu-get (? (& op 8) 15 14))) (cpu-continue))
        ((0xa1 0xa9) (cpu-set (? (& op 8) 15 14) (cpu-pop)) (cpu-continue))
        ((0xa3 0xab 0xb3 0xbb 0xba) (cpu-bit-test op prefix))
        ((0xa4 0xa5 0xac 0xad) (cpu-double-shift op prefix))
        (0xaf (cpu-imul op prefix))
        ((0xb2 0xb4 0xb5) (cpu-transfer op prefix))
        ((0xb6 0xbe)
          (auto modrm (cpu-fetch))
          (auto value (cpu-load (cpu-operand modrm prefix) 0))
          (cpu-store (cpu-reg modrm) 1 (? (= op 0xbe) (cpu-signed value 0) value)))
        ((0xbc 0xbd) (cpu-bit-scan op prefix))
        (otherwise -1)))))
