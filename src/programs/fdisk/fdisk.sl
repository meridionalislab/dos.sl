; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft us dos 4.00 main.c, fdparse.c, makepart.c and diskout.c.
(include "fdisk-rules.sl")
(static key-fdisk (Str 8) "FDISK")
(static fd-absent (Str 32) "No fixed disks present.\r\n")
(static fd-range-text (Str 40) "Parameter value not in allowed range - ")
(static fd-read-error (Str 32) "Error reading fixed disk.\r\n")
(static fd-write-error (Str 32) "Error writing fixed disk.\r\n")
(static fd-banner (Str 176) "\r\n                              MS-DOS Version 4.00\r\n                            Fixed Disk Setup Program\r\n                        (C)Copyright Microsoft Corp. 1983, 1988\r\n")
(static fd-menu (Str 128) "\r\n                                 FDISK Options\r\n\r\n    Current fixed disk drive: 1\r\n\r\n    Choose one of the following:\r\n")
(static fd-options (Str 176) "\r\n    1. Create DOS Partition or Logical DOS Drive\r\n    2. Set active partition\r\n    3. Delete DOS Partition or Logical DOS Drive\r\n    4. Display partition information\r\n")
(static fd-exit (Str 56) "\r\n    Press Esc to exit FDISK\r\n    Enter choice: [1] ")
(static fd-create (Str 136) "\r\n                    Create DOS Partition or Logical DOS Drive\r\n\r\n    Current fixed disk drive: 1\r\n    Choose one of the following:\r\n")
(static fd-choices (Str 144) "\r\n    1. Create Primary DOS Partition\r\n    2. Create Extended DOS Partition\r\n    3. Create Logical DOS Drive(s) in the Extended DOS Partition\r\n")
(static fd-back (Str 48) "\r\n    Press Esc to return to FDISK Options\r\n")
(static fd-choice (Str 24) "    Enter choice: [1] ")
(static fd-maximum (Str 152) "    Do you wish to use the maximum available size for a Primary DOS Partition\r\n    and make the partition active (Y/N).....................? [Y] ")
(static fd-size-text (Str 40) "    Enter partition size in Mbytes: [")
(static fd-close (Str 8) "] ")
(static fd-information (Str 96) "\r\n                          Display Partition Information\r\n\r\n    Current fixed disk drive: 1\r\n")
(static fd-none (Str 32) "    No partitions defined\r\n")
(static fd-title (Str 80) "    Partition Status   Type    Size in Mbytes   Percentage of Disk Used\r\n")
(static fd-primary-text (Str 40) "     C: 1        A    PRI DOS       ")
(static fd-inactive (Str 40) "     C: 1             PRI DOS       ")
(static fd-extended-text (Str 40) "        2             EXT DOS       ")
(static fd-logical-text (Str 40) "                      LOG DOS       ")
(static fd-percent-text (Str 16) "        ")
(static fd-total (Str 32) "    Total disk space is ")
(static fd-bytes (Str 40) " Mbytes (1 Mbyte = 1048576 bytes)\r\n")
(static fd-active (Str 80) "    Enter the number of the partition you want to make active...........: [1] ")
(static fd-made-active (Str 32) "    Partition 1 made active\r\n")
(static fd-already-active (Str 72) "    The only startable partition on Drive 1 is already set active.\r\n")
(static fd-no-active (Str 40) "    No partitions to make active.\r\n")
(static fd-delete (Str 200) "\r\n    Delete DOS Partition or Logical DOS Drive\r\n    1.  Delete Primary DOS Partition\r\n    2.  Delete Extended DOS Partition\r\n    3.  Delete Logical DOS Drive(s) in the Extended DOS Partition\r\n")
(static fd-warning-pri (Str 72) "    WARNING! Data in the deleted Primary DOS Partition will be lost.\r\n")
(static fd-warning-ext (Str 72) "    WARNING! Data in the deleted Extended DOS Partition will be lost.\r\n")
(static fd-warning-log (Str 72) "    WARNING! Data in a deleted Logical DOS Drive will be lost.\r\n")
(static fd-continue-text (Str 64) "    Do you wish to continue (Y/N).................? [N] ")
(static fd-no-primary (Str 48) "    No Primary DOS Partition to delete.\r\n")
(static fd-no-extended (Str 48) "    No Extended DOS Partition to delete.\r\n")
(static fd-no-logical (Str 32) "    No logical drives defined\r\n")
(static fd-has-extended (Str 96) "    Cannot delete Primary DOS Partition on drive 1 when an Extended DOS Partition exists.\r\n")
(static fd-has-logical (Str 72) "    Cannot delete Extended DOS Partition while logical drives exist.\r\n")
(static fd-deleted-pri (Str 40) "    Primary DOS Partition deleted\r\n")
(static fd-deleted-ext (Str 40) "    Extended DOS Partition deleted\r\n")
(static fd-deleted-log (Str 24) "    Drive deleted\r\n")
(static fd-created-pri (Str 40) "    Primary DOS Partition created\r\n")
(static fd-created-ext (Str 40) "    Extended DOS Partition created\r\n")
(static fd-created-log (Str 64) "    Logical DOS Drive created, drive letters changed or added\r\n")
(static fd-duplicate-pri (Str 48) "    Primary DOS Partition already exists.\r\n")
(static fd-duplicate-ext (Str 48) "    Extended DOS Partition already exists.\r\n")
(static fd-no-space (Str 48) "    No space to create a DOS partition.\r\n")
(static fd-need-primary (Str 88) "    Cannot create Extended DOS Partition without Primary DOS Partition on disk 1.\r\n")
(static fd-which (Str 72) "    What drive do you want to delete...............................? [")

; the drive is positional. dos permits the three size fields in any
; order and keeps the last occurrence. the first parser error wins.
(deftype Fdisk () (sum (FdOptions i64 i64 i64 i64 i64)))
(type fd-number (-> (i64 i64 i64) (<?> i64)))
(fn fd-number (p end limit)
  (let ((n (chcp-number p end 0)))
    (cond ((or (>= p end) (< n 0)) (<-> (addr file-format)))
          ((or (= n 0) (> n limit)) (<-> (addr fd-range-text)))
          (t (<+> n)))))
(type fd-use (-> (Fdisk i64 i64) Fdisk))
(fn fd-use (options field n)
  (match options
    ((FdOptions disk pri ext log quiet)
      (variant FdOptions (? (= field 0) n disk) (? (= field 1) n pri)
        (? (= field 2) n ext) (? (= field 3) n log) (? (= field 4) 1 quiet)))))
(type fd-token (-> (i64 i64 Fdisk) (<?> Fdisk)))
(fn fd-token (p end options)
  (match options
    ((FdOptions disk pri ext log quiet)
      (let* ((n (- end p)) (key (? (>= n 4) (& (rd32 p) 0xdfdfdfff) 0))
             (field (case key (0x4952502f 1) (0x5458452f 2) (0x474f4c2f 3) (otherwise 0))))
        (cond ((/= (rd p) 47)
               (? disk (<-> (addr file-extra))
                 (<$> (partial fd-use options 0) (fd-number p end 2))))
              ((and (= n 2) (= (fold-case (rd (+ p 1))) 81)) (<+> (fd-use options 4 1)))
              ((or (= field 0) (and (> n 4) (/= (rd (+ p 4)) 58))) (<-> (addr file-switch)))
              ((= n 4) (<-> (addr file-required)))
              (t (<$> (partial fd-use options field) (fd-number (+ p 5) end 4000))))))))
; pass the scalar option fields around the loop. each token may
; construct a fresh options value in the caller's activation record.
(type fd-parse (-> (i64 i64 i64 i64 i64 i64) (<?> Fdisk)))
(fn fd-parse (raw disk pri ext log quiet)
  (let ((p (parser-skip raw)) (options (variant FdOptions disk pri ext log quiet)))
    (? (= (rd p) 0) (<+> options)
      (let ((end (filename-end p)))
        (match (fd-token p end options)
          ((<+> next) (match next
            ((FdOptions d a b c q) (musttail fd-parse (filename-next end 0) d a b c q))))
          ((<-> msg) (filename-report msg raw end) (<-> quiet)))))))

; sector buffers at 56 mib hold the mbr in slot zero, up to 23 ebrs
; and independent slots for new boot sectors. no filesystem is mounted.
(fn fd-buffer ((slot i64)) -> i64 (+ 0x3800000 (* slot 512)))
(fn fd-table ((slot i64)) -> i64 (+ (fd-buffer slot) 446))
(fn fd-stop ((p i64)) -> i64
  (? (= (rd (+ p 4)) 0) 0 (+ 1 (fd-position (rd (+ p 7)) (rd (+ p 6))))))
(fn fd-primary () -> i64 (fd-stop (fd-table 0)))
(fn fd-extended () -> i64 (fd-stop (+ (fd-table 0) 16)))
(fn fd-log-start ((count i64)) -> i64
  (? count (fd-stop (fd-table count)) (fd-primary)))
(fn fd-empty-sector ((p i64)) -> i64
  (or (bytes-equal-value p 512 0) (bytes-equal-value p 512 246)))

; the mbr uses absolute offsets. each logical volume is relative to
; its own ebr. its forward link is relative to the extended partition.
(fn fd-record ((p i64) (start i64) (stop i64) (head i64) (id i64) (offset i64)) -> i64
  (wr p 0) (wr (+ p 1) head) (wr (+ p 2) (fd-sector start 1)) (wr (+ p 3) start)
  (wr (+ p 4) id) (wr (+ p 5) 15) (wr (+ p 6) (fd-sector (- stop 1) 63))
  (wr (+ p 7) (- stop 1)) (wr32 (+ p 8) offset)
  (wr32 (+ p 12) (- (fd-lba stop 0) (fd-lba start head))))
(fn fd-agrees ((p i64) (start i64) (stop i64) (head i64) (id i64) (offset i64)) -> i64
  (auto expected (fd-buffer 31))
  (fd-record expected start stop head id offset)
  (dc-same (+ p 1) (+ expected 1) 15))

; a link must start exactly after the preceding drive and lead to a
; matching record. this rejects cycles, overlaps and truncated chains.
(fn fd-chain ((slot i64) (base i64) (start i64) (limit i64) (expected i64)) -> i64
  (block done
    (unless (and (<= slot 23) (< start limit) (fixed-io 1 (fd-lba start 0) slot))
      (return done -1))
    (auto p (fd-table slot))
    (when (and (= slot 1) (fd-empty-sector (fd-buffer slot))) (return done 0))
    (auto stop (fd-stop p))
    (unless (and (= (rd16 (+ p 64)) 0xaa55) (= (rd p) 0) (fd-kind (rd (+ p 4)))
                 (fd-extent start stop limit) (or (= expected 0) (= stop expected))
                 (fd-agrees p start stop 1 (rd (+ p 4)) 63) (bytes-equal-value (+ p 32) 32 0))
      (return done -1))
    (? (bytes-equal-value (+ p 16) 16 0) slot
      (let* ((link (+ p 16)) (next (fd-stop link)))
        (? (and (= (rd link) 0) (fd-extent stop next limit)
                 (fd-agrees link stop next 0 5 (fd-lba (- stop base) 0)))
          (musttail fd-chain (+ slot 1) base stop limit next) -1)))))

; refuse unsupported layouts and foreign data in unsigned sectors.
; all-zero unused entries must follow the supported dos partitions.
(fn fd-open ((limit i64)) -> i64
  (declare (noinline))
  (block done
    (unless (fixed-io 1 0 0) (return done -1))
    (auto mbr (fd-buffer 0))
    (auto p (fd-table 0))
    (when (bytes-equal-value mbr 512 0) (return done 0))
    (unless (= (rd16 (+ p 64)) 0xaa55) (return done -1))
    (when (bytes-equal-value p 64 0) (return done 0))
    (auto last (fd-primary))
    (unless (and (or (= (rd p) 0) (= (rd p) 128)) (fd-kind (rd (+ p 4)))
                 (fd-extent 0 last limit) (fd-agrees p 0 last 1 (rd (+ p 4)) 63)
                 (bytes-equal-value (+ p 32) 32 0))
      (return done -1))
    (when (bytes-equal-value (+ p 16) 16 0) (return done 0))
    (auto stop (fd-extended))
    (? (and (= (rd (+ p 16)) 0) (fd-extent last stop limit)
             (fd-agrees (+ p 16) last stop 0 5 (fd-lba last 0)))
      (fd-chain 1 last last stop 0) -1)))

; check every new boot sector before publishing anything. the original
; int13.c writes whole tracks from a one-sector buffer. store the f6
; marker in the new boot sector only. never copy adjacent memory.
(fn fd-free-boot ((lba i64)) -> i64
  (and (fixed-io 1 lba 30) (fd-empty-sector (fd-buffer 30))))
(fn fd-submit ((lba i64) (slot i64)) -> i64
  (and (fixed-io 2 lba slot) (fixed-io 3 0 0)))
(fn fd-link ((n i64) (base i64) (start i64) (stop i64)) -> i64
  (auto slot (+ n 1))
  (auto p (fd-table slot))
  (zero-bytes (fd-buffer slot) 512)
  (fd-record p start stop 1 6 63)
  (wr16 (+ p 64) 0xaa55)
  (and (fd-submit (fd-lba start 0) slot)
    (or (= n 0)
      (progn
        (fd-record (+ (fd-table n) 16) start stop 0 5 (fd-lba (- start base) 0))
        (fd-submit (fd-lba (fd-log-start (- n 1)) 0) n)))))

; first construct the complete requested geometry. commit the new
; volume markers and ebrs before publishing their parent table.
(fn fd-create-set ((limit i64) (n i64) (pri i64) (ext i64) (log i64) (active i64)) -> i64
  (declare (noinline))
  (block done
    (auto old (fd-primary))
    (auto prior (fd-extended))
    (auto p (? old old (fd-size pri limit)))
    (auto e (? prior prior (? (and p ext (< p limit)) (+ p (fd-size ext (- limit p))) 0)))
    (auto start (? n (fd-log-start n) p))
    (auto stop (+ start (fd-size log (- e start))))
    (auto first (> p old))
    (auto more (> e prior))
    (auto volume (> stop start))
    (auto record (fd-table 0))
    (when (or (and volume (>= n 23))
              (and first (or (not (fd-free-boot 63))
                             (and (/= (rd16 (+ record 64)) 0xaa55) (/= (rd16 0x9efc00) 0x33fa))))
              (and more (not (fd-free-boot (fd-lba p 0))))
              (and volume (or (not (fd-free-boot (fd-lba start 0)))
                              (not (fd-free-boot (fd-lba start 1))))))
      (return done 0))
    (dotimes (i 512) (wr (+ (fd-buffer 29) i) 246))
    (when first
      (unless (= (rd16 (+ record 64)) 0xaa55)
        (copy-bytes (fd-buffer 0) 0x9efc00 218)
        (wr16 (+ record 64) 0xaa55))
      (fd-record record 0 p 1 6 63) (wr record active)
      (unless (fd-submit 63 29) (return done 0)))
    (when more
      (fd-record (+ record 16) p e 0 5 (fd-lba p 0))
      (when (and (not volume) (not (fd-submit (fd-lba p 0) 29))) (return done 0)))
    (when volume
      (unless (and (fd-submit (fd-lba start 1) 29) (fd-link n p start stop))
        (return done 0)))
    (or (not (or first more)) (fd-submit 0 0))))

; text menus use the existing dos keyboard and stream services.
; esc and end of input always abandon the pending selection.
(fn fd-input ((answer i64) (n i64) (letters i64)) -> i64
  (auto c (dos-get 0 1))
  (cond ((or (< c 0) (= c 27) (= c 3)) (crlf) -1)
        ((= c 13) (crlf) (? (< n 0) answer n))
        ((and letters (>= (fold-case c) 65) (<= (fold-case c) 90))
         (emit-char (fold-case c)) (musttail fd-input answer (fold-case c) letters))
        ((and (not letters) (>= c 48) (<= c 57) (< n 1000))
         (emit-char c) (musttail fd-input answer (+ (? (< n 0) 0 (* n 10)) (- c 48)) letters))
        ((= c 8) (musttail fd-input answer -1 letters))
        (t (musttail fd-input answer n letters))))
(fn fd-amount ((space i64)) -> i64
  (auto default (fd-mbytes space))
  (say fd-size-text) (decimal default 1 32) (say fd-close)
  (auto n (fd-input default -1 0))
  (? (and (> n 0) (<= n default)) n 0))
(fn fd-show-row ((name i64) (size i64) (total i64)) -> i64
  (write-str name) (decimal (fd-mbytes size) 3 32)
  (say fd-percent-text) (decimal (fd-percent size total) 3 32) (emit-char 37) (crlf))
(fn fd-info ((limit i64) (n i64)) -> i64
  (say fd-information)
  (auto pri (fd-primary))
  (auto ext (fd-extended))
  (? pri
    (progn
      (say fd-title)
      (fd-show-row (? (rd (fd-table 0)) (addr fd-primary-text) (addr fd-inactive)) pri limit)
      (when ext
        (fd-show-row (addr fd-extended-text) (- ext pri) limit)
        (dotimes (i n)
          (fd-show-row (addr fd-logical-text) (- (fd-log-start (+ i 1)) (fd-log-start i)) (- ext pri))))
      (say fd-total) (decimal (fd-mbytes limit) 4 32) (say fd-bytes))
    (say fd-none))
  (say fd-back) (dos-get 0 1))
(fn fd-enable () -> i64
  (cond ((= (fd-primary) 0) (addr fd-no-active))
        ((rd (fd-table 0)) (addr fd-already-active))
        (t (say fd-active)
           (? (/= (fd-input 1 -1 0) 1) 0
             (progn (wr (fd-table 0) 128)
               (? (fd-submit 0 0) (addr fd-made-active) (addr fd-write-error)))))))

(fn fd-make ((limit i64) (n i64) (kind i64)) -> i64
  (declare (noinline))
  (block done
    (auto p (fd-primary))
    (auto e (fd-extended))
    (auto space (case kind (1 limit) (2 (- limit p)) (otherwise (- e (fd-log-start n)))))
    (cond ((or (< kind 1) (> kind 3)) (return done 0))
          ((and (= kind 1) p) (return done (addr fd-duplicate-pri)))
          ((and (= kind 2) e) (return done (addr fd-duplicate-ext)))
          ((and (= kind 2) (= p 0)) (return done (addr fd-need-primary)))
          ((or (<= space 0) (and (= kind 3) (>= n 23))) (return done (addr fd-no-space))))
    (auto choice (? (= kind 1) (progn (say fd-maximum) (fd-input 89 -1 1)) 78))
    (unless (or (= choice 78) (= choice 89)) (return done 0))
    (auto amount (? (= choice 89) 4000 (fd-amount space)))
    (unless amount (return done 0))
    (? (fd-create-set limit n (? (= kind 1) amount 0) (? (= kind 2) amount 0)
          (? (= kind 3) amount 0) (? (= choice 89) 128 0))
      (case kind (1 (addr fd-created-pri)) (2 (addr fd-created-ext)) (otherwise (addr fd-created-log)))
      (addr fd-write-error))))

; delete only the last unformatted volume in a checked chain. a
; bootable or formatted volume requires the full dos label dialog.
(fn fd-forget ((kind i64) (n i64)) -> i64
  (? (/= kind 3)
    (progn (zero-bytes (+ (fd-table 0) (* (- kind 1) 16)) 16) (fd-submit 0 0))
    (let ((last (fd-lba (fd-log-start (- n 1)) 0)))
      (dotimes (i 512) (wr (+ (fd-buffer 29) i) 246))
      (and (or (= n 1)
             (progn (zero-bytes (+ (fd-table (- n 1)) 16) 16)
               (fd-submit (fd-lba (fd-log-start (- n 2)) 0) (- n 1))))
           (fd-submit last 29)))))
(fn fd-remove ((n i64) (kind i64)) -> i64
  (declare (noinline))
  (block done
    (cond ((or (< kind 1) (> kind 3)) (return done 0))
          ((and (= kind 1) (= (fd-primary) 0)) (return done (addr fd-no-primary)))
          ((and (= kind 1) (fd-extended)) (return done (addr fd-has-extended)))
          ((and (= kind 2) (= (fd-extended) 0)) (return done (addr fd-no-extended)))
          ((and (= kind 2) n) (return done (addr fd-has-logical)))
          ((and (= kind 3) (= n 0)) (return done (addr fd-no-logical))))
    (write-str (case kind (1 (addr fd-warning-pri)) (2 (addr fd-warning-ext)) (otherwise (addr fd-warning-log))))
    (when (= kind 3)
      (say fd-which) (emit-char (+ 67 n)) (say fd-close)
      (unless (= (fd-input (+ 67 n) -1 1) (+ 67 n)) (return done 0)))
    (say fd-continue-text)
    (unless (= (fd-input 78 -1 1) 89) (return done 0))
    (auto start (case kind (1 63) (2 (fd-lba (fd-primary) 0)) (otherwise (fd-lba (fd-log-start (- n 1)) 1))))
    (? (and (fd-free-boot start) (fd-forget kind n))
      (case kind (1 (addr fd-deleted-pri)) (2 (addr fd-deleted-ext)) (otherwise (addr fd-deleted-log)))
      (addr fd-write-error))))
(fn fd-interactive ((limit i64) (n i64) (quiet i64)) -> i64
  (declare (noinline))
  (block done
    (when (< n 0) (filter-error 0 (addr fd-read-error) 1) (return done quiet))
    (say fd-menu) (say fd-options) (say fd-exit)
    (auto key (fd-input 1 -1 0))
    (when (< key 0) (return done (fd-level quiet (fd-primary) 0)))
    (auto msg (case key
      (1 (say fd-create) (say fd-choices) (say fd-back) (say fd-choice)
         (fd-make limit n (fd-input 1 -1 0)))
      (2 (fd-enable))
      (3 (say fd-delete) (say fd-back) (say fd-choice) (fd-remove n (fd-input 1 -1 0)))
      (4 (fd-info limit n) 0)
      (otherwise 0)))
    (when msg (write-str msg))
    (musttail fd-interactive limit (fd-open limit) quiet)))

; /q by itself still enters the options menu. with no dos primary
; partition, /q returns one even after an earlier syntax error.
(type fd-execute (-> (Fdisk) (<?> i64)))
(fn fd-execute (args)
  (declare (noinline))
  (match args
    ((FdOptions disk pri ext log quiet)
      (let* ((limit (fd-cylinders (fixed-io 0 0 0))) (changes (or pri ext log)))
        (cond ((or (and disk (not changes)) (and changes (not disk)))
               (filter-error 0 (addr invalid-parameter) 1) (<-> quiet))
              ((= limit 0) (filter-error 0 (addr fd-absent) 1) (<-> quiet))
              ((> disk 1) (filter-error 0 (addr invalid-parameter) 1) (<-> quiet))
              ((not disk) (say fd-banner) (<+> (fd-interactive limit (fd-open limit) quiet)))
              (t (let ((n (fd-open limit)))
                   (cond ((< n 0) (filter-error 0 (addr fd-read-error) 1) (<-> quiet))
                         ((not (fd-create-set limit n pri ext log 128))
                          (filter-error 0 (addr fd-write-error) 1) (<-> 1))
                         (t (<+> (fd-level quiet (fd-primary) 1)))))))))))
(fn fdisk-command ((tail i64)) -> i64
  (declare (noinline))
  (handle-init)
  (match (>>= (fd-parse tail 0 0 0 0 0) fd-execute)
    ((<-> level) level) ((<+> level) level)))
