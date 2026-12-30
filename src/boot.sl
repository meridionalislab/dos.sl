; Copyright (c) 2026 David Lucius Severus

; request aligned modules and memory totals from the multiboot loader.
; link fills in the final addresses, including both reserved stacks.
(static multiboot (Array u32 8)
  (declare (used) (section ".multiboot"))
  (arr (0x1badb002 65539 0xe4514ffb
        (link u32 (start ".multiboot"))
        (link u32 (origin))
        (link u32 (+ (image-size) (origin)))
        (link u32 (address "kernel.end"))
        (link u32 (address "boot32")))))

; selectors eight and sixteen refer to long code and flat data
(static descriptors (Array u64 3)
  (declare (link-name "dos_gdt") (aligned 16) (used))
  (arr (0 0x00af9b000000ffff 0x00cf93000000ffff)))

; use three adjacent zero filled pages for the top levels and the directory
; map 96 mib for the low dos work areas and the native image at 64 mib.
(static tables (Array u64 1536)
  (declare (mutable) (aligned 4096) (link-name "dos_pages")))

(boot-entry boot32 (mode protected32)
  (handoff (signature eax u32) (record-address ebx PhysAddr))
  (with-stack "bootstrap"
    (at tables 0 (link u64 (+ (address "dos_pages") 4099)))
    (at tables 512 (link u64 (+ (address "dos_pages") 8195)))
    (dotimes (page 48)
      (at tables (+ 1024 page) (+ 131 (* (->u64 page) 2097152))))
    (processor (x86::load-gdt (link VirtAddr (address "dos_gdt")) 23))
    (processor (x86::write-cr 'cr4 (| (x86::read-cr 'cr4) 0x20)))
    (processor (x86::write-cr 'cr3 (link u64 (address "dos_pages"))))
    (processor (x86::write-msr 0xc0000080 (| (x86::read-msr 0xc0000080) 0x100)))
    (processor (x86::enter-long-mode 'kernel64 8 signature record-address))))

; the disk remains writable and private to this boot
(fn load-disk ((info i64)) -> i64
  (block done
    (when (or (< info 256) (> info 0x1ffffe0)) (return done 0))
    (let ((flags (rd32 info)) (mods (rd32 (+ info 24))))
      (when (or (/= (& flags 9) 9) (= (rd32 (+ info 20)) 0)
                (not (boot-span (rd32 (+ info 8)) mods 8)))
        (return done 0))
      (let* ((start (rd32 mods)) (end (rd32 (+ mods 4))) (n (- end start)))
        (? (boot-module (rd32 (+ info 8)) (->i64 (link u64 (address "kernel.end"))) start end)
          (boot-copy start n) 0)))))

; only the loader-reserved image and stacks are in use here. check ram
; before copying a module, probing any ata channel or publishing slots.
(fn boot-volume ((p i64)) -> i64
  (? (or (< p 256) (> p 0x1ffffe0) (= (& (rd32 p) 1) 0)) 0
    (let ((upper (rd32 (+ p 8))))
      (? (not (boot-fits upper (->i64 (link u64 (address "kernel.end"))))) 0
        (let* ((mode (ata-requested p)) (bytes (? mode (ata-load mode) (load-disk p))))
          (when (> bytes 0)
            ; the module has been consumed. publish only backed ems frames.
            (frame-reset)
            (wr32 0x9e53b0 0)
            (wr32 0x9e53b4 (boot-ems-count upper (->i64 (link u64 (address "kernel.end")))))
            (wr32 0x9e5300 (cond ((>= upper 56320) 2) ((>= upper 52224) 1) (t 0))))
          bytes)))))

(boot-entry kernel64 (mode long64)
  (handoff (magic rdi u32) (info rsi PhysAddr))
  (with-stack "kernel"
    (processor (x86::write-segment 'ds 16))
    (processor (x86::write-segment 'es 16))
    (processor (x86::write-segment 'ss 16))
    (serial-start)
    (let ((n (? (= magic (->u32 0x2badb002))
               (boot-volume (->i64 (address-bits info))) 0)))
      (? (> n 0) (dos-main n)
        (progn (serial-send 69) (serial-send 49) (serial-send 13) (serial-send 10))))))
