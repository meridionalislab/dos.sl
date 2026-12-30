; Copyright (c) 2026 David Lucius Severus

; dos/ms_table.asm err_table_21, packed for ch, bh and bl.
; a variable locus comes from the operation that discovered the error.
(defn error-detail ((code i64) (locus i64)) i64
  (cond ((= code 1) (+ (* locus 65536) 0x0704))
        ((or (= code 2) (= code 3) (= code 15) (= code 18)) 0x020803)
        ((or (= code 4) (= code 38) (= code 39)) 0x010104)
        ((= code 5) (+ (* locus 65536) 0x0303))
        ((or (= code 6) (= code 12)) 0x010704)
        ((= code 7) 0x050705)
        ((or (= code 8) (= code 36)) 0x050104)
        ((or (= code 9) (= code 10)) 0x050704)
        ((or (= code 11) (= code 87)) 0x010903)
        ((= code 13) 0x010904)
        ((= code 16) 0x020303)
        ((= code 17) 0x020d03)
        ((or (= code 32) (= code 33)) 0x020a02)
        ((= code 50) 0x030903)
        ((= code 80) 0x020c03)
        ((= code 82) 0x020104)
        ((= code 83) 0x010d04)
        ((= code 84) (+ (* locus 65536) 0x0104))
        ((= code 85) 0x030c03)
        ((= code 86) 0x010303)
        ((= code 90) 0x020d04)
        (t 0)))
(defn error-locus ((op i64)) i64
  (? (or (and (>= op 0x39) (<= op 0x43)) (= op 0x56) (= op 0x5b) (= op 0x6c)) 2 1))
(defn error-cx ((detail i64) (cx i64)) i64 (+ (* (/ detail 65536) 256) (& cx 255)))
