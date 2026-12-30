; Copyright (c) 2026 David Lucius Severus

; assgmain keeps the drive table at psp offset 103h. reserve segment
; 0300h below the application arena and outside the graphics tables.
(static assign_installed u8 (declare (section ".data") (mutable) (used) (link-name "assign_installed")))
(static assign_original (Str 16) (declare (used) (link-name "assign_original")) "Original ")
(static assign_target (Str 16) (declare (used) (link-name "assign_target")) ": set to ")
(static assign_invalid (Str 24) (declare (used) (link-name "assign_invalid")) "Invalid parameter - ")
(static assign_missing (Str 40) (declare (used) (link-name "assign_missing")) "Required parameter missing - ")
(static assign_delimiters (Array u8 8) (declare (used) (link-name "assign_delimiters"))
  (arr (43 44 59 61 9 32 47 0)))

(fn assign_query () (declare (naked) (link-name "assign_query"))
  (asm
    (cmp 0 byte[@assign_installed])
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x601 word[r15])
    (mov @fetch r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 255 byte[r15])
    (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x300 word[r15+20])
    (mov @fetch r11d) (jmp r11)))

; map a one based drive in eax exactly once, preserving other registers.
(fn assigned_drive () (declare (naked) (link-name "assigned_drive"))
  (asm
    (cmp 0 byte[@assign_installed])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[rax+0x603102] eax) (ret)))

; r12 points to 26 unpublished drive bytes. r13d holds an unmatched drive.
; r14d records a status switch in bit zero and a completed pair in bit one.
(fn assign_command () (declare (naked) (link-name "assign_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 6 esi) (mov esi r15d)
    (mov 0x9e5360 r12d) (xor r13d r13d) (xor r14d r14d)
    (mov 1 eax) (mov @assign_identity r11d) (jmp r11)))

(fn assign_next () (declare (naked) (link-name "assign_next"))
  (asm
    (mov esi r8d)
    (mov @parser_skip r11d) (call r11)
    (mov byte[rsi] al) (test al al)
    (mov @assign_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @assign_delimiters edi) (mov 4 ecx) (repne scasb)
    (mov @assign_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov esi ebx) (inc esi)
    (mov @assign_scan r11d) (jmp r11)))

(fn assign_empty () (declare (naked) (link-name "assign_empty"))
  (asm
    (lea [rsi+1] ebp) (mov 2 edx) (mov @assign_missing r9d)
    (mov @assign_error r11d) (jmp r11)))

(fn assign_scan () (declare (naked) (link-name "assign_scan"))
  (asm
    (cmp 0x4081 word[rsi])
    (mov @assign_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lodsb) (mov @assign_delimiters edi) (mov 8 ecx) (repne scasb)
    (mov @assign_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec esi) (mov @assign_token r11d) (jmp r11)))

; keep the raw span in r8 and ebp. only a delimiter other than whitespace
; becomes part of the error message. a colon ends the spelling of a drive.
(fn assign_token () (declare (naked) (link-name "assign_token"))
  (asm
    (mov esi ebp) (mov esi edx) (sub ebx edx)
    (mov @parser_skip r11d) (call r11)
    (mov byte[rsi] al) (mov @assign_delimiters edi) (mov 4 ecx) (repne scasb)
    (lea [rsi+1] eax) (cmove eax esi) (cmove eax ebp)
    (mov ebx edi) (mov edx ecx) (mov 58 al) (repne scasb)
    (lea [rdi-1] eax) (cmove eax edi) (sub ebx edi)
    (cmp 47 byte[rbx])
    (mov @assign_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @file_value r9d) (mov 8 edx) (cmp 1 edi)
    (mov @assign_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rbx] eax) (or 32 eax) (sub 96 eax) (lea [rax-1] ecx) (cmp 25 ecx)
    (mov @assign_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 2 ecx) (cmp dword[@physical_count] ecx) (cmovb dword[@physical_count] ecx)
    (cmp ecx eax)
    (mov @assign_bad_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test r13d r13d)
    (mov @assign_pair r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax r13d) (mov @assign_next r11d) (jmp r11)))

(fn assign_pair () (declare (naked) (link-name "assign_pair"))
  (asm
    (dec r13d) (mov al byte[r12+r13])
    (xor r13d r13d) (or 2 r14d) (mov esi r15d)
    (mov @assign_next r11d) (jmp r11)))

(fn assign_switch () (declare (naked) (link-name "assign_switch"))
  (asm
    (mov edx ecx) (mov 3 edx) (mov @file_switch r9d)
    (test 1 r14d)
    (mov @assign_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 4 edi)
    (mov @assign_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[rbx] eax) (or 0x20202000 eax) (cmp 0x6174732f eax)
    (mov @assign_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 4 edi)
    (mov @assign_status_arg r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 edi)
    (mov @assign_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rbx+3] eax) (or 0x20202020 eax) (cmp 0x73757461 eax)
    (mov @assign_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @assign_status_arg r11d) (jmp r11)))

(fn assign_status_arg () (declare (naked) (link-name "assign_status_arg"))
  (asm
    (mov @file_format r9d) (mov 9 edx) (cmp edi ecx)
    (mov @assign_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 1 r14d) (mov esi r15d) (mov @assign_next r11d) (jmp r11)))

(fn assign_end () (declare (naked) (link-name "assign_end"))
  (asm
    (mov esi ebp) (test r13d r13d)
    (mov @assign_bad_drive r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 1 r14d)
    (mov @assign_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 7 eax) (mov 5 edx) (cmp 0 byte[@assign_installed]) (cmovne edx eax)
    (mov al byte[@errorlevel]) (mov 1 byte[@assign_installed])
    (mov r12d esi) (mov 0x603103 edi) (mov 26 ecx) (rep movsb)
    (movzx byte[@default_drive] eax) (inc eax)
    (mov @map_drive r11d) (call r11)
    (cmp 1 eax)
    (mov @assign_keep_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[@default_drive])
    (mov @assign_keep_drive r11d) (jmp r11)))

(fn assign_keep_drive () (declare (naked) (link-name "assign_keep_drive"))
  (asm
    (mov @prompt r11d) (jmp r11)))

(fn assign_identity () (declare (naked) (link-name "assign_identity"))
  (asm
    (mov al byte[rax+0x9e535f]) (inc eax) (cmp 26 eax)
    (mov @assign_identity r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @assign_next r11d) (jmp r11)))

(fn assign_status () (declare (naked) (link-name "assign_status"))
  (asm
    (mov 1 byte[@errorlevel]) (cmp 0 byte[@assign_installed])
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 255 byte[@errorlevel]) (xor ebx ebx)
    (mov @assign_row r11d) (jmp r11)))

(fn assign_row () (declare (naked) (link-name "assign_row"))
  (asm
    (inc ebx) (cmp 26 ebx)
    (mov @prompt r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp bl byte[rbx+0x603102])
    (mov @assign_row r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2 byte[@errorlevel])
    (mov @assign_original esi) (mov @write r11d) (call r11)
    (lea [rbx+64] eax) (mov @putc r11d) (call r11)
    (mov @assign_target esi) (mov @write r11d) (call r11)
    (mov byte[rbx+0x603102] al) (add 64 al) (mov @putc r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @assign_row r11d) (jmp r11)))

(fn assign_bad_drive () (declare (naked) (link-name "assign_bad_drive"))
  (asm
    (mov r15d r8d) (mov @assign_invalid r9d) (mov 10 edx)
    (mov @assign_error r11d) (jmp r11)))

(fn assign_error () (declare (naked) (link-name "assign_error"))
  (asm
    (mov dl byte[@errorlevel]) (mov 0 byte[rbp])
    (mov @filter_detach r11d) (call r11)
    (mov r9d esi) (mov @write r11d) (call r11)
    (mov r8d esi) (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

; dos stores the logical default separately from the mapped volume.
(static default_drive u8 (declare (section ".data") (mutable) (used) (link-name "default_drive")))
(static invalid_drive (Str 32) (declare (used) (link-name "invalid_drive")) "Invalid drive specification\r\n")

(fn drive_letter () (declare (naked) (link-name "drive_letter"))
  (asm
    (movzx al eax) (or 32 eax) (sub 96 eax)
    (mov @map_drive r11d) (call r11)
    (cmp 1 eax) (ret)))

(fn select_drive () (declare (naked) (link-name "select_drive"))
  (asm
    (movzx dl eax) (inc eax)
    (mov @map_drive r11d) (call r11)
    (cmp 1 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dl byte[@default_drive]) (ret)))

(fn shell_drive () (declare (naked) (link-name "shell_drive"))
  (asm
    (mov byte[rsi] dl) (or 32 dl) (sub 97 dl)
    (mov @select_drive r11d) (call r11)
    (mov @invalid_drive esi)
    (mov @prompt r11d) (mov @message r10d) (cmove r11d r10d) (jmp r10)))
