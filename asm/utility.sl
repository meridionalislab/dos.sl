; Copyright (c) 2026 David Lucius Severus

; keep the larger command implementations in their own slangas unit.
; the command table in the shell references these entry points by name.
(image (target x86-64) (origin 0x300000) (entry "edlin")
  (section ".text" (align 16) (keep))
  (section ".rodata" (align 16) (keep))
  (section ".data" (align 16) (keep))
  (section ".symbols" (align 4) (keep))
  (assert (<= (+ (origin) (image-size)) 0x380000) "kernel stack overlap"))
