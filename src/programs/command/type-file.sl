; Copyright (c) 2026 David Lucius Severus

; command/tcmd1b.asm opens one file. keep the original argument for
; diagnostics and append, even when the local lookup uses a shorter name.
(static invalid-name (Str 40) "Invalid filename or file not found\r\n")

(fn type-width ((p i64) (n i64) (i i64)) -> i64
  (? (or (= i n) (= (rd (+ p i)) 26)) i
    (musttail type-width p n (+ i 1))))
(fn type-stream ((cluster i64) (left i64)) -> i64
  (? (= left 0) 0
    (let* ((n (fat-lesser fat-unit left)) (p (smart-window (fat-cluster cluster) n))
           (width (type-width p n 0)))
      (filter-write p width)
      (? (< width n) 0 (musttail type-stream (fat-link cluster) (- left n))))))

(type type-open (-> (i64 i64) (<?> i64)))
(fn type-open (raw path)
  (let* ((leaf (path-leaf path)) (key (fat-resolve path 0)))
    (cond ((= (rd leaf) 0) (<-> 5))
          ((and (>= key 0) (= (- (find-char leaf 46) leaf) 3)
                (equal-name leaf (addr device-nul) 3)) (pure 0))
          (t (let* ((local (fat-find path key))
                    (entry (? local local (append-open raw))))
               (cond ((= entry 0) (<-> (? (< key 0) 3 2)))
                     ((< (fat-file entry) 0) (<-> 5))
                     (t (<+> entry))))))))

(fn type-command ((raw i64)) -> i64
  (declare (noinline))
  (let ((name 0x900200))
    (wr16 name 0)
    (match (listing-args name raw 32)
      ((<-> error) 0)
      ((<+> flags)
       (cond ((wildcard name) (dir-error (addr invalid-name)))
             ((drive-only name) (filter-error (addr file-missing) name 0))
             (t (match (>>= (dir-qualify 0 name 0x900c00) (partial type-open name))
                  ((<-> code)
                   (filter-error (case code (5 (addr file-denied)) (3 (addr file-bad-dir))
                                   (otherwise (addr file-missing))) name 0))
                  ((<+> entry) (? entry (type-stream (fat-head entry) (fat-length entry)) 0)))))))))
