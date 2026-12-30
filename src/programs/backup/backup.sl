; Copyright (c) 2026 David Lucius Severus

(static key-backup (Str 8) "BACKUP")
(static bk-source (Str 96) "\r\nInsert backup source diskette in drive A:\r\nPress any key to continue . . .\r\n")
(static bk-warning (Str 168) "\r\nInsert backup diskette 01 in drive B:\r\n\r\nWARNING! Files in the target drive\r\nB:\\ root directory will be erased\r\nPress any key to continue . . .\r\n")
(static bk-last (Str 96) "\r\nInsert last backup diskette in drive B:\r\nPress any key to continue . . .\r\n")
(static bk-wrong (Str 48) "\r\nLast backup diskette not inserted\r\n")
(static bk-no-files (Str 56) "\r\nWARNING! No files were found to back up\r\n")
(static bk-dest (Str 48) "\r\nTarget cannot be used for backup\r\n")
(static bk-begin (Str 48) "\r\n*** Backing up files to drive B: ***\r\n")
(static bk-title (Str 32) "Diskette Number: 01\r\n")
(static bk-system (Str 72) "IBMBIO  COMIBMDOS  COMIO      SYSMSDOS   SYSCOMMAND COMCMD     EXE")

; TODO: split files across diskettes when the target fills. increment
; the disk and file part numbers separately as in backup.h.
(fn bk-init () -> Archive
  (zero-bytes 0x2800000 139)
  (wr 0x2800000 139) (copy-bytes 0x2800001 (addr bk-signature) 8)
  (wr 0x2800009 1) (wr 0x280008a 255)
  (variant ArchivePlan 139 0 0 0))

; a directory block is created only for a nonempty selection. backpatch
; the preceding block only after the new offset and size have passed.
(fn bk-block ((ctl i64) (last i64) (width i64)) -> i64
  (auto p (+ 0x2800000 ctl))
  (when last (wr32 (+ 0x2800042 last) ctl))
  (zero-bytes p 70) (wr p 70)
  (copy-bytes (+ p 1) 0x9f1300 width)
  (wr32 (+ p 66) 0xffffffff) ctl)
(fn bk-header ((p i64) (e i64) (data i64) (size i64)) -> i64
  (zero-bytes p 34) (wr p 34)
  (fat-name e (+ p 1)) (wr (+ p 13) 3)
  (wr32 (+ p 14) size) (wr16 (+ p 18) 1)
  (wr32 (+ p 20) data) (wr32 (+ p 24) size)
  (wr16 (+ p 28) (fat-attr e)) (wr32 (+ p 30) (rd32 (+ e 22))))
(type bk-add (-> (i64 i64 i64 Archive) (<?> Archive)))
(fn bk-add (e width before plan)
  (match plan
    ((ArchivePlan ctl data last count)
      (let* ((size (fat-length e)) (first (= count before)) (offset (+ ctl (? first 70 0))))
        (? (or (not (bk-bound offset 34 0xc0000))
                (not (bk-bound data size 0x300000))
                (< (fat-file e) 0)
                (/= (fat-read e 0 (+ 0x2900000 data) size) size))
          (<-> (addr bk-dest))
          (let ((block-offset (? first (bk-block ctl last width) last)))
            (bk-header (+ 0x2800000 offset) e data size)
            (wr16 (+ 0x2800040 block-offset) (+ 1 (- count before)))
            (wr32 (+ 0x28c0000 (* count 4)) e)
            (<+> (variant ArchivePlan (+ offset 34) (+ data size) block-offset (+ count 1)))))))))

(fn bk-protected ((entry i64)) -> i64
  (block found
    (dotimes (i 6)
      (when (dc-same entry (+ (addr bk-system) (* 11 i)) 11) (return found 1)))
    0))

; visit files in directory order before descending to child directories.
(type bk-walk (-> (i64 i64 i64 Archive) (<?> Archive)))
(fn bk-walk (dir width flags start)
  (declare (noinline))
  (block done
    (unless (and (< width 63) (walk-mark dir)) (return done (<-> (addr bk-dest))))
    (auto first (fat-visible (fat-begin dir)))
    (auto before (bk-count start))
    (auto result
      (do ((entry first (fat-next entry))
           (plan start
             (? (and (bk-selected flags (fat-attr entry)) (fcb-match 0x9f1201 entry)
                      (or dir (not (bk-protected entry))))
               (match (bk-add entry width before plan)
                 ((<-> msg) (return done (<-> msg))) ((<+> next) next))
               plan)))
          ((= entry 0) plan)))
    (unless (& flags 1) (return done (<+> result)))
    (do ((entry first (fat-next entry))
         (plan result
           (? (and (& (fat-attr entry) 16) (/= (rd entry) 46))
             (let* ((head (fat-head entry)) (prefix (+ width (/= width 0)))
                    (n (fat-name entry (+ 0x9f1300 prefix))))
               (when width (wr (+ 0x9f1300 width) 92))
               (when (or (< (fat-chain head) 1) (/= (fat-parent head) dir))
                 (return done (<-> (addr bk-dest))))
               (match (bk-walk head (+ prefix n) flags plan)
                 ((<-> msg) (return done (<-> msg))) ((<+> next) next)))
             plan)))
        ((= entry 0) (<+> plan)))))

(fn bk-label-root () -> i64
  (block done
    (do ((entry fat-root (+ entry 32))) ((or (>= entry fat-root-end) (= (rd entry) 0)) 0)
      (unless (= (rd entry) 229)
        (auto attr (fat-attr entry))
        (when (= attr 15) (return done 0))
        (unless (& attr 16)
          (unless (& attr 8)
            (when (< (fat-file entry) 0) (return done 0))
            (fat-release (fat-head entry)))
          (wr entry 229))))
    (auto slot (fat-slot 0 0))
    (unless slot (return done 0))
    (zero-bytes slot 32) (copy-bytes slot (addr bk-label) 11)
    (wr (+ slot 11) 8) (fat-stamp slot 0 0)
    (when (= (rd 0x2000026) 41) (copy-bytes 0x200002b (addr bk-label) 11))
    1))
(fn bk-output ((name i64) (src i64) (size i64)) -> i64
  (let ((old (fat-lookup name)))
    (when (and old (not (& (fat-attr old) 24))) (wr (+ old 11) 32))
    (let ((entry (fat-write-entry name src size 0)))
      (when entry (wr (+ entry 11) 33)) entry)))
(fn bk-write ((append i64) (ctl i64) (data i64)) -> i64
  (declare (noinline))
  (block done
    (unless (bk-volume 2) (return done 0))
    (auto bytes (* 512 (disk-secondary)))
    (copy-bytes 0x2c00000 0x2000000 bytes)
    (refresh-clock)
    (? (and (or append (bk-label-root))
             (bk-output (addr bk-payload) 0x2900000 data)
             (bk-output (addr bk-control) 0x2800000 ctl)
             (= (secondary-commit) 0))
      1
      (progn (copy-bytes 0x2000000 0x2c00000 bytes) (fast-purge) 0))))

(fn bk-list ((db i64) (ctl i64)) -> i64
  (? (= db ctl) 0
    (let* ((p (+ 0x2800000 db)) (files (rd16 (+ p 64))))
      (dotimes (i files)
        (crlf) (emit-char 92)
        (when (rd (+ p 1)) (write-str (+ p 1)) (emit-char 92))
        (auto name (+ p 71 (* i 34)))
        (filter-write name (rt-name-size name 12)))
      (musttail bk-list (bk-next db files) ctl))))
(type bk-save (-> (i64 i64 Archive) (<?> i64)))
(fn bk-save (flags start plan)
  (match plan
    ((ArchivePlan ctl data last count)
      (cond ((= count 0) (say bk-no-files) (<+> 1))
            ((and (not (& flags 4)) (not (bk-key (addr bk-warning) 0))) (<+> 3))
            ((not (bk-write (& flags 4) ctl data)) (<-> (addr bk-dest)))
            (t (fat-choose 1)
               (dotimes (i count)
                 (auto e (rd32 (+ 0x28c0000 (* i 4))))
                 (wr (+ e 11) (bk-stored (fat-attr e))))
               (filter-error 0 (addr bk-begin) 1) (say bk-title)
               (bk-list start ctl) (<+> 0))))))
(type bk-gather (-> (i64 Archive) (<?> i64)))
(fn bk-gather (flags plan)
  (declare (noinline))
  (block done
    (unless (bk-volume 1) (return done (<-> (addr bk-dest))))
    (auto dir (mask-directory 0x9f1000 0x9f1200))
    (when (< dir 0) (say bk-no-files) (return done (<+> 1)))
    (auto path (fat-ascend dir 0x9f12ff 0))
    (when (and dir (= path 0)) (return done (<-> (addr bk-dest))))
    (walk-begin)
    (match plan
      ((ArchivePlan ctl data last count)
        (>>= (bk-walk dir (? path (- path 1) 0) flags plan)
             (partial bk-save flags ctl))))))
(type bk-run (-> (i64) (<?> i64)))
(fn bk-run (flags)
  (cond ((not (bk-key (addr bk-source) 0)) (<+> 3))
        ((and (& flags 4) (not (bk-key (addr bk-last) 0))) (<+> 3))
        ((and (& flags 4) (not (bk-volume 2))) (<-> (addr bk-wrong)))
        ((& flags 4) (>>= (bk-load (addr bk-wrong)) (partial bk-gather flags)))
        (t (bk-gather flags (bk-init)))))
