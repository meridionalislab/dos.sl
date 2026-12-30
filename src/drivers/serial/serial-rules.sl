; Copyright (c) 2026 David Lucius Severus

; 1.8432 mhz clock divided by sixteen. int 14h selects the rate by
; the top three bits of al. the low five bits are the line control.
(defn uart-baud ((index i64)) i64
  (? (= index 0) 110 (ash 150 (- index 1))))
(defn uart-divisor ((config i64)) i64
  (/ 115200 (uart-baud (& (ash config -5) 7))))
(defn uart-line ((config i64)) i64 (& config 31))
(defn uart-port ((p i64)) i64 (and (>= p 0x3f8) (< p 0x400)))
(defn uart-register ((p i64) (line i64)) i64
  (+ (- p 0x3f8) (? (and (< p 0x3fa) (& line 128)) 8 0)))
(defn uart-modem ((control i64)) i64
  (? (& control 16)
    (+ (ash (& control 2) 3) (ash (& control 1) 5) (ash (& control 12) 4))
    0xb0))
