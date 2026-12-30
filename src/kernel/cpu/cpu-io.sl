; Copyright (c) 2026 David Lucius Severus

(include "../../drivers/serial/serial.sl")

; each program owns its other port latches
; guest io never reaches the host interrupt controller or video hardware
(static cpu-ports (Array u8 37) (declare (mutable)))

(fn cpu-port-reset () -> i64
  (dotimes (index 37) (at cpu-ports index (->u8 0)))
  (at cpu-ports 0 (->u8 255))
  (at cpu-ports 1 (->u8 255))
  (at cpu-ports 2 (->u8 255))
  0)

(fn cpu-port-index ((port i64)) -> i64
  (cpu-port-cell (& port 65535) (->i64 (at cpu-ports 4))))

(fn cpu-in-byte ((port i64)) -> i64
  (? (uart-port port) (uart-get port)
    (let ((index (cpu-port-index port)))
      (? (and (> index 0) (< index 37)) (->i64 (at cpu-ports index)) 255))))

(fn cpu-out-byte ((port i64) (value i64)) -> i64
  (? (uart-port port) (uart-put port (& value 255))
    (let ((index (cpu-port-index port)))
      (when (and (> index 0) (< index 37))
        (at cpu-ports index (->u8 (& value (? (= index 4) 31 255)))))))
  0)

; word accesses visit adjacent ports in low byte order
(fn cpu-in ((port i64) (wide i64)) -> i64
  (auto low (cpu-in-byte port))
  (? wide (| low (ash (cpu-in-byte (+ port 1)) 8)) low))

(fn cpu-out ((port i64) (wide i64) (value i64)) -> i64
  (cpu-out-byte port value)
  (when wide (cpu-out-byte (+ port 1) (ash value -8)))
  (cpu-continue))
