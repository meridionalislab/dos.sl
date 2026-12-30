; Copyright (c) 2026 David Lucius Severus

; debug.com, ibm and microsoft dos 4.00. the shell uses the existing
; guest psp. a colon separates two independent 16-bit address fields.
(defn dbg-digit ((c i64)) i64
  (cond ((and (>= c 48) (<= c 57)) (- c 48))
        ((and (>= c 65) (<= c 70)) (- c 55))
        ((and (>= c 97) (<= c 102)) (- c 87))
        (t -1)))
(defn dbg-ascii ((c i64)) i64 (? (and (>= c 32) (< c 127)) c 46))
(defn dbg-addr ((seg i64) (off i64)) i64 (+ (* seg 65536) (& off 65535)))
(defn dbg-offset ((address i64)) i64 (& address 65535))
(defn dbg-segment ((address i64)) i64 (& (ash address -16) 65535))
(defn dbg-next ((address i64) (delta i64)) i64
  (dbg-addr (dbg-segment address) (+ address delta)))
(defn dbg-distance ((first i64) (last i64) (length i64)) i64
  (? (and length (= last 0)) 65536
    (let ((n (? length last (+ 1 (- last first)))))
      (? (and (> n 0) (<= (+ first n) 65536)) n 0))))
(defn dbg-backward ((src i64) (count i64) (dst i64)) i64
  (and (> dst src) (< dst (+ src count))))
(defn dbg-word ((p i64) (v i64)) i64 (+ (ash p 32) (& v 0xffffffff)))
(defn dbg-rest ((x i64)) i64 (ash x -32))
(defn dbg-val ((x i64)) i64 (& x 0xffffffff))
(defn dbg-nibble ((v i64)) i64 (+ (? (> v 9) 55 48) v))
