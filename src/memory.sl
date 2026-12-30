; Copyright (c) 2026 David Lucius Severus

(fn rd16 ((p i64)) -> i64 (| (rd p) (ash (rd (+ p 1)) 8)))
(fn rd32 ((p i64)) -> i64 (| (rd16 p) (ash (rd16 (+ p 2)) 16)))
(fn wr16 ((p i64) (v i64)) -> i64 (wr p v) (wr (+ p 1) (ash v -8)))
(fn wr32 ((p i64) (v i64)) -> i64 (wr16 p v) (wr16 (+ p 2) (ash v -16)))
; WARNING: the copy runs forward. if dst starts inside the source at a
; higher address, it overwrites bytes that the loop still needs to read.
(fn copy-bytes ((dst i64) (src i64) (n i64)) -> i64
  (dotimes (i n) (wr (+ dst i) (rd (+ src i)))) n)
(fn zero-bytes ((dst i64) (n i64)) -> i64
  (dotimes (i n) (wr (+ dst i) 0)) n)

(include "drivers/serial/uart.sl")
