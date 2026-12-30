; Copyright (c) 2026 David Lucius Severus

; accept a bounded command line and preserve the argument spelling
(static line (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "line")))
(static erase_key (Array u8 4) (declare (used) (link-name "erase_key")) (arr (8 32 8 0)))
(static break_key (Str 8) (declare (used) (link-name "break_key")) "^C\r\n")

(fn read_line () (declare (naked) (link-name "read_line"))
  (asm
    (mov @line edi) (xor eax eax) (mov 136 ecx) (rep stosb)
    (mov @line edi)
    (mov @poll r11d) (jmp r11)))

(fn poll () (declare (naked) (link-name "poll"))
  (asm
    (pause) (cmp 0 word[@kb_extra])
    (mov @kb_pop r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x3fd edx) (in dx al) (cmp 255 al)
    (mov @keyboard r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 al)
    (mov @keyboard r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x3f8 edx) (in dx al)
    (mov @key r11d) (jmp r11)))

(fn key () (declare (naked) (link-name "key"))
  (asm
    (cmp 0 byte[@bios_wait])
    (mov @bios_keycode r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (cmp 0 byte[@reading_console])
    (mov @console_key r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@guest_wait])
    (mov @guest_key r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 29 byte[@filter_wait])
    (mov @ed_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@filter_wait])
    (mov @filter_key r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@paused])
    (mov @pause_done r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @submit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @line_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 27 al))
  (asm
    (mov @blank r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al)
    (mov @cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 127 al)
    (mov @erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @poll r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov edi ecx) (sub @line ecx) (cmp 127 ecx)
    (mov @poll r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb)
    (mov @putc r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn line_input () (declare (naked) (link-name "line_input"))
  (asm
    (cmp @line edi)
    (mov @poll r11d) (mov @submit r10d) (cmovne r10d r11d) (jmp r11)))

(fn erase () (declare (naked) (link-name "erase"))
  (asm
    (cmp @line edi)
    (mov @poll r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edi) (mov 0 byte[rdi])
    (mov @erase_key esi)
    (mov @write r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn cancel () (declare (naked) (link-name "cancel"))
  (asm
    (mov @break_key esi)
    (mov @message r11d) (jmp r11)))

; translate the standard pc scan set with independent shift keys
(static control_down u8 (declare (mutable) (section ".data") (used) (link-name "control_down")))
(static shifted u8 (declare (mutable) (section ".data") (used) (link-name "shifted")))
(static unshift (Array u8 58) (declare (used) (link-name "unshift"))
  (arr (0 27 49 50 51 52 53 54 55 56 57 48 45 61 8 32
        113 119 101 114 116 121 117 105 111 112 91 93 13 0
        97 115 100 102 103 104 106 107 108 59 39 96 0 92
        122 120 99 118 98 110 109 44 46 47 0 42 0 32)))
(static shift (Array u8 58) (declare (used) (link-name "shift"))
  (arr (0 27 33 64 35 36 37 94 38 42 40 41 95 43 8 32
        81 87 69 82 84 89 85 73 79 80 123 125 13 0
        65 83 68 70 71 72 74 75 76 58 34 126 0 124
        90 88 67 86 66 78 77 60 62 63 0 42 0 32)))

; a direct input request with no key must return without waiting
(fn no_key () (declare (naked) (link-name "no_key"))
  (asm
    (cmp 1 byte[@bios_wait])
    (mov @bios_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 byte[@guest_wait])
    (mov @direct_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @poll r11d) (jmp r11)))

(fn keyboard () (declare (naked) (link-name "keyboard"))
  (asm
    (in 0x64 al) (test 1 al)
    (mov @no_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (in 0x60 al) (movzx al eax)
    (cmp 12 byte[@filter_wait]) (mov @cp_scan_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 29 byte[@filter_wait])
    (mov @sl_scan r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ordinary_key r11d) (jmp r11)))

(fn ordinary_key () (declare (naked) (link-name "ordinary_key"))
  (asm
    (cmp 0 word[@kb_size])
    (mov @kb_scancode r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov eax edx) (and 127 edx)
    (cmp 29 edx)
    (mov @control_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 edx)
    (mov @shift_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 54 edx)
    (mov @shift_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 eax)
    (mov @poll r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[@shifted]) (mov @unshift ecx) (mov @shift edx) (cmovne edx ecx)
    (mov byte[rcx+rax] al)
    (cmp 0 byte[@control_down])
    (mov @key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx al edx) (or 32 edx) (sub 97 edx) (cmp 25 edx)
    (mov @key r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (and 31 al)
    (mov @key r11d) (jmp r11)))

(fn control_key () (declare (naked) (link-name "control_key"))
  (asm
    (test 128 al) (sete al) (mov al byte[@control_down])
    (mov @poll r11d) (jmp r11)))

(fn shift_key () (declare (naked) (link-name "shift_key"))
  (asm
    (mov 1 ebx) (mov 2 ecx) (cmp 54 edx) (cmove ecx ebx)
    (movzx byte[@shifted] edx)
    (mov edx ecx) (or ebx ecx) (not ebx) (and ebx edx)
    (test 128 al) (cmove ecx edx) (mov dl byte[@shifted])
    (mov @poll r11d) (jmp r11)))
