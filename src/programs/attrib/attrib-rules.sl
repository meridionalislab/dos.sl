; Copyright (c) 2026 David Lucius Severus

; the two masks contain only the read only and archive bits
(defn attrib-update ((old i64) (plus i64) (minus i64)) i64
  (| (& old (! minus)) plus))

; include the separator when checking the next directory name
(defn attrib-child ((used i64) (width i64)) i64
  (? (> (+ used width) 126) 0 (+ (+ used width) 1)))
