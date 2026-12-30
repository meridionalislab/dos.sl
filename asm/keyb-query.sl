; Copyright (c) 2026 David Lucius Severus

; msdos 4.00 keybi2f. preserve bx even on the version query.
(static kb_table (Array u8 2048) (declare (section ".data") (mutable) (used) (link-name "kb_table")))
(static kb_size u16 (declare (section ".data") (mutable) (used) (link-name "kb_size")))
(static kb_national u8 (declare (section ".data") (mutable) (used) (link-name "kb_national")))

; separate the guest's shared data from the private validated tables.
(fn kb_mirror () (declare (naked) (link-name "kb_mirror"))
  (asm
    (movzx word[@kb_size] ecx)
    (mov @kb_table esi) (mov 0x6044dc edi) (rep movsb) (ret)))

(fn kb_query () (declare (naked) (link-name "kb_query"))
  (asm
    (cmp 0 word[@kb_size]) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and -2 word[r15+18]) (mov byte[r15] al)
    (cmp 0x80 al) (mov @kb_present r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x81 al) (mov @kb_codepage r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x82 al) (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[r15+6] al))
  (asm
    (cmp 255 al) (mov @kb_enable r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al) (mov @kb_carry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@kb_national]) (mov @fetch r11d) (jmp r11)))

(fn kb_enable () (declare (naked) (link-name "kb_enable"))
  (asm
    (mov 1 byte[@kb_national]) (mov @fetch r11d) (jmp r11)))

(fn kb_present () (declare (naked) (link-name "kb_present"))
  (asm
    (mov @kb_mirror r11d) (call r11)
    (mov 0x340 word[r15+20]) (mov 0x10dc word[r15+14])
    (mov 65535 word[r15]) (mov @fetch r11d) (jmp r11)))

(fn kb_codepage () (declare (naked) (link-name "kb_codepage"))
  (asm
    (mov @kb_table esi) (movzx word[rsi+30] edx)
    (mov word[r15+6] ax) (mov @kb_invoke r11d) (jmp r11)))

(fn kb_invoke () (declare (naked) (link-name "kb_invoke"))
  (asm
    (lea [rsi+rdx] edi) (sub 0x10dc edi)
    (cmp ax word[rdi+2]) (mov @kb_activate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rdi] edx) (mov dx word[r15+14])
    (cmp 65535 edx) (mov @kb_invoke r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 word[r15]) (mov @kb_carry r11d) (jmp r11)))

(fn kb_activate () (declare (naked) (link-name "kb_activate"))
  (asm
    (mov ax word[rsi+24]) (mov dx word[rsi+28])
    (mov @kb_mirror r11d) (call r11) (mov @fetch r11d) (jmp r11)))

(fn kb_carry () (declare (naked) (link-name "kb_carry"))
  (asm
    (or 1 word[r15+18]) (mov @fetch r11d) (jmp r11)))
