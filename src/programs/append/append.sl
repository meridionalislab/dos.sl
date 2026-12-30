; Copyright (c) 2026 David Lucius Severus

(static append-already (Str 32) "APPEND already installed")
(static append-empty (Str 16) "No Append")
(static append-prefix (Str 8) "APPEND=")
(static append-blank (Str 4) " ")

; track accepted switches and the last directory span without changing the
; resident list. on a later invocation dos retains the prefix before an error.
(deftype AppendLine () (sum (Parsed i64 i64 i64 i64) (Stopped i64 i64 i64 i64 i64 i64)))

(type append-switch (-> (i64 i64 i64) (<?> i64)))
(fn append-switch (p colon used)
  (let* ((n (- colon p)) (letter (fold-case (rd (+ p 1))))
         (bit (cond ((and (= n 2) (= letter 88)) 0x8000)
                    ((and (= n 2) (= letter 69)) 0x4000)
                    ((and (= n 5) (equal-name (+ p 1) (addr key-path) 4)) 0x2000)
                    (t 0))))
    (? (or (= bit 0) (& used bit)) (<-> (addr file-switch)) (pure bit))))

; return a signed mask. a negative mask clears the requested bit.
(type append-value (-> (i64 i64 i64) (<?> i64)))
(fn append-value (colon end bit)
  (let* ((p (+ colon 1)) (n (- end p)))
    (cond ((= colon end) (? (= bit 0x2000) (<-> (addr file-required)) (pure bit)))
          ((or (= bit 0x4000) (= n 0)) (<-> (addr file-format)))
          ((and (= n 2) (equal-name p (addr key-on) n)) (<+> bit))
          ((and (= n 3) (equal-name p (addr key-off) n)) (<+> (- 0 bit)))
          (t (<-> (addr file-value))))))

(fn append-token-end ((p i64)) -> i64
  (? (or (assign-stop (rd p)) (= (rd p) 44) (parser-blank p)) p
    (musttail append-token-end (+ p 1))))

(fn append-parse ((raw i64) (mode i64) (used i64) (dir i64) (width i64)) -> AppendLine
  (let* ((p (parser-skip raw)) (c (rd p)))
    (? (= c 0) (variant Parsed mode used dir width)
      (let* ((end (append-token-end (+ p 1))) (n (- end p))
             (next (? (= (rd end) 44) (+ end 1) end))
             (last (word-end p)) (colon (parameter-colon p end)))
        (cond
          ((= c 47)
           (match (>>= (append-switch p colon used) (partial append-value colon end))
             ((<-> error) (variant Stopped mode dir width error raw last))
             ((<+> mask)
              (let* ((bit (? (< mask 0) (- 0 mask) mask))
                     (seen (? (and (= bit 0x8000) (= end colon)) 1 bit)))
                (musttail append-parse next (append-mode mode bit (> mask 0)) (| used seen) dir width)))))
          ((< (find-char p 61) end) (variant Stopped mode dir width (addr file-keyword) raw last))
          (dir (variant Stopped mode dir width (addr file-extra) raw last))
          ; bare /x leaves the parser's x result set for later positionals.
          ((& used 1) (musttail append-parse next mode used dir width))
          (t (musttail append-parse next mode used p n)))))))

(fn append-publish ((mode i64) (dir i64) (width i64)) -> i64
  (when (< append-state 0) (wr16 0x803200 59))
  (when dir
    (filename-copy dir 0x803200 (fat-lesser width 127))
    (when (and (>= append-state 0) (& mode 0x4000))
      (assign (addr key-append) (? (= (rd 0x803200) 59) (addr append-blank) 0x803200))))
  (set append-state mode) 0)

(fn append-status () -> i64
  (let ((p (append-list)))
    (? (or (= p 0) (case (rd p) ((0 32 59) 1) (otherwise 0)))
      (filename-report (addr append-empty) 0 0)
      (progn (say append-prefix) (filter-write p (append-length p)) (crlf) 0))))

(fn append-invoke ((raw i64)) -> i64
  (declare (noinline))
  (let* ((first (< append-state 0)) (initial (? first 0 0x4000)))
    (match (append-parse raw (? first 0x3001 append-state) initial 0 0)
      ((Parsed mode used dir width)
       (? (and (not first) (= used initial) (= dir 0)) (append-status)
         (append-publish mode dir width)))
      ((Stopped mode dir width error start end)
       (unless first (append-publish mode dir width))
       (filename-report error start end) first))))

; a resident invocation is a command extension and leaves errorlevel
; unchanged. a slash attached to the name launches a second copy instead.
(fn append-command ((raw i64)) -> i64
  (cond ((< append-state 0) (append-invoke raw))
        ((= (rd raw) 47) (filename-report (addr append-already) 0 0) 252)
        (t (append-invoke raw) errorlevel)))
