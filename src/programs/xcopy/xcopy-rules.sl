; Copyright (c) 2026 David Lucius Severus

; the low byte contains /s /e /a /m /v /p /w. the date occupies the next word.
(defn xcopy-date ((year i64) (month i64) (day i64)) i64
  (? (valid-date year month day)
    (+ (* 512 (- year 1980)) (+ (* 32 month) day)) 0))
(defn xcopy-selected ((flags i64) (attr i64) (date i64)) i64
  (? (< date (/ flags 256)) 0
    (? (= (& flags 12) 0) 1 (? (= (& attr 32) 0) 0 1))))
; the last archive option decides whether to clear the source bit.
(defn xcopy-add ((flags i64) (bit i64)) i64
  (| bit (? (= (& bit 12) 0) flags (& flags (! 12)))))
