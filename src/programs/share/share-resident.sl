; Copyright (c) 2026 David Lucius Severus

(include "share-rules.sl")

; a zero capacity means share has not been installed. /nc suppresses
; open-mode checks until a public installation query or a plain reload.
(static share-limit i64 (declare (mutable)) 0)
(static share-space i64 (declare (mutable)) 0)
(static share-quiet i64 (declare (mutable)) 0)

(fn share-query ((op i64)) -> i64
  (when share-limit
    (let ((quiet (or (= op 129) (and (= op 128) share-quiet))))
      (unless (= op 64) (set share-quiet (= op 129)))
      (set-al (? quiet 240 255)))) 0)

; TODO: let the guest int 24h handler decide whether to retry a
; compatibility conflict. error 83 assumes the handler chose fail.
; the system descriptor identifies one open even across dup and exec.
(fn share-check ((entry i64) (flags i64) (s i64)) -> i64
  (cond ((or (= entry 0) (= share-limit 0) share-quiet (= s 255)) 0)
        ((and (rd32 (share-cell s)) (= entry (rd32 (system-row s))))
         (let ((err (share-conflict (rd (+ (system-row s) 9)) flags)))
           (? err (- 0 err) (musttail share-check entry flags (+ s 1)))))
        (t (musttail share-check entry flags (+ s 1)))))

(include "share-pool.sl")
(fn share-reset () -> i64
  (when share-limit
    (zero-bytes 0x9b0000 (* share-limit 16))
    (pool-free (share-base share-space) (- share-space 3))) 0)
(fn share-close ((owner i64)) -> i64
  (when (and share-limit (rd32 owner)) (pool-drop (share-base share-space) owner))
  (dotimes (i share-limit)
    (let ((p (share-lock-row i))) (when (= (rd32 p) owner) (wr32 p 0)))) 0)

; find an exact unlock or a free slot after checking the whole table.
; a failed search leaves the previous ranges untouched.
(type share-place (-> (i64 i64 i64 i64 i64 i64) (<?> i64)))
(fn share-place (owner start bytes unlock i free)
  (? (= i share-limit)
    (? (or unlock (= free 0)) (<-> 33) (pure free))
    (let* ((p (share-lock-row i)) (s (rd32 p))
           (a (rd32 (+ p 8))) (n (rd32 (+ p 12))))
      (cond ((= s 0) (musttail share-place owner start bytes unlock (+ i 1) p))
            ((and unlock (= s owner) (= start a) (= bytes n)) (pure p))
            ((and (not unlock) (= (rd32 owner) (rd32 (+ p 4)))
                  (share-overlap start bytes a n)) (<-> 33))
            (t (musttail share-place owner start bytes unlock (+ i 1) free))))))

(fn share-range ((op i64) (h i64) (start i64) (bytes i64)) -> i64
  (let ((owner (handle-row h)))
    (cond ((= (slot h) 255) -6)
          ((or (> op 1) (= share-limit 0) (device h)) -1)
          ((= bytes 0) -33)
          (t (match (share-place owner start bytes op 0 0)
               ((<-> error) (- 0 error))
               ((<+> p)
                (? op (wr32 p 0)
                  (progn (wr32 (+ p 4) (rd32 owner))
                         (wr32 (+ p 8) start) (wr32 (+ p 12) bytes)
                         (wr32 p owner))) 0))))))

; a range excludes other opens, including those in the same process,
; but leaves the owner and its duplicate handles free to transfer data.
(fn share-busy ((owner i64) (n i64) (i i64)) -> i64
  (? (or (= n 0) (= i share-limit)) 0
    (let* ((p (share-lock-row i)) (s (rd32 p)))
      (? (and s (/= s owner) (= (rd32 owner) (rd32 (+ p 4)))
               (share-overlap (rd32 (+ owner 4)) n (rd32 (+ p 8)) (rd32 (+ p 12)))) 1
        (musttail share-busy owner n (+ i 1))))))

; the server close-by-name call takes the exact physical spelling
; from 5d05h. compare only through the end of the stored name.
(fn share-same ((a i64) (b i64)) -> i64
  (let ((c (rd a)))
    (cond ((/= c (rd (cpu-bus b))) 0) ((= c 0) 1)
          (t (musttail share-same (+ a 1) (+ b 1))))))
(type share-named (-> (i64 i64) (<?> i64)))
(fn share-named (p name)
  (cond ((>= p 0x9bfffd) (<-> 3))
        ((and (pool-refs p) (share-same (+ p 12) name)) (<+> (rd32 (+ p 4))))
        (t (musttail share-named (pool-next p) name))))

; only trusted job shadows contain descriptor indices. invalidate
; every alias before a released slot can be reused by an open.
(fn share-prune ((table i64) (n i64)) -> i64
  (let ((shadow (job-shadow table)))
    (dotimes (h n)
      (let ((s (rd (+ shadow h))))
        (when (and (/= s 255) (= (rd32 (share-cell s)) 0))
          (wr (+ shadow h) 255) (wr (+ table h) 255))))) 0)
(fn share-release ((op i64) (entry i64) (uid i64) (pid i64)) -> i64
  (dotimes (s system-limit)
    (let* ((row (system-row s)) (target (rd32 row)) (refs (share-cell s)))
      (when (and target (rd32 refs)
                 (? (= op 2) (= entry target)
                   (share-owner-matches op uid pid (rd16 (+ row 14)))))
        (share-close row) (wr32 refs 0) (wr32 row 0))))
  ; ah=55h can create another table without suspending a task.
  (dotimes (seg 0x9ff1)
    (let ((p (prefix-record seg)))
      (when (rd16 p) (share-prune (recorded-table p) (rd16 p)))))
  (? (= op 2) 3 uid))

(fn share-server ((op i64) (dpl i64)) -> i64
  (cond ((or (= share-limit 0) (not (guest-span dpl 22))) -1)
        ((= op 5) (pool-report dpl))
        ((= op 2)
         (let ((name (cpu-address (rd16 (+ dpl 12)) (rd16 (+ dpl 6)))))
           (match (share-named (share-base share-space) name)
             ((<-> code) (- 0 code))
             ((<+> entry) (share-release op entry 0 0)))))
        (t (share-release op 0 (rd16 (+ dpl 18)) (rd16 (+ dpl 20))))))
