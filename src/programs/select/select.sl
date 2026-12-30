; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft us select. sstub.asm, scn_parm.asm, caservic.asm,
; gen_coms.asm, macros7.inc and the install list in sel_file.inc.
(include "select-rules.sl")
(static key-select (Str 8) "SELECT")
(static sl-menu (Str 8) "MENU")
(static sl-com (Str 16) "SELECT.COM")
(static sl-exe (Str 16) "SELECT.EXE")
(static sl-stub (Str 104) "Insert SELECT diskette in drive A:\r\n\r\nPress Enter to continue installing DOS,\r\nor press Esc to exit.\r\n")
(static sl-boot (Str 80) "Invalid SELECT boot media\r\n\r\nInsert INSTALL diskette in drive A:, then retry")
(static sl-media (Str 80) "Invalid disk/diskette media\r\n\r\nInsert INSTALL diskette in drive A:, then retry")
(static sl-invalid (Str 136) "Invalid parameters on SELECT command line\r\n\r\nMake sure the INSTALL diskette is in drive A:,\r\nthen press Ctrl+Alt+Del to restart.")
(static sl-error (Str 48) "\x07Unable to install DOS.  Program terminated\r\n")
(static sl-dat (Str 16) "A:\\SELECT.DAT")
(static sl-hlp (Str 16) "A:\\SELECT.HLP")
(static sl-bad-dat (Str 40) "Missing or unreadable SELECT.DAT file\r\n")
(static sl-bad-hlp (Str 40) "Missing or unreadable SELECT.HLP file\r\n")
(static sl-continue (Str 40) "Enter    Esc=Cancel    F3=Exit\r\n")
(static sl-keys (Str 56) "F1=Help    F9=Keys    Enter    Esc=Cancel    F3=Exit\r\n")
(static sl-options (Str 96) "1. United States (US)   2. United Kingdom (UK)\r\n3. Germany (GR)         4. France (FR)\r\n")
(static sl-choose (Str 16) "Choice: [")
(static sl-close (Str 8) "] ")
(static sl-drive (Str 24) "B:   STARTUP diskette\r\n")
(static sl-review (Str 40) "Review Selections\r\nDOS function: ")
(static sl-country (Str 16) "    Keyboard: ")
(static sl-ask (Str 96) "WARNING! All data on diskette in drive B: will be lost.\r\nDo you wish to continue (Y/N)? [N] ")
(static sl-complete (Str 48) "Installation of MS-DOS 4.0 is complete.\r\n")
(static sl-removed (Str 48) "Remove the STARTUP diskette from drive B.\r\n")
(static sl-exit (Str 32) "F3=Exit    Enter=Continue\r\n")
(static sl-scripts (Str 24) "CONFIG  SYSAUTOEXECBAT")
(static sl-start (Str 16) "BREAK=ON\r\n")
(static sl-minimal (Str 16) "FILES=8\r\n")
(static sl-balance (Str 24) "BUFFERS=20\r\nFILES=20\r\n")
(static sl-maximum (Str 40) "BUFFERS=25,8\r\nFCBS=20,8\r\nFILES=20\r\n")
(static sl-shell (Str 56) "LASTDRIVE=E\r\nSHELL=A:\\COMMAND.COM /MSG /P /E:256\r\n")
(static sl-batch (Str 64) "@ECHO OFF\r\nSET COMSPEC=A:\\COMMAND.COM\r\nVERIFY OFF\r\nVER\r\n")
(static sl-us (Str 16) "USUKGRFR")
(static sl-cnt (Str 80) "COUNTRY=44,,COUNTRY.SYS\r\n\0COUNTRY=49,,COUNTRY.SYS\r\n\0COUNTRY=33,,COUNTRY.SYS\r\n\0")
(static sl-kbd (Str 80) "KEYB UK,,KEYBOARD.SYS\r\n\0KEYB GR,,KEYBOARD.SYS\r\n\0KEYB FR,,KEYBOARD.SYS\r\n\0")
(static sl-files (Str 248) "A:\\IO.SYS\0\0\0\0\0\0\0A:\\MSDOS.SYS\0\0\0\0A:\\COMMAND.COM\0\0A:\\KEYB.COM\0\0\0\0\0A:\\KEYBOARD.SYS\0A:\\COUNTRY.SYS\0\0A:\\FORMAT.COM\0\0\0A:\\SYS.COM\0\0\0\0\0\0A:\\DISKCOPY.COM\0A:\\DRIVER.SYS\0\0\0A:\\MODE.COM\0\0\0\0\0A:\\NLSFUNC.EXE\0\0A:\\RAMDRIVE.SYS\0A:\\REPLACE.EXE\0\0A:\\SHARE.EXE\0\0\0\0")

; the loader uses a 32 kib input window. expanded panels occupy the
; beginning of the private format workspace until confirmation.
(type sl-resource (-> (i64 i64) (<?> i64)))
(fn sl-resource (name message)
  (let* ((e (fat-lookup name)) (n (? e (fat-length e) 0)))
    (? (and (sl-bounds 0 n 32768) (= (fat-read e 0 0x9f4000 n) n))
      (<+> n) (<-> message))))

; caservic.asm accepts ff ff, ff 01 and ff 02 both as isolated
; characters and within a run. reject incomplete or oversized runs.
(type sl-unpack (-> (i64 i64 i64) (<?> i64)))
(fn sl-unpack (p used end)
  (cond ((= p end) (<+> used))
        ((or (> p end) (>= used 65536)) (<-> (addr sl-bad-dat)))
        (t (let* ((a (rd p)) (marker (= a 255))
                  (b (? (and marker (< (+ p 1) end)) (rd (+ p 1)) 0))
                  (run (and marker (< (sl-escape b) 0)))
                  (n (? run b 1)) (where (? run (+ p 2) p))
                  (c (? (< where end) (rd where) 255))
                  (code (? (/= c 255) c
                          (? (< (+ where 1) end) (sl-escape (rd (+ where 1))) -1))))
             (? (or (< code 0) (not (sl-bounds used n 65536)))
               (<-> (addr sl-bad-dat))
               (progn
                 (dotimes (j n) (wr (+ 0xc00000 used j) code))
                 (musttail sl-unpack (+ where (? (= c 255) 2 1)) (+ used n) end)))))))
(type sl-expand (-> (i64) (<?> i64)))
(fn sl-expand (n) (sl-unpack 0x9f4000 0 (+ 0x9f4000 n)))

(fn sl-lines ((p i64) (bytes i64) (width i64)) -> i64
  (when bytes
    (let ((end (do ((i width (- i 1))) ((or (= i 0) (/= (rd (+ p i -1)) 32)) i))))
      (when end
        (dotimes (i end)
          (let ((c (rd (+ p i)))) (emit-char (? (< c 32) 32 c))))
        (crlf)))
    (musttail sl-lines (+ p width) (- bytes width) width)))

; castruc.inc gives the border eight bytes. the local archive's
; panels.asm emits seven question marks after text conversion. verify
; each candidate against the actual row width and expanded bounds.
(fn sl-panel ((id i64) (limit i64)) -> i64
  (block done
    (auto vector (+ (rd16 0xc00000) -2 (* 4 id)))
    (unless (and (>= limit 16) (<= id (rd16 0xc00002)) (sl-bounds vector 2 limit))
      (return done 0))
    (auto off (rd16 (+ 0xc00000 vector)))
    (unless (sl-bounds off 33 limit) (return done 0))
    (auto pcb (+ 0xc00000 off))
    (auto width (rd16 (+ pcb 9)))
    (dotimes (i 2)
      (auto n (rd16 (+ pcb 29 (- 0 i))))
      (auto data (rd16 (+ pcb 31 (- 0 i))))
      (when (sl-panel-valid width n data limit)
        (sl-lines (+ 0xc00000 data) n width)
        (return done 1)))
    0))

(fn sl-workspaces ((limit i64)) -> i64
  (block done
    (auto list (rd16 0xc00004))
    (unless (sl-bounds list 4 limit) (return done 0))
    (auto off (rd16 (+ 0xc00002 list)))
    (unless (sl-bounds off 177 limit) (return done 0))
    (auto scb (+ 0xc00000 off))
    (auto width (rd16 (+ scb 18)))
    (auto bytes (* width (rd16 (+ scb 20))))
    (auto data (rd16 (+ scb 175)))
    (unless (sl-panel-valid width bytes data limit) (return done 0))
    (sl-lines (+ 0xc00000 data) bytes width) 1))

; select.hlp has a directory of eight-byte topic records. ampersands
; mark newlines. never follow a topic beyond the bytes actually read.
(type sl-help-text (-> (i64 i64) (<?> i64)))
(fn sl-help-text (topic n)
  (block done
    (auto off (rd16 0x9f4008))
    (unless (and (>= n 12) (= (rd16 0x9f4000) 0x1234) (sl-bounds off 4 n))
      (return done (<-> (addr sl-bad-hlp))))
    (auto index (+ off 4 (* 8 (- topic 1))))
    (unless (and (<= topic (rd16 (+ 0x9f4000 off))) (sl-bounds index 8 n))
      (return done (<-> (addr sl-bad-hlp))))
    (auto row (+ 0x9f4000 index))
    (auto pos (rd16 (+ row 4)))
    (auto length (rd16 (+ row 6)))
    (unless (and (= (rd32 row) topic) (sl-bounds pos length n) (<= length 4096))
      (return done (<-> (addr sl-bad-hlp))))
    (crlf)
    (dotimes (i length)
      (auto c (rd (+ 0x9f4000 pos i)))
      (cond ((= c 38) (crlf)) ((or (< c 32) (= c 64)) (emit-char 32)) (t (emit-char c))))
    (crlf) (<+> 1)))
(fn sl-help ((topic i64)) -> i64
  (match (>>= (sl-resource (addr sl-hlp) (addr sl-bad-hlp)) (partial sl-help-text topic))
    ((<-> msg) (write-str msg) 0)
    ((<+> ok) ok)))

; configuration follows the floppy branch of gen_coms. a startup
; diskette boots as a even though select constructs it in b.
(fn sl-append ((p i64) (s i64)) -> i64
  (let ((n (length-of s))) (copy-bytes p s (+ n 1)) (+ p n)))
(fn sl-configure ((work i64) (country i64)) -> i64
  (let* ((cfg (sl-append 0x9fd000 (addr sl-start)))
         (loc (? (= country 1) cfg (sl-append cfg (+ (addr sl-cnt) (* 26 (- country 2))))))
         (opt (case work (1 (addr sl-minimal)) (2 (addr sl-balance)) (otherwise (addr sl-maximum))))
         (bat (sl-append 0x9fd100 (addr sl-batch))))
    (sl-append (sl-append loc opt) (addr sl-shell))
    (when (/= country 1) (sl-append bat (+ (addr sl-kbd) (* 24 (- country 2))))) 0))

; a stage consists of two immutable cursors. the root slot and first
; free cluster advance only after a complete source file has been read.
(deftype SlStage () (sum (SlCursor i64 i64)))
(type sl-write (-> (i64 i64 i64 i64 i64) (<?> SlStage)))
(fn sl-write (kb entry used slot file)
  (let* ((script (< slot 0)) (src (+ 0x9fd000 (* 256 (+ slot 2))))
         (n (? script (length-of src) (fat-length file)))
         (unit (* 512 (fmt-span kb))) (after (+ used (fat-ceil n unit)))
         (target (+ 0xc00000 (* 512 (fmt-data kb)) (* used unit))))
    (cond ((or (<= n 0) (> n 65536) (> after (fmt-units kb))) (<-> (addr sl-error)))
          ((and (not script) (/= (fat-read file 0 target n) n)) (<-> (addr sl-error)))
          (t (? script
               (progn
                 (copy-bytes target src n)
                 (copy-bytes entry (+ (addr sl-scripts) (* 11 (+ slot 2))) 11)
                 (wr16 (+ entry 22) fat-time) (wr16 (+ entry 24) fat-date))
               (progn
                 (copy-bytes entry file 11)
                 (copy-bytes (+ entry 22) (+ file 22) 4)))
             (wr (+ entry 11) 32) (wr16 (+ entry 26) (+ 2 used)) (wr32 (+ entry 28) n)
             (fmt-link (+ 2 used) (+ 2 after))
             (<+> (variant SlCursor (+ entry 32) after))))))

(type sl-copy (-> (i64 i64 i64 i64 i64) (<?> i64)))
(fn sl-copy (kb country slot entry used)
  (? (= slot 15) (<+> kb)
    (let* ((file (? (< slot 0) 0 (fat-lookup (+ (addr sl-files) (* slot 16)))))
           (next (? (= slot -1) 3 (+ slot 1))))
      (cond ((and (>= slot 0) (= file 0))
             (? (sl-required slot country) (<-> (addr fmt-missing))
               (musttail sl-copy kb country next entry used)))
            (t (match (sl-write kb entry used slot file)
                 ((<-> err) (<-> err))
                 ((<+> done)
                  (match done ((SlCursor e u) (musttail sl-copy kb country next e u))))))))))

; TODO: implement the fixed-disk branch of gen_coms. the startup
; scripts here assume the new diskette will boot as drive a.
(type sl-stage (-> (i64 i64 i64) (<?> i64)))
(fn sl-stage (work country kb)
  (refresh-clock)
  (sl-configure work country)
  (zero-bytes 0xc00000 (* kb 1024))
  (let ((root (fmt-bpb kb)))
    (>>= (fmt-install kb 0 0 root 0) (partial sl-copy kb country -2 (+ root 96)))))

(type sl-publish (-> (i64) (<?> i64)))
(fn sl-publish (kb)
  (let ((stride (* 512 (fmt-stride kb))))
    (copy-bytes (+ 0xc00200 stride) 0xc00200 stride)
    (wr32 0xc00027 (fmt-serial (date-parts today) (clock-cx ticks) (clock-dx ticks)))
    (copy-bytes 0x2000000 0xc00000 (* 1024 kb))
    (? (or (not (fat-reload-secondary)) (< (secondary-commit) 0))
      (<-> (addr sl-error)) (<+> 1))))

(type sl-target (-> (i64) (<?> i64)))
(fn sl-target (count)
  (let ((kb (sl-geometry count)))
    (cond ((or joined (/= (mapped-drive 2) 2) (rd (subst-row 2))) (<-> (addr fmt-alias)))
          ((or (= kb 0) (/= (rd16 0x9efffe) 0xaa55) stdin-file stdout-file
               (not (dc-source-fat 0x1000000))
               (not (or (and (mounted-volume 2) (dc-source-fat 0x2000000))
                        (bytes-equal-value 0x2000000 (* kb 1024) 0))))
           (<-> (addr sl-media)))
          (t (<+> kb)))))

; only this utility needs the f1, f3, f9 and arrow scan codes.
; serial terminals can use ?, x, k and the numbered alternatives.
(fn sl-poll () -> i64
  (cond ((or kb-extra ansi-left (serial-ready)) (poll-key))
        ((keyboard-ready)
         (let* ((scan (->i64 (x86::in8 0x60))) (code (sl-key-code scan)))
           (? code code (keyboard-key scan))))
        (t 0)))
(fn sl-key () -> i64
  (declare (noinline))
  (let ((c (? stdin-file (dos-get 0 1)
             (do ((key (sl-poll) (sl-poll))) (key key) (x86::pause)))))
    (? (= c 10) 13 (? (< c 0) c (fold-case c)))))
(fn sl-insert () -> i64
  (let ((c (sl-key)))
    (cond ((or (< c 0) (= c 3) (= c 27)) 0)
          ((= c 13) 1)
          (t (emit-char 7) (musttail sl-insert)))))
(fn sl-choice ((v i64)) -> i64
  (say sl-choose) (emit-char (+ 48 v)) (say sl-close))
(fn sl-summary ((work i64) (country i64)) -> i64
  (say sl-drive) (say sl-review) (emit-char (+ 48 work)) (say sl-country)
  (auto code (+ (addr sl-us) (* 2 (- country 1))))
  (emit-char (rd code)) (emit-char (rd (+ code 1))) (crlf))

(fn sl-turn ((limit i64) (step i64) (work i64) (country i64)) -> i64
  (block done
    (crlf)
    (auto panel (case step (1 1) (2 2) (3 4) (4 5) (5 9) (otherwise 3)))
    (unless (sl-panel panel limit) (return done 0))
    (case step
      (3 (unless (sl-workspaces limit) (return done 0)))
      (4 (say sl-options))
      (5 (sl-summary work country))
      (otherwise 0))
    (cond ((= step 6) (say sl-exit))
          ((<= step 2) (say sl-continue))
          (t (say sl-keys)
             (when (or (= step 3) (= step 4)) (sl-choice (? (= step 3) work country)))))
    1))

; esc returns to the preceding selection. no disk is staged until
; the operator accepts the explicit erase warning on the console.
(type sl-dialog (-> (i64 i64 i64 i64 i64) (<?> i64)))
(fn sl-dialog (limit step work country resume)
  (declare (noinline))
  (? (not (sl-turn limit step work country)) (<-> (addr sl-bad-dat))
    (let ((c (sl-key)))
      (cond ((or (< c 0) (= c 3)) (<+> 0))
            ((= step 6)
             (? (= c 88) (<+> 0) (musttail sl-dialog limit resume work country 0)))
            ((or (= c 88) (and (= c 27) (= step 1)))
             (musttail sl-dialog limit 6 work country step))
            ((= c 27) (musttail sl-dialog limit (- step 1) work country 0))
            ((or (= c 63) (= c 75))
             (sl-help (? (= c 75) 1 (sl-topic step work)))
             (say sl-continue) (sl-key) (musttail sl-dialog limit step work country 0))
            ((and (= c 13) (= step 5))
             (match (sl-target (disk-secondary))
               ((<-> msg) (<-> msg))
               ((<+> kb)
                (? (not (sl-panel 58 limit)) (<-> (addr sl-bad-dat))
                  (progn
                    (say sl-ask)
                    (let ((answer (sl-key)))
                      (crlf)
                      (? (/= answer 89) (<+> 0)
                        (progn
                          (sl-panel 66 limit)
                          (>>= (sl-stage work country kb) sl-publish)))))))))
            ((= c 13) (musttail sl-dialog limit (+ step 1) work country 0))
            ((= step 3) (musttail sl-dialog limit step (sl-adjust c work 3) country 0))
            ((= step 4) (musttail sl-dialog limit step work (sl-adjust c country 4) 0))
            (t (musttail sl-dialog limit step work country 0))))))

(type sl-begin (-> (i64) (<?> i64)))
(fn sl-begin (limit) (sl-dialog limit 1 2 1 0))
(fn select-command ((tail i64) (stub i64)) -> i64
  (declare (noinline))
  (handle-init)
  (auto p (skip-space tail))
  (cond ((and stub (progn (say sl-stub) (not (sl-insert)))) 0)
        ((or default-drive (/= (mapped-drive 1) 1) (rd (subst-row 1)))
         (say sl-boot) 0)
        ((not (and (word-is p sl-menu) (= (rd (next-word p)) 0)))
         (say sl-invalid) 0)
        (t (match (>>= (>>= (sl-resource (addr sl-dat) (addr sl-bad-dat)) sl-expand) sl-begin)
             ((<-> msg) (write-str msg) 0)
             ((<+> status) (? status (progn (say sl-complete) (say sl-removed) 0) 0))))))
