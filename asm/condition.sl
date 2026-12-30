; Copyright (c) 2026 David Lucius Severus

; each not reverses the result of the following comparison
(static negated u8 (declare (section ".data") (mutable) (used) (link-name "negated")))
(static level_key (Str 16) (declare (used) (link-name "level_key")) "ERRORLEVEL")
(static exist_key (Str 8) (declare (used) (link-name "exist_key")) "EXIST")
(static not_key (Str 4) (declare (used) (link-name "not_key")) "NOT")

(fn condition () (declare (naked) (link-name "condition"))
  (asm
    (mov 0 byte[@negated])
    (mov @test_condition r11d) (jmp r11)))

(fn test_condition () (declare (naked) (link-name "test_condition"))
  (asm
    (mov @not_key edi)
    (mov @test_key r11d) (call r11)
    (test eax eax)
    (mov @test_not r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @exist_key edi)
    (mov @test_key r11d) (call r11)
    (test eax eax)
    (mov @test_exist r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @level_key edi)
    (mov @test_key r11d) (call r11)
    (xor ecx ecx) (test eax eax)
    (mov @test_level r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi edi)
    (mov @left_word r11d) (jmp r11)))

(fn test_not () (declare (naked) (link-name "test_not"))
  (asm
    (xor 1 byte[@negated])
    (mov @test_condition r11d) (jmp r11)))

; advance past a complete keyword only on a match
(fn test_key () (declare (naked) (link-name "test_key"))
  (asm
    (xor ecx ecx)
    (mov @key_char r11d) (jmp r11)))

(fn key_char () (declare (naked) (link-name "key_char"))
  (asm
    (cmp 0 byte[rdi+rcx])
    (mov @key_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rsi+rcx] al) (and 0xdf al)
    (cmp byte[rdi+rcx] al)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ecx)
    (mov @key_char r11d) (jmp r11)))

(fn key_end () (declare (naked) (link-name "key_end"))
  (asm
    (mov byte[rsi+rcx] al)
    (mov @word_space r11d) (call r11)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add ecx esi)
    (mov @skip_spaces r11d) (call r11)
    (mov @success r11d) (jmp r11)))

; if errorlevel compares the last termination code to a decimal lower bound
(fn test_level () (declare (naked) (link-name "test_level"))
  (asm
    (movzx byte[rsi] eax) (sub 48 eax)
    (cmp 9 eax)
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 10 ecx ecx) (add eax ecx)
    (cmp 255 ecx)
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (inc esi)
    (mov byte[rsi] al)
    (mov @word_space r11d) (call r11)
    (mov @test_level r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp cl byte[@errorlevel]) (setae al)
    (mov @test_result r11d) (jmp r11)))

; keep the command position even if a directory component does not exist
(fn test_exist () (declare (naked) (link-name "test_exist"))
  (asm
    (mov esi ebp)
    (mov @exist_word r11d) (jmp r11)))

(fn exist_word () (declare (naked) (link-name "exist_word"))
  (asm
    (cmp 32 byte[rbp])
    (mov @exist_path r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (inc ebp)
    (mov @exist_word r11d) (jmp r11)))

(fn exist_path () (declare (naked) (link-name "exist_path"))
  (asm
    (mov 1 r12d)
    (mov @parse_name r11d) (call r11)
    (mov ebp esi) (test eax eax)
    (mov @test_result r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (mov @exist_entry r11d) (jmp r11)))

(fn exist_entry () (declare (naked) (link-name "exist_entry"))
  (asm
    (test eax eax)
    (mov @test_result r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[r14+11])
    (mov @test_result r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @next_entry r11d) (call r11)
    (mov @exist_entry r11d) (jmp r11)))

; compare both words byte for byte including quotes
(fn left_word () (declare (naked) (link-name "left_word"))
  (asm
    (cmp 61 byte[rsi])
    (mov @equal_pair r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rsi])
    (mov @equal_pair r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (inc esi)
    (mov @left_word r11d) (jmp r11)))

(fn equal_pair () (declare (naked) (link-name "equal_pair"))
  (asm
    (mov esi ecx) (sub edi ecx)
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0x3d3d word[rsi])
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 esi)
    (mov @skip_spaces r11d) (call r11)
    (mov esi ebp)
    (mov @right_word r11d) (jmp r11)))

(fn right_word () (declare (naked) (link-name "right_word"))
  (asm
    (cmp 32 byte[rbp])
    (mov @compare_words r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (inc ebp)
    (mov @right_word r11d) (jmp r11)))

(fn compare_words () (declare (naked) (link-name "compare_words"))
  (asm
    (xor eax eax) (mov ebp edx) (sub esi edx)
    (cmp ecx edx)
    (mov @word_result r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (repe cmpsb) (sete al)
    (mov @word_result r11d) (jmp r11)))

(fn word_result () (declare (naked) (link-name "word_result"))
  (asm
    (mov ebp esi)
    (mov @test_result r11d) (jmp r11)))

(fn test_result () (declare (naked) (link-name "test_result"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp byte[@negated] al)
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @active_batch r11d) (call r11)
    (cmp dword[@for_owner] eax)
    (mov @conditional_command r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    ; a true if consumes the redirection, then the loop resumes.
    (mov 0 dword[@for_redirect]) (mov 0 byte[@for_input])
    (mov @conditional_command r11d) (jmp r11)))

(fn conditional_command () (declare (naked) (link-name "conditional_command"))
  (asm
    (mov @line edi) (mov 128 ecx) (add edi ecx) (sub esi ecx)
    (rep movsb)
    (mov @interpret r11d) (jmp r11)))
