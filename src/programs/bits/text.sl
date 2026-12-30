; Copyright (c) 2026 David Lucius Severus

; each scan produces a new offset and leaves the input intact
(fn length-of ((p i64)) -> i64
  (let ((n (terminated-length p))) (? (< n 0) 0 n)))
(include "separators.sl")
(fn skip-space ((p i64)) -> i64
  (do ((s p (+ s 1))) ((not (space-byte (rd s))) s)))
(fn word-end ((p i64)) -> i64
  (do ((s p (+ s 1))) ((or (= (rd s) 0) (space-byte (rd s))) s)))
(fn next-word ((p i64)) -> i64 (|> p word-end skip-space))
(fn same-word ((p i64) (q i64)) -> i64
  (declare (noinline))
  (do ((i 0 (+ i 1)))
      ((or (= (rd (+ q i)) 0) (/= (fold-case (rd (+ p i))) (rd (+ q i))))
       (and (= (rd (+ q i)) 0) (or (= (rd (+ p i)) 0) (space-byte (rd (+ p i))))))))
(macro word-is (syntax-rules () ((_ p name) (same-word p (addr name)))))
(fn split-word ((p i64) (dst i64)) -> i64
  (let* ((start (skip-space p)) (end (word-end start)) (n (- end start)))
    (copy-bytes dst start n)
    (wr (+ dst n) 0)
    (skip-space end)))
(fn join-ext ((dst i64) (command i64) (ext i64)) -> i64
  (let ((n (length-of command)))
    (copy-bytes dst command n)
    (copy-bytes (+ dst n) ext 5)
    dst))
(fn has-dot ((p i64)) -> i64
  (do ((s p (+ s 1))
       (dot 0 (case (rd s) ((47 92) 0) (46 1) (otherwise dot))))
      ((= (rd s) 0) dot)))
(fn is-bat ((p i64)) -> i64
  (let ((n (length-of p)))
    (? (< n 4) 0 (same-word (- (+ p n) 4) (addr ext-bat)))))

; wildcard matching keeps the name and extension in distinct fields
(fn match-field ((pat i64) (name i64) (width i64)) -> i64
  (block answer
    (dotimes (i width)
      (let ((c (rd (+ pat i))))
        (when (= c 42) (return answer 1))
        (when (or (= c 46) (= c 0))
          (return answer (do ((k i (+ k 1))) ((or (= k width) (/= (rd (+ name k)) 32)) (= k width)))))
        (unless (or (= c 63) (= (fold-case c) (rd (+ name i)))) (return answer 0))))
    (let ((c (rd (+ pat width)))) (or (= c 46) (= c 0) (= c 42)))))
(fn pattern-match ((pat i64) (entry i64)) -> i64
  (? (= (rd pat) 0) 1
    (let ((dot (do ((p pat (+ p 1))) ((or (= (rd p) 0) (= (rd p) 46)) p))))
      (and (match-field pat entry 8)
           (match-field (? (= (rd dot) 46) (+ dot 1) dot) (+ entry 8) 3)))))
(fn find-char ((p i64) (c i64)) -> i64
  (do ((q p (+ q 1))) ((or (= (rd q) 0) (= (rd q) c)) q)))

(include "../command/shell-rules.sl")

; preserve embedded spaces and separators in a quoted batch argument
(fn item-end ((p i64) (quoted i64)) -> i64
  (let ((c (rd p)))
    (? (or (= c 0) (and (= quoted 0) (shell-delimiter c))) p
      (musttail item-end (+ p 1) (? (= c 34) (not quoted) quoted)))))
(fn argument-end ((p i64)) -> i64 (flip item-end 0 p))
(fn skip-list ((p i64)) -> i64
  (do ((q p (+ q 1))) ((not ((>> rd shell-delimiter) q)) q)))
(fn on-off ((p i64) (n i64)) -> i64
  (cond ((and (= n 2) (equal-name p (addr key-on) n)) 1)
        ((and (= n 3) (equal-name p (addr key-off) n)) 0)
        (t -1)))
(fn next-item ((p i64)) -> i64 (|> p argument-end skip-list))
(fn item-size ((p i64)) -> i64
  ; <**> supplies p to both functions. flip puts the end offset first
  ; in the subtraction, giving (argument-end p) minus p.
  ((<**> argument-end (flip -)) p))
; a slash starts an option on the command line. dos paths also accept
; it as a separator after the caller has collected a complete name.
(fn leaf-start ((p i64) (last i64) (slash i64)) -> i64
  (let ((c (rd p)) (next (+ p 1)))
    (cond ((= c 0) last)
          ((or (= c 58) (= c 92) (and slash (= c 47))) (musttail leaf-start next next slash))
          (t (musttail leaf-start next last slash)))))
(fn path-leaf ((path i64)) -> i64 (leaf-start path path 1))
(fn argument-leaf ((path i64)) -> i64 (leaf-start path path 0))
(fn wildcard ((path i64)) -> i64
  (or (rd (find-char path 42)) (rd (find-char path 63))))

; the double equals comparison is case sensitive
(fn compare-text ((a i64) (b i64) (n i64)) -> i64
  (do ((i 0 (+ i 1))) ((or (>= i n) (/= (rd (+ a i)) (rd (+ b i)))) (= i n))))
