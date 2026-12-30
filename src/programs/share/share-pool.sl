; Copyright (c) 2026 David Lucius Severus

; variable master file records follow the lock storage. the length
; word includes any short tail. a zero reference count marks free
; space. use the physical directory entry to recognize file aliases.
(fn pool-free ((p i64) (n i64)) -> i64
  (wr16 p n) (wr16 (+ p 2) 0) p)
(fn pool-next ((p i64)) -> i64 (+ p (rd16 p)))
(fn pool-refs ((p i64)) -> i64 (rd16 (+ p 2)))
(fn pool-coalesce ((p i64)) -> i64
  (? (>= p 0x9bfffd) 0
    (let ((q (pool-next p)))
      (cond ((and (< q 0x9bfffd) (= (pool-refs p) 0) (= (pool-refs q) 0))
             (wr16 p (+ (rd16 p) (rd16 q))) (musttail pool-coalesce p))
            (t (musttail pool-coalesce q))))))
; each open descriptor belongs to one chain. dup adds a handle to
; the same descriptor. an independent open becomes the new head.
(fn pool-unlink ((link i64) (owner i64)) -> i64
  (let ((row (rd32 link)))
    (cond ((= row 0) 0)
          ((= row owner) (wr32 link (rd32 (share-link row))) 1)
          (t (musttail pool-unlink (share-link row) owner)))))

(fn pool-drop ((p i64) (owner i64)) -> i64
  (? (>= p 0x9bfffd) 0
    (? (and (pool-refs p) (= (rd32 (+ p 4)) (rd32 owner))
             (pool-unlink (+ p 8) owner))
      (let ((left (- (pool-refs p) 1)))
        (wr16 (+ p 2) left)
        (unless left (pool-coalesce (share-base share-space))) 0)
      (musttail pool-drop (pool-next p) owner))))

; slide the headers, descriptor chains and dos names forward
; together. no descriptor holds a pointer into this moving table.
(fn pool-compact ((from i64) (dest i64)) -> i64
  (? (>= from 0x9bfffd)
    (? (< dest from) (pool-free dest (- from dest)) 0)
    (let ((n (rd16 from)))
      (? (pool-refs from)
        (progn (unless (= from dest) (copy-bytes dest from n))
               (musttail pool-compact (+ from n) (+ dest n)))
        (musttail pool-compact (+ from n) dest)))))

; check for an existing file even after finding a suitable free row.
; no row is charged until the open succeeds.
(fn pool-find ((p i64) (entry i64) (needed i64) (free i64) (total i64)) -> i64
  (? (>= p 0x9bfffd)
    (cond (free free)
          ((< total needed) 0)
          (t (let ((start (share-base share-space))) (pool-compact start start))))
    (let ((n (rd16 p)))
      (cond ((= (pool-refs p) 0)
             (musttail pool-find (+ p n) entry needed
               (? (and (= free 0) (>= n needed)) p free) (+ total n)))
            ((= (rd32 (+ p 4)) entry) p)
            (t (musttail pool-find (+ p n) entry needed free total))))))

(fn pool-bind ((p i64) (needed i64) (owner i64) (pid i64)) -> i64
  (wr16 (+ owner 14) pid)
  (unless (pool-refs p)
    (let* ((n (rd16 p)) (charged (share-take n needed)))
      (when (< charged n) (pool-free (+ p charged) (- n charged)))
      (wr16 p charged) (wr32 (+ p 4) (rd32 owner)) (wr32 (+ p 8) 0)
      (copy-bytes (+ p 12) 0x921800 (- needed 12))))
  (wr32 (share-link owner) (rd32 (+ p 8)))
  (wr32 (+ p 8) owner)
  (wr16 (+ p 2) (+ 1 (pool-refs p))))

(fn pool-size ((path i64)) -> i64
  (let ((key (fat-resolve path 0)))
    (? (< key 0) 0
      (let* ((parent (fat-ascend (fat-dir key) 0x921802 0))
             (n (share-name-size parent (fat-stem key) (fat-suffix key)))
             (leaf (+ path (fat-start key))) (dest (+ 0x921803 parent)))
        (wr16 0x921800 (+ 0x3a40 volume-id)) (wr (- dest 1) 92)
        (dotimes (i (- n parent 16)) (wr (+ dest i) (fold-case (rd (+ leaf i)))))
        (wr (+ 0x921800 (- n 13)) 0) n))))
(fn pool-stream ((path i64) (h i64)) -> i64
  (let ((entry (handle-entry h)))
    (when entry
      (let* ((n (pool-size path)) (p (pool-find (share-base share-space) entry n 0 0)))
        (when (and n p) (pool-bind p n (handle-row h) shell-psp))))) 0)

(fn pool-open ((name i64) (flags i64) (create i64) (mode i64)) -> i64
  (declare (noinline))
  (let* ((local (fat-lookup name))
         (other (? (or create local) 0 (append-open name)))
         (entry (? other other local))
         (err (share-check entry flags 0)))
    (cond ((or (< (free-job) 0) (= (free-slot) 255)) -4)
          (err err)
          ((and (= entry 0) (not create)) -2)
          (t (let* ((n (pool-size (? other 0x932000 name)))
                    (p (pool-find (share-base share-space) entry n 0 0)))
               (? (and n (= p 0)) (share-pool-error flags create)
                 (let ((h (handle-open name create mode)))
                   (when (and n (>= h 0)) (pool-bind p n (handle-row h) psp)) h)))))))

; int 21h/5d05h uses the two zero-based indices from the dpl.
; a bad descriptor index still refreshes the last returned name.
(type pool-file (-> (i64 i64) (<?> i64)))
(fn pool-file (p i)
  (cond ((>= p 0x9bfffd) (<-> 18))
        ((= (pool-refs p) 0) (musttail pool-file (pool-next p) i))
        ((= i 0) (<+> p))
        (t (musttail pool-file (pool-next p) (- i 1)))))

(type pool-owner (-> (i64 i64) (<?> i64)))
(fn pool-owner (i row)
  (cond ((= row 0) (<-> 18)) ((= i 0) (<+> row))
        (t (musttail pool-owner (- i 1) (rd32 (share-link row))))))

(type pool-select (-> (i64 i64) (<?> i64)))
(fn pool-select (i p)
  (let ((name (+ p 12)))
    (copy-bytes 0x801f00 name (+ 1 (length-of name)))
    (pool-owner i (rd32 (+ p 8)))))

(fn pool-locks ((owner i64) (i i64) (count i64)) -> i64
  (? (= i share-limit) count
    (musttail pool-locks owner (+ i 1) (+ count (= owner (rd32 (share-lock-row i)))))))

(fn pool-report ((dpl i64)) -> i64
  (let ((file (pool-file (share-base share-space) (rd16 (+ dpl 2))))
        (index (rd16 (+ dpl 4))))
    (match (>>= file (partial pool-select index))
      ((<-> code) (- 0 code))
      ((<+> owner)
       (cpu-set 3 0) (cpu-set 1 (pool-locks owner 0 0))
       (cpu-set 8 0x1f0) (cpu-set 7 0)
       (share-file-flags (rd 0x801f00))))))
