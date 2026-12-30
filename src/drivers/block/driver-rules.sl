; Copyright (c) 2026 David Lucius Severus

; dev/driver/driver.asm. the external block driver takes a bios disk
; number and builds a recommended bpb independently of the media in use.
(defn drv-slot ((letter i64)) i64
  (? (= letter 68) 0 (? (= letter 70) 1 (? (= letter 84) 2
    (? (= letter 72) 3 (? (= letter 83) 4 (? (= letter 67) 5 -1)))))))
(defn drv-range ((slot i64) (n i64)) i64
  (? (= slot 0) (and (>= n 0) (<= n 127))
    (? (= slot 1) (or (= n 0) (= n 1) (= n 2) (= n 7))
      (and (> n 0) (<= n (? (= slot 2) 999 99))))))
(defn drv-tracks ((form i64) (n i64)) i64 (? n n (? (= form 0) 40 80)))
(defn drv-sectors ((form i64) (n i64)) i64 (? n n (? (= form 1) 15 9)))
(defn drv-total ((tracks i64) (heads i64) (sectors i64)) i64 (& (* tracks heads sectors) 65535))
(defn drv-span ((form i64) (heads i64)) i64
  (? (and (= heads 2) (or (= form 2) (= form 0))) 2 1))
(defn drv-root ((form i64)) i64 (? (or (= form 1) (= form 7)) 224 112))
(defn drv-media ((form i64) (heads i64) (sectors i64)) i64
  (? (= form 0) (+ (? (= sectors 8) 254 252) (= heads 2))
    (? (= (= form 7) (= heads 2)) 240 249)))
(defn drv-stride ((form i64) (total i64)) i64
  (? (= form 7) (+ 1 (/ (* 3 (& (- total 1) 65535)) 1024))
    (? (= form 1) 7 (? (= form 0) 2 3))))
