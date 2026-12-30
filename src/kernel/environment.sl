; Copyright (c) 2026 David Lucius Severus

; shared by the command processor, resident utilities and child processes.
(fn after-string ((p i64)) -> i64 (+ p (length-of p) 1))
(fn env-end () -> i64 (do ((p 0x940000 (after-string p))) ((= (rd p) 0) p)))
(fn env-reset () -> i64 (copy-bytes 0x940000 (addr shell-path) (+ 1 (size shell-path))))
(fn equal-name ((a i64) (b i64) (n i64)) -> i64
  (do ((i 0 (+ i 1)))
      ((or (= i n) (/= (fold-case (rd (+ a i))) (fold-case (rd (+ b i))))) (= i n))))
(fn env-find ((p i64) (n i64)) -> i64
  (block found
    (do ((q 0x940000 (after-string q))) ((= (rd q) 0) 0)
      (when (and (= (- (find-char q 61) q) n) (equal-name p q n)) (return found q)))))
(fn set-environment ((args i64)) -> i64
  (let* ((eq (find-char args 61)) (n (- eq args))
         (old (env-find args n)) (end (env-end)))
    (cond ((= (rd args) 0)
           (do ((p 0x940000 (after-string p))) ((= (rd p) 0) 0) (write-str p) (crlf)))
          ((or (= n 0) (/= (rd eq) 61) (= (rd (find-char (+ eq 1) 61)) 61))
            (say syntax-error))
          ((> (+ end (length-of args) 2) 0x940e00) (say no-memory))
          (t (when old (let ((next (after-string old))) (copy-bytes old next (+ 1 (- end next)))))
             (when (or (rd (+ eq 1)) (and (= n 4) (equal-name args (addr key-path) 4)))
               (let ((dest (env-end)))
                 (dotimes (i n) (wr (+ dest i) (fold-case (rd (+ args i)))))
                 (copy-bytes (+ dest n) eq (+ 1 (length-of eq)))
                 (wr (after-string dest) 0)))
             0))))

; path and prompt are ordinary environment entries
(fn assign ((key i64) (value i64)) -> i64
  (let ((n (length-of key)))
    (copy-bytes 0x950400 key n)
    (wr (+ 0x950400 n) 61)
    (copy-bytes (+ 0x950401 n) value (+ 1 (length-of value)))
    (set-environment 0x950400)))
