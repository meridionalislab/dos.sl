; Copyright (c) 2026 David Lucius Severus

(include "../programs/append/append-rules.sl")

(theorem append-enabled () (== i64 (append-allow 0x3001 1 1 0) 1) (refl))
(theorem append-disabled () (== i64 (append-allow 0xb000 0 0 0) 0) (refl))
(theorem append-local () (== i64 (append-allow 1 0 0 0) 1) (refl))
(theorem append-no-drive () (== i64 (append-allow 0x2001 1 0 0) 0) (refl))
(theorem append-no-path () (== i64 (append-allow 0x1001 0 1 0) 0) (refl))
(theorem append-drive-path () (== i64 (append-allow 0x1001 1 0 0) 0) (refl))
(theorem append-x-off () (== i64 (append-allow 0x7001 0 0 1) 0) (refl))
(theorem append-x-on () (== i64 (append-allow 0x8001 0 0 1) 1) (refl))
(theorem append-switches () (== i64
  (append-mode (append-mode 0x7001 0x8000 1) 0x2000 0) 0xd001) (refl))
(theorem append-longest () (== i64 (append-fits 114 1 12) 1) (refl))
(theorem append-terminator () (== i64 (append-fits 115 1 12) 0) (refl))
(theorem append-separator () (== i64 (append-fits 115 0 12) 1) (refl))
(append-allow 0x3001 0 0 0)
