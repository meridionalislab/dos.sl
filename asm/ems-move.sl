; Copyright (c) 2026 David Lucius Severus

; int 67h/57h. snapshot the packed descriptor before mapping any
; pages. keep the remaining count in r12d and byte positions in
; r13d and r14d. only a validated handle can supply a page vector.
(fn ems_move () (declare (naked) (link-name "ems_move"))
  (asm
    (cmp 1 byte[r15]) (mov @ems_sub r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x3810400 ebp) (xor ecx ecx) (mov @ems_descriptor r11d) (jmp r11)))

(fn ems_descriptor () (declare (naked) (link-name "ems_descriptor"))
  (asm
    (mov @ems_in r11d) (call r11) (mov ax word[rbp+rcx]) (add 2 ecx) (cmp 18 ecx) (mov @ems_descriptor r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[rbp] r12d) (test r12d r12d) (mov @ems_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x100000 r12d) (mov @ems_too_long r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rbp+4] rsi) (mov @ems_origin r11d) (call r11) (mov eax r13d)
    (lea [rbp+11] rsi) (mov @ems_origin r11d) (call r11) (mov eax r14d)
    (movzx byte[r15] eax) (mov eax dword[rbp+32]) (mov 0 dword[rbp+28])
    (test eax eax) (mov @ems_ranges r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rbp+4] al) (test al byte[rbp+11]) (mov @ems_ranges r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[rbp+5] ax) (cmp word[rbp+12] ax) (mov @ems_ranges r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ems_distance r11d) (call r11) (cmp r12d eax) (mov @ems_conflict r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @ems_ranges r11d) (jmp r11)))

(fn ems_origin () (declare (naked) (link-name "ems_origin"))
  (asm
    (movzx word[rsi+5] eax) (movzx word[rsi+3] edx)
    (mov 4 ecx) (mov 14 edi) (cmp 0 byte[rsi]) (cmovne edi ecx)
    (shl cl eax) (add edx eax) (ret)))

(fn ems_distance () (declare (naked) (link-name "ems_distance"))
  (asm
    (mov r13d eax) (sub r14d eax) (mov r14d edx) (sub r13d edx)
    (cmovae edx eax) (ret)))

(fn ems_ranges () (declare (naked) (link-name "ems_ranges"))
  (asm
    (lea [rbp+4] rsi) (mov r13d edi) (mov @ems_range r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx dword[rbp+20])
    (lea [rbp+11] rsi) (mov r14d edi) (mov @ems_range r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx dword[rbp+24])
    (cmp dword[rbp+20] edx) (mov @ems_same_space r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
; with distinct address spaces the original tests the incoming dx.
    (cmp 0 word[r15+4]) (mov @ems_warning r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_run r11d) (jmp r11)))

(fn ems_range () (declare (naked) (link-name "ems_range"))
  (asm
    (cmp 0 byte[rsi]) (mov @ems_conventional r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 byte[rsi]) (mov @ems_bad_type r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+1] eax) (cmp 255 eax) (mov @ems_handle_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (imul 4224 eax edx) (add 0x3820000 edx)
    (cmp 0 byte[rdx]) (mov @ems_handle_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rdx+2] eax) (cmp word[rsi+5] ax) (mov @ems_log_error r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 16384 word[rsi+3]) (mov @ems_bad_offset r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (shl 14 eax) (add r12d edi) (cmp eax edi) (mov @ems_region_short r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ems_ok r11d) (jmp r11)))

(fn ems_conventional () (declare (naked) (link-name "ems_conventional"))
  (asm
    (xor edx edx) (add r12d edi) (cmp 0x100000 edi) (mov @ems_wrap r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0xe0000 edi) (mov @ems_ok r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx word[0x3810002] eax) (shl 4 eax) (cmp eax edi) (mov @ems_in_frame r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ems_ok r11d) (jmp r11)))

(fn ems_same_space () (declare (naked) (link-name "ems_same_space"))
  (asm
    (mov @ems_distance r11d) (call r11) (cmp r12d eax) (mov @ems_run r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 1 byte[r15]) (mov @ems_conflict r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax) (mov @ems_warning r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r13d r14d) (mov @ems_backward r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 dword[rbp+20]) (mov @ems_run r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x92 dword[rbp+28]) (mov @ems_run r11d) (jmp r11)))

(fn ems_backward () (declare (naked) (link-name "ems_backward"))
  (asm
    (mov 0x92 dword[rbp+28]) (mov -1 dword[rbp+32])
    (add r12d r13d) (dec r13d) (add r12d r14d) (dec r14d)
    (mov @ems_run r11d) (jmp r11)))

; limit a run to the next page edge on either side. borrow the
; first two physical slots without publishing a change to the map.
(fn ems_run () (declare (naked) (link-name "ems_run"))
  (asm
    (mov r12d ebx)
    (mov r13d eax) (mov @ems_limit r11d) (call r11) (mov r14d eax) (mov @ems_limit r11d) (call r11)
    (mov dword[rbp+24] edx) (mov r14d eax) (mov 1 ecx) (mov @ems_view r11d) (call r11)
    (test eax eax) (mov @ems_map_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax r8d)
    (mov dword[rbp+20] edx) (mov r13d eax) (xor ecx ecx) (mov @ems_view r11d) (call r11)
    (test eax eax) (mov @ems_map_failure r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax esi) (mov r8d edi) (mov ebx ecx)
    (cmp 0 dword[rbp+32]) (mov @ems_reverse r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (cmp 1 dword[rbp+32]) (mov @ems_exchange r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (rep movsb) (mov @ems_advance r11d) (jmp r11)))

(fn ems_limit () (declare (naked) (link-name "ems_limit"))
  (asm
    (and 16383 eax) (mov 16384 edx) (sub eax edx) (inc eax)
    (cmp 0 dword[rbp+32]) (cmovl eax edx)
    (cmp edx ebx) (cmova edx ebx) (ret)))

(fn ems_view () (declare (naked) (link-name "ems_view"))
  (asm
    (test edx edx) (mov @ems_direct r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax esi) (shr 14 esi) (movzx word[rdx+rsi*2+32] esi)
    (movzx word[rcx*2+0x3810100] edi)
    (push rax) (mov @ems_frame_call r11d) (call r11) (pop rdx)
    (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 16383 edx) (shl 4 edi) (lea [rdi+rdx+0x600000] eax) (ret)))

(fn ems_direct () (declare (naked) (link-name "ems_direct"))
  (asm
    (add 0x600000 eax) (ret)))

(fn ems_exchange () (declare (naked) (link-name "ems_exchange"))
  (asm
    (mov byte[rsi] al) (mov byte[rdi] dl) (mov al byte[rdi]) (mov dl byte[rsi])
    (inc esi) (inc edi) (dec ecx) (mov @ems_exchange r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ems_advance r11d) (jmp r11)))

(fn ems_reverse () (declare (naked) (link-name "ems_reverse"))
  (asm
    (mov byte[rsi] al) (mov al byte[rdi]) (dec esi) (dec edi)
    (dec ecx) (mov @ems_reverse r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (sub ebx r13d) (sub ebx r14d) (mov @ems_remaining r11d) (jmp r11)))

(fn ems_advance () (declare (naked) (link-name "ems_advance"))
  (asm
    (add ebx r13d) (add ebx r14d) (mov @ems_remaining r11d) (jmp r11)))

(fn ems_remaining () (declare (naked) (link-name "ems_remaining"))
  (asm
    (sub ebx r12d) (mov @ems_run r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ems_restore_source r11d) (jmp r11)))

(fn ems_map_failure () (declare (naked) (link-name "ems_map_failure"))
  (asm
    (mov 0xa3 dword[rbp+28]) (mov @ems_restore_source r11d) (jmp r11)))

(fn ems_restore_source () (declare (naked) (link-name "ems_restore_source"))
  (asm
    (cmp 0 dword[rbp+20]) (mov @ems_restore_dest r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[0x3810100] edi) (movzx word[0x3810280] esi) (mov @ems_frame_call r11d) (call r11)
    (mov @ems_restore_dest r11d) (jmp r11)))

(fn ems_restore_dest () (declare (naked) (link-name "ems_restore_dest"))
  (asm
    (cmp 0 dword[rbp+24]) (mov @ems_move_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[0x3810102] edi) (movzx word[0x3810282] esi) (mov @ems_frame_call r11d) (call r11)
    (mov @ems_move_done r11d) (jmp r11)))

(fn ems_move_done () (declare (naked) (link-name "ems_move_done"))
  (asm
    (mov dword[rbp+28] eax) (ret)))

(fn ems_warning () (declare (naked) (link-name "ems_warning"))
  (asm
    (mov 0x92 eax) (ret)))

(fn ems_region_short () (declare (naked) (link-name "ems_region_short"))
  (asm
    (mov 0x93 eax) (ret)))

(fn ems_in_frame () (declare (naked) (link-name "ems_in_frame"))
  (asm
    (mov 0x94 eax) (ret)))

(fn ems_bad_offset () (declare (naked) (link-name "ems_bad_offset"))
  (asm
    (mov 0x95 eax) (ret)))

(fn ems_too_long () (declare (naked) (link-name "ems_too_long"))
  (asm
    (mov 0x96 eax) (ret)))

(fn ems_conflict () (declare (naked) (link-name "ems_conflict"))
  (asm
    (mov 0x97 eax) (ret)))

(fn ems_bad_type () (declare (naked) (link-name "ems_bad_type"))
  (asm
    (mov 0x98 eax) (ret)))

(fn ems_wrap () (declare (naked) (link-name "ems_wrap"))
  (asm
    (mov 0xa2 eax) (ret)))
