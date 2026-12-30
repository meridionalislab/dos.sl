; Copyright (c) 2026 David Lucius Severus

(include "append-rules.sl")
(static key-append (Str 8) "APPEND")
(static append-state i64 (declare (mutable)) -1)
; b704h always names the resident list. /e reads the environment instead.
(fn append-list () -> i64
  (? (& append-state 0x4000)
    (let ((row (env-find (addr key-append) 6))) (? row (+ row 7) 0))
    0x803200))
(fn append-end ((p i64) (limit i64) (separator i64)) -> i64
  (? (or (>= p limit) (= (rd p) 0) (= (rd p) separator)) p
    (musttail append-end (+ p 1) limit separator)))
(fn append-length ((p i64)) -> i64 (- (append-end p (+ p 127) 0) p))
(fn append-separator ((p i64) (end i64)) -> i64
  (? (= p end) 0 (let ((c (rd (- end 1)))) (not (or (fat-separator c) (= c 58))))))
; a candidate is private to the dos call. keep the original argument intact
; until a successful one-shot true-name request.
(fn append-candidate ((p i64) (end i64) (leaf i64) (width i64)) -> i64
  (let* ((n (- end p)) (sep (append-separator p end)) (dst 0x932000))
    (? (not (append-fits n sep width)) 0
      (progn (copy-bytes dst p n) (wr (+ dst n) 92)
             (copy-bytes (+ dst n sep) leaf (+ width 1)) dst))))
(fn append-next ((p i64) (limit i64) (leaf i64) (width i64) (try (-> (i64) i64))) -> i64
  (? (or (>= p limit) (= (rd p) 0)) 0
    (let* ((end (append-end p limit 59)) (path (append-candidate p end leaf width))
           (entry (? path (try path) 0)))
      (? (or entry (= end limit) (= (rd end) 0)) entry
        (musttail append-next (+ end 1) limit leaf width try)))))
(fn append-search ((path i64) (extended i64) (try (-> (i64) i64))) -> i64
  (? (or (< append-state 0) (= (& append-state 1) 0)) 0
    (let* ((p (append-list)) (drive (= (rd (+ path 1)) 58))
           (end (append-end path (+ path 128) 0)))
      (? (or (= p 0) (= end (+ path 128)) (= (rd p) 59) (= (rd p) 32)) 0
        (let ((leaf (path-leaf path)))
          (? (append-allow append-state drive (/= leaf path) extended)
            (append-next p (+ p 127) leaf (- end leaf) try) 0))))))
(fn append-open ((path i64)) -> i64 (append-search path 0 fat-lookup))
(fn append-file ((path i64)) -> i64 ((<|> fat-lookup append-open) path))
(fn append-exec ((path i64)) -> i64 (append-search path 1 fat-lookup))
