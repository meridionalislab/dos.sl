; Copyright (c) 2026 David Lucius Severus

; keep the command table handler in the shell assembly unit.
; the command reader and instruction handlers live with the cpu.
; the command record starts at 9e8400h. it contains the operation,
; range, destination, dump cursor, disassembly cursor, editor cursor,
; com indicator, ip and extension. the filename starts at 9e8200h.
(fn debug_command () (declare (naked) (link-name "debug_command"))
  (asm
    (push rsi) (mov @reset_guest r11d) (call r11) (mov @kb_mirror r11d) (call r11)
    (mov 0x9e8000 edi) (mov 0x1000 ecx) (xor eax eax) (rep stosb)
    (mov @regs edi) (mov 30 ecx) (rep stosb)
    (mov @regs edi) (mov 0xffee word[rdi+8]) (mov 0xf202 word[rdi+18])
    (mov 0x1000 word[rdi+16]) (mov 0x1000 word[rdi+20])
    (mov 0x1000 word[rdi+22]) (mov 0x1000 word[rdi+24])
    (mov 0x20cd word[0x610000]) (mov 0x100 dword[0x9e8420])
    (mov 0x10000100 eax) (mov eax dword[0x9e8410]) (mov eax dword[0x9e8414])
    (mov eax dword[0x9e8418]) (mov eax dword[0x9e8404]))
  (asm
    (pop rsi) (mov @db_filename r11d) (call r11)
    (cmp 0 byte[0x9e8200]) (mov @db_loop r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @db_load r11d) (jmp r11)))
