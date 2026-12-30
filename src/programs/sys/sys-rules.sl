; Copyright (c) 2026 David Lucius Severus

; dos/bootform.inc ibmloadsize is three sectors, starting at cluster two.
(defn sys-first-free ((span i64)) i64 (+ 2 (/ (+ span 1535) span)))
(defn sys-room ((available i64) (bios i64) (kernel i64)) i64
  (>= available (+ bios kernel)))
(defn sys-size ((n i64) (minimum i64)) i64 (and (>= n minimum) (<= n 65536)))
(defn sys-unit ((bytes i64) (signature i64)) i64 (and (= bytes 512) (= signature 41)))
(defn sys-physical ((media i64)) i64 (? (= media 248) 128 0))
; a transfer requires a physical floppy letter with no path translation.
(defn sys-destination ((id i64) (mapped i64) (subst i64)) i64
  (and (>= id 1) (<= id 2) (= id mapped) (= subst 0)))
