; Copyright (c) 2026 David Lucius Severus

(static file_value (Str 32) (declare (used) (link-name "file_value")) "Parameter value not allowed - ")
; the parser recognizes the double byte blank on every code page
(fn parser_skip () (declare (naked) (link-name "parser_skip"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (cmp 0x4081 word[rsi])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 esi) (mov @parser_skip r11d) (jmp r11)))

; both commands accept two filenames and report errors in the original spelling
(static file_delimiters (Array u8 7) (declare (used) (link-name "file_delimiters")) (arr (9 32 43 44 59 0 47)))
(static file_switch (Str 24) (declare (used) (link-name "file_switch")) "Invalid switch - ")
(static file_extra (Str 24) (declare (used) (link-name "file_extra")) "Too many parameters - ")
(static file_format (Str 40) (declare (used) (link-name "file_format")) "Parameter format not correct - ")
(static file_keyword (Str 24) (declare (used) (link-name "file_keyword")) "Invalid keyword - ")

; esi follows the first byte and r13 counts positions including empty ones
; leave the offending span in ebx and esi and the diagnostic in edx
(fn file_argument () (declare (naked) (link-name "file_argument"))
  (asm
    (lea [rsi-1] ebx) (mov edi r9d)
    (mov @file_token r11d) (jmp r11)))

(fn file_token () (declare (naked) (link-name "file_token"))
  (asm
    (lodsb) (mov @file_delimiters edi) (mov 7 ecx) (repne scasb)
    (mov @file_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov ebx edi) (mov esi ecx) (sub ebx ecx)
    (xor edx edx)
    (mov @file_format eax) (cmp 34 byte[rbx]) (cmove eax edx)
    (cmp 43 byte[rbx]) (cmove eax edx)
    (cmp 59 byte[rbx]) (cmove eax edx)
    (mov @file_extra eax) (cmp 2 r13d) (cmove eax edx)
    (mov 61 al) (repne scasb) (mov @file_keyword eax) (cmove eax edx)
    (mov @file_switch eax) (cmp 47 byte[rbx]) (cmove eax edx)
    (test edx edx)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r9d edi) (xor r8d r8d)
    (mov @file_fold r11d) (jmp r11)))

; r8 reports wildcards and r9 points to the folded string
(fn file_fold () (declare (naked) (link-name "file_fold"))
  (asm
    (mov byte[rbx] al) (inc ebx)
    (mov 1 ecx) (cmp 42 al) (cmove ecx r8d) (cmp 63 al) (cmove ecx r8d)
    (mov @uppercase r11d) (call r11)
    (stosb) (cmp esi ebx)
    (mov @file_fold r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0 byte[rdi]) (inc ebp) (inc r13d) (ret)))

; commas and semicolons may directly follow a file utility
(fn file_utility () (declare (naked) (link-name "file_utility"))
  (asm
    (mov qword[@token] rax)
    (mov @utility_names edi) (add 40 edi) (mov 25 ecx)
    (mov @utility_table r11d) (jmp r11)))

; consume one separator and leave any second separator for the next ordinal
; edx enables the extra semicolon delimiter after whitespace
(fn file_after () (declare (naked) (link-name "file_after"))
  (asm
    (mov esi ecx)
    (mov @skip_spaces r11d) (call r11)
    (lea [rsi+1] eax)
    (cmp 44 byte[rsi])
    (mov @file_advance r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ecx esi)
    (mov @file_adjacent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test edx edx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 byte[rsi]) (cmove eax esi) (ret)))

(fn file_adjacent () (declare (naked) (link-name "file_adjacent"))
  (asm
    (mov byte[rsi] cl) (cmp 43 cl) (cmove eax esi)
    (cmp 59 cl) (cmove eax esi) (ret)))

(fn file_advance () (declare (naked) (link-name "file_advance"))
  (asm (inc esi) (ret)))
