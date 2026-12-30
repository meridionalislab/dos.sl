; Copyright (c) 2026 David Lucius Severus

; mem counts paragraphs from the first psp, excluding the preceding mcb.
(defn mem-capacity ((ceiling i64) (psp-base i64)) i64
  (? (< ceiling psp-base) 0 (* 16 (- ceiling psp-base))))
; advance past a resident only if its table has actually been installed.
(defn mem-next ((cursor i64) (active i64) (base i64) (bytes i64)) i64
  (? active (+ base bytes) cursor))
(defn mem-clip ((start i64) (stop i64)) i64
  (? (> (- stop start) 40) (+ start 40) stop))
