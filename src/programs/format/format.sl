; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft us format. construct a new fat12 image separately
; from the mounted disks. the guest sees the replacement only on success.
(static key-format (Str 8) "FORMAT")
(static fmt-ask (Str 40) "Insert new diskette for drive ")
(static fmt-ready (Str 40) ":\r\n\rand press ENTER when ready...")
(static fmt-percent (Str 32) " percent of disk formatted")
(static fmt-complete (Str 24) "\rFormat complete")
(static fmt-more (Str 32) "\r\n\rFormat another (Y/N)?")
(static fmt-system (Str 32) " bytes used by system\r\n")
(static fmt-free (Str 48) " allocation units available on disk\r\n\r\n")
(static fmt-options-bad (Str 32) "\rParameters not compatible\r\n")
(static fmt-pair (Str 48) "\rMust enter both /T and /N parameters\r\n")
(static fmt-device (Str 48) "\rParameters not supported by drive\r\n")
(static fmt-unsupported (Str 40) "\rParameters not supported\r\n")
(static fmt-failed (Str 40) "\rError writing FAT           \r\n")
(static fmt-stop (Str 24) "\rFormat terminated")
(static fmt-cancel (Str 24) "\rFormat Broken\r\n")
(fn fmt-progress () -> i64
  (dotimes (i 101)
    (emit-char 13) (decimal i 3 32) (say fmt-percent) (fill-spaces 40) (emit-char 13))
  (say fmt-complete) (fill-spaces 53) (crlf))

(fn fmt-report ((kb i64) (used i64)) -> i64
  (let* ((unit (* 512 (fmt-span kb))) (total (fmt-units kb)) (free (- total used)))
    (crlf) (crlf) (decimal (* total unit) 10 32) (say disk-total)
    (when used (decimal (* used unit) 10 32) (say fmt-system))
    (decimal (* free unit) 10 32) (say disk-available)
    (decimal unit 10 32) (say disk-unit-size)
    (decimal free 10 32) (say fmt-free)
    (write-str (+ (addr serial-title) 1))
    (hex-word (rd16 0xc00029)) (emit-char 45) (hex-word (rd16 0xc00027)) (crlf)))

; an empty label is legal. a failed or interrupted input never publishes
; an image, even if the transfer of the system files already succeeded.
(fn fmt-request () -> i64
  (crlf) (say label-prompt)
  (do ((i 0 (edit-byte 0x9e7300 127 i c)) (c (dos-get 0 1) (dos-get 0 1)))
      ((or (< c 0) (= c 3) (= c 13))
        (? (/= c 13) -1
          (progn
            (emit-char 13) (wr (+ 0x9e7300 i) 0)
            (let ((n (label-parse (skip-space 0x9e7300))))
              (? (< n 0) (progn (say label-bad) (musttail fmt-request)) n)))))))

(type fmt-label (-> (i64 i64) (<?> i64)))
(fn fmt-label (entry width)
  (let ((n (? (> width 0) width (fmt-request))))
    (cond ((< n 0) (<-> (addr fmt-cancel)))
          ((= n 0) (<+> 0))
          (t (fcb-store-name entry (addr label-name))
             (fat-stamp entry 0 0) (wr (+ entry 11) 40)
             (copy-bytes 0xc0002b (addr label-name) 11) (<+> n)))))

(type fmt-commit (-> (i64 i64 i64 i64) (<?> i64)))
(fn fmt-commit (base kb used width)
  (let ((stride (* 512 (fmt-stride kb))))
    (copy-bytes (+ 0xc00200 stride) 0xc00200 stride)
    (wr32 0xc00027 (fmt-serial (date-parts today) (clock-cx ticks) (clock-dx ticks)))
    (copy-bytes base 0xc00000 (* kb 1024))
    (? (= base (fat-base)) (fat-forget-paths) (fat-reload-secondary))
    (? (< (? (= base (fat-base)) (disk-commit) (secondary-commit)) 0)
      (<-> (addr fmt-failed))
      (progn (fmt-report kb used) (<+> width)))))

(type fmt-build (-> (i64 i64 i64 i64) (<?> i64)))
(fn fmt-build (base kb flags width)
  (declare (noinline))
  (refresh-clock)
  (copy-bytes 0xc00000 base (* kb 1024))
  (let* ((root (fmt-bpb kb)) (reserve (& flags 2))
         (files (cond (reserve 2) ((& flags 1) 3) (t 0)))
         (used (? files (fmt-install kb reserve 0 root 0) (the (<?> i64) (<+> 0)))))
    (>>= used (lambda (n)
      (fmt-progress)
      (when (& flags 1) (say sys-ok))
      (>>= (fmt-label (+ root (* 32 files)) width) (partial fmt-commit base kb n))))))

(fn fmt-again () -> i64
  (say fmt-more)
  (let ((key (dos-get 0 1)))
    (cond ((or (< key 0) (= key 3)) 0)
          (t (emit-char key) (emit-char 13)
             (let ((answer (label-answer (fold-case key))))
               (? (< answer 0) (musttail fmt-again) answer))))))

(fn fmt-abort ((msg i64)) -> i64
  (write-str msg) (say fmt-stop) (fill-spaces 51) (crlf) 4)

(fn fmt-run ((id i64) (kb i64) (flags i64) (width i64)) -> i64
  (say fmt-ask) (emit-char (+ 64 id)) (say fmt-ready)
  (let ((key (do ((c (dos-get 0 1) (dos-get 0 1))) ((or (< c 0) (= c 3) (= c 13)) c))))
    (cond ((/= key 13) (say fmt-cancel) 3)
          ; format.asm status_for_format reports no rom support for
          ; explicit high-density track geometry on the reference pc.
          ((& flags 64) (emit-char 13) (crlf) (crlf) (say fmt-unsupported) 4)
          (t (emit-char 13) (crlf) (crlf)
             (match (fmt-build (dc-base id) kb flags width)
               ((<-> msg) (fmt-abort msg))
               ((<+> n)
                (let ((input-drive (? (>= stdin-file 0x2000000) 2 1)))
                  (? (and (not (and stdin-file (= id input-drive))) (fmt-again))
                    (musttail fmt-run id kb flags width) 0))))))))

; a is mounted while the shell runs. only replace it when the new bpb
; describes the identical fat layout. never retain a pending output entry.
(fn fmt-compatible ((base i64) (kb i64)) -> i64
  (? (/= base (fat-base)) (< stdout-file 0x2000000)
    (progn (fmt-bpb kb)
      (and (= stdout-file 0) (dc-same (+ base 11) 0xc0000b 17)))))

(fn fmt-check ((id i64) (flags i64) (size i64) (tracks i64) (sectors i64)) -> i64
  (declare (noinline))
  (let* ((base (dc-base id)) (count (dc-count base)) (kb (fmt-size (/ count 2)))
         (invalid (fmt-options flags size tracks sectors)))
    (cond ((= id 0) (filename-report (addr file-required) 0 0) 0)
          ((or (= id joined) (/= (mapped-drive id) id) (rd (subst-row id))) (fmt-abort (addr fmt-alias)))
          ((or (> id 2) (= count 0)) (filter-error 0 (addr invalid-drive) 1) 0)
          ((= invalid 1) (fmt-abort (addr fmt-options-bad)))
          ((= invalid 2) (fmt-abort (addr fmt-pair)))
          ((or (and (& flags 16) (& flags 32)) (and (& flags 28) tracks)
               (and (= kb 1440) size (/= size 720) (/= size 1440)))
           (fmt-abort (addr fmt-options-bad)))
          ((and (= kb 1440) (& flags 28)) (fmt-abort (addr fmt-device)))
          ((and (= kb 1440) (or size tracks))
           (handle-init) (fmt-run id kb (| flags 64) 0))
          ((or (= kb 0) (/= count (* 2 kb)) (not (fmt-agree kb size))
               (not (fmt-agree (fmt-tracks kb) tracks)) (not (fmt-agree (fmt-width kb) sectors))
               (and (& flags 4) (/= (fmt-sides kb) 1)) (and (& flags 8) (/= kb 360))
               (& flags 16) (/= (rd16 0x9efffe) 0xaa55)
               (and (& flags 2) (/= (rd16 0x9efd00) 0x1f0e))
               (not (fmt-compatible base kb))) (fmt-abort (addr fmt-unsupported)))
          (t (handle-init) (fmt-run id kb flags (? (rd 0x9e7000) (label-parse 0x9e7000) 0))))))

; /f accepts explicit k, kb, m and mb suffixes as in forparse.inc.
(fn fmt-kb ((p i64) (end i64)) -> i64
  (let* ((big (and (> (- end p) 2) (= (rd16 p) 0x2e31)))
         (b (? (= (fold-case (rd (- end 1))) 66) 1 0))
         (unit (= (fold-case (rd (- end 1 b))) (? big 77 75)))
         (last (- end b (? unit 1 0))))
    (cond ((and b (not unit)) 0)
          (big (cond ((and (= (- last p) 3) (= (rd (+ p 2)) 50)) 1200)
                     ((and (= (- last p) 4) (= (rd16 (+ p 2)) 0x3434)) 1440)
                     (t 0)))
          (t (fmt-size (? (> last p) (chcp-number p last 0) 0))))))

(type fmt-value (-> (i64 i64 i64) (<?> i64)))
(fn fmt-value (p end key)
  (cond ((and (= key 86) (= end (+ p 2))) (pure 0))
        ((= end (+ p 2)) (<-> (addr file-required)))
        ((/= (rd (+ p 2)) 58) (<-> (addr file-switch)))
        ((= end (+ p 3)) (<-> (addr file-format)))
        ((= key 86) (filename-copy (+ p 3) 0x9e7000 (- end (+ p 3))) (pure 0))
        ((= key 70) (let ((n (fmt-kb (+ p 3) end)))
                      (? n (pure n) (<-> (addr file-value)))))
        (t (let ((n (chcp-number (+ p 3) end 0)))
             (cond ((< n 0) (<-> (addr file-format)))
                   ((or (= n 0) (> n 65535)) (<-> (addr chcp-outside)))
                   (t (<+> n)))))))

; low bits represent /s /b /1 /4 /8 /v. keep numeric options separate.
(fn fmt-parse ((raw i64) (id i64) (flags i64) (kb i64) (tracks i64) (sectors i64)) -> i64
  (let ((p (parser-skip raw)))
    (? (= (rd p) 0) (fmt-check id flags kb tracks sectors)
      (let* ((end (filename-end p)) (next (filename-next end 0))
             (key (fold-case (rd (+ p 1))))
             (bit (case key (83 1) (66 2) (49 4) (52 8) (56 16) (86 32) (otherwise 0))))
        (cond ((/= (rd p) 47)
               (cond (id (filename-report (addr file-extra) raw end))
                     ((or (/= end (+ p 2)) (= (drive-of p) 0))
                      (filename-report (addr file-format) raw end))
                     (t (musttail fmt-parse next (drive-of p) flags kb tracks sectors))))
              ((or (& flags bit) (and (= key 70) kb) (and (= key 84) tracks)
                   (and (= key 78) sectors) (not (or bit (= key 70) (= key 84) (= key 78))))
               (filename-report (addr file-switch) raw end))
              ((and bit (/= bit 32))
               (? (= end (+ p 2)) (musttail fmt-parse next id (| flags bit) kb tracks sectors)
                 (filename-report (? (= (rd (+ p 2)) 58) (addr file-format) (addr file-switch)) raw end)))
              (t (match (fmt-value p end key)
                   ((<-> msg) (filename-report msg raw end))
                   ((<+> n) (musttail fmt-parse next id (| flags bit)
                               (? (= key 70) n kb) (? (= key 84) n tracks)
                               (? (= key 78) n sectors))))))))))
(fn format-command ((tail i64)) -> i64
  (declare (noinline))
  (fat-choose 1) (wr 0x9e7000 0) (fmt-parse tail 0 0 0 0 0))
