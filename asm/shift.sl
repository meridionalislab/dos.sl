; Copyright (c) 2026 David Lucius Severus

; d0/d1 use one bit, d2/d3 sample cl before changing any register
; c0/c1 read the count immediately after the displacement
(fn shift_count () (declare (naked) (link-name "shift_count"))
  (asm
    (cmp 0xd0 bl)
    (mov @shift_immediate r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 1 ecx) (movzx byte[r15+2] eax) (test 2 bl) (cmovne eax ecx)
    (mov @shift_select r11d) (jmp r11)))

(fn shift_immediate () (declare (naked) (link-name "shift_immediate"))
  (asm
    (cmp r13d r12d)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[r12] ecx) (inc r12d)
    (mov @shift_select r11d) (jmp r11)))

; select the operation once, then use one-bit steps for the full 8086 count
; a zero count leaves even the input carry unchanged
(fn shift_select () (declare (naked) (link-name "shift_select"))
  (asm
    (test ecx ecx)
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @shift_shl_byte esi) (mov @shift_shl_word edx)
    (cmp 0 r8d) (mov @shift_rol_byte eax) (mov @shift_rol_word ebp) (cmove eax esi) (cmove ebp edx)
    (cmp 1 r8d) (mov @shift_ror_byte eax) (mov @shift_ror_word ebp) (cmove eax esi) (cmove ebp edx)
    (cmp 2 r8d) (mov @shift_rcl_byte eax) (mov @shift_rcl_word ebp) (cmove eax esi) (cmove ebp edx)
    (cmp 3 r8d) (mov @shift_rcr_byte eax) (mov @shift_rcr_word ebp) (cmove eax esi) (cmove ebp edx)
    (cmp 5 r8d) (mov @shift_shr_byte eax) (mov @shift_shr_word ebp) (cmove eax esi) (cmove ebp edx)
    (cmp 7 r8d) (mov @shift_sar_byte eax) (mov @shift_sar_word ebp) (cmove eax esi) (cmove ebp edx)
    (test 1 bl) (cmovne edx esi)
    (mov @shift_start_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rdi] ebp)
    (mov @shift_start r11d) (jmp r11)))

(fn shift_start_byte () (declare (naked) (link-name "shift_start_byte"))
  (asm
    (movzx byte[rdi] ebp) (shl 8 ebp)
    (mov @shift_start r11d) (jmp r11)))

(fn shift_start () (declare (naked) (link-name "shift_start"))
  (asm
    (movzx byte[r15+18] eax) (shr 1 eax)
    (jmp rsi)))

; dec preserves carry for the next rcl or rcr
(fn shift_next () (declare (naked) (link-name "shift_next"))
  (asm
    (pushfq) (pop r9)
    (dec ecx)
    (mov @shift_result r11d) (cmovne esi r11d) (jmp r11)))

; use the change in sign for overflow as in the native interpreter
; shifts replace sf/zf/pf while rotates leave these flags alone
(fn shift_result () (declare (naked) (link-name "shift_result"))
  (asm
    (and 1 ebx) (movzx byte[rdi+rbx] eax) (shl 8 eax)
    (xor ebp eax) (shr 4 eax) (and 0x800 eax)
    (mov 0xc5 edx) (mov 1 ecx) (cmp 4 r8d) (cmovb ecx edx)
    (and edx r9d) (or r9d eax) (or 0x800 edx) (not edx)
    (and dx word[r15+18]) (or ax word[r15+18])
    (mov @fetch r11d) (jmp r11)))

(fn shift_rol_byte () (declare (naked) (link-name "shift_rol_byte"))
  (asm
    (rol 1 byte[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_rol_word () (declare (naked) (link-name "shift_rol_word"))
  (asm
    (rol 1 word[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_ror_byte () (declare (naked) (link-name "shift_ror_byte"))
  (asm
    (ror 1 byte[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_ror_word () (declare (naked) (link-name "shift_ror_word"))
  (asm
    (ror 1 word[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_rcl_byte () (declare (naked) (link-name "shift_rcl_byte"))
  (asm
    (rcl 1 byte[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_rcl_word () (declare (naked) (link-name "shift_rcl_word"))
  (asm
    (rcl 1 word[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_rcr_byte () (declare (naked) (link-name "shift_rcr_byte"))
  (asm
    (rcr 1 byte[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_rcr_word () (declare (naked) (link-name "shift_rcr_word"))
  (asm
    (rcr 1 word[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_shl_byte () (declare (naked) (link-name "shift_shl_byte"))
  (asm
    (shl 1 byte[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_shl_word () (declare (naked) (link-name "shift_shl_word"))
  (asm
    (shl 1 word[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_shr_byte () (declare (naked) (link-name "shift_shr_byte"))
  (asm
    (shr 1 byte[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_shr_word () (declare (naked) (link-name "shift_shr_word"))
  (asm
    (shr 1 word[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_sar_byte () (declare (naked) (link-name "shift_sar_byte"))
  (asm
    (sar 1 byte[rdi])
    (mov @shift_next r11d) (jmp r11)))

(fn shift_sar_word () (declare (naked) (link-name "shift_sar_word"))
  (asm
    (sar 1 word[rdi])
    (mov @shift_next r11d) (jmp r11)))
