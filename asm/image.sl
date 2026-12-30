; Copyright (c) 2026 David Lucius Severus

(image (target x86-64) (origin 0x100000) (entry "boot32")
  (section ".multiboot" (align 4) (keep))
  (section ".dos" (at 0x200000) (keep))
  (section ".bss" (align 4096) (zero))
  (stack "bootstrap" 16384) (stack "kernel" 262144)
  (assert (<= (address "kernel.end") 0x400000) "reserve memory for the disk module"))

(include "../src/platform.sl")
(fn ems-bus () -> i64 0x600000)
(include "../src/boot-record.sl")
(include "../src/drivers/ata/ata.sl")
(include "../src/drivers/emm386/page-frame.sl")
; the external symbol names the start of the linked assembly payload
(type enter-asm (-> (i64) i64))
(extern-fn enter-asm "_binary_bin_asm_bin_start" 1)
; link resolves each callback at build time. after the module copy,
; store the addresses in the six slots used by the assembly payload.
(fn dos-main ((n i64)) -> i64
  (stage-boot-record)
  (wr32 0x4fffe8 (->i64 (link u32 (address "frame_bind"))))
  (wr32 0x4fffec (->i64 (link u32 (address "fixed_io"))))
  (wr32 0x4ffff0 (->i64 (link u32 (address "disk_commit"))))
  (wr32 0x4ffff4 (->i64 (link u32 (address "disk_probe"))))
  (wr32 0x4ffff8 (->i64 (link u32 (address "disk_secondary"))))
  (wr32 0x4ffffc (->i64 (link u32 (address "secondary_commit"))))
  (enter-asm n))
(include "../src/boot.sl")
