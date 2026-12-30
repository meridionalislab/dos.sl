; Copyright (c) 2026 David Lucius Severus

(include "../programs/mem/mem-rules.sl")

(theorem mem-transient () (== i64 (mem-capacity 0xa000 0x1000) 589824) (refl))
(theorem mem-reference () (== i64 (mem-capacity 0x9fc0 0x0fde) 589344) (refl))
(theorem mem-last-paragraph () (== i64 (mem-capacity 0xa000 0x9fff) 16) (refl))
(theorem mem-no-room () (== i64 (mem-capacity 0x9fff 0xa000) 0) (refl))
(theorem mem-absent () (== i64 (mem-next 0x2410 0 0x3103 26) 0x2410) (refl))
(theorem mem-installed () (== i64 (mem-next 0x2410 1 0x3103 26) 0x311d) (refl))
(theorem mem-short () (== i64 (mem-clip 7 11) 11) (refl))
(theorem mem-diagnostic () (== i64 (mem-clip 7 48) 47) (refl))
(mem-capacity 0xa000 0x1000)
