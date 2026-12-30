; Copyright (c) 2026 David Lucius Severus

(include "more-rules.sl")

(static key-more (Str 8) "MORE")
(static more-msg (Str 16) "-- More --")

; the page prompt reads the console even when input comes from a pipe
(fn more-pause () -> i64
  (let ((saved redirect))
    (set redirect -1)
    (say more-msg)
    (read-key)
    (crlf) (crlf)
    (set redirect saved) 0))

; the column for tab expansion follows the dos character service
; the independent page counters follow the original filter
(fn more-chunk ((p i64) (end i64) (pos i64)) -> i64
  (cond ((>= p end) pos)
        ((= (rd p) 26) 0)
        (t (let* ((c (rd p)) (next (more-step pos c ansi-width)))
             (cooked-byte c)
             (when (more-stop next) (more-pause))
             (musttail more-chunk (+ p 1) end (more-resume next))))))
(fn more-read ((pos i64)) -> i64
  (let ((n (filter-read 0 0xa00000 4096)))
    (? (<= n 0) 0
      (let ((next (more-chunk 0xa00000 (+ 0xa00000 n) pos)))
        (? next (musttail more-read next) 0)))))
(fn more-command () -> i64
  (declare (noinline))
  (handle-init)
  (set dos-column 0)
  (crlf)
  (more-read 257))
