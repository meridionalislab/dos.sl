; Copyright (c) 2026 David Lucius Severus

(static key-diskcomp (Str 16) "DISKCOMP")

(fn dc-match ((src i64) (dst i64) (size i64) (boot i64)) -> i64
  (? (and boot (dc-has-serial dst))
    (and (dc-same src dst 39) (dc-same (+ src 43) (+ dst 43) (- size 43)))
    (dc-same src dst size)))

(fn dc-compare ((src i64) (dst i64) (tracks i64) (heads i64) (sectors i64)) -> i64
  (do ((i 0 (+ i 1))
       (errors 0
         (let ((head (% i heads)) (track (/ i heads)))
           (? (dc-match (dc-at src track head) (dc-at dst track head) (* sectors 512) (= i 0))
             errors
             (progn (say dc-error) (decimal head 0 0) (say dc-track) (decimal track 0 0)
                    (crlf) (+ errors 1))))))
      ((= i (* tracks heads)) (unless errors (say dc-ok)) 0)))
