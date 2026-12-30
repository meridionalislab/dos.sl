; Copyright (c) 2026 David Lucius Severus

; two bounded lru lists, each at most 999 sixteen-byte records. a name
; record holds the parent cluster and address of the live short entry.
; extents hold file head, first logical cluster, physical start and limit.
; a fat mutation drops the extents. releasing clusters or writing absolute
; sectors also drops names, before a directory can be reused as file data.
(fn fast-touch ((slot i64)) -> i64
  (set fast-tick (+ fast-tick 1))
  (wr32 (+ slot 8) fast-tick) slot)
(fn fast-oldest ((best i64) (p i64) (end i64)) -> i64
  (? (>= p end) best
    (musttail fast-oldest (? (< (rd32 (+ p 8)) (rd32 (+ best 8))) p best) (+ p 16) end)))
(fn fast-victim ((base i64) (used i64) (capacity i64)) -> i64
  (let ((end (fast-slot base used)))
    (? (< used capacity) end (fast-oldest base (+ base 16) end))))
; pass the two lookup keys explicitly. this keeps the standalone fat
; client heapless even when the probe is not inlined.
(fn fast-hit ((p i64) (end i64) (get (-> (i64 i64 i64) i64)) (a i64) (b i64)) -> i64
  (? (>= p end) 0
    (let ((value (get a b p)))
      (? value (progn (fast-touch p) value) (musttail fast-hit (+ p 16) end get a b)))))

; check against current directory bytes so attributes, timestamps, short
; names, deletes and new files reusing an existing slot are visible.
(fn fast-entry ((path i64) (key i64) (p i64)) -> i64
  (? (/= (rd32 p) (fat-dir key)) 0
    (let ((entry (rd32 (+ p 4))))
      (? (or (= (rd entry) 229) (= (rd entry) 0) (& (fat-attr entry) 8)) 0
        (? (fat-match entry path key) entry 0)))))
(fn fast-find ((path i64) (key i64)) -> i64
  (let* ((limit (fast-names fast-plan))
         (hit (fast-hit 0x9c0000 (fast-slot 0x9c0000 fast-files) fast-entry path key)))
    (? hit hit
      (let ((entry (fat-search ((>> fat-begin fat-visible) (fat-dir key)) path key)))
        (when (and limit entry)
          (let ((slot (fast-victim 0x9c0000 fast-files limit)))
            (wr32 slot (fat-dir key)) (wr32 (+ slot 4) entry) (fast-touch slot)
            (when (< fast-files limit) (set fast-files (+ fast-files 1)))))
        entry))))

; the caller has already checked the complete fat chain. a run stops at
; the first nonconsecutive link, including the end-of-chain marker.
(fn fast-follow ((head i64) (count i64)) -> i64
  (? (= count 0) head (musttail fast-follow (fat-link head) (- count 1))))
(fn fast-run ((n i64) (end i64)) -> i64
  (? (or (>= (+ n 1) fat-limit) (/= (fat-link n) (+ n 1))) end
    (musttail fast-run (+ n 1) (+ end 1))))
(fn fast-span ((head i64) (target i64) (slot i64)) -> i64
  (? (/= (rd16 slot) head) 0
    (fast-cluster (rd16 (+ slot 2)) (rd16 (+ slot 6)) (rd16 (+ slot 4)) target)))
(fn fast-seek ((head i64) (target i64)) -> i64
  (let* ((limit (fast-extents fast-plan))
         (hit (fast-hit 0x9c4000 (fast-slot 0x9c4000 fast-runs) fast-span head target)))
    (? hit hit
      (let ((n (fast-follow head target)))
        (when limit
          (let ((slot (fast-victim 0x9c4000 fast-runs limit)))
            (wr16 slot head) (wr16 (+ slot 2) target)
            (wr16 (+ slot 4) n) (wr16 (+ slot 6) (fast-run n (+ target 1)))
            (fast-touch slot)
            (when (< fast-runs limit) (set fast-runs (+ fast-runs 1)))))
        n))))
