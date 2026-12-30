; Copyright (c) 2026 David Lucius Severus

; com1 is a private uart. it survives program loads and has no access to
; the host serial console. bios services and port i/o see the same latches.
(include "serial-rules.sl")
(static uart-control i64 (declare (mutable)) 3)
(static uart-bits i64 (declare (mutable)) 8)
(static uart-clock i64 (declare (mutable)) 48)
(static uart-ier i64 (declare (mutable)) 0)
(static uart-scratch i64 (declare (mutable)) 0)
(static uart-buffer i64 (declare (mutable)) 0)
(static uart-ready i64 (declare (mutable)) 0)

(fn uart-init ((config i64)) -> i64
  (set uart-clock (uart-divisor config))
  (set uart-control (uart-line config)) 0)

(fn uart-get ((p i64)) -> i64
  (case (uart-register p uart-control)
    (0 (set uart-ready 0) uart-buffer)
    (1 uart-ier) (2 1) (3 uart-control) (4 uart-bits)
    (5 (+ 96 uart-ready)) (6 (uart-modem uart-bits)) (7 uart-scratch)
    (8 (& uart-clock 255)) (otherwise (ash uart-clock -8))))

(fn uart-put ((p i64) (b i64)) -> i64
  (case (uart-register p uart-control)
    (0 (when (& uart-bits 16) (set uart-buffer b) (set uart-ready 1)))
    (1 (set uart-ier (& b 15))) (2 (when (& b 2) (set uart-ready 0)))
    (3 (set uart-control b)) (4 (set uart-bits (& b 31))) (7 (set uart-scratch b))
    (8 (set uart-clock (+ (& uart-clock 0xff00) b)))
    (9 (set uart-clock (+ (& uart-clock 255) (ash b 8))))
    (otherwise 0))
  0)

(fn bios-serial ((ax i64) (port i64)) -> i64
  (? port ax
    (let ((c (& ax 255)))
      (case (ash ax -8)
        ((0 3) (when (< ax 256) (uart-init c))
               (+ (ash (uart-get 0x3fd) 8) (uart-get 0x3fe)))
        (1 (uart-put 0x3f8 c) (+ (ash (uart-get 0x3fd) 8) c))
        (2 (? uart-ready (uart-get 0x3f8) (+ 0xe000 c)))
        (otherwise ax)))))
