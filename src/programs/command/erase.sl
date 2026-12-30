; Copyright (c) 2026 David Lucius Severus

; tcmd1b parses the operand, then tucode asks once for eleven fcb
; question marks or once per matching file with /p. a bare star
; spans just the stem, unlike dir's implicit extension.
(static erase-sure (Str 72) "All files in directory will be deleted!\r\nAre you sure (Y/N)?")
(static erase-this (Str 24) ",    Delete (Y/N)?")
(fn erase-field ((p i64) (left i64)) -> i64
  (cond ((or (= left 0) (= (rd p) 42)) 1)
        ((= (rd p) 63) (musttail erase-field (+ p 1) (- left 1)))
        (t 0)))
(fn erase-all ((pat i64)) -> i64
  (let ((dot (find-char pat 46)))
    (or (= (rd pat) 0)
        (and (rd dot) (erase-field pat 8) (erase-field (+ dot 1) 3)))))

; do not accept a partial reply on eof. echo the buffered input to
; the same stream as the question, even when both are redirected.
(fn erase-read ((n i64) (c i64)) -> i64
  (cond ((or (< c 0) (= c 3) (= c 26)) -1)
        ((= c 13)
         (emit-char c) (wr (+ 0x900b00 n) 0)
         (? n (|> 0x900b00 skip-space rd fold-case) 0))
        ((and (= c 10) (= n 0)) (musttail erase-read 0 (dos-get 0 1)))
        (t (let ((next (edit-byte 0x900b00 119 n c)))
             (musttail erase-read next (dos-get 0 1))))))
(fn erase-ask ((letter i64) (entry i64) (volume i64)) -> i64
  (? entry
    (progn
      (crlf) (emit-char letter) (emit-char 58) (write-str 0x900400)
      (when (rd 0x900401) (emit-char 92))
      (fat-name entry 0x900500) (write-str 0x900500) (say erase-this))
    (say erase-sure))
  (let* ((c (erase-read 0 (dos-get 0 1))) (answer (erase-decision c)))
    (fat-choose volume)
    (when (and (not entry) (> answer 0) c) (crlf))
    (? (= answer 2) (musttail erase-ask letter entry volume) answer)))

; status 0 means no match, 1 means only protected files and 2 means
; the operation has succeeded. keep the first hard error.
(fn erase-scan ((entry i64) (pat i64) (letter i64) (each i64) (status i64)) -> i64
  (cond ((= entry 0)
         (case status (0 (dir-error (addr no-file))) (1 (dir-error (addr denied)))
           (otherwise (? each (crlf) 0))))
        ((or (& (fat-attr entry) 22) (not (pattern-match pat entry)))
         (musttail erase-scan (fat-next entry) pat letter each status))
        (t (let ((answer (? each (erase-ask letter entry volume-id) 1)))
             (cond ((< answer 0) 0)
                   ((= answer 0) (musttail erase-scan (fat-next entry) pat letter each 2))
                   (t (let* ((ro (& (fat-attr entry) 1)) (next (erase-progress status ro each)))
                        (? (or (< next 0) (and (not ro) (< (fat-file entry) 0)))
                          (dir-error (addr denied))
                          (progn
                            (unless ro (fat-release (fat-head entry)) (wr entry 229))
                            (musttail erase-scan (fat-next entry) pat letter each next))))))))))

(fn erase-matches ((path i64) (dir i64) (pat i64) (each i64)) -> i64
  (let ((letter (volume-letter path)))
    (handle-init)
    (cond ((not (fat-consistent)) (dir-error (addr denied)))
          ((and (not each) (erase-all pat) (/= (erase-ask letter 0 volume-id) 1)) 0)
          (t (when each (fat-logical (drive-row (assign-letter letter)) dir 0x900400))
             (erase-scan ((>> fat-begin fat-visible) dir) pat letter each 0)))))

(fn erase-path ((path i64) (each i64)) -> i64
  (let* ((leaf (path-leaf path)) (whole (fat-resolve path 1))
         (dir (? (>= whole 0) whole (listing-parent path leaf))))
    (cond ((= dir -5) (dir-error (addr denied)))
          ((< dir 0) (dir-error (addr path-not-found)))
          ((dir-device leaf) (dir-error (addr denied)))
          (t (erase-matches path dir (? (>= whole 0) (+ leaf (length-of leaf)) leaf) each)))))

; expand each part separately and reject traversal above the logical
; root before resolving a mask or asking for confirmation.
(fn erase-command ((raw i64)) -> i64
  (declare (noinline))
  (wr32 0x900200 0)
  (match (listing-args 0x900200 raw 16)
    ((<-> error) 0)
    ((<+> flags)
     (? (or (= (rd 0x900200) 0) (drive-only 0x900200)) (dir-error (addr no-file))
       (match (dir-qualify 0 0x900200 0x900c00)
         ((<-> code) (dir-error (addr path-not-found)))
         ((<+> path) (erase-path path (& flags 2))))))))
