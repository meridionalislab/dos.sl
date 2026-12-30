; Copyright (c) 2026 David Lucius Severus

; the second slangas unit contains the guest cpu and dos entry points.
; the boot wrapper links the units into one payload at 200000h.
(image (target x86-64) (origin 0x280000) (entry "guest_start")
  (section ".text" (align 16) (keep))
  (section ".rodata" (align 16) (keep))
  (section ".data" (align 16) (keep))
  (section ".symbols" (align 4) (keep))
  (assert (<= (+ (origin) (image-size)) 0x300000) "utility overlap"))
