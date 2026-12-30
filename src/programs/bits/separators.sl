; Copyright (c) 2026 David Lucius Severus

; common byte classes for the dos command tail parser.
(fn space-byte ((v i64)) -> i64 (or (= v 32) (= v 9)))
(fn assign-separator ((c i64)) -> i64 (case c ((43 44 59 61) 1) (otherwise 0)))
(fn assign-stop ((c i64)) -> i64 (or (= c 0) (= c 47) (space-byte c)))
