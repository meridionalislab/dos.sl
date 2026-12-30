; Copyright (c) 2026 David Lucius Severus

(static key-diskcopy (Str 16) "DISKCOPY")
(fn dc-safe-target ((src i64) (dst i64) (heads i64)) -> i64
  (and (= (dc-count src) (dc-count dst)) (dc-source-fat src)
       (or (= src dst) (and (/= dst 0x1000000) (< stdout-file 0x2000000))
           (and (= stdout-file 0) (= heads (dc-sides src))
                (dc-same (+ src 11) (+ dst 11) 17)))))
(fn dc-copy ((src i64) (dst i64) (tracks i64) (heads i64) (sectors i64)) -> i64
  (declare (noinline))
  (unless (= src dst)
    (unless (= (dc-geometry dst) tracks) (say dc-formatting))
    (dotimes (track tracks)
      (dotimes (head heads)
        (let ((offset (dc-offset track head (dc-sides src) sectors)))
          (copy-bytes (+ dst offset) (+ src offset) (* sectors 512)))))
    (cond ((= dst 0x1000000) (fat-forget-paths))
          ((= heads (dc-sides src)) (fat-reload-secondary))
          (t (fat-forget-secondary))))
  (auto serial (dc-has-serial src))
  (when serial (refresh-clock) (wr32 (+ dst 39) (dc-serial (date-parts today) ticks)))
  (? (< (? (= dst 0x1000000) (disk-commit) (secondary-commit)) 0)
    (progn (say dc-fault) (say dc-copy-ended))
    (when serial
      (crlf) (write-str (+ (addr serial-title) 1))
      (hex-word (rd16 (+ dst 41))) (emit-char 45) (hex-word (rd16 (+ dst 39))) (crlf)))
  0)
