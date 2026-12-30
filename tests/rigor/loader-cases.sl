; Copyright (c) 2026 David Lucius Severus

(include "../../src/kernel/rules.sl")
(include "../../src/programs/bits/result.sl")
(include "../../src/programs/command/shell-rules.sl")

; map a failed load to a negative dos error. a successful load returns sp.
(fn stack-answer ((r (<?> i64))) -> i64
  (match r ((<-> e) (- 0 e)) ((<+> x) x)))
(fn check-com ((n i64) (span i64)) -> i64
  (let* ((space (? (>= span 4096) 65534 (- (* span 16) 2)))
         (expected (cond ((<= n 0) -11) ((> (+ n 256) space) -8) (t space))))
    (= expected (|> span (partial com-stack n) stack-answer))))

; use noncommuting functions to detect a change in argument order
(fn byte-offset ((x i64)) -> i64 (+ 256 x))
(fn byte-count ((paragraphs i64)) -> i64 (* 16 paragraphs))
(fn difference ((x i64) (y i64)) -> i64 (- x y))
(fn reject-zero ((x i64)) -> i64 (? x x 17))
(fn check-reader ((n i64)) -> i64
  (and (= ((<< byte-offset byte-count) n) (+ 256 (* 16 n)))
       (= ((>> byte-offset byte-count) n) (* 16 (+ n 256)))
       (= ((<&> byte-offset byte-count) n) (+ 256 (* 16 n)))
       (= ((<*> difference byte-offset) n) -256)
       (= ((<> difference byte-offset) n) -256)
       (= ((<**> byte-offset (flip difference)) n) 256)
       (= ((<|> byte-count reject-zero) n) (? n (* 16 n) 17))
       (= ((>>= byte-offset difference) n) 256)))
(fn valid-range ((i i64)) -> i64
  (and (check-com i 17) (check-com i 32) (check-com (+ i 65024) 4096)
       (check-reader i)))
