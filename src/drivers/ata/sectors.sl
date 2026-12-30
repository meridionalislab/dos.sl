; Copyright (c) 2026 David Lucius Severus

; reserve four mib each for the live volume and its last committed image
(defn sector-base ((lba i64)) i64 (+ 0x1000000 (* lba 512)))
(defn sector-shadow ((lba i64)) i64 (+ 0x1800000 (* lba 512)))
(defn sector-count ((n i64)) i64 (? (< n 1) 0 (? (> n 8192) 0 n)))
(defn ata-state ((s i64)) i64
  (? (= s 255) -1
    (? (> s 127) 0
      (? (= s 0) -1
        (? (= (% s 2) 1) -1 (? (= (% (/ s 32) 2) 1) -1 (? (= (% (/ s 8) 2) 0) 1 2)))))))

; multiboot counts kibibytes above the first mib
(defn disk-memory ((upper i64)) i64 (? (< upper 28672) 0 1))
; retain the old shadow unless every pending write and flush succeeded
(defn sector-confirm ((pending i64) (flushed i64)) i64
  (? (= pending 0) 0 (? (= flushed 0) -29 1)))
(defn sector-pending ((attempt i64) (changed i64)) i64
  (? (= attempt 0) changed 1))

; use complete, aligned sector windows only. identify and flush use
; sector zero even before a drive has published its capacity.
(defn pio-bus ((bus i64)) i64 (or (= bus 0x1f0) (= bus 0x170)))
(defn pio-live ((bus i64) (lba i64)) i64
  (? (= bus 0x1f0) (sector-base lba) (+ 0x2000000 (* lba 512))))
(defn pio-saved ((bus i64) (lba i64)) i64
  (? (= bus 0x1f0) (sector-shadow lba) (+ 0x2400000 (* lba 512))))
(defn pio-index ((bus i64) (lba i64)) i64
  (? (= bus 0x1f0) lba (+ 8192 lba)))
(defn pio-request ((bus i64) (code i64) (lba i64)) i64
  (and (pio-bus bus) (>= lba 0) (< lba 8192)
       (or (= code 0x20) (= code 0x30) (and (= lba 0) (or (= code 0xec) (= code 0xe7))))))
(defn pio-destination ((bus i64) (code i64) (lba i64) (p i64)) i64
  (and (pio-request bus code lba)
       (? (= code 0xec) (= p (pio-saved bus 0))
         (and (= code 0x20) (or (= p (pio-live bus lba)) (and (= bus 0x1f0) (= p 0x9dfe00)))))))
(defn fixed-request ((code i64) (lba i64) (p i64) (sectors i64)) i64
  (? (= code 0xec) (and (= p 0x3800000) (= lba 0))
    (and (> sectors 0) (<= sectors 1032192) (>= lba 0) (< lba sectors)
         (? (= code 0xe7) (and (= p 0) (= lba 0))
           (and (or (= code 0x20) (= code 0x30)) (= (% p 512) 0)
                (or (and (>= p 0x3800000) (< p 0x3804000))
                    (and (>= p 0x9ec600) (< p 0x9ed000))))))))
