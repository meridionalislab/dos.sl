; Copyright (c) 2026 David Lucius Severus

(include "../kernel/error-rules.sl")
(theorem error-open () (== i64 (error-detail 5 (error-locus 0x3d)) 0x020303) (refl))
(theorem error-attr () (== i64 (error-detail 5 (error-locus 0x5a)) 0x010303) (refl))
(theorem error-allocator () (== i64 (error-detail 8 1) 0x050104) (refl))
(theorem error-share () (== i64 (error-detail 32 1) 0x020a02) (refl))
(theorem error-lock () (== i64 (error-detail 33 1) 0x020a02) (refl))
(theorem error-critical () (== i64 (error-detail 83 2) 0x010d04) (refl))
(theorem error-preserve () (== i64 (error-cx 0x050104 0xf1aa) 0x05aa) (refl))
(error-detail 2 1)
