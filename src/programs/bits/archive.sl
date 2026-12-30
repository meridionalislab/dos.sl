; Copyright (c) 2026 David Lucius Severus

; backup and restore use the same disk checks, argument parser and archive reader.
; ibm and microsoft backup.com and restore.com. the dos 4.00 packed
; format is defined by cmd/backup/backup.h and cmd/restore/rtnew1.c.
(include "backup-rules.sl")

(static bk-missing-src (Str 40) "\r\nNo source drive specified\r\n")
(static bk-missing-dst (Str 40) "\r\nNo target drive specified\r\n")
(static bk-invalid (Str 40) "\r\nInvalid drive specification\r\n")
(static bk-same (Str 48) "\r\nSource and target drives are the same\r\n")

(static bk-signature (Str 16) "BACKUP  ")
(static bk-label (Str 16) "BACKUP  001")
(static bk-control (Str 24) "B:\\CONTROL.001")
(static bk-payload (Str 24) "B:\\BACKUP.001")

; parse before prompting. source filespec and target drive trade places
; on restore. bit 4 distinguishes the two command lines.
(type bk-parse (-> (i64 i64 i64) (<?> i64)))
(fn bk-parse (p count flags)
  (? (= (rd p) 0)
    (case count (0 (<-> (addr bk-missing-src))) (1 (<-> (addr bk-missing-dst)))
      (otherwise (<+> flags)))
    (let* ((end (filename-end p)) (switch (and (>= count 2) (= (rd p) 47)))
           (bit (? (= (- end p) 2) (bk-option (& flags 16) (fold-case (rd (+ p 1)))) 0)))
      (cond ((and switch (or (= bit 0) (& flags bit)))
             (filename-report (addr file-switch) p end) (<-> 0))
            ((and (= count 2) (not switch)) (filename-report (addr file-extra) p end) (<-> 0))
            ((> (- end p) 127) (filename-report (addr file-format) p end) (<-> 0))
            (t (unless switch
                 (filename-copy p (? count 0x9f1100 0x9f1000) (- end p)))
               (musttail bk-parse (parser-skip (filename-next end 1))
                 (? switch count (+ count 1)) (? switch (| flags bit) flags)))))))

(type bk-drives (-> (i64) (<?> i64)))
(fn bk-drives (flags)
  (let* ((restore (& flags 16)) (a (? restore 0x9f1100 0x9f1000))
         (b (? restore 0x9f1000 0x9f1100)))
    (cond ((not (drive-only b))
           (filename-report (addr file-format) b (+ b (length-of b))) (<-> 0))
          ((and (drive-of a) (= (drive-of a) (drive-of b))) (<-> (addr bk-same)))
          ((or (/= (drive-of b) 2) (/= (drive-of a) 1) (not (physical-drive 2))
               joined (>= stdout-file 0x2000000)
               (/= (mapped-drive 1) 1) (/= (mapped-drive 2) 2))
           (<-> (addr bk-invalid)))
          (t (<+> flags)))))

(fn bk-key ((msg i64) (echo i64)) -> i64
  (filter-error 0 msg 1)
  (auto c (dos-get 0 1))
  (when (and echo (>= c 0)) (emit-char c))
  (and (>= c 0) (/= c 3)))

; the staging window contains the control stream at 40 mib, a list of
; source entries at 40.75 mib and the data stream from 41 to 44 mib.
; a disjoint 4 mib snapshot lets failures roll back every affected fat
; and directory byte before any write is submitted to the controller.
(deftype Archive () (sum (ArchivePlan i64 i64 i64 i64)))
(fn bk-count ((plan Archive)) -> i64
  (match plan ((ArchivePlan ctl data last count) count)))

; TODO: prompt for the next disk and verify both sequence numbers
; before joining file parts. only a complete .001 set is accepted here.

; a short name can fill all 12 bytes without a trailing nul.
(fn rt-name-size ((p i64) (max i64)) -> i64
  (do ((i 0 (+ i 1))) ((or (= i max) (= (rd (+ p i)) 0)) i)))
(fn rt-path-ok ((p i64) (size i64)) -> i64
  (block done
    (when (= size 0) (return done 1))
    (do ((i 0 (+ i 1)) (start 0 (? (= c 92) (+ i 1) start)))
        ((= i size) (>= (fat-component 0 p start (- i start)) 0))
      (auto c (rd (+ p i)))
      (when (or (= c 47) (and (= c 92) (< (fat-component 0 p start (- i start)) 0)))
        (return done 0)))))
(fn rt-check ((ctl i64) (data i64) (db i64) (offset i64)) -> i64
  (declare (noinline))
  (block done
    (unless (bk-bound db 70 ctl) (return done 0))
    (auto p (+ 0x2800000 db))
    (auto files (rd16 (+ p 64)))
    (auto end (bk-next db files))
    (auto width (rt-name-size (+ p 1) 63))
    (when (or (/= (rd p) 70) (>= width 63) (not (rt-path-ok (+ p 1) width))
              (not (bk-link end (rd32 (+ p 66)) ctl)))
      (return done 0))
    (auto next
      (do ((i 0 (+ i 1)) (cursor offset (+ cursor bytes)))
          ((= i files) cursor)
        (auto h (+ p 70 (* i 34)))
        (auto bytes (rd32 (+ h 24)))
        (auto n (rt-name-size (+ h 1) 12))
        (unless (and (= (rd h) 34) (>= (fat-component 0 (+ h 1) 0 n) 0)
                     (= (& (rd16 (+ h 28)) 0xffd8) 0)
                     (bk-part (rd (+ h 13)) (rd16 (+ h 18)) (rd32 (+ h 14)) bytes)
                     (= (rd32 (+ h 20)) cursor) (bk-bound cursor bytes data))
          (return done 0))
        (dotimes (j n) (when (fat-separator (rd (+ h 1 j))) (return done 0)))))
    (? (= end ctl) (? (= next data) db 0) (musttail rt-check ctl data end next))))

(type bk-load (-> (i64) (<?> Archive)))
(fn bk-load (msg)
  (declare (noinline))
  (block done
    (auto control (fat-lookup (addr bk-control)))
    (auto payload (fat-lookup (addr bk-payload)))
    (unless (and control payload) (return done (<-> msg)))
    (auto ctl (fat-length control))
    (auto data (fat-length payload))
    (unless (and (>= ctl 209) (<= ctl 0xc0000) (<= data 0x300000)
                 (= (fat-read control 0 0x2800000 ctl) ctl)
                 (= (fat-read payload 0 0x2900000 data) data)
                 (= (rd 0x2800000) 139) (dc-same 0x2800001 (addr bk-signature) 8)
                 (= (rd 0x2800009) 1) (= (rd 0x280008a) 255))
      (return done (<-> msg)))
    (auto last (rt-check ctl data 139 0))
    (? last (<+> (variant ArchivePlan ctl data last 0)) (<-> msg))))

; reject shared owners, dangling root links and mismatched replicas
; before touching either the destination files or their fat entries.
(fn bk-volume ((id i64)) -> i64
  (fat-choose id)
  (and (= sector-bytes 512) (<= fat-limit 8192) (dc-source-fat (dc-base id))
       (match (rec-index) ((<-> msg) 0) ((<+> n) (rec-owners)))))

(fn backup-command ((tail i64) (restore i64)) -> i64
  (declare (noinline))
  (handle-init)
  (auto parsed (>>= (bk-parse (parser-skip tail) 0 restore) bk-drives))
  (auto result (? restore (>>= parsed rt-run) (>>= parsed bk-run)))
  (fat-choose 1)
  (match result
    ((<-> msg) (progn (when msg (filter-error 0 msg 1)) 4))
    ((<+> level) level)))
