; Copyright (c) 2026 David Lucius Severus

; dos/file and dos/rename. qualify both asciiz names before looking up
; either file. a missing parent is a later error than a malformed name.
(type move-path (-> (i64 i64) (<?> i64)))
(fn move-path (p out)
  (let ((raw 0x931000))
    (cond ((or (not (guest-span p 128)) (not (dir-input p raw 0))
               (drive-only raw) (and (= (rd (+ raw 1)) 58) (not (drive-letter (rd raw))))
               (= (rd16 raw) 0x5c5c)) (<-> 3))
          (t (match (dir-qualify 4 raw out)
               ((<-> err) (<-> 3))
               ((<+> path) (? (or (wildcard path) (not (name-fits (length-of path))))
                              (<-> 3) (pure path))))))))

(fn move-current-dir ((path i64)) -> i64
  (let* ((buf 0x931600) (n (fat-drive-cwd (drive-of path) buf)))
    (and n (= n (length-of (+ path 2))) (equal-name buf (+ path 2) n))))
(fn move-volume ((path i64)) -> i64
  (drive-of (dir-physical path path 0x931500)))

; compatibility opens are closed by share. with no resident share
; a moved file keeps its handles and the position of each open.
(fn move-rebind ((old i64) (fresh i64)) -> i64
  (when (/= old fresh)
    (dotimes (s system-limit)
      (let ((row (system-row s)))
        (when (and (rd32 (share-cell s)) (= (rd32 row) old)) (wr32 row fresh)))))
  0x12)

(type move-dest (-> (i64 i64 i64 i64) (<?> i64)))
(fn move-dest (entry key dest leaf)
  (let* ((origin volume-id) (target (path-leaf dest)))
    (when (= (rd (+ dest 3)) 0) (copy-bytes target leaf (+ 1 (length-of leaf))))
    (let ((next (fat-resolve dest 0)))
      (cond ((< next 0) (<-> 3))
            ((/= origin volume-id) (<-> 17))
            ((dir-device target) (<-> 5))
            (t (let ((fresh (fat-rename entry key dest next)))
                 (? fresh (pure (move-rebind entry fresh)) (<-> 5))))))))

(type move-source (-> (i64 i64) (<?> i64)))
(fn move-source (dest src)
  (let* ((err (move-error (move-current-dir src) (move-volume src) (move-volume dest)))
         (leaf (path-leaf src)))
    (cond (err (<-> err)) ((= (rd (+ src 3)) 0) (<-> 2))
          (t (let* ((key (fat-resolve src 0)) (entry (fat-find src key)))
               (cond ((< key 0) (<-> 3)) ((dir-device leaf) (<-> 5))
                     ((= entry 0) (<-> 2))
                     ((and (& (fat-attr entry) 16) (drive-busy (fat-head entry) 1)) (<-> 16))
                     ((share-check entry 0 0) (<-> 83))
                     (t (when (and share-limit (not share-quiet)) (share-release 2 entry 0 0))
                        (move-dest entry key dest leaf))))))))

(fn dos-rename ((src i64) (dest i64)) -> i64
  (declare (noinline))
  (match (>>= (move-path dest 0x931300)
              (lambda (path) (>>= (move-path src 0x931100) (partial move-source path))))
    ((<-> err) (- 0 err))
    ((<+> ax) ax)))
