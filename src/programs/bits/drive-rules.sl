; Copyright (c) 2026 David Lucius Severus

; translate an uppercase dos drive letter to a one-based index.
(defn assign-letter ((c i64)) i64 (? (< c 65) 0 (? (> c 90) 0 (- c 64))))
