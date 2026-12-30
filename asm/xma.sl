; Copyright (c) 2026 David Lucius Severus

; the emulated pc has no xma adapter. leave the ems vector unchanged.
(static xmaem_header (Str 112) (declare (used) (link-name "xmaem_header")) "80386 XMA Emulator Version 1.10\r\n         (C) Copyright IBM Corporation 1987, 1988  All rights reserved\r\n")
(static xmaem_none (Str 96) (declare (used) (link-name "xmaem_none")) "80386 XMA Emulator not installed. This system unit\r\n         is not supported.\r\n")
(static xma2ems_header (Str 120) (declare (used) (link-name "xma2ems_header")) "XMA2EMS: Expanded Memory Manager\r\n(c)Copyright Microsoft Corporation 1988                     All rights reserved\r\n")
(static xma2ems_none (Str 72) (declare (used) (link-name "xma2ems_none")) "Cannot find adapter\r\nExpanded Memory Manager has NOT been installed")
(fn xmaem_name () (declare (naked) (link-name "xmaem_name"))
  (asm
    (mov dword[rdi] eax) (or 0x20202020 eax) (cmp 0x65616d78 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+4] eax) (or 0x20202020 eax) (cmp 0x79732e6d eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rdi+8] al) (or 32 al) (cmp 115 al) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11) (mov @xmaem_header esi) (mov @write r11d) (call r11) (mov @xmaem_none esi) (mov @write r11d) (jmp r11)))

(fn xma2ems_name () (declare (naked) (link-name "xma2ems_name"))
  (asm
    (mov dword[rdi] eax) (or 0x20202020 eax) (cmp 0x32616d78 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+4] eax) (or 0x20202020 eax) (cmp 0x2e736d65 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+7] eax) (or 0x20202020 eax) (cmp 0x7379732e eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11) (mov @xma2ems_header esi) (mov @write r11d) (call r11) (mov @xma2ems_none esi) (mov @write r11d) (call r11)
    (mov @drv_line esi) (mov @write r11d) (call r11) (mov dword[0x9e530c] eax) (mov @decimal r11d) (call r11) (mov @newline r11d) (jmp r11)))
