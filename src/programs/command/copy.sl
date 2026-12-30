; Copyright (c) 2026 David Lucius Severus

; command/copy and copypr1/2. a 127 byte command can contain at most
; 64 one-character sources separated by plus signs. row zero describes
; the target. each row keeps its switches, displayed prefix and fcb mask.
(static copy-args (Array u8 12480) (declare (mutable)))
(static copy-lost (Str 48) "Content of destination lost before copy\r\n")
(static copy-handle (Str 24) "Invalid handle - ")
(static copy-binary (Str 48) "Cannot do binary reads from a device\r\n")
(static copy-con (Str 32) "CON        ")
(static copy-nul (Str 32) "NUL        ")
(fn copy-row ((i i64)) -> i64 (+ (addr copy-args) (* i 192)))
(fn copy-mask ((row i64)) -> i64 (+ row 149))
(fn copy-end ((p i64)) -> i64
  (let ((c (rd p)))
    (? (or (= c 0) (= c 43) (= c 47) (shell-delimiter c)) p
      (musttail copy-end (+ p 1)))))
(fn copy-option ((c i64)) -> i64
  (case (fold-case c) (65 1) (66 2) (86 4) (otherwise 0)))

; the low two bits apply before the first source and again at close.
; /v is global. bits 3 through 6 record a pending plus, concatenation,
; an explicit target and +,,. a leading plus leaves the first argument
; uncounted. bit 7 records that omission until the next plain name.
(type copy-parse (-> (i64 i64 i64) (<?> i64)))
(fn copy-parse (raw n flags)
  (let* ((p (skip-space raw)) (c (rd p)) (dest (& flags 32)) (plus (& flags 8)))
    (cond
      ((= c 0)
       (cond ((and dest (& flags 128)) (<-> (addr invalid-dir)))
             ((or (= n 0) (& flags 128)) (<-> (addr no-arg)))
             ((and plus (= n 1) (not dest)) (<-> (addr copy-self)))
             (t (<+> (+ (* n 256) flags)))))
      ((= c 47)
       (let* ((ch (rd (+ p 1))) (bit (copy-option ch)) (end (+ p (? ch 2 1)))
              (row (copy-row (? dest 0 n))))
         (cond ((or (= bit 0) (and (= bit 4) (& flags 4)))
                (let ((q (skip-space end)))
                  (filename-report (addr file-switch) raw
                    (? (and (= ch 61) (rd q)) (+ q 1) end))) (<-> 0))
               ((or (= n 0) (= bit 4)) (musttail copy-parse end n (| flags bit)))
               (t (wr row (| (rd row) bit)) (musttail copy-parse end n flags)))))
      ((= c 43) (musttail copy-parse (+ p 1) n (| flags (? n 24 152))))
      ((and plus (= (rd16 p) 0x2c2c))
       (musttail copy-parse (+ p 2) n (| (? dest 192 64) (& flags (! 8)))))
      ((shell-delimiter c) (musttail copy-parse (+ p 1) n flags))
      ((and dest (not plus)) (<-> (addr filter-extra)))
      ((and (& flags 128) (not plus))
       (musttail copy-parse (copy-end p) n (& flags (! 128))))
      ((and (>= n 64) plus (not dest)) (<-> (addr filter-extra)))
      (t (let* ((end (copy-end p)) (source (and (not dest) (or (= n 0) plus)))
                (i (? source (+ n 1) 0)) (row (copy-row i)))
           (wr32 row 0) (wr16 (+ row 4) 0)
           (when (= c 92) (wr16 (+ row 4) (+ 0x3a41 default-drive)))
           (filename-copy p (+ row (? (= c 92) 6 4)) (- end p))
           (when (and (= (- end p) 4)
                      (case (rd32 (+ row 4)) ((0x3a4e4f43 0x3a4c554e) 1) (otherwise 0)))
             (wr (+ row 7) 0))
           (musttail copy-parse end (? source i n)
             (& (! 8) (? source flags (| flags 32)))))))))

(fn copy-device ((name i64)) -> i64
  (cond ((/= (- (find-char name 46) name) 3) 0)
        ((equal-name name (addr device-con) 3) 1)
        ((equal-name name (addr device-nul) 3) 2)
        (t 0)))
(fn copy-special ((row i64)) -> i64
  (case (rd (+ row 2)) (1 (addr copy-con)) (2 (addr copy-nul)) (otherwise 0)))

; preserve the caller's spelling of the parent when printing matches.
; a directory supplies *.* and a bare star matches only extensionless files.
(fn copy-prefix ((row i64) (whole i64) (leaf i64)) -> i64
  (let* ((path (+ row 4)) (end (+ path (length-of path)))
         (name (? whole (addr all-files) leaf)) (cut (? whole end (argument-leaf path)))
         (slash (and whole (> cut path) (/= (rd (- cut 1)) 58) (/= (rd (- cut 1)) 92))))
    (wr (+ row 1) (wildcard name))
    (wr (+ row 2) (copy-device name))
    (fcb-parse-name name (+ name 128) (+ row 148) 0)
    (when slash (wr cut 92))
    (wr (+ cut slash) 0)
    (wr (+ row 3) (+ (- cut path) slash))
    row))

(type copy-path (-> (i64) (<?> i64)))
(fn copy-path (row)
  (let* ((raw (+ row 4)) (start (? (drive-of raw) (+ raw 2) raw))
         (n (length-of start)) (dst (= row (copy-row 0))))
    (cond ((not (path-drive-ok raw)) (<-> (addr invalid-drive)))
          ((dir-wild-parent raw 0) (<-> (addr invalid-dir)))
          ((and (> n 1) (= (rd (+ start n -1)) 92))
           (<-> (? dst (addr invalid-dir) (addr path-not-found))))
          ((= n 0)
           (let ((dir (? (= start raw) (fat-cwd) (fat-resolve raw 1))))
             (wr32 (+ row 164) (fat-begin dir))
             (<+> (copy-prefix row 1 start))))
          (t (match (dir-qualify 0 raw 0x900c00)
               ((<-> code)
                (cond ((and (= code 3) (not (and (= (rd16 start) 0x2e2e) (= n 2)))) (<-> (addr path-not-found)))
                      (dst (<-> (addr output-create-error))) (t (<-> (addr file-missing)))))
               ((<+> path)
                (let* ((leaf (path-leaf path)) (whole (fat-resolve path 1))
                       (dir (? (>= whole 0) whole (listing-parent path leaf))))
                  (cond ((= dir -5) (<-> (addr denied)))
                        ((< dir 0) (<-> (addr path-not-found)))
                        (t (wr32 (+ row 164) (fat-begin dir))
                           (<+> (copy-prefix row (>= whole 0) leaf)))))))))))

(fn copy-pick ((mask i64) (entry i64)) -> i64
  (cond ((= entry 0) 0)
        ((and (fcb-visible entry 0) (fcb-match mask entry)) entry)
        (t (musttail copy-pick mask (fat-next entry)))))
(fn copy-first ((row i64)) -> i64
  (? (rd (+ row 2)) (copy-special row)
    (copy-pick (copy-mask row) (fat-visible (rd32 (+ row 164))))))
(fn copy-next ((row i64) (entry i64)) -> i64
  (? (rd (+ row 1)) (copy-pick (copy-mask row) (fat-next entry)) 0))
(fn copy-name ((row i64) (entry i64)) -> i64
  (let ((p (+ row 4)))
    (fat-name entry (+ p (rd (+ row 3)))) p))
(fn copy-template ((dst i64) (entry i64)) -> i64
  (let ((name 0x957240))
    (copy-bytes name entry 11)
    (copy-name dst (fcb-store-name name (copy-mask dst)))))

(fn copy-target ((entry i64)) -> i64 (copy-template (copy-row 0) entry))

; cooked con reads include the final cr/lf for each complete line.
; ctrl-z or f6 followed by enter omits the remainder of the last line.
(type copy-console-read (-> (i64) (<?> i64)))
(fn copy-console-read (used)
  (let* ((p 0x900b00) (n (filter-input p 128 1))
         (stop (and n (= (rd (+ p n -1)) 26))) (width (- n stop)))
    (cond ((= n 0) (<-> 0))
          ((not (copy-room used width)) (<-> (addr disk-space)))
          (t (copy-bytes (+ 0xa00000 used) p width)
             (? stop (<+> (+ used width)) (musttail copy-console-read (+ used width)))))))

; like a named con input, a named output bypasses stream redirection.
; the default device mode stops at ctrl-z. /b writes all bytes.
(fn copy-console-write ((flags i64) (used i64)) -> i64
  (let* ((source (copy-ascii (rd (copy-row 1)) (copy-ascii flags -1)))
         (mode (copy-ascii (| (rd (copy-row 0)) flags) source))
         (n (? (= mode 0) used (type-width 0xa00000 used 0))))
    (dotimes (i n) (console-char (rd (+ 0xa00000 i))))
    (/= used 0)))

; bound each transfer, including the final marker, before modifying
; a destination. a source may be the target of an explicit append.
(type copy-stage (-> (i64 i64 i64) (<?> i64)))
(fn copy-stage (entry ascii used)
  (cond ((and (= ascii 0) (or (= entry (addr copy-con)) (= entry (addr copy-nul))))
         (<-> (addr copy-binary)))
        ((= entry (addr copy-nul)) (pure used))
        ((= entry (addr copy-con)) (copy-console-read used))
        ((< (fat-file entry) 0) (<-> (addr no-file)))
        ((not (fat-consistent)) (<-> (addr denied)))
        (t (let* ((space (- 0x400000 used)) (out (+ 0xa00000 used))
                  (len (fat-length entry)) (n (fat-read entry 0 out (fat-lesser len space)))
                  (width (? (= ascii 1) (type-width out n 0) n)))
             (? (or (< width n) (= n len)) (<+> (+ used width)) (<-> (addr disk-space)))))))

(type copy-save (-> (i64 i64 i64 i64) (<?> i64)))
(fn copy-save (entry path n flags)
  (let ((out (fat-write-entry path 0xa00000 n 0)))
    (cond ((= out 0) (<-> (addr disk-space)))
          ((and (& flags 4) (or (< (fat-file out) 0)
                               (not (copy-verify (fat-head out) 0xa00000 n))))
           (<-> (addr denied)))
          (t (when entry (wr32 (+ out 22) (rd32 (+ entry 22)))) (<+> 1)))))

(type copy-close (-> (i64 i64 i64 i64 i64) (<?> i64)))
(fn copy-close (flags first join ascii used)
  (let* ((dst (copy-row 0)) (path (copy-target first)) (leaf (argument-leaf path))
         (mark (? (& flags 128) 0 (copy-ascii (| (rd dst) flags) ascii)))
         (old (fat-lookup path)))
    (cond ((= (rd (+ dst 2)) 1) (<+> (copy-console-write flags used)))
          ((= (rd (+ dst 2)) 2) (<+> (/= used 0)))
          ((and (= old first) (not join)) (<-> (addr copy-self)))
          ((or (dir-device leaf) (not (fat-consistent))
               (and old (or (& (fat-attr old) 23) (< (fat-file old) 0))))
           (<-> (addr file-denied)))
          ((= used 0) (when old (fat-erase path)) (<+> 0))
          ((not (copy-room used mark)) (<-> (addr disk-space)))
          (t (when mark (wr (+ 0xa00000 used) 26))
             (copy-save (? (or join (= first (addr copy-con))) 0 first) path (+ used mark) flags)))))

; binary is the default for individual transfers. an explicit /a on
; the target writes a single eof without shortening binary input.
(fn copy-diagnostic ((msg i64)) -> i64
  (cond ((= msg (addr file-denied)) (filter-error msg (+ (copy-row 0) 4) 0))
        ((= msg (addr no-file)) (say no-file))
        (msg (dir-error msg)) (t 0)))
(fn copy-many ((flags i64) (row i64) (entry i64) (ascii i64) (count i64)) -> i64
  (? (= entry 0) (copy-summary count 0)
    (progn
      (when (rd (+ row 1)) (write-str (copy-name row entry)) (crlf))
      (match (>>= (copy-stage entry ascii 0) (partial copy-close flags entry 0 (= ascii 1)))
        ((<-> msg)
         (copy-diagnostic msg) (? (= msg (addr no-file)) 0 (copy-summary count 0)))
        ((<+> copied-now)
         (musttail copy-many flags row (copy-next row entry) ascii (+ count copied-now)))))))

; refuse a protected target at the first open, before displaying the
; remaining input names. later occurrences of the destination in a list
; cannot supply the bytes it contained before dos opened it for writing.
(type copy-accept (-> (i64 i64 i64 i64) (<?> i64)))
(fn copy-accept (first entry ascii used)
  (let* ((path (copy-target (? first first entry))) (old (fat-lookup path)))
    (cond ((and first (= ascii 0) (or (= entry (addr copy-con)) (= entry (addr copy-nul))))
           ; coperrp unlinks the output if it was already opened.
           (when (not (rd (+ (copy-row 0) 2))) (copy-close 0 first 1 0 0))
           (<-> (addr copy-binary)))
          ((and first (= old entry))
           (dir-error (addr copy-lost)) (<+> -1))
          ((and (not first) old (& (fat-attr old) 23)) (<-> (addr file-denied)))
          (t (copy-stage entry ascii used)))))

; flshfil has created the output before opening the next input. test
; against the resolved parent and expanded names even on a new file.
(fn copy-alias ((row i64) (name i64) (target i64)) -> i64
  (let ((dst (copy-row 0)))
    (and (= (rd32 (+ row 164)) (rd32 (+ dst 164)))
         (same-word (argument-leaf name) (argument-leaf target)))))
(fn copy-absent ((first i64) (next i64)) -> i64
  (let* ((target (copy-target first)) (name (copy-name next (copy-mask next))))
    (? (copy-alias next name target)
      (progn (write-str name) (crlf) (dir-error (addr copy-lost)) 1) 0)))

; closing flushes once more. when the destination is the first source,
; dos has only sought past that input. an ascii close forces a write.
(type copy-finish (-> (i64 i64 i64 i64 i64) (<?> i64)))
(fn copy-finish (plan first last ascii used)
  (let ((seek (and (= first last) (& plan 16) (not (& plan 64))
                   (copy-ascii (| (rd (copy-row 0)) plan) ascii)
                   (= first (fat-lookup (copy-target first))))))
    (? (or (& plan 128) seek)
      (progn (dir-error (addr copy-lost)) (copy-close (| plan 128) first 1 ascii used))
      (copy-close plan first 1 ascii used))))

; a missing ordinary source leaves the previous file selected. bit 7
; records a repeated destination until the next successful open.
(type copy-gather (-> (i64 i64 i64 i64 i64 i64 i64) (<?> i64)))
(fn copy-gather (plan i entry first last ascii used)
  (let* ((row (copy-row i)) (err (rd32 (+ row 168))))
    (cond
      (err
       (when first (copy-close (| plan 128) first 1 ascii used))
       (<-> err))
      (entry
       (write-str (copy-name row entry)) (crlf)
       (match (copy-accept first entry ascii used)
         ((<-> msg) (<-> msg))
         ((<+> next)
          (musttail copy-gather (? (< next 0) (| plan 128) (& plan (! 128))) i
            (copy-next row entry) (? first first entry) entry ascii (? (< next 0) used next)))))
      ((< i (/ plan 256))
       (let* ((next (copy-row (+ i 1))) (bad (rd32 (+ next 168)))
              (file (? bad 0 (copy-first next)))
              (lost (and first (not bad) (not file) (copy-absent first next))))
         (musttail copy-gather (? lost (| plan 128) plan)
           (+ i 1) file first last (copy-ascii (rd next) ascii) used)))
      (first (copy-finish plan first last ascii used))
      (t (<+> 0)))))

; a wildcard with one literal destination is discovered at the first
; close. copypr2 can emit an intermediate marker before switching to
; concatenation, including when that first file is the only match.
(type copy-implicit (-> (i64 i64 i64 i64) (<?> i64)))
(fn copy-implicit (plan row entry before)
  (let ((after (copy-ascii (| plan (rd (copy-row 0))) before)))
    (write-str (copy-name row entry)) (crlf)
    (>>= (copy-accept 0 entry (copy-initial before after) 0)
      (lambda (n)
        (let ((mark (and (> n 0) (= after 1))))
          (? (not (copy-room n mark)) (<-> (addr disk-space))
            (progn
              (when mark (wr (+ 0xa00000 n) 26))
              (copy-gather plan 1 (copy-next row entry) entry entry (/= after 0) (+ n mark)))))))))

; with ambiguous names on both sides, the first match supplies the
; substitution bytes for every later operand as well as the target.
; error_on_source closes the previous source handle again. immediately
; after the first open this handle belongs to the output. a later
; failure leaves the output valid and terminates the whole search.
(type copy-pair-error (-> (i64 i64 i64 i64 i64) (<?> i64)))
(fn copy-pair-error (plan first i mode used)
  (? (= i 2)
    (progn (filter-error (addr copy-handle) (copy-target first) 0)
           (copy-close plan first 1 mode 0) (<-> 0))
    (<$> (lambda (n) (| n 2)) (copy-close plan first 1 mode used))))

(type copy-pair (-> (i64 i64 i64 i64 i64) (<?> i64)))
(fn copy-pair (plan first i ascii used)
  (let* ((row (copy-row i)) (err (rd32 (+ row 168))) (path (? err 0 (copy-template row first)))
         (mode (copy-ascii (rd row) ascii))
         (entry (cond (err 0) ((rd (+ row 2)) (copy-special row)) (t (fat-lookup path))))
         (alias (and (not err) (not entry) (copy-alias row path (copy-target first)))))
    (unless err (write-str path) (crlf))
    (cond (err (<-> err))
          ((and (not alias) (or (= entry 0) (and (not (rd (+ row 2))) (& (fat-attr entry) 16))))
           (filter-error (? entry (addr file-denied) (addr file-missing)) path 0)
           (copy-pair-error plan first i mode used))
          (t (match (copy-accept first entry mode used)
               ((<-> msg) (<-> msg))
               ((<+> next)
                (let* ((lost (< next 0)) (n (? lost used next)))
                  (? (= i (/ plan 256))
                    (copy-finish (? lost (| plan 128) plan) first 0 mode n)
                    (musttail copy-pair plan first (+ i 1) mode n)))))))))

; searchnext resumes the primary directory cursor, but srctail still
; points into the final operand. the second and later names therefore
; open under that prefix. an unambiguous last operand ends the search.
(type copy-primary (-> (i64 i64 i64 i64) (<?> i64)))
(fn copy-primary (plan prefix entry ascii)
  (let* ((name (copy-name prefix entry))
         (file (? (= prefix (copy-row 1)) entry (fat-lookup name))))
    (write-str name) (crlf)
    (cond ((= file 0) (filter-error (addr file-missing) name 0) (<-> 0))
          ((< plan 512)
           (>>= (copy-accept 0 file ascii 0)
             (lambda (used)
               (crlf) (filter-error (addr file-missing) (+ (addr copy-nul) 11) 0)
               (filter-error (addr copy-handle) (copy-target file) 0) (<-> 0))))
          (t (>>= (copy-accept 0 file ascii 0) (partial copy-pair plan file 2 ascii))))))

(fn copy-pairs ((plan i64) (prefix i64) (entry i64) (ascii i64) (count i64)) -> i64
  (? (= entry 0) (copy-summary count 0)
    (match (copy-primary plan prefix entry ascii)
      ((<-> msg) (copy-diagnostic msg) (copy-summary count 0))
      ((<+> done)
       (let* ((last (copy-row (/ plan 256)))
              (next (? (and (not (& done 2)) (rd (+ last 1))) (copy-next (copy-row 1) entry) 0)))
         (musttail copy-pairs plan last next ascii (+ count (& done 1))))))))

(fn copy-run ((plan i64) (row i64) (entry i64)) -> i64
  (let* ((dst (copy-row 0)) (source (rd (+ row 1))) (target (rd (+ dst 1)))
         (plus (& plan 16)) (join (copy-join plus source target))
         (mode (copy-ascii (rd row) (copy-ascii plan (? plus 1 -1)))))
    (cond ((not join) (copy-many plan row entry mode 0))
          ((and plus source target entry) (copy-pairs plan row entry mode 0))
          (t (match (? plus (copy-gather plan 1 entry 0 0 mode 0)
                          (copy-implicit plan row entry mode))
               ((<-> msg)
                (copy-diagnostic msg)
                (? (or (= msg (addr no-file)) (= msg (addr invalid-drive))
                       (= msg (addr path-not-found)) (= msg (addr invalid-dir))) 0 (copy-summary 0 0)))
               ((<+> count) (copy-summary count 0)))))))

(type copy-sources (-> (i64 i64) (<?> i64)))
(fn copy-sources (plan i)
  (let ((row (copy-row i)))
    (wr32 (+ row 168) 0)
    (match (copy-path row)
      ((<-> msg) (? (= i 1) (<-> msg) (progn (wr32 (+ row 168) msg) (<+> plan))))
      ((<+> value) (? (= i (/ plan 256)) (<+> plan) (musttail copy-sources plan (+ i 1)))))))

(fn copy-dispatch ((plan i64)) -> i64
  (let* ((row (copy-row 1)) (dst (copy-row 0)) (entry (copy-first row)))
    (cond ((not (path-drive-ok (+ dst 4))) (dir-error (addr invalid-drive)))
          ((and (= entry 0) (not (& plan 16)))
           (filter-error (addr file-missing) (copy-name row (copy-mask row)) 0)
           (copy-summary 0 0))
          (t (match (copy-path dst)
               ((<-> msg)
                (? (and entry (/= msg (addr invalid-dir)) (or (& plan 16) (rd (+ row 1))))
                  (progn (write-str (copy-name row entry)) (crlf)) 0)
                (dir-error msg)
                (? (= msg (addr output-create-error)) (copy-summary 0 0) 0))
               ((<+> target) (copy-run plan row entry)))))))

(fn copy-command ((raw i64)) -> i64
  (declare (noinline))
  (wr32 (copy-row 0) 0) (wr32 (+ (copy-row 0) 4) (+ 0x3a41 default-drive))
  (match (>>= (copy-parse raw 0 0) (lambda (plan) (copy-sources plan 1)))
    ((<+> plan) (copy-dispatch plan))
    ((<-> msg)
     (cond ((= msg (addr file-missing))
            (filter-error msg (+ (copy-row 1) 4) 0) (copy-summary 0 0))
           ((= msg (addr copy-self)) (dir-error msg) (copy-summary 0 0))
           (t (copy-diagnostic msg))))))
