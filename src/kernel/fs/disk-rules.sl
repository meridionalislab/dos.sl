; Copyright (c) 2026 David Lucius Severus

; receive a sector range only if the entire request fits the volume
(defn transfer-bytes ((start i64) (count i64) (total i64) (width i64)) i64
  (? (< start 0) -1 (? (< count 0) -1
    (? (> count (- total start)) -1 (* count width)))))
; bit eight suppresses a code page check and the higher bits are reserved
(defn open-action ((exists i64) (action i64)) i64
  (? (> action 511) -1
    (let ((request (% action 256)))
      (? (= request 0) -1
        (? (> request 18) -1
          (? (> (% request 16) 2) -1
            (? (= exists 0) (? (< request 16) -2 2)
              (? (= request 16) -80 (? (= (% request 16) 1) 1 3)))))))))
; the low nibble selects access and bits four through six select sharing
(defn open-mode ((flags i64)) i64
  (? (> (% flags 128) 66) -12
    (? (> (% flags 16) 2) -12 (% flags 16))))
