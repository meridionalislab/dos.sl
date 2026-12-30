; Copyright (c) 2026 David Lucius Severus

; ms-dos 4.00 fastinit uses the low word returned by sysparse.
(defn fast-count ((value i64) (extent i64)) i64
  (let ((n (& value 65535)))
    (? (> n 999) 0
      (? (< n 10) (? extent (? n 12 0) 0) n))))
; proc_default uses 30h for each cache, independently of default_names.
(defn fast-pair ((names i64) (extents i64)) i64
  (+ names (* 65536 extents)))
(defn fast-default () i64 (fast-pair 48 48))
(defn fast-names ((plan i64)) i64 (& plan 65535))
(defn fast-extents ((plan i64)) i64 (/ plan 65536))
(defn fast-slot ((base i64) (index i64)) i64 (+ base (* index 16)))
; each extent is a half-open range of logical clusters in one file.
(defn fast-cluster ((first i64) (end i64) (physical i64) (target i64)) i64
  (? (< target first) 0 (? (< target end) (+ physical (- target first)) 0)))

; check_mem checks the 4.00 resident size before probing for ems. open
; uses 100 paragraphs of code, 13 bytes per drive and 48 per name.
; seek uses 239 paragraphs, one per drive and one per extent.
(defn fast-page ((plan i64) (drives i64)) i64
  (let ((names (fast-names plan)) (runs (fast-extents plan)))
    (+ (? names (+ (+ 100 (/ (+ (* drives 13) 15) 16)) (* 3 names)) 0)
       (? runs (+ (+ 239 drives) runs) 0))))
(defn fast-ems-error ((plan i64) (drives i64)) i64
  (? (>= (fast-page plan drives) 0x404) 16 14))
