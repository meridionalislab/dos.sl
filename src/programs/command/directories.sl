; Copyright (c) 2026 David Lucius Severus

; command's cd, md, rd and truename share the positional parser. preserve
; the spelling of a rejected token and fold the accepted path exactly once.
(static dir-exists (Str 32) "Directory already exists\r\n")
(static dir-remove (Str 64) "Invalid path, not directory,\r\nor directory not empty\r\n")
(static dir-current (Str 48) "Attempt to remove current directory - ")

(fn directory-key ((cmd i64) (name i64) (width i64)) -> i64
  (and (equal-name cmd name width)
       (case (rd (+ cmd width)) ((0 34 43 44 46 47 59 61 92) 1) (otherwise 0))))
(fn directory-code ((cmd i64)) -> i64
  (cond ((directory-key cmd (addr key-cd) 2) 12)
        ((directory-key cmd (addr key-md) 2) 22)
        ((directory-key cmd (addr key-rd) 2) 32)
        ((directory-key cmd (addr key-chdir) 5) 15)
        ((directory-key cmd (addr key-mkdir) 5) 25)
        ((directory-key cmd (addr key-rmdir) 5) 35)
        ((directory-key cmd (addr key-true) 8) 48) (t 0)))

; a second token fails before any directory is changed. drive selection
; errors on the first token take precedence over a trailing argument.
(type directory-args (-> (i64 i64) (<?> i64)))
(fn directory-args (path end)
  (let ((next (|> (filename-next end 0) parser-skip)))
    (cond ((and (= (rd (+ path 1)) 58) (not (drive-letter (rd path)))) (<-> 0))
          ((rd next) (filename-check next (filename-end next) 2))
          (t (pure path)))))

(fn dir-error ((message i64)) -> i64 (filter-error 0 message 1) 0)
(fn dir-failure ((op i64) (raw i64) (error i64)) -> i64
  (case op
    (1 (dir-error (addr invalid-dir))) (2 (dir-error (addr create-error)))
    (3 (dir-error (addr dir-remove)))
    (otherwise (filter-error (? (= error 2) (addr file-missing) (addr file-bad-dir)) raw 0))))
(fn dir-action ((op i64) (raw i64) (name i64)) -> i64
  (case op
    (1 (cond ((fat-chdir name) 0)
             ((fat-lookup name) (filter-error (addr file-denied) raw 0))
             (t (dir-error (addr invalid-dir)))))
    (2 (? (fat-mkdir name) 0
         (let ((entry (fat-lookup name)))
           (dir-error (? (and entry (= (& (fat-attr entry) 22) 16))
                        (addr dir-exists) (addr create-error))))))
    (3 (cond ((wildcard name) (filter-error (addr dir-current) raw 0))
             ((fat-rmdir name) 0)
             (t (let* ((dir (fat-resolve name 1)) (row (drive-row (drive-of name))))
                  (? (and (= dir (rd16 (+ row 4))) (= volume-id (row-volume row 0)))
                    (filter-error (addr dir-current) raw 0) (dir-error (addr dir-remove)))))))
    (otherwise (crlf) (write-str (dir-physical raw name 0x900500)) (crlf))))

(fn dir-execute ((op i64) (path i64)) -> i64
  (cond ((and (= op 1) (or (= (rd path) 0) (drive-only path)))
         (show-current (? (rd path) (rd path) (+ default-drive 65))) (crlf))
        ((and (or (= op 2) (= op 3)) (drive-only path)) (dir-failure op path 3))
        (t (match (dir-qualify op path 0x900400)
             ((<-> code) (dir-failure op path code))
             ((<+> name) (dir-action op path name))))))
(fn directory-command ((code i64) (line i64)) -> i64
  (declare (noinline))
  (let* ((op (/ code 10)) (args (+ line (% code 10))) (p (parser-skip args)) (path 0x900200))
    (wr16 path 0)
    (? (= (rd p) 0)
      (? (or (= op 2) (= op 3)) (dir-error (addr no-arg)) (dir-execute op path))
      (let ((end (filename-end p)))
        (match (>>= (filename-parse p end 1 path) (partial directory-args path))
          ((<+> name) (dir-execute op name))
          ((<-> message)
           (cond ((= message 0) (dir-error (addr invalid-drive)))
                 ((= (rd path) 0) (filename-report message args end))
                 (t (let ((next (parser-skip (filename-next end 0))))
                      (filename-report message next (filename-end next)))))))))))
