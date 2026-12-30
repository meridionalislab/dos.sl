; Copyright (c) 2026 David Lucius Severus

; real mode integer execution for dos programs
(include "cpu-rules.sl")

; all interrupt numbers fit in one byte
(defn cpu-continue () i64 256)

(include "cpu-io.sl")

(fn cpu-address ((segment i64) (offset i64)) -> i64
  (cpu-physical segment offset))

; keep physical access at the register and bus boundary
; ax cx dx bx sp bp si di es cs ss ds ip flags fs gs
(fn cpu-get ((index i64)) -> i64
  (->i64 (region-at cpu-cells u16 (& index 15))))

(fn cpu-set ((index i64) (value i64)) -> i64
  (auto word (& value 65535))
  (region-at cpu-cells u16 (& index 15) (->u16 word))
  word)

(fn cpu-reset () -> i64
  (cpu-port-reset)
  (dotimes (index 16) (cpu-set index 0))
  (cpu-set 13 0x202))

; only visible guest text cells map directly to the hardware
(static text-page i64 (declare (mutable)) 0)
(fn cpu-display ((x i64)) -> i64
  (? (and text-page (>= x text-page) (< x (+ text-page 4000)))
    (+ 0xb8000 (- x text-page)) x))
; only these two windows stay outside every frame-bind slot.
; a byte result of -1 delegates the access to the existing device or EMS path.
(fn guest-load ((p i64)) -> i64
  (cond ((and (>= p 0x800000) (< p 0x840000)) (->i64 (region-at guest-low u8 (- p 0x800000))))
        ((and (>= p 0x8f0000) (< p 0x900000)) (->i64 (region-at guest-high u8 (- p 0x8f0000))))
        (t -1)))
(fn guest-store ((p i64) (v i64)) -> i64
  (cond ((and (>= p 0x800000) (< p 0x840000))
         (region-at guest-low u8 (- p 0x800000) (->u8 (& v 255))) 0)
        ((and (>= p 0x8f0000) (< p 0x900000))
         (region-at guest-high u8 (- p 0x8f0000) (->u8 (& v 255))) 0)
        (t -1)))

(fn cpu-byte ((address i64)) -> i64
  (? (cpu-span address 1)
    (let* ((p (cpu-display address)) (byte (guest-load p)))
      (? (< byte 0) (rd p) byte)) 0))

(fn cpu-put-byte ((address i64) (value i64)) -> i64
  (? (cpu-span address 1)
    (let ((p (cpu-display address)))
      (? (< (guest-store p value) 0) (wr p value) 0)) 0))

(fn cpu-read ((address i64) (wide i64)) -> i64
  (auto low (cpu-byte address))
  (? (and wide (cpu-span address 1)) (| low (ash (cpu-byte (cpu-bus (+ address 1))) 8)) low))

(fn cpu-write ((address i64) (wide i64) (value i64)) -> i64
  (cpu-put-byte address value)
  (when (and wide (cpu-span address 1)) (cpu-put-byte (cpu-bus (+ address 1)) (ash value -8)))
  0)

(fn cpu-fetch () -> i64
  (auto ip (cpu-get 12))
  (cpu-set 12 (cpu-advance ip 1))
  (cpu-byte (cpu-address (cpu-get 9) ip)))

(fn cpu-immediate ((wide i64)) -> i64
  (auto low (cpu-fetch))
  (? wide (| low (ash (cpu-fetch) 8)) low))

(fn cpu-push ((value i64)) -> i64
  (auto sp (cpu-set 4 (cpu-advance (cpu-get 4) -2)))
  (cpu-write (cpu-address (cpu-get 10) sp) 1 value))

(fn cpu-pop () -> i64
  (auto sp (cpu-get 4))
  (cpu-set 4 (cpu-advance sp 2))
  (cpu-read (cpu-address (cpu-get 10) sp) 1))

; register operands use their three bit code
; memory operands use their resolved host address
(fn cpu-load ((operand i64) (wide i64)) -> i64
  (cond
    ((>= operand 8) (cpu-read operand wide))
    (wide (cpu-get operand))
    ((< operand 4) (& (cpu-get operand) 255))
    (otherwise (ash (cpu-get (- operand 4)) -8))))

(fn cpu-store ((operand i64) (wide i64) (value i64)) -> i64
  (cond
    ((>= operand 8) (cpu-write operand wide value))
    (wide (cpu-set operand value))
    ((< operand 4) (cpu-set operand (| (& (cpu-get operand) 0xff00) (& value 255))))
    (otherwise (cpu-set (- operand 4) (| (& (cpu-get (- operand 4)) 255) (ash (& value 255) 8)))))
  (cpu-continue))

(fn cpu-segment ((prefix i64) (base i64)) -> i64
  (cpu-get (? prefix prefix base)))

(fn cpu-reg ((modrm i64)) -> i64 (& (ash modrm -3) 7))

; decode the effective offset once so immediate operands follow the displacement
(fn cpu-offset ((mode i64) (rm i64)) -> i64
  (auto base
    (case rm
      (0 (+ (cpu-get 3) (cpu-get 6)))
      (1 (+ (cpu-get 3) (cpu-get 7)))
      (2 (+ (cpu-get 5) (cpu-get 6)))
      (3 (+ (cpu-get 5) (cpu-get 7)))
      (4 (cpu-get 6))
      (5 (cpu-get 7))
      (6 (? mode (cpu-get 5) (cpu-immediate 1)))
      (otherwise (cpu-get 3))))
  (auto displacement
    (case mode
      (1 (cpu-signed (cpu-fetch) 0))
      (2 (cpu-immediate 1))
      (otherwise 0)))
  (& (+ base displacement) 65535))

(fn cpu-indexed ((modrm i64) (prefix i64) (delta i64)) -> i64
  (auto mode (ash modrm -6))
  (auto rm (& modrm 7))
  (? (= mode 3) rm
    (let ((base (cpu-default-segment mode rm)))
      (cpu-address (cpu-segment prefix base) (+ (cpu-offset mode rm) delta)))))

(fn cpu-operand ((modrm i64) (prefix i64)) -> i64
  (cpu-indexed modrm prefix 0))

; keep the result in the low word and the flags in the high word.
; on sysv, <$> applies the width mask before calling cpu-pack.
(fn cpu-byte-result ((x i64)) -> i64 (& x 255))
(fn cpu-word-result ((x i64)) -> i64 (& x 65535))
(fn cpu-pack ((bits i64) (value i64)) -> i64 (| value (ash bits 16)))
(fn cpu-width ((wide i64) (bits i64) (raw i64)) -> i64
  (? wide
    ((<$> (partial cpu-pack bits) cpu-word-result) raw)
    ((<$> (partial cpu-pack bits) cpu-byte-result) raw)))

; NOTE: >>= passes both the low word and the original packed value to
; cpu-add-szp. this keeps the carry flag while adding sign, zero and parity.
(fn cpu-add-szp ((sign i64) (value i64) (packed i64)) -> i64
  (| packed (ash (cpu-szp value sign) 16)))

(fn cpu-flags ((mask i64) (bits i64)) -> i64
  (cpu-set 13 (| (& (cpu-get 13) (! mask)) bits 2))
  (cpu-continue))

; the operation number is the reg field of group one
; comparison uses subtraction and suppresses the destination write
(fn cpu-arithmetic ((kind i64) (wide i64) (left i64) (right i64) (carry i64)) -> i64
  (auto mask (cpu-mask wide))
  (auto sign (ash (+ mask 1) -1))
  (auto raw
    (case kind
      (0 (+ left right))
      (1 (| left right))
      (2 (+ left right carry))
      (3 (- left right carry))
      (4 (& left right))
      (6 (^ left right))
      (otherwise (- left right))))
  (auto delta (^ left right))
  (auto arithmetic (? (or (= kind 1) (= kind 4) (= kind 6)) 0
    (| (? (& raw (+ mask 1)) 1 0)
       (& (^ delta raw) 16)
       (? (& sign (^ left raw) (? (or (= kind 0) (= kind 2)) (! delta) delta)) 2048 0))))
  ((>>= cpu-word-result (partial cpu-add-szp sign)) (cpu-width wide arithmetic raw)))

(fn cpu-alu ((kind i64) (wide i64) (left i64) (right i64)) -> i64
  (declare (noinline))
  (auto result (cpu-arithmetic kind wide left right (& (cpu-get 13) 1)))
  (cpu-flags 0x8d5 (ash result -16))
  (cpu-word-result result))

(fn cpu-modify ((operand i64) (wide i64) (kind i64) (value i64)) -> i64
  (auto result (cpu-alu kind wide (cpu-load operand wide) value))
  (? (= kind 7) (cpu-continue) (cpu-store operand wide result)))

(fn cpu-inc-dec ((operand i64) (wide i64) (decrement i64)) -> i64
  (auto carry (& (cpu-get 13) 1))
  (cpu-modify operand wide (? decrement 5 0) 1)
  (cpu-flags 1 carry))

(fn cpu-binary ((op i64) (prefix i64)) -> i64
  (auto wide (& op 1))
  (auto kind (ash op -3))
  (? (& op 4) (cpu-modify 0 wide kind (cpu-immediate wide))
    (let* ((modrm (cpu-fetch)) (rm (cpu-operand modrm prefix)) (reg (cpu-reg modrm)))
      (? (& op 2)
        (cpu-modify reg wide kind (cpu-load rm wide))
        (cpu-modify rm wide kind (cpu-load reg wide))))))

(fn cpu-group-one ((op i64) (prefix i64)) -> i64
  (auto wide (& op 1))
  (auto modrm (cpu-fetch))
  (auto rm (cpu-operand modrm prefix))
  (auto value (? (= op 0x83) (& (cpu-signed (cpu-fetch) 0) 65535) (cpu-immediate wide)))
  (cpu-modify rm wide (cpu-reg modrm) value))

; shifts on the original processor consume the full unsigned count
; rotates preserve the status bits other than carry and overflow
(fn cpu-shift-bit ((kind i64) (sign i64) (state i64)) -> i64
  (auto carry (ash state -16))
  (auto value (cpu-word-result state))
  (auto high (? (& sign value) 1 0))
  (auto low (& value 1))
  (auto next
    (case kind
      (0 (| (ash value 1) high))
      (1 (| (ash value -1) (* low sign)))
      (2 (| (ash value 1) carry))
      (3 (| (ash value -1) (* carry sign)))
      (5 (ash value -1))
      (7 (| (ash value -1) (& value sign)))
      (otherwise (ash value 1))))
  (| (ash (? (& kind 1) low high) 16) (& next (- (* 2 sign) 1))))

(fn cpu-rotate ((kind i64) (sign i64) (count i64) (initial i64)) -> i64
  (do ((i 0 (+ i 1)) (state initial (cpu-shift-bit kind sign state)))
    ((= i count) state)))

(fn cpu-shift ((op i64) (prefix i64)) -> i64
  (declare (noinline))
  (auto wide (& op 1))
  (auto modrm (cpu-fetch))
  (auto rm (cpu-operand modrm prefix))
  (auto kind (cpu-reg modrm))
  (auto count (cond ((< op 0xd0) (cpu-fetch)) ((& op 2) (cpu-load 1 0)) (otherwise 1)))
  (auto sign (ash (+ (cpu-mask wide) 1) -1))
  (auto original (cpu-load rm wide))
  (auto initial (| (ash (& (cpu-get 13) 1) 16) original))
  (when count
    (auto result (cpu-rotate kind sign count initial))
    (auto carry (ash result -16))
    (auto value (cpu-word-result result))
    (auto overflow (? (& sign (^ value original)) 2048 0))
    (? (< kind 4) (cpu-flags 0x801 (| carry overflow))
      (cpu-flags 0x8c5 (| carry overflow (cpu-szp value sign))))
    (cpu-store rm wide value))
  (cpu-continue))

(fn cpu-multiply ((value i64) (wide i64) (signed i64)) -> i64
  (auto ax (cpu-load 0 wide))
  (auto product (? signed (* (cpu-signed ax wide) (cpu-signed value wide)) (* ax value)))
  (cpu-set 0 product)
  (when wide (cpu-set 2 (ash product -16)))
  (cpu-flags 0x801 (? (= (cpu-narrow product (+ 1 (cpu-mask wide)) signed) 65536) 0x801 0)))

(fn cpu-divide ((value i64) (wide i64) (signed i64)) -> i64
  (auto divisor (? signed (cpu-signed value wide) value))
  (auto high (? wide (cpu-get 2) (cpu-load 4 0)))
  (auto dividend (+ (* (? signed (cpu-signed high wide) high) (+ 1 (cpu-mask wide)))
                    (cpu-load 0 wide)))
  (auto quotient (cpu-quotient dividend divisor wide signed))
  (? (= quotient 65536) -3
    (progn
      (cpu-store 0 wide quotient)
      (cpu-store (? wide 2 4) wide (- dividend (* quotient divisor))))))

(fn cpu-group-three ((op i64) (prefix i64)) -> i64
  (declare (noinline))
  (auto wide (& op 1))
  (auto modrm (cpu-fetch))
  (auto rm (cpu-operand modrm prefix))
  (auto value (cpu-load rm wide))
  (auto kind (cpu-reg modrm))
  (case kind
    (0 (cpu-alu 4 wide value (cpu-immediate wide)) (cpu-continue))
    (2 (cpu-store rm wide (! value)))
    (3 (cpu-store rm wide (cpu-alu 5 wide 0 value)))
    ((4 5) (cpu-multiply value wide (& kind 1)))
    ((6 7) (cpu-divide value wide (& kind 1)))
    (otherwise -1)))

(fn cpu-relative ((displacement i64)) -> i64
  (cpu-set 12 (cpu-advance (cpu-get 12) displacement))
  (cpu-continue))

(fn cpu-far ((segment i64) (offset i64) (call i64)) -> i64
  (when call
    (cpu-push (cpu-get 9))
    (cpu-push (cpu-get 12)))
  (cpu-set 9 segment)
  (cpu-set 12 offset)
  (cpu-continue))

(fn cpu-return ((op i64)) -> i64
  (auto adjust (? (& op 1) 0 (cpu-immediate 1)))
  (cpu-set 12 (cpu-pop))
  (when (& op 8) (cpu-set 9 (cpu-pop)))
  (cpu-set 4 (+ (cpu-get 4) adjust))
  (cpu-continue))

(fn cpu-group-five ((op i64) (prefix i64)) -> i64
  (auto wide (& op 1))
  (auto modrm (cpu-fetch))
  (auto rm (cpu-operand modrm prefix))
  (auto kind (cpu-reg modrm))
  (cond
    ((< kind 2) (cpu-inc-dec rm wide kind))
    ((= wide 0) -1)
    ((or (= kind 2) (= kind 4))
      (auto target (cpu-load rm 1))
      (when (= kind 2) (cpu-push (cpu-get 12)))
      (cpu-set 12 target)
      (cpu-continue))
    ((or (= kind 3) (= kind 5))
      (? (< rm 8) -1
        (cpu-far (cpu-read (cpu-bus (+ rm 2)) 1) (cpu-read rm 1) (? (= kind 3) 1 0))))
    ((= kind 6) (cpu-push (? (= rm 4) (- (cpu-get 4) 2) (cpu-load rm 1))) (cpu-continue))
    (otherwise -1)))

(fn cpu-loop ((op i64)) -> i64
  (auto displacement (cpu-signed (cpu-fetch) 0))
  (auto cx (? (= op 0xe3) (cpu-get 1) (cpu-set 1 (cpu-advance (cpu-get 1) -1))))
  (auto branch
    (case op
      (0xe0 (and (/= cx 0) (= (& (cpu-get 13) 64) 0)))
      (0xe1 (and (/= cx 0) (/= (& (cpu-get 13) 64) 0)))
      (0xe2 (/= cx 0))
      (otherwise (= cx 0))))
  (? branch (cpu-relative displacement) (cpu-continue)))

(fn cpu-exchange ((left i64) (right i64) (wide i64)) -> i64
  (auto value (cpu-load left wide))
  (cpu-store left wide (cpu-load right wide))
  (cpu-store right wide value))

(fn cpu-segment-register ((reg i64)) -> i64
  (? (< reg 4) (+ reg 8) (+ reg 10)))

(fn cpu-transfer ((op i64) (prefix i64)) -> i64
  (declare (noinline))
  (auto wide (& op 1))
  (auto modrm (cpu-fetch))
  (auto reg (cpu-reg modrm))
  (? (= op 0x8d)
    (? (>= modrm 192) -1
      (cpu-store reg 1 (cpu-offset (ash modrm -6) (& modrm 7))))
    (let ((rm (cpu-operand modrm prefix)))
      (case op
        ((0x84 0x85) (cpu-alu 4 wide (cpu-load rm wide) (cpu-load reg wide)) (cpu-continue))
        ((0x86 0x87) (cpu-exchange rm reg wide))
        ((0x88 0x89) (cpu-store rm wide (cpu-load reg wide)))
        ((0x8a 0x8b) (cpu-store reg wide (cpu-load rm wide)))
        (0x8c (? (< reg 6) (cpu-store rm 1 (cpu-get (cpu-segment-register reg))) -1))
        (0x8e (? (or (= reg 1) (> reg 5)) -1
                 (progn (cpu-set (cpu-segment-register reg) (cpu-load rm 1)) (cpu-continue))))
        (0x8f (? (= reg 0) (cpu-store rm 1 (cpu-pop)) -1))
        ((0xc4 0xc5 0xb2 0xb4 0xb5)
          (? (< rm 8) -1
            (let ((segment (case op (0xc4 8) (0xc5 11) (0xb2 10) (0xb4 14) (otherwise 15))))
              (cpu-set segment (cpu-read (cpu-bus (+ rm 2)) 1))
              (cpu-store reg 1 (cpu-read rm 1)))))
        ((0xc6 0xc7) (? (= reg 0) (cpu-store rm wide (cpu-immediate wide)) -1))
        (otherwise -1)))))

; a repeat iteration consumes one instruction budget unit
; keep the prefix address in ip while another iteration is pending
(fn cpu-string ((op i64) (prefix i64) (rep i64) (start i64)) -> i64
  (declare (noinline))
  (auto wide (& op 1))
  (auto kind (? (< op 0xa0) (& op 0xfe) (& op 14)))
  (auto step (cpu-stride wide (& (cpu-get 13) 1024)))
  (auto si (cpu-get 6))
  (auto di (cpu-get 7))
  (auto source (cpu-address (cpu-segment prefix 11) si))
  (auto dest (cpu-address (cpu-get 8) di))
  (when (or (= rep 0) (/= (cpu-get 1) 0))
    (case kind
      (0x6c (cpu-write dest wide (cpu-in (cpu-get 2) wide)))
      (0x6e (cpu-out (cpu-get 2) wide (cpu-read source wide)))
      (4 (cpu-write dest wide (cpu-read source wide)))
      (6 (cpu-alu 7 wide (cpu-read source wide) (cpu-read dest wide)))
      (10 (cpu-write dest wide (cpu-load 0 wide)))
      (12 (cpu-store 0 wide (cpu-read source wide)))
      (otherwise (cpu-alu 7 wide (cpu-load 0 wide) (cpu-read dest wide))))
    (when (or (<= kind 6) (= kind 12) (= kind 0x6e)) (cpu-set 6 (cpu-advance si step)))
    (when (and (/= kind 12) (/= kind 0x6e)) (cpu-set 7 (cpu-advance di step)))
    (when rep
      (auto cx (cpu-set 1 (cpu-advance (cpu-get 1) -1)))
      (auto equal (? (& (cpu-get 13) 64) 1 0))
      (when (cpu-repeat-more kind cx rep equal) (cpu-set 12 start))))
  (cpu-continue))

(fn cpu-accumulator ((op i64) (prefix i64)) -> i64
  (auto wide (& op 1))
  (auto address (cpu-address (cpu-segment prefix 11) (cpu-immediate 1)))
  (? (& op 2)
    (cpu-store address wide (cpu-load 0 wide))
    (cpu-store 0 wide (cpu-load address wide))))

(fn cpu-adjust ((op i64)) -> i64
  (auto al (cpu-load 0 0))
  (auto flags (cpu-get 13))
  (auto low (? (or (> (& al 15) 9) (/= (& flags 16) 0)) 1 0))
  (auto direction (? (& op 8) -1 1))
  (? (& op 16)
    (progn
      (cpu-set 0 (& (+ (cpu-get 0) (* direction low 0x106)) 0xff0f))
      (cpu-flags 17 (* low 17)))
    (let* ((high (? (or (> al 0x99) (/= (& flags 1) 0)) 1 0))
           (value (& (+ al (* direction (+ (* low 6) (* high 0x60)))) 255))
           (borrow (? (and (= op 0x2f) (= low 1) (< al 6)) 1 0)))
      (cpu-store 0 0 value)
      (cpu-flags 0xd5 (| high borrow (* low 16) (cpu-szp value 128))))))

(fn cpu-ascii ((op i64)) -> i64
  (auto base (cpu-fetch))
  (auto al (cpu-load 0 0))
  (cond
    ((= op 0xd5)
      (auto value (& (+ al (* base (cpu-load 4 0))) 255))
      (cpu-set 0 value)
      (cpu-flags 0xc4 (cpu-szp value 128)))
    ((= base 0) -3)
    (otherwise
      (cpu-set 0 (| (ash (/ al base) 8) (% al base)))
      (cpu-flags 0xc4 (cpu-szp (cpu-load 0 0) 128)))))

(fn cpu-low ((op i64) (prefix i64)) -> i64
  (cond
    ((< (& op 7) 6) (cpu-binary op prefix))
    ((= (& op 7) 6) (cpu-push (cpu-get (+ 8 (ash op -3)))) (cpu-continue))
    ((> op 0x20) (cpu-adjust op))
    (otherwise (cpu-set (+ 8 (ash op -3)) (cpu-pop)) (cpu-continue))))

(fn cpu-stack ((op i64)) -> i64
  (auto reg (& op 7))
  (case (& op 0xf8)
    ((0x40 0x48) (cpu-inc-dec reg 1 (& op 8)))
    (0x50 (cpu-push (? (= reg 4) (- (cpu-get 4) 2) (cpu-get reg))) (cpu-continue))
    (0x58 (cpu-set reg (cpu-pop)) (cpu-continue))
    (0x60
      (case op
        (0x60
          (auto sp (cpu-get 4))
          (dotimes (index 8) (cpu-push (? (= index 4) sp (cpu-get index))))
          (cpu-continue))
        (0x61
          (dotimes (index 8)
            (auto value (cpu-pop))
            (when (/= index 3) (cpu-set (- 7 index) value)))
          (cpu-continue))
        (otherwise -1)))
    (otherwise
      (case op
        (0x68 (cpu-push (cpu-immediate 1)) (cpu-continue))
        (0x6a (cpu-push (cpu-signed (cpu-fetch) 0)) (cpu-continue))
        (otherwise -1)))))

(fn cpu-misc ((op i64)) -> i64
  (case op
    (0x98 (cpu-set 0 (cpu-signed (cpu-load 0 0) 0)) (cpu-continue))
    (0x99 (cpu-set 2 (? (& (cpu-get 0) 32768) 65535 0)) (cpu-continue))
    ((0x9a 0xea)
      (auto target (cpu-immediate 1))
      (cpu-far (cpu-immediate 1) target (? (= op 0x9a) 1 0)))
    (0x9b (cpu-continue))
    (0x9c (cpu-push (| 0xf002 (cpu-get 13))) (cpu-continue))
    (0x9d (cpu-set 13 (| 2 (& (cpu-pop) 0xfd5))) (cpu-continue))
    (0x9e (cpu-flags 0xd5 (& (cpu-load 4 0) 0xd5)))
    (0x9f (cpu-store 4 0 (| 2 (& (cpu-get 13) 0xd5))))
    (otherwise -1)))

(include "cpu-extended.sl")

; instructions return a vector number or a terminal status
; the dispatcher below resolves guest interrupt handlers
(fn cpu-execute ((op i64) (prefix i64) (rep i64) (start i64)) -> i64
  (declare (noinline))
  (cond
    ((= op 0x0f) (cpu-extended prefix))
    ((< op 0x40) (cpu-low op prefix))
    ((= op 0x62) (cpu-bound prefix start))
    ((or (= op 0x69) (= op 0x6b)) (cpu-imul op prefix))
    ((< op 0x6c) (cpu-stack op))
    ((< op 0x70) (cpu-string op prefix rep start))
    ((< op 0x80)
      (auto displacement (cpu-signed (cpu-fetch) 0))
      (? (cpu-condition op (cpu-get 13)) (cpu-relative displacement) (cpu-continue)))
    ((< op 0x84) (cpu-group-one op prefix))
    ((< op 0x90) (cpu-transfer op prefix))
    ((< op 0x98) (cpu-exchange 0 (& op 7) 1))
    ((< op 0xa0) (cpu-misc op))
    ((< op 0xa4) (cpu-accumulator op prefix))
    ((or (= op 0xa8) (= op 0xa9))
      (auto wide (& op 1))
      (cpu-alu 4 wide (cpu-load 0 wide) (cpu-immediate wide))
      (cpu-continue))
    ((< op 0xb0) (cpu-string op prefix rep start))
    ((< op 0xc0)
      (auto wide (ash (& op 8) -3))
      (cpu-store (& op 7) wide (cpu-immediate wide)))
    (otherwise
      (case op
        ((0xc0 0xc1 0xd0 0xd1 0xd2 0xd3) (cpu-shift op prefix))
        ((0xc2 0xc3 0xca 0xcb) (cpu-return op))
        ((0xc4 0xc5 0xc6 0xc7) (cpu-transfer op prefix))
        (0xc8 (cpu-enter))
        (0xc9 (cpu-set 4 (cpu-get 5)) (cpu-set 5 (cpu-pop)) (cpu-continue))
        (0xcc 3)
        (0xcd (cpu-fetch))
        (0xce (? (& (cpu-get 13) 2048) 4 (cpu-continue)))
        (0xcf
          (cpu-set 12 (cpu-pop))
          (cpu-set 9 (cpu-pop))
          (cpu-set 13 (| 2 (& (cpu-pop) 0xfd5)))
          (cpu-continue))
        ((0xd4 0xd5) (cpu-ascii op))
        (0xd6 (cpu-store 0 0 (? (& (cpu-get 13) 1) 255 0)))
        (0xd7 (cpu-store 0 0 (cpu-byte (cpu-address (cpu-segment prefix 11)
                                                    (+ (cpu-get 3) (cpu-load 0 0))))))
        ((0xe0 0xe1 0xe2 0xe3) (cpu-loop op))
        ((0xe4 0xe5 0xe6 0xe7 0xec 0xed 0xee 0xef)
          (auto port (? (& op 8) (cpu-get 2) (cpu-fetch)))
          (auto wide (& op 1))
          (? (& op 2) (cpu-out port wide (cpu-load 0 wide))
            (cpu-store 0 wide (cpu-in port wide))))
        ((0xe8 0xe9)
          (auto displacement (cpu-immediate 1))
          (when (= op 0xe8) (cpu-push (cpu-get 12)))
          (cpu-relative displacement))
        (0xea (cpu-misc op))
        (0xeb (cpu-relative (cpu-signed (cpu-fetch) 0)))
        (0xf1 1)
        (0xf5 (cpu-flags 1 (^ 1 (& (cpu-get 13) 1))))
        ((0xf6 0xf7) (cpu-group-three op prefix))
        (0xf8 (cpu-flags 1 0))
        (0xf9 (cpu-flags 1 1))
        (0xfa (cpu-flags 512 0))
        (0xfb (cpu-flags 512 512))
        (0xfc (cpu-flags 1024 0))
        (0xfd (cpu-flags 1024 1024))
        ((0xfe 0xff) (cpu-group-five op prefix))
        (otherwise -1)))))

; bound even a stream of segment overrides that crosses the ip wrap
(fn cpu-prefix ((previous i64) (op i64)) -> i64
  (case op
    ((0x26 0x2e 0x36 0x3e) (+ 8 (& (ash op -3) 3)))
    (0x64 14)
    (0x65 15)
    (otherwise previous)))

(fn cpu-repeat ((previous i64) (op i64)) -> i64
  (case op ((0xf2 0xf3) op) (otherwise previous)))

(fn cpu-prefix-byte ((op i64)) -> i64
  (case op ((0x26 0x2e 0x36 0x3e 0x64 0x65 0xf0 0xf2 0xf3) 1) (otherwise 0)))

; an empty vector belongs to the dos dispatcher and consumes no guest stack
; handlers installed through the dos vector services receive a real interrupt frame
(fn cpu-interrupt ((vector i64) (fallback i64)) -> i64
  (auto p (cpu-vector vector))
  (auto offset (cpu-read p 1))
  (auto segment (cpu-read (+ p 2) 1))
  ; the emmxxxx0 service and mapped-call return stubs finish with iret.
  ; a guest hook can chain through the saved vector.
  (? (and (| segment offset)
           (not (and (= segment 0x500) (= offset (+ 0x100 vector))))
           (not (and (= vector 0x67) (= (cpu-get 9) 0x500)
                     (or (= (cpu-get 12) 0xe2) (= (cpu-get 12) 0xe6)))))
    (progn
      (cpu-push (| 0xf002 (cpu-get 13)))
      (cpu-flags 0x300 0)
      (cpu-far segment offset 1))
    fallback))

(fn cpu-dispatch ((status i64)) -> i64
  (cond
    ((= status -3) (cpu-interrupt 0 -3))
    ((and (>= status 0) (< status 256)) (cpu-interrupt status status))
    (otherwise status)))

; sample the trace flag before executing the instruction
; loading ss defers single stepping until its paired stack update
(fn cpu-tracing ((op i64)) -> i64
  (cond
    ((= (& (cpu-get 13) 0x100) 0) 0)
    ((= op 0x17) 0)
    ((= op 0x8e) (? (= (cpu-reg (cpu-byte (cpu-address (cpu-get 9) (cpu-get 12)))) 2) 0 1))
    ((= op 0x0f) (? (= (cpu-byte (cpu-address (cpu-get 9) (cpu-get 12))) 0xb2) 0 1))
    (otherwise 1)))

(fn cpu-retire ((op i64) (prefix i64) (rep i64) (start i64)) -> i64
  (auto tracing (cpu-tracing op))
  (auto status (cpu-execute op prefix rep start))
  (? (and tracing (= status (cpu-continue)))
    (cpu-interrupt 1 1)
    (cpu-dispatch status)))

(fn cpu-decode () -> i64
  (auto start (cpu-get 12))
  (do ((i 1 (+ i 1))
       (op (cpu-fetch) (cpu-fetch))
       (prefix 0 (cpu-prefix prefix op))
       (rep 0 (cpu-repeat rep op)))
    ((or (= i 15) (= (cpu-prefix-byte op) 0))
      (? (cpu-prefix-byte op) -1 (cpu-retire op prefix rep start)))))

(fn cpu-step () -> i64
  (auto pc (cpu-address (cpu-get 9) (cpu-get 12)))
  (cond
    ; a hook may jmp far to a saved dos or bios vector, or pushf
    ; and call far. consume its frame before running the service.
    ((and (>= pc 0x805100) (< pc 0x805200))
      (cpu-set 12 (cpu-pop)) (cpu-set 9 (cpu-pop))
      (cpu-set 13 (| 2 (& (cpu-pop) 0xfd5))) (- pc 0x805100))
    ; call 5 pushes two return addresses. discard the offset 000ah in
    ; the psp and combine its segment with the caller's near return ip.
    ((= pc 0x8000c0)
      (cpu-pop)
      (let* ((cs (cpu-pop)) (ip (cpu-pop)) (op (& (cpu-get 1) 255)))
        (cpu-set 9 cs) (cpu-set 12 ip)
        (? (> op 0x24)
           (progn (cpu-set 0 (& cs 0xff00)) (cpu-continue))
           (progn (cpu-set 0 (| (ash op 8) (& cs 255))) 0x21))))
    (otherwise (cpu-decode))))

; return the interrupt number on a service request.
; ERROR: -1 marks an unsupported instruction, -2 an exhausted instruction
; budget and -3 a divide error without a guest handler.
(fn cpu-run ((steps i64)) -> i64
  (declare (noinline))
  (do ((i 0 (+ i 1)) (status (cpu-continue) (cpu-step)))
    ((or (>= i steps) (/= status (cpu-continue)))
      (? (= status (cpu-continue)) -2 status))))
