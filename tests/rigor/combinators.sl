; Copyright (c) 2026 David Lucius Severus

(include "loader-cases.sl")
; reader <$> is function-first on sysv and value-first on vm and native.
(fn sysv-range ((n i64)) -> i64
  (and (valid-range n) (= ((<$> byte-offset byte-count) n) (+ 256 (* 16 n)))))
(print (do ((i 0 (+ i 1))) ((or (= i 513) (not (sysv-range i))) i)))
