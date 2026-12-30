; Copyright (c) 2026 David Lucius Severus

; filesys.c has a void entry point. the us build leaves distinct low
; bytes after status, detach and attach. only parser failures call exit(1).
(defn fs-status ((count i64) (detach i64)) i64
  (? (< count 2) 202 (? (and (= count 2) detach) 44 132)))
