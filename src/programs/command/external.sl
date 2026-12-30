; Copyright (c) 2026 David Lucius Severus

; resolve executable names in the command processor search order
(fn by-extension ((suffix i64) (dest i64) (name i64)) -> i64
  (|> (join-ext dest name suffix) fat-lookup))
(fn try-directory ((cmd i64) (dst i64)) -> i64
  (block found
    (when (has-dot cmd)
      (let ((ext (- (+ cmd (length-of cmd)) 4)))
        (unless (and (>= ext cmd) (or (word-is ext ext-com) (word-is ext ext-exe) (word-is ext ext-bat)))
          (return found 0)))
      (copy-bytes dst cmd (+ 1 (length-of cmd)))
      (return found (fat-lookup dst)))
    ; <|> stops at the first nonzero result. later extensions cannot
    ; overwrite the name in dst once a directory entry matches.
    ((<|> (partial by-extension (addr ext-com) dst)
          (<|> (partial by-extension (addr ext-exe) dst)
               (partial by-extension (addr ext-bat) dst))) cmd)))

; finish each directory before considering the next path component
(fn search-path ((p i64) (cmd i64) (dst i64)) -> i64
  (let* ((end (find-char p 59)) (n (- end p)) (m (length-of cmd)))
    (block done
      (when (and (> n 0) (<= (+ n m) 126))
        (copy-bytes 0x950500 p n)
        (wr (+ 0x950500 n) 92)
        (copy-bytes (+ 0x950501 n) cmd (+ m 1))
        (let ((entry (try-directory 0x950500 dst)))
          (when entry (return done entry))))
      (? (= (rd end) 0) 0 (musttail search-path (+ end 1) cmd dst)))))
(fn find-program ((cmd i64) (dst i64)) -> i64
  (let ((entry (try-directory cmd dst)) (path (env-find (addr key-path) 4)))
    (? (or entry (= path 0) (rd (find-char cmd 92)) (rd (find-char cmd 47)) (rd (find-char cmd 58)))
      entry (search-path (+ path 5) cmd dst))))

(static exec-denied (Str 24) "Access denied \r\n")
(fn external-command ((cmd i64) (args i64) (state i64)) -> i64
  (declare (noinline))
  (let* ((name 0x900500) (entry (find-program cmd name)))
    (cond ((= entry 0) (filter-error 0 (addr bad-command) 1) state)
          ((& (fat-attr entry) 16) (say exec-denied) state)
          ((is-bat name) (start-batch entry cmd args) state)
          (t (set verify-write (& (ash state -2) 1))
             (set check-break (& (ash state -1) 1))
             (let* ((absolute (? (< (full-name name 0x931500) 0) name 0x931500))
                    (rc (execute-file entry absolute args)))
               (set errorlevel (? (< rc 0) 1 rc))
               (case rc (-8 (say no-memory)) (-11 (say bad-format)) (otherwise 0))
               (shell-switches state check-break verify-write))))))

(fn call-batch ((cmd i64) (args i64)) -> i64
  (let* ((name 0x900500) (entry (find-program cmd name)))
    (cond ((or (= entry 0) (not (is-bat name))) (filter-error 0 (addr bad-command) 1))
          ((>= batch-depth 29) (say no-memory))
          ((or (< (fat-file entry) 0) (> (fat-length entry) 65535)) (say read-error))
          (t (when batch-end (push-batch)) (start-batch entry cmd args)))))
