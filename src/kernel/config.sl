; Copyright (c) 2026 David Lucius Severus

; resolve built-in drivers by the final component of the device path.
(include "../drivers/ramdrive/ramdrive.sl")
(include "../drivers/block/driver.sl")
(include "../drivers/xma/xma.sl")
(include "../drivers/emm386/emm386.sl")
(static config-smart (Str 16) "SMARTDRV.SYS")
(static config-ram (Str 16) "RAMDRIVE.SYS")
(static config-file (Str 16) "CONFIG.SYS")
(static config-device (Str 8) "DEVICE")
(static config-ansi (Str 16) "ANSI.SYS")
(static config-error (Str 32) "Invalid parameter - ")
(fn config-options ((p i64) (options i64)) -> i64
  ; fixed text height already satisfies the line count switch
  (cond ((= (rd p) 0) (ansi-install options))
        ((and (= (rd p) #\/) (rd (+ p 1)))
          (let ((flag (case (fold-case (rd (+ p 1))) (#\X 1) (#\K 2) (#\L 0) (otherwise -1))))
            (? (< flag 0) (progn (say config-error) (write-str p) (crlf))
              (musttail config-options (skip-space (+ p 2)) (| options flag)))))
        (t (say config-error) (write-str p) (crlf))))
(fn config-match ((p i64) (name i64) (length i64)) -> i64
  (and (equal-name p name length)
       (let ((c (rd (+ p length)))) (or (= c 0) (= c 47) (ram-space c)))))
; TODO: load external device drivers as sysconf does. pass the init
; request to the strategy and interrupt entries before linking the driver.
(fn config-path ((p i64) (line i64)) -> i64
  (block done
    (do ((q p (+ q 1))) ((or (= (rd q) 0) (space-byte (rd q))) 0)
      (when (or (= q p) (fat-separator (rd (- q 1))))
        (when (config-match q (addr config-emm) 10) (return done (emm-install (+ q 10))))
        (when (config-match q (addr config-xmaem) 9) (return done (xmaem-install)))
        (when (config-match q (addr config-xma2ems) 11) (return done (xma2ems-install line))))
      (when (and (or (= q p) (fat-separator (rd (- q 1))))
                 (equal-name q (addr config-driver) 10)
                 (or (= (rd (+ q 10)) 0) (= (rd (+ q 10)) 47) (ram-space (rd (+ q 10)))))
        (return done (drv-install (+ q 10) line)))
      (when (and (or (= q p) (fat-separator (rd (- q 1))))
                 (equal-name q (addr config-smart) 12)
                 (or (= (rd (+ q 12)) 0) (ram-space (rd (+ q 12)))))
        (return done (smart-install (+ q 12))))
      (when (and (or (= q p) (fat-separator (rd (- q 1))))
                 (equal-name q (addr config-ram) 12)
                 (or (= (rd (+ q 12)) 0) (ram-space (rd (+ q 12)))))
        (return done (ram-install (+ q 12) line)))
      (when (and (or (= q p) (fat-separator (rd (- q 1))))
                 (equal-name q (addr config-ansi) 8))
        (let ((next (+ q 8)))
          (when (or (= (rd next) 0) (space-byte (rd next)) (= (rd next) #\/))
            (return done (config-options (skip-space next) 0))))))))
(include "nls/config-country.sl")
(static config-files (Str 8) "FILES")
(static config-parameter (Str 32) "Bad command or parameters - ")

(static config-last (Str 12) "LASTDRIVE")
(static config-cpsw (Str 8) "CPSW")
(static config-multitrack (Str 12) "MULTITRACK")

; bios/sysconf.asm accepts one parameter. keep its original start
; for diagnostics unless the first value is valid and another follows.
(fn cfg-count ((p i64) (n i64)) -> i64
  (let ((value (chcp-number p (+ p n) 0)))
    (? (files-valid value) value -1)))
(fn cfg-letter ((p i64) (n i64)) -> i64
  (shell-last-drive (|> p rd fold-case assign-letter) n (rd (+ p 1))))
(type cfg-finish (-> (i64 i64) (<?> i64)))
(fn cfg-finish (tail value)
  (? (rd tail) (<-> tail) (<+> value)))
(type cfg-first (-> (i64 i64) (<?> i64)))
(fn cfg-first (p value)
  (? (< value 0) (<-> p) (<+> value)))
(fn cfg-one ((parse (-> (i64 i64) i64)) (p i64) (line i64)) -> i64
  (let* ((start (skip-list p)) (n (item-size start)) (tail (skip-list (+ start n))))
    (match (>>= (cfg-first start (parse start n)) (partial cfg-finish tail))
      ((<+> value) value)
      ((<-> bad)
       (crlf) (say config-parameter)
       (dotimes (i (length-of bad)) (|> (+ bad i) rd fold-case emit-char))
       (say drv-line) (decimal line 0 0) (crlf) -1))))

(fn cfg-key ((p i64) (word i64) (n i64)) -> i64
  (and (equal-name p word n)
       (or (= (rd (+ p n)) 0) (shell-delimiter (rd (+ p n))))))
(fn config-line ((p i64) (line i64)) -> i64
  (cond ((cfg-key p (addr config-files) 5)
          (let ((n (cfg-one cfg-count (+ p 5) line)))
            (when (>= n 0) (set system-limit n))))
        ((cfg-key p (addr config-last) 9)
          (let ((id (cfg-one cfg-letter (+ p 9) line)))
            (when (>= id 0) (set last-drive id))))
        ((cfg-key p (addr key-break) 5)
          (let ((flag (cfg-one on-off (+ p 5) line)))
            (when (>= flag 0) (set check-break flag))))
        ; cpsw was disabled in disp.asm. the ports issue sector i/o
        ; without bios multi-track transfers. both lines still parse.
        ((cfg-key p (addr config-cpsw) 4) (cfg-one on-off (+ p 4) line))
        ((cfg-key p (addr config-multitrack) 10) (cfg-one on-off (+ p 10) line))
        ((equal-name p (addr config-country) 7)
          (cfg-country (skip-space (+ p 7)) line))
        (t 0))
  (when (equal-name p (addr config-device) 6)
    (let ((eq (skip-space (+ p 6))))
      (when (= (rd eq) #\=)
        (let* ((path (skip-space (+ eq 1))) (letter (fold-case (rd path))))
          (config-path (? (and (>= letter #\A) (<= letter #\Z) (= (rd (+ path 1)) #\:))
                         (+ path 2) path) line)))))
  0)

; TODO: run the ifs and install passes after device setup. sysinit1
; checks for a stay-resident exit from each install program.

; scan config.sys in the batch buffer before loading autoexec.bat.
(fn config-lines ((p i64) (line i64)) -> i64
  (auto end (do ((q p (+ q 1))) ((case (rd q) ((0 10 13 26) 1) (otherwise 0)) q)))
  (auto stop (rd end))
  (wr end 0) (config-line (skip-space p) line)
  (? (or (= stop 0) (= stop 26)) 0
    (musttail config-lines (+ end (? (and (= stop 13) (= (rd (+ end 1)) 10)) 2 1)) (+ line 1))))
(fn config-init () -> i64
  (set conventional-top (* 64 (conventional-kib)))
  (wr 0x990900 0) (zero-bytes 0x9ec000 48)
  (auto entry (fat-lookup (addr config-file)))
  (when entry
    (let ((n (fat-read entry 0 0x700000 65535)))
      (? (= n (fat-length entry)) (progn (wr (+ 0x700000 n) 0) (config-lines 0x700000 1))
        (say read-error))))
  (when (< last-drive physical-count) (set last-drive physical-count))
  0)
