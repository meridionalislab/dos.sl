; Copyright (c) 2026 David Lucius Severus

; only production images link the sys, format /b and fdisk guest code.
; the standalone cpu and fat fixtures use the same multiboot entry.
(extern-static system-boot (Array u8 832) "_binary_msboot_bin_start")
(fn stage-boot-record () -> i64
  (dotimes (i 512) (region-at sys u8 i (at system-boot i)))
  (dotimes (i 102) (region-at format u8 i (at system-boot (+ i 512))))
  (dotimes (i 218) (region-at fdisk u8 i (at system-boot (+ i 614))))
  218)
