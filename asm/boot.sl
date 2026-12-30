; Copyright (c) 2026 David Lucius Severus

; NOTE: mx puts the source first. (mov edi dword[@disk_size]) stores edi.
; the build resolves @ names to addresses before the final assembly pass.
; use call for a helper that returns and jmp to continue in another block.
; lea [rip+7] puts the address after cmov and jmp in r10.
; if the condition holds, cmov replaces it with the target in r11.

(image (target x86-64) (origin 0x200000) (entry "dos")
  (section ".entry" (align 16) (keep))
  (section ".text" (align 16) (keep))
  (section ".rodata" (align 16) (keep))
  (section ".data" (align 16) (keep))
  (section ".symbols" (align 4) (keep))
  (assert (= (start ".entry") (origin)) "bad entry address")
  (assert (<= (+ (origin) (image-size)) 0x280000) "guest CPU overlap"))

(fn dos () (declare (naked) (link-name "dos") (section ".entry"))
  (asm
    (cld) (mov edi dword[@disk_size])
    ; bound the allocation arena to conventional memory below the ebda.
    (movzx word[0x413] eax) (mov 640 edx)
    (cmp 512 eax) (cmovb edx eax) (cmp edx eax) (cmova edx eax)
    (mov eax dword[@bios_kib]) (shl 10 eax) (add 0x600000 eax) (mov eax dword[@arena_top])
    (mov @clear r11d) (call r11)
    (mov @banner esi)
    (mov @write r11d) (call r11)
    (mov @mount r11d) (jmp r11)))

(static banner (Str 104) (declare (link-name "banner") (used))
  "\r\n\r\nMicrosoft(R) MS-DOS(R) Version 4.00\r\n             (C)Copyright Microsoft Corp 1981-1988\r\n")
