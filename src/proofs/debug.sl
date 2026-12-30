; Copyright (c) 2026 David Lucius Severus

(include "../programs/debug/debug-rules.sl")

(theorem dbg-range-end () (== i64 (dbg-distance 65520 16 1) 16) (refl))
(theorem dbg-range-long () (== i64 (dbg-distance 65520 17 1) 0) (refl))
(theorem dbg-last-byte () (== i64 (dbg-distance 65535 65535 0) 1) (refl))
(theorem dbg-range-reversed () (== i64 (dbg-distance 257 256 0) 0) (refl))
(theorem dbg-segment-size () (== i64 (dbg-distance 0 0 1) 65536) (refl))
(theorem dbg-full-rotation () (== i64 (dbg-distance 256 0 1) 65536) (refl))
(theorem dbg-next-byte () (== i64 (dbg-next 0x1234ffff 1) 0x12340000) (refl))
(theorem dbg-move-overlap () (== i64 (dbg-backward 256 16 271) 1) (refl))
(theorem dbg-move-touch () (== i64 (dbg-backward 256 16 272) 0) (refl))
(theorem dbg-blank () (== i64 (dbg-ascii 32) 32) (refl))
(theorem dbg-del () (== i64 (dbg-ascii 127) 46) (refl))
(theorem dbg-lowercase () (== i64 (dbg-digit 102) 15) (refl))
(theorem dbg-nonhex () (== i64 (dbg-digit 103) -1) (refl))
(theorem dbg-field () (== i64 (dbg-val (dbg-word 0x1234 0xffffabcd)) 0xffffabcd) (refl))
(theorem dbg-cursor () (== i64 (dbg-rest (dbg-word 0x1234 0xffffabcd)) 0x1234) (refl))

(dbg-distance 65535 65535 0)
