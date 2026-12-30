; Copyright (c) 2026 David Lucius Severus

(static errorlevel i64 (declare (mutable)) 0)
(static batch-pos i64 (declare (mutable)) 0)
(static batch-end i64 (declare (mutable)) 0)
(static batch-shift i64 (declare (mutable)) 0)
(fn start-batch ((entry i64) (cmd i64) (args i64)) -> i64
  (let ((n (fat-read entry 0 0x700000 65535)))
    (? (or (< n 0) (/= (fat-length entry) n)) (say read-error)
      (progn
        (copy-bytes 0x950000 cmd (+ 1 (length-of cmd)))
        (copy-bytes 0x950100 args (+ 1 (length-of args)))
        (set batch-shift 0)
        (set batch-pos 0x700000)
        (set batch-end (+ batch-pos n))
        (wr batch-end 0) 0))))
(fn batch-param ((n i64)) -> i64
  (? (= n 0) 0x950000
    (do ((p (skip-list 0x950100) (next-item p)) (i 1 (+ i 1)))
        ((or (>= i n) (= (rd p) 0)) p))))
; musttail reuses the current stack frame for the next input byte.
(fn expand-bytes ((p i64) (out i64) (limit i64) (batch i64)) -> i64
  (cond ((or (= (rd p) 0) (>= out limit)) (wr out 0))
        ((/= (rd p) 37)
          (wr out (rd p)) (musttail expand-bytes (+ p 1) (+ out 1) limit batch))
        (t
          (let* ((start (+ p 1)) (c (rd start))
                 (digit (and batch (>= c 48) (<= c 57)))
                 (end (? digit start (find-char start 37)))
                 ; an unmatched percent drops only itself. preserve
                 ; the remaining bytes, including any redirection.
                 (old (? (rd end) (env-find start (- end start)) 0))
                 (src (cond (digit (batch-param (+ batch-shift (- c 48))))
                            ((= c 37) p) (old (+ old (- end start) 1)) (t 0)))
                 (len (cond (digit (item-size src)) ((= c 37) 1)
                            (src (length-of src)) (t 0)))
                 (amount (shell-take (- limit out) len)))
            (when amount (copy-bytes out src amount))
            (musttail expand-bytes (? (= (rd end) 0) start (+ end 1)) (+ out amount) limit batch)))))
(fn next-line ((p i64)) -> i64
  (do ((s p (+ s 1))) ((and (/= (rd s) 13) (/= (rd s) 10)) s)))
(fn end-line ((p i64)) -> i64
  (do ((s p (+ s 1))) ((or (>= s batch-end) (= (rd s) 13) (= (rd s) 10) (= (rd s) 26)) s)))
(fn batch-read ((dest i64)) -> i64
  (let* ((p batch-pos) (end (end-line p)) (n (fat-lesser 127 (- end p))))
    (copy-bytes dest p n) (wr (+ dest n) 0)
    (set batch-pos (? (= (rd end) 26) batch-end (next-line end))) n))
(fn goto-label ((name i64)) -> i64
  (block found
    (set batch-pos 0x700000)
    (do () ((>= batch-pos batch-end) (say label-missing))
      (batch-read 0x950200)
      (let* ((p (skip-space 0x950200)) (s (skip-space (+ p 1))) (n (shell-label (- (word-end s) s))))
        (when (and (= (rd p) 58) (= (shell-label (length-of name)) n) (equal-name name s n))
          (return found 0))))))

(fn show-path ((args i64)) -> i64
  (let ((path (env-find (addr key-path) 4)))
    (cond ((= (rd16 args) 59) (assign (addr key-path) (+ args 1)))
          ((rd args)
           (dotimes (i (length-of args)) (wr (+ 0x950600 i) (|> (+ args i) rd fold-case)))
           (wr (+ 0x950600 (length-of args)) 0)
           (assign (addr key-path) 0x950600))
          ((and path (rd (+ path 5))) (write-str path) (crlf))
          (t (say no-path) (when (>= redirect 0) (crlf))))))
(include "datetime.sl")
(fn prompt-code ((c i64)) -> i64
  (case (fold-case c)
    (36 (emit-char 36)) (66 (emit-char 124)) (69 (emit-char 27))
    (68 (show-today)) (84 (show-time))
    (71 (emit-char 62)) (72 (emit-char 8)) (76 (emit-char 60))
    (78 (emit-char (+ 65 default-drive))) (80 (show-current (+ 65 default-drive))) (81 (emit-char 61))
    (86 (say short-ver)) (95 (crlf)) (otherwise 0)))
(fn show-prompt () -> i64
  (let ((text (env-find (addr key-prompt) 6)))
    (? (= text 0) (progn (emit-char (+ 65 default-drive)) (emit-char 62))
      (do ((p (+ text 7) (+ p (? (and (= (rd p) 36) (rd (+ p 1))) 2 1))))
          ((= (rd p) 0) 0)
        (? (= (rd p) 36) (prompt-code (rd (+ p 1))) (emit-char (rd p)))))))

; a call suspends the text and positional arguments of its caller
; the environment and working directory remain shared
(static batch-depth i64 (declare (mutable)) 0)
(fn push-batch () -> i64
  (let ((p (batch-frame batch-depth)))
    (wr32 p batch-pos) (wr32 (+ p 4) batch-end) (wr32 (+ p 8) batch-shift)
    (copy-bytes (+ p 16) 0x950000 512)
    (copy-bytes (+ p 1024) 0x700000 (+ 1 (- batch-end 0x700000)))
    (set batch-depth (+ batch-depth 1)) 0))
(fn pop-batch () -> i64
  (set batch-depth (- batch-depth 1))
  (let ((p (batch-frame batch-depth)))
    (set batch-pos (rd32 p)) (set batch-end (rd32 (+ p 4)))
    (set batch-shift (rd32 (+ p 8)))
    (copy-bytes 0x950000 (+ p 16) 512)
    (copy-bytes 0x700000 (+ p 1024) (+ 1 (- batch-end 0x700000))) 0))
(fn batch-ready () -> i64
  (do () ((or (< batch-pos batch-end) (= batch-depth 0)) (< batch-pos batch-end))
    (pop-batch)))

(fn if-clause ((test i64) (neg i64)) -> i64
  (let* ((special (or (word-is test key-exist) (word-is test key-errorlevel)))
         (eq (find-char test 61)))
    (cond (special
           (let* ((value (next-word test)) (rest (split-word value 0x950300))
                  (ok (? (word-is test key-exist) (path-exists 0x950300)
                          (>= errorlevel (parse-number value)))))
             (? (/= ok neg) rest 0)))
          ((/= (rd16 eq) 0x3d3d) (say syntax-error) 0)
          (t (let* ((a (word-end test)) (start (skip-space (+ eq 2)))
                    (end (word-end start)) (len (- (fat-lesser a eq) test))
                    (ok (and (= len (- end start)) (compare-text test start len))))
               (? (/= ok neg) (skip-space end) 0))))))
