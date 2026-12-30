; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft cmd/sys. stage both sources before changing either entry.
(include "sys-rules.sl")
(static key-sys (Str 8) "SYS")
(static sys-default (Str 40) "Cannot specify default drive\r\n")
(static sys-alias (Str 48) "Cannot SYS a SUBSTed or ASSIGNed drive\r\n")
(static sys-missing (Str 40) "No system on default drive\r\n")
(static sys-bad-path (Str 24) "Extended Error 238\r\n")
(static sys-full (Str 48) "No room for system on destination disk\r\n")

; the first two root entries may hold unrelated files. move their metadata
; intact and maintain the end marker when consuming a previously unused slot.
(fn sys-vacate ((entry i64)) -> i64
  (? (or (= (rd entry) 0) (= (rd entry) 229)) 1
    (let ((dest (fat-vacant (+ fat-root 64))))
      (? (= dest 0) 0
        (progn
          (when (and (= (rd dest) 0) (< (+ dest 32) fat-root-end)) (wr (+ dest 32) 0))
          (copy-bytes dest entry 32) (wr entry 229) 1)))))

; inspect root owners and the live fat after each relocation. a prior move
; can change the predecessor of the following sector.
(fn sys-root-owner ((entry i64) (id i64)) -> i64
  (cond ((or (>= entry fat-root-end) (= (rd entry) 0)) 0)
        ((and (/= (rd entry) 229) (= (fat-head entry) id) (>= (fat-file entry) 0)) entry)
        (t (musttail sys-root-owner (+ entry 32) id))))
(fn sys-previous ((id i64) (n i64)) -> i64
  (cond ((>= n fat-limit) 0) ((= (fat-link n) id) n)
        (t (musttail sys-previous id (+ n 1)))))
(fn sys-relocate ((id i64) (limit i64)) -> i64
  (cond ((= id limit) 1)
        ((= (fat-link id) 0) (musttail sys-relocate (+ id 1) limit))
        ((= (fat-link id) (rec-bad-link fat-kind)) 0)
        (t (let* ((prev (sys-previous id 2))
                  (entry (? prev 0 (sys-root-owner fat-root id)))
                  (dest (fat-reserve limit 0 0 1)))
             (? (or (= dest 0) (not (or entry prev))) 0
               (progn
                 (copy-bytes (fat-cluster dest) (fat-cluster id) fat-unit)
                 (fat-mark dest (fat-link id))
                 (? prev (fat-mark prev dest) (wr16 (+ entry 26) dest))
                 (fat-mark id 0)
                 (musttail sys-relocate (+ id 1) limit)))))))

(fn sys-remove ((suffix i64)) -> i64
  (let ((entry (fat-lookup (sys-root-path volume-id suffix))))
    (cond ((= entry 0) 1) ((< (fat-file entry) 0) 0)
          (t (fat-release (fat-head entry)) (wr entry 229) 1))))
(fn sys-publish ((suffix i64) (entry i64) (source i64) (bytes i64)) -> i64
  (let* ((name (sys-root-path volume-id suffix)) (key (fat-resolve name 0))
         (head (fat-allocate 0 (fat-ceil bytes fat-unit))))
    (zero-bytes entry 32)
    (fat-save-key entry name key)
    (fat-transfer head 0 source bytes 1)
    (fat-stamp entry head bytes)
    (wr (+ entry 11) 7) 1))

; only the code and physical drive byte change. preserve the target bpb,
; serial number, volume label and file system identifier.
(fn sys-install ((bios i64) (kernel i64)) -> i64
  (let ((limit (sys-first-free fat-unit)))
    (? (and (sys-remove (addr sys-bios)) (sys-remove (addr sys-dos))
             (sys-room (fat-available) (fat-ceil bios fat-unit) (fat-ceil kernel fat-unit))
             (sys-vacate fat-root) (sys-vacate (+ fat-root 32))
             (sys-relocate 2 limit))
      (progn
        (sys-publish (addr sys-bios) fat-root 0x960000 bios)
        (sys-publish (addr sys-dos) (+ fat-root 32) 0x970000 kernel)
        (copy-bytes (fat-origin) 0x9efe00 11)
        (copy-bytes (+ (fat-origin) 62) 0x9efe3e 450)
        (wr (+ (fat-origin) 36) (sys-physical (rd (+ (fat-origin) 21)))) 1)
      0)))

(type sys-copy (-> (i64 i64 i64) (<?> i64)))
(fn sys-copy (target bios kernel)
  (declare (noinline))
  (fat-choose target)
  (let ((bytes (* disk-sectors sector-bytes)) (base (fat-origin)))
    (? (and (= volume-id target) (sys-unit sector-bytes (rd (+ base 38))) (<= fat-unit 65536)
             (>= (- fat-root-end fat-root) 96) (fat-consistent)
             (match (rec-index) ((<-> err) 0) ((<+> n) (rec-owners))))
      (progn
        (copy-bytes 0xa00000 base bytes)
        (fast-purge)
        (? (sys-install bios kernel) (progn (fast-purge) (<+> (addr sys-ok)))
          (progn (copy-bytes base 0xa00000 bytes) (fast-purge) (<-> (addr sys-full)))))
      (<-> (addr sys-full)))))

(type sys-read (-> (i64 i64 i64) (<?> i64)))
(fn sys-read (suffix dest minimum)
  (let ((end (+ 0x9e6000 (length-of 0x9e6000))))
    (copy-bytes end suffix (+ (length-of suffix) 1))
    (let* ((entry (fat-lookup 0x9e6000)) (size (? entry (fat-length entry) 0)))
      (wr end 0)
      (? (and (sys-size size minimum) (= (fat-read entry 0 dest size) size))
        (<+> size) (<-> (addr sys-missing))))))

(type sys-transfer (-> (i64) (<?> i64)))
(fn sys-transfer (target)
  (let* ((source 0x9e6000) (given (= target 0x9e6100))
         (id (drive-of target)) (src (? given (drive-of source) (+ default-drive 1))))
    (cond ((and (not given) (= id src)) (<-> (addr sys-default)))
          ((= src 0) (<-> (addr sys-bad-path)))
          ((not (drive-present id)) (<-> (addr invalid-drive)))
          ((not (sys-destination id (drive-id id) (rd (subst-row id)))) (<-> (addr sys-alias)))
          ((not (drive-present src)) (<-> (addr invalid-drive)))
          ((or (> (length-of source) 53) (/= (rd16 0x9efffe) 0xaa55)) (<-> (addr sys-missing)))
          (t
            (unless given (wr16 source (+ 0x3a40 src)) (wr (+ source 2) 0))
            (>>= (sys-read (addr sys-bios) 0x960000 1536)
              (lambda (bios)
                (? (/= (rd16 0x960003) 4) (<-> (addr sys-missing))
                  (>>= (sys-read (addr sys-dos) 0x970000 1) (partial sys-copy id bios)))))))))

(type sys-parse (-> (i64 i64 i64) (<?> i64)))
(fn sys-parse (tail p count)
  (let ((out (+ 0x9e6000 (* count 256))))
    (? (= (rd p) 0)
      (? (and count (drive-only (- out 256)) (drive-of (- out 256)))
        (pure (- out 256)) (<-> (addr no-arg)))
      (let ((end (filename-end p)))
        (match (filename-parse p end count out)
          ((<-> msg)
            (progn
              (filename-report (? (= msg (addr file-extra)) msg (addr file-format))
                               (? count p tail) end)
              (<-> 0)))
          ((<+> next)
            (? (and count (not (and (drive-only out) (drive-of out))))
              (progn (filename-report (addr file-format) p end) (<-> 0))
              (musttail sys-parse tail (parser-skip (filename-next next 0)) (+ count 1)))))))))
(fn sys-command ((tail i64)) -> i64
  (declare (noinline))
  (match (>>= (sys-parse tail (parser-skip tail) 0) sys-transfer)
    ((<-> msg) (progn (when msg (filter-error 0 msg 1)) 0))
    ((<+> msg) (progn (filter-error 0 msg 1) 0))))
