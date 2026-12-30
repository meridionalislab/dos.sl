; Copyright (c) 2026 David Lucius Severus

; validate the entire input before truncating it to a fat label
(defn label-width ((n i64)) i64 (? (> n 11) 11 n))
(defn label-invalid ((c i64) (bad-name i64)) i64
  (? (= c 32) 0 (? (= c 46) 1 (? (= c 47) 1 (? (= c 92) 1 bad-name)))))

; the first byte uses a different encoding for the deleted entry marker
(defn label-display ((i i64) (c i64)) i64
  (? (= i 0) (? (= c 5) 229 c) c))

; only an empty reply on a labelled volume asks for confirmation
(defn label-confirm ((entry i64) (width i64)) i64
  (? (= entry 0) 0 (? (= width 0) 1 0)))
(defn label-answer ((key i64)) i64
  (? (= key 89) 1 (? (= key 78) 0 -1)))
