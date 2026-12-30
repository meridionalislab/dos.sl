; Copyright (c) 2026 David Lucius Severus

; us recover, ibm and microsoft cmd/recover/recover.asm and recproc.asm.
(static key-recover (Str 8) "RECOVER")
(static rec-invalid (Str 40) "\r\nInvalid drive or file name\r\n")
(static rec-alias (Str 56) "\r\nCannot RECOVER an ASSIGNed or SUBSTed drive\r\n")
(static rec-full (Str 40) "\r\nWARNING - directory full\r\n")
(static rec-ask (Str 80) "\r\nPress any key to begin recovery of the\r\nfile(s) on drive A:\r\n\r\n")
(static rec-read (Str 48) "\r\nCannot read file allocation table\r\n")
(static rec-write (Str 48) "\r\nCannot write file allocation table\r\n")
(static rec-of (Str 8) " of ")
(static rec-files (Str 32) " file(s) recovered\r\n")
(static rec-bytes (Str 32) " bytes recovered\r\n")
(static rec-name (Str 16) "FILE0000REC")

; recover orders filennnn.rec by the final cluster.
; every chain traced from an eof is disjoint. a cycle or a link into
; free space leaves allocated units unaccounted for and aborts the scan.
(fn rec-back ((id i64) (n i64)) -> i64
  (let ((prev (rd16 (rec-prev id))))
    (? prev (musttail rec-back prev (+ n 1)) (| (ash n 16) id))))
(type rec-plan (-> (i64) (<?> i64)))
(fn rec-plan (used)
  (declare (noinline))
  (do ((id 2 (+ id 1))
       (count 0 (+ count (/= chain 0)))
       (left used (- left (ash chain -16))))
      ((>= id fat-limit)
       (cond (left (<-> (addr rec-read)))
             ((rec-fits count (/ (- fat-root-end fat-root) 32)) (<+> count))
             (t (<-> (addr rec-full)))))
    (auto chain (? (fat-end fat-kind (fat-link id)) (rec-back id 1) 0))
    (when chain (wr32 (rec-slot count) chain))))

(fn rec-root-entry ((i i64)) -> i64
  (let* ((e (+ fat-root (* i 32))) (n (+ i 1)) (plan (rd32 (rec-slot i))))
    (zero-bytes e 32)
    (copy-bytes e (addr rec-name) 11)
    (wr (+ e 4) (rec-digit n 1000)) (wr (+ e 5) (rec-digit n 100))
    (wr (+ e 6) (rec-digit n 10)) (wr (+ e 7) (rec-digit n 1))
    (wr16 (+ e 22) fat-time) (wr16 (+ e 24) fat-date)
    (wr16 (+ e 26) (& plan 65535))
    (wr32 (+ e 28) (* (ash plan -16) fat-unit))))

; check every name, length and space requirement before replacing the root.
; preserve fat copies and data sectors, including the old directory chains.
(fn rec-publish ((count i64)) -> i64
  (dotimes (i count) (rec-root-entry i))
  (let ((next (+ fat-root (* count 32))))
    (dotimes (j (- fat-data next)) (wr (+ next j) 229)))
  ; the old directory chains are now files. any cached entry or subst
  ; mapping into those chains must expire with the old root.
  (fast-purge)
  (zero-bytes 0x9e0000 3456)
  (set joined 0) (set join-point 0) (set join-host 0)
  (select-drive 0)
  (crlf) (decimal count 0 0) (say rec-files) 0)

; keep one status byte for every cluster visited. count the partial final
; unit exactly. no file data or directory metadata is edited during i/o.
(type rec-scan (-> (i64) (<?> i64)))
(fn rec-scan (entry)
  (declare (noinline))
  (block done
    (auto count (fat-file entry))
    (when (< count 0) (return done (<-> (addr rec-read))))
    (do ((i 0 (+ i 1)) (id (fat-head entry) (fat-link id))
         (left (fat-length entry) (rec-remaining left fat-unit))
         (kept 0 (+ kept (rec-credit left fat-unit ok))))
        ((>= i count) (<+> kept))
      (auto ok (disk-probe (fat-cluster id) fat-unit))
      (when (< ok 0) (return done (<-> (addr rec-read))))
      (wr (+ 0x9dd000 id) ok))))

; on an actual media error, splice around each unreadable cluster and
; mark it bad in every mirror. check ownership before the first fat edit.
(type rec-repair (-> (i64 i64 i64) (<?> i64)))
(fn rec-repair (entry kept used)
  (declare (noinline))
  (? (or (< used (fat-ceil (fat-length entry) fat-unit)) (not (rec-owners))) (<-> (addr rec-read))
    (do ((id (fat-head entry) next)
         (first 0 (? (and good (= first 0)) id first))
         (prev 0 (? good id prev)))
        ((fat-end fat-kind id)
         (when prev (fat-mark prev id))
         (wr16 (+ entry 26) first) (wr32 (+ entry 28) kept)
         (<+> kept))
      (auto good (rd (+ 0x9dd000 id)))
      (auto next (fat-link id))
      (? good (when prev (fat-mark prev id)) (fat-mark id (rec-bad-link fat-kind))))))

(type rec-result (-> (i64 i64) (<?> i64)))
(fn rec-result (entry kept)
  (? (= (fat-length entry) kept) (<+> kept)
    (>>= (rec-index) (partial rec-repair entry kept))))
(fn rec-report ((original i64) (kept i64)) -> i64
  (crlf) (decimal kept 0 0) (say rec-of) (decimal original 0 0) (say rec-bytes) 0)

(type rec-file (-> (i64) (<?> i64)))
(fn rec-file (path)
  (declare (noinline))
  (block done
    (auto leaf (path-leaf path))
    (when (= (rd leaf) 0) (return done (<-> (addr rec-invalid))))
    (fcb-parse-name leaf (+ leaf (length-of leaf) 1) 0x9d0200 0)
    (wr leaf 0)
    (auto parent (? (= leaf path) fat-directory (fat-resolve path 1)))
    (auto entry (fcb-find 0x9d0201 0 (? (< parent 0) fat-directory parent) 0 0))
    (unless entry (return done (<-> (addr no-file))))
    (auto size (fat-length entry))
    (<$> (partial rec-report size) (>>= (rec-scan entry) (partial rec-result entry)))))

(type rec-run (-> (i64) (<?> i64)))
(fn rec-run (path)
  (declare (noinline))
  (let* ((given (= (rd (+ path 1)) 58))
         (id (? given (|> path rd fold-case assign-letter) (+ default-drive 1))))
    (cond ((or (= id 0) (not (drive-present id))) (<-> (addr rec-invalid)))
          ((/= id 1) (<-> (addr rec-alias)))
          ; a redirected file is bound to an existing directory slot.
          ; replacing the root would invalidate its pending shell write.
          ((and (drive-only path) stdout-file) (<-> (addr rec-write)))
          (t (fat-choose 1) (say rec-ask)
             (let ((key (dos-get 0 1)))
               (cond ((or (= key 3) (< key 0)) (<+> 0))
                     ((not (fat-consistent)) (<-> (addr rec-read)))
                     ((drive-only path) (<$> rec-publish (>>= (rec-index) rec-plan)))
                     (t (rec-file path))))))))

(type rec-parse (-> (i64 i64 i64) (<?> i64)))
(fn rec-parse (tail p count)
  (? (= (rd p) 0)
    (? count (<+> 0x9d0000) (<-> (addr rec-invalid)))
    (let ((end (filename-end p)))
      (match (filename-parse p end count 0x9d0000)
        ((<-> msg)
         (let ((begin (do ((q p (- q 1))) ((or (= q tail) (space-byte (rd (- q 1)))) q))))
           (report-argument msg begin (word-end p) 1) (<-> 0)))
        ((<+> next)
          (let ((rest (parser-skip (filename-next next 0))))
            (? (and (drive-only 0x9d0000) (= (rd rest) 0)
                     (rd next) (not (space-byte (rd next))))
              (<-> (addr rec-invalid))
              (musttail rec-parse tail rest 2))))))))

(fn recover-command ((args i64)) -> i64
  (declare (noinline))
  (handle-init)
  (match (>>= (rec-parse args (parser-skip args) 0) rec-run)
    ((<-> msg) (progn (when msg (filter-error 0 msg 1)) 0))
    ((<+> status) status)))
