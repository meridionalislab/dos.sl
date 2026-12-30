; Copyright (c) 2026 David Lucius Severus

(static copy-self (Str 40) "File cannot be copied onto itself\r\n")

(fn copy-summary ((count i64) (level i64)) -> i64
  (decimal (? (< count 0) 0 count) 9 32) (write-str (+ (addr copied) 9)) level)

; check the newly linked bytes before reporting success or clearing the archive bit.
(fn copy-verify ((cluster i64) (src i64) (left i64)) -> i64
  (? (= left 0) 1
    (let ((n (fat-lesser left fat-unit)))
      (? (compare-text (fat-cluster cluster) src n)
        (musttail copy-verify (fat-link cluster) (+ src n) (- left n)) 0))))
