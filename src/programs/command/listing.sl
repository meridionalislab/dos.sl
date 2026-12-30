; Copyright (c) 2026 David Lucius Severus

; command/tcmd1a.asm. the first two bits select /w and /p. bit 2
; records the optional path position even when a comma omitted it.
; tcmd1b's vol accepts just the drive. bit 3 selects that grammar.
; del and erase use bit 4 and accept only /p. type uses bit 5 and
; accepts no switches. all three require one pathname. ren uses
; bits 6 and 7 for its first and second required name respectively.
(type listing-option (-> (i64 i64 i64) (<?> i64)))
(fn listing-option (p end flags)
  (let ((bit (listing-switch (fold-case (rd (+ p 1))))))
    (cond ((or (= bit 0) (and (& flags 16) (= bit 1))) (<-> (addr file-switch)))
          ((and (> (- end p) 2) (= (rd (+ p 2)) 58)) (<-> (addr file-format)))
          ((/= (- end p) 2) (<-> (addr file-switch)))
          ((& flags bit) (<-> (addr file-extra)))
          (t (<+> (| flags bit))))))

(type listing-name (-> (i64 i64 i64 i64) (<?> i64)))
(fn listing-name (path p flags width)
  (? (and (& flags 8) (or (/= width 2) (/= (rd (+ p 1)) 58)))
    (<-> (addr file-format))
    (progn (filename-copy p path width) (<+> (| flags 4)))))
(type listing-token (-> (i64 i64 i64 i64) (<?> i64)))
(fn listing-token (path p end flags)
  (let ((drive (and (>= (- end p) 2) (= (rd (+ p 1)) 58))) (first (rd p)))
    (cond ((= first 47) (? (& flags 232) (<-> (addr file-switch)) (listing-option p end flags)))
          ; b is a valid drive letter even with a single diskette drive.
          ((and drive (= flags 128) (or (= (fold-case first) 66) (drive-letter first)))
           (<-> (addr invalid-parameter)))
          ((and drive (not (drive-letter first))) (<-> (addr invalid-drive)))
          ((or (= first 91) (= first 93)) (<-> (addr file-format)))
          (t (>>= (filename-check p end (? (& flags 4) 2 1))
                (partial listing-name path p flags))))))

; command retains the leading blanks on a rejected first token only.
(type listing-args (-> (i64 i64 i64) (<?> i64)))
(fn listing-args (path raw flags)
  (let* ((p (parser-skip raw)) (c (rd p)))
    (cond ((and (& flags 240) (not (& flags 4)) (or (= c 0) (= c 44)))
           (dir-error (addr no-arg)) (<-> (addr no-arg)))
          ((= c 0) (pure flags))
          ((= c 44) (musttail listing-args path (+ p 1) (| flags 4)))
          (t (let ((end (? (= c 47)
                    (do ((q (+ p 1) (+ q 1))) ((or (filter-break (rd q)) (= (rd q) 44)) q))
                    (filename-end p))))
               (match (listing-token path p end flags)
                 ((<-> msg)
                  (? (or (= msg (addr invalid-drive)) (= msg (addr invalid-parameter))) (dir-error msg)
                    (filename-report msg raw end)) (<-> msg))
                 ((<+> next)
                  (let ((after (filename-next end 0)))
                    (cond ((= flags 64) (musttail listing-args 0x900300 after 128))
                          (t (musttail listing-args path after
                               (? (and (= c 47) (= (rd end) 44)) (| next 4) next))))))))))))

(fn listing-stamp ((date i64) (time i64)) -> i64
  (let* ((format (? nls-loaded 0x990044 (addr nls-format)))
         (order (rd16 format)) (separator (rd (+ format 11)))
         (day (& date 31)) (month (& (ash date -5) 15)) (year (% (+ 80 (ash date -9)) 100))
         (hour (ash time -11)) (full (rd (+ format 17))))
    (emit-char 32)
    (decimal (case order (1 day) (2 year) (otherwise month)) 2 48)
    (emit-char separator)
    (decimal (? order month day) 2 48)
    (emit-char separator)
    (decimal (? (= order 2) day year) 2 48)
    (decimal (? full hour (listing-hour hour)) (? full 5 4) 32)
    (emit-char (rd (+ format 13))) (decimal (& (ash time -5) 63) 2 48)
    (? full 0 (emit-char (? (< hour 12) 97 112)))))

(fn listing-line ((flags i64) (rows i64)) -> i64
  (crlf)
  (when (listing-pause flags rows) (say pause-msg) (crlf) (read-key) (crlf))
  rows)
(fn listing-entry ((entry i64) (flags i64) (count i64) (rows i64)) -> i64
  (dotimes (i 8) (emit-char (rd (+ entry i))))
  (emit-char 32)
  (dotimes (i 3) (emit-char (rd (+ entry i 8))))
  (? (& flags 1)
    (? (listing-tab count) (progn (emit-char 9) rows) (listing-line flags (+ rows 1)))
    (let ((date (rd16 (+ entry 24))))
      (? (& (fat-attr entry) 16) (say dir-mark) (decimal (fat-length entry) 10 32))
      (? date
        (progn (listing-stamp date (rd16 (+ entry 22))) (listing-line flags (+ rows 1)))
        (progn (crlf) rows)))))

; dos has written the prefix to the file when it queries free space.
; the shell stages those bytes, so account for additional clusters on
; the same physical volume without publishing a partial file.
(fn listing-free () -> i64
  (let ((available (fat-free)) (base (fat-origin)))
    (? (and (>= stdout-file base) (< stdout-file (+ base (fat-capacity))) (> redirect 0))
      (let* ((old (fat-ceil (fat-length stdout-file) fat-unit))
             (new (fat-ceil (+ stdout-start redirect) fat-unit))
             (used (* (- new old) fat-unit)))
        (cond ((<= used 0) available) ((> used available) 0) (t (- available used))))
      available)))
(fn listing-scan ((entry i64) (pat i64) (flags i64) (count i64) (rows i64)) -> i64
  (cond ((= entry 0)
          (when (and (& flags 1) (listing-tab count)) (listing-line flags (+ rows 1)))
          (? (= count 0) (dir-error (addr no-file))
            (progn (decimal count 9 32) (say file-count)
                   (decimal (listing-free) 11 32) (say free-count))))
        ((or (& (fat-attr entry) 6) (not (pattern-match pat entry)))
         (musttail listing-scan (fat-next entry) pat flags count rows))
        (t (let ((next (listing-entry entry flags (+ count 1) rows)))
             (musttail listing-scan (fat-next entry) pat flags (+ count 1) next)))))

; a missing extension means every extension. an explicit trailing
; period restricts the search to names without one.
(fn listing-mask ((leaf i64)) -> i64
  (let ((dot (find-char leaf 46)))
    (cond ((= (rd leaf) 0) leaf)
          ((= (rd dot) 0) (wr16 dot 0x2a2e) (wr (+ dot 2) 0) leaf)
          ((= (rd32 leaf) 0x2e2e2e) (wr16 leaf 0x2e2a) (wr (+ leaf 2) 0) leaf)
          ((= (rd (+ dot 1)) 46) (wr (+ dot 1) 0) leaf)
          (t leaf))))
(fn listing-header ((letter i64) (dir i64)) -> i64
  (say dir-title) (emit-char letter) (emit-char 58)
  (fat-logical (drive-row (assign-letter letter)) dir 0x900400)
  (write-str 0x900400) (crlf) (crlf))
(fn listing-invalid ((letter i64)) -> i64
  (fat-select (assign-letter letter) 0)
  (listing-header letter (drive-current (assign-letter letter)))
  (dir-error (addr invalid-dir)))
(fn listing-parent ((path i64) (leaf i64)) -> i64
  (? (= path leaf) (fat-cwd)
    (let ((n (- leaf path)) (base 0x900300))
      (copy-bytes base path n) (wr (+ base n) 0)
      (let ((dir (fat-resolve base 1)))
        (? (>= dir 0) dir
          (progn (wr (+ base n -1) 0) (? (fat-lookup base) -5 -3)))))))

(fn listing-run ((path i64) (flags i64)) -> i64
  (let* ((letter (volume-letter path)) (start (? (drive-of path) (+ path 2) path))
         (leaf (path-leaf path)) (end (+ leaf (length-of leaf))))
    (auto row (drive-row (assign-letter letter)))
    (auto root (= (rd16 (+ row 2)) (rd16 (+ row 4))))
    (fat-select (assign-letter letter) 0)
    (show-volume letter)
    (cond ((& flags 8) 0)
          ((and (= (rd16 start) 0x2e2e) (= (rd (+ start 2)) 0) root)
           (listing-invalid letter))
          ((and (= (rd16 start) 0x2e2e) (= (rd (+ start 2)) 92) root)
           (dir-error (addr path-not-found)))
          (t (let* ((whole (? (= (rd path) 0) (fat-cwd) (fat-resolve path 1)))
                    (dir (? (>= whole 0) whole (listing-parent path leaf))))
               (cond
                 ((and (> (- end start) 1) (= (rd (- end 1)) 92)
                       (/= whole (rd16 (+ row 2)))) (listing-invalid letter))
                 ((= dir -5) (dir-error (addr denied)))
                 ((< dir 0) (dir-error (addr path-not-found)))
                 (t
                  (listing-header letter dir)
                  (let ((pat (? (>= whole 0) end (listing-mask leaf))))
                    (listing-scan ((>> fat-begin fat-visible) dir) pat flags 0 0)))))))))
(fn list-directory ((raw i64) (mode i64)) -> i64
  (declare (noinline))
  (wr32 0x900200 0)
  (match (listing-args 0x900200 raw mode)
    ((<-> error) 0)
    ((<+> flags) (listing-run 0x900200 flags))))
