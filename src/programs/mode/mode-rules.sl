; Copyright (c) 2026 David Lucius Severus

; one nibble per field. zero denotes an omitted parameter. the rate
; number is the bios selector plus one. the parity order is e, o, n.
(defn mode-field ((bits i64) (slot i64)) i64
  (& (ash bits (* -4 slot)) 15))
(defn mode-rate ((bits i64)) i64 (- (mode-field bits 0) 1))
(defn mode-width ((bits i64)) i64 (? (= (mode-field bits 2) 2) 8 7))
(defn mode-stop ((bits i64)) i64
  (let ((s (mode-field bits 3)))
    (? s s (? (= (mode-rate bits) 0) 2 1))))
; dos 4.00 sets bl for an explicit stop=2 but ah=00 consumes al only.
; the default at 110 baud is the one path that sets bit 2 of al.
(defn mode-line ((bits i64)) i64
  (+ (ash (mode-rate bits) 5)
     (? (= (mode-field bits 1) 3) 0 (? (= (mode-field bits 1) 2) 8 24))
     (? (and (= (mode-rate bits) 0) (= (mode-field bits 3) 0)) 4 0)
     (- (mode-width bits) 5)))
; fold long and short forms to the same value. a negative result
; denotes a valid option requiring the ps/2 extended initializer.
(defn mode-value ((slot i64) (index i64)) i64
  (? (= index 0) 0
    (? (= slot 0) (? (> index 16) -1 (+ 1 (% (- index 1) 8)))
      (? (= slot 1) (? (> index 6) -1 (+ 1 (% (- index 1) 3)))
        (? (= slot 4) (? (= index 6) 1 index)
          (? (> index 2) -1 index))))))
