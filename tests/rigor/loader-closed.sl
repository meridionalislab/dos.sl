; Copyright (c) 2026 David Lucius Severus

; keep the result computation private and the entry free of i/o.
(include "loader-cases.sl")
(do ((i 0 (+ i 1))) ((or (= i 513) (not (valid-range i))) i))
