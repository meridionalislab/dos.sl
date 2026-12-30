; Copyright (c) 2026 David Lucius Severus

; us replace follows ibm and microsoft's cmd/replace/replace.c.
(include "replace-rules.sl")
(static key-replace (Str 8) "REPLACE")
(static rp-source (Str 32) "Source path required\r\n")
(static rp-conflict (Str 40) "Invalid parameter combination\r\n")
(static rp-none (Str 24) "\r\nNo files replaced\r\n")
(static rp-empty (Str 24) "\r\nNo files added\r\n")
(static rp-replacing (Str 16) "\r\nReplacing ")
(static rp-adding (Str 16) "\r\nAdding ")
(static rp-replaced (Str 24) " file(s) replaced\r\n")
(static rp-added (Str 24) " file(s) added\r\n")
(static rp-missing (Str 24) "\r\nNo files found - ")
(static rp-ask (Str 16) "\r\nReplace ")
(static rp-add (Str 16) "\r\nAdd ")
(static rp-answer (Str 16) "? (Y/N)")

(type rp-option (-> (i64 i64 i64) (<?> i64)))
(fn rp-option (flags p end)
  (let ((bit (replace-switch (fold-case (rd (+ p 1))))))
    (cond ((or (= bit 0) (& flags bit)) (<-> (addr file-switch)))
          ((= (- end p) 2) (<+> (| flags bit)))
          ((and (= (- end p) 3) (= (rd (+ p 2)) 58)) (<-> (addr file-parameter)))
          (t (<-> (addr file-switch))))))

(fn rp-unquote ((p i64) (dest i64)) -> i64
  (let ((c (rd p)))
    (unless (= c 34) (wr dest c))
    (? (= c 0) 0x970700 (musttail rp-unquote (+ p 1) (+ dest (/= c 34))))))

; check repeated switches as read. conflicts wait until both operands
; and all switches have passed the dos command tail parser.
(type rp-parse (-> (i64 i64 i64) (<?> i64)))
(fn rp-parse (p count flags)
  (? (= (rd p) 0)
    (cond ((= count 0) (<-> (addr rp-source)))
          ((replace-conflict flags) (<-> (addr rp-conflict)))
          (t (<+> flags)))
    (let* ((end (filename-end p)) (switch (= (rd p) 47))
           (item (? switch (rp-option flags p end)
                   (filename-parse p end count (? count 0x970100 0x970000)))))
      (match item
        ((<-> msg) (filename-report (? (= msg (addr file-format)) (addr file-parameter) msg) p end) (<-> 0))
        ((<+> value)
          (musttail rp-parse (parser-skip (filename-next end 1))
            (? switch count (+ count 1)) (? switch value flags)))))))

; a full disk skips one file and still allows later, smaller files to fit.
; keep the first error alongside the number of completed transfers.
(deftype ReplaceTotal () (sum (Replaced i64 i64)))
(fn rp-zero () -> ReplaceTotal (variant Replaced 0 0))
(fn rp-credit ((total ReplaceTotal)) -> ReplaceTotal
  (match total ((Replaced n err) (variant Replaced (+ n 1) err))))
(fn rp-skip-full ((total ReplaceTotal)) -> ReplaceTotal
  (match total ((Replaced n err) (variant Replaced n 8))))
(fn rp-summary ((flags i64) (level i64) (total ReplaceTotal)) -> i64
  (match total
    ((Replaced count err)
      (? (= count 0) (write-str (? (& flags 1) (addr rp-empty) (addr rp-none)))
        (progn (crlf) (decimal count 0 0)
          (write-str (? (& flags 1) (addr rp-added) (addr rp-replaced)))))
      (? err err level))))

(static rp-same (Str 40) "File cannot be copied onto itself - ")
(static rp-full (Str 32) "Insufficient disk space - ")

; keep the typed spelling for failed lookups. a bare source directory
; is a file search, so it must not acquire an implicit wildcard.
(fn rp-expand ((arg i64) (dest i64)) -> i64
  (let* ((drive (= (rd (+ arg 1)) 58)) (start (+ arg (? drive 2 0)))
         (root (= (rd start) 92)) (valid-drive (path-drive-ok arg))
         (base (cond (root 2) ((not valid-drive) 3)
                     (t (+ 2 (fat-drive-cwd (drive-of arg) (+ dest 2))))))
         (offset (? (> base 3) (+ base 1) base))
         (width (length-of start)))
    (wr dest (? drive (rd arg) (+ default-drive 65)))
    (wr16 (+ dest 1) 0x5c3a)
    (when (> base 3) (wr (+ dest base) 92))
    (copy-bytes (+ dest offset) start (+ 1 width))
    (+ offset width)))

(fn rp-detail ((msg i64) (path i64)) -> i64
  (write-str msg) (write-str path) (crlf))

(type rp-stop (-> (i64 ReplaceTotal i64) (<?> ReplaceTotal)))
(fn rp-stop (flags count code)
  (<-> (rp-summary flags code count)))

; the question goes to stderr. int 21h service 08h reads a single key
; without echo, including when input comes from a redirected file.
(fn rp-confirm ((flags i64)) -> i64
  (filter-error (? (& flags 1) (addr rp-add) (addr rp-ask)) 0x970400 1)
  (filter-error 0 (addr rp-answer) 1)
  (let ((c (dos-get 0 1)))
    (? (or (< c 0) (= c 3)) -1
      (case (fold-case c) (78 0) (89 1) (otherwise (musttail rp-confirm flags))))))

; dos discards a short replacement and continues to the next file.
; only a confirmed shortage on a valid target can remove the old entry.
(type rp-store (-> (i64 i64 i64 ReplaceTotal) (<?> ReplaceTotal)))
(fn rp-store (flags source old count)
  (declare (noinline))
  (block done
    (auto name 0x970400)
    (auto attr (? old (fat-attr old) 0))
    (auto bytes (fat-length source))
    (rp-detail (? (& flags 1) (addr rp-adding) (addr rp-replacing)) name)
    (when (or (and old (or (& attr 22) (and (& attr 1) (not (& flags 4)))
                           (< (fat-file old) 0)))
              (/= (fat-read source 0 0xa00000 bytes) bytes))
      (rp-detail (addr file-denied) name)
      (return done (rp-stop flags count 5)))
    (when (& attr 1) (wr (+ old 11) (& attr 254)))
    (auto out (fat-write-entry name 0xa00000 bytes 0))
    (when (& attr 1) (wr (+ old 11) (| (fat-attr old) 1)))
    (unless out
      (when (and old (= old (fat-lookup name))
                 (> (fat-ceil bytes fat-unit) (+ (fat-file old) (fat-available))))
        (fat-release (fat-head old)) (wr old 229))
      (filter-error (addr rp-full) name 0)
      (return done (<+> (rp-skip-full count))))
    (wr32 (+ out 22) (rd32 (+ source 22)))
    (<+> (rp-credit count))))

(type rp-file (-> (i64 i64 i64 i64 ReplaceTotal) (<?> ReplaceTotal)))
(fn rp-file (flags source old used count)
  (cond ((and old (not (replace-selected flags (rd32 (+ source 22)) (rd32 (+ old 22)))))
         (<+> count))
        ((> (+ used (fat-name source (+ 0x970400 used))) 127)
         (rp-detail (addr file-bad-dir) 0x970400) (rp-stop flags count 3))
        ((= source old) (filter-error (addr rp-same) 0x970400 0) (<+> count))
        (t (case (? (& flags 2) (rp-confirm flags) 1)
             (-1 (rp-stop flags count 1))
             (0 (<+> count))
             (otherwise (rp-store flags source old count))))))

; /a enumerates source names. existing visible files and directories
; in the destination both suppress an addition.
(type rp-add-files (-> (i64 i64 i64 i64 ReplaceTotal) (<?> ReplaceTotal)))
(fn rp-add-files (flags first dir used start)
  (declare (noinline))
  (block done
    (do ((entry first (fat-next entry))
         (count start
           (? (and (fcb-visible entry 0) (fcb-match 0x970601 entry)
                    (= (fcb-find entry 16 dir 0 0) 0))
             (let ((old (fcb-find entry 22 dir 0 0)))
               (match (rp-file flags entry old used count)
                 ((<-> code) (return done (<-> code))) ((<+> n) n)))
             count)))
        ((= entry 0) (<+> count)))))

; replace visits the target in physical directory order, descending at
; the child entry. resolve each candidate against the one source folder.
(type rp-walk (-> (i64 i64 i64 i64 ReplaceTotal) (<?> ReplaceTotal)))
(fn rp-walk (flags source dir used start)
  (declare (noinline))
  (block done
    (unless (walk-mark dir) (return done (rp-stop flags start 3)))
    (do ((entry (|> dir fat-begin fat-visible) (fat-next entry))
         (count start
           (cond ((or (= (rd entry) 46) (& (fat-attr entry) 6)) count)
                 ((& (fat-attr entry) 16)
                  (? (not (& flags 8)) count
                    (let ((head (fat-head entry)) (end (+ used (fat-name entry (+ 0x970400 used)))))
                      (when (or (> end 126) (< (fat-chain head) 1) (/= (fat-parent head) dir))
                        (rp-detail (addr file-bad-dir) 0x970400)
                        (return done (rp-stop flags count 3)))
                      (wr16 (+ 0x970400 end) 92)
                      (match (rp-walk flags source head (+ end 1) count)
                        ((<-> code) (return done (<-> code))) ((<+> n) n)))))
                 ((fcb-match 0x970601 entry)
                  (let ((file (fcb-find entry 0 source 0 0)))
                    (? (= file 0) count
                      (match (rp-file flags file entry used count)
                        ((<-> code) (return done (<-> code))) ((<+> n) n)))))
                 (t count))))
        ((= entry 0) (<+> count)))))

; expand relative dot and parent destinations to the current or parent
; directory. leave an explicit absolute path as the user typed it.
(type rp-target (-> (i64 i64) (<?> ReplaceTotal)))
(fn rp-target (flags source)
  (declare (noinline))
  (block done
    (auto arg 0x970100)
    (auto path 0x970400)
    (auto n (rp-expand arg path))
    (when (and (not (path-drive-ok arg)) (/= (rd (+ arg 2)) 92))
      (filter-error (addr file-drive) path 0) (return done (rp-stop flags (rp-zero) 15)))
    (auto dir (fat-resolve path 1))
    (when (< dir 0)
      (when (& flags 1) (return done (<+> (rp-zero))))
      (rp-detail (addr file-bad-dir) path) (return done (rp-stop flags (rp-zero) 3)))
    (auto first (+ arg (? (= (rd (+ arg 1)) 58) 2 0)))
    (auto end
      (? (= (rd first) 46)
        (+ 2 (fat-ascend dir (+ path 2) 0)) n))
    (auto used
      (? (= (rd (+ path end -1)) 92) end (progn (wr16 (+ path end) 92) (+ end 1))))
    (? (& flags 1) (rp-add-files flags (|> source fat-begin fat-visible) dir used (rp-zero))
      (progn (walk-begin) (rp-walk flags source dir used (rp-zero))))))

(type rp-origin (-> (i64) (<?> i64)))
(fn rp-origin (flags)
  (declare (noinline))
  (block done
    (auto path 0x970200)
    (auto n (rp-expand 0x970000 path))
    (auto leaf (argument-leaf path))
    (auto saved (rd leaf))
    (fcb-parse-name leaf (+ path n 1) 0x970600 0)
    (wr leaf 0)
    (auto dir (fat-resolve path 1))
    (wr leaf saved)
    (when (or (< dir 0) (= saved 0) (> n 127))
      (rp-detail (addr file-bad-dir) path) (return done (<-> (rp-summary flags 3 (rp-zero)))))
    (when (= (fcb-find 0x970601 0 dir 0 0) 0)
      (rp-detail (addr rp-missing) path) (return done (<-> 2)))
    (<+> dir)))

(fn replace-command ((args i64)) -> i64
  (declare (noinline))
  (handle-init)
  (wr16 0x970100 0)
  (match (rp-parse (parser-skip (rp-unquote args 0x970700)) 0 0)
    ((<-> msg) (? msg (filter-error 0 msg 11) 11))
    ((<+> flags)
      (progn
        (when (& flags 32) (filter-error 0 (addr pause-msg) 0) (dos-get 0 1))
        (match (<$> (partial rp-summary flags 0) (>>= (rp-origin flags) (partial rp-target flags)))
          ((<-> code) code)
          ((<+> code) code))))))
