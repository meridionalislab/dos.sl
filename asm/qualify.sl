; Copyright (c) 2026 David Lucius Severus

; int 21h ah=60h. copy and fold the source before validating the
; destination. ds:si and es:di may alias. a guest operation holds the
; register pointer on the stack, using r15d=5 for a local translation,
; 6 for a unc name and 7 for a unc name with a drive prefix.
(fn full_name () (declare (naked) (link-name "full_name"))
  (asm
    (movzx word[r15+12] esi) (mov @path_from_si r11d) (call r11)
    (test eax eax) (mov @unknown_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fold_path r11d) (call r11)
    (mov @dir_raw esi) (push r15) (mov 5 r15d)
    (cmp 58 byte[rsi+1]) (mov @full_network r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rsi+2]) (mov @full_file_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5c5c word[rsi+2]) (mov @unc_prefixed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rsi] al) (mov @drive_letter r11d) (call r11) (mov @full_path_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_qualify r11d) (jmp r11)))

(fn full_network () (declare (naked) (link-name "full_network"))
  (asm
    (cmp 0x5c5c word[rsi]) (mov @dir_qualify r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 6 r15d) (mov @unc_start r11d) (jmp r11)))

(fn unc_prefixed () (declare (naked) (link-name "unc_prefixed"))
  (asm
    (add 2 esi) (mov 7 r15d) (mov @unc_start r11d) (jmp r11)))

; a server component is not clipped to eight bytes.
(fn unc_start () (declare (naked) (link-name "unc_start"))
  (asm
    (mov @dir_full edi) (movsw) (mov @unc_server r11d) (jmp r11)))

(fn unc_server () (declare (naked) (link-name "unc_server"))
  (asm
    (cmp 0 byte[rsi]) (mov @unc_terminated r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi r14d) (cmp 92 byte[rsi]) (mov @dir_part r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movsb) (mov @unc_server r11d) (jmp r11)))

(fn unc_terminated () (declare (naked) (link-name "unc_terminated"))
  (asm
    (mov 0 byte[rdi]) (mov @unc_ready r11d) (jmp r11)))

(fn unc_ready () (declare (naked) (link-name "unc_ready"))
  (asm
    (xor edx edx) (mov 0x3a00 eax) (cmp 7 r15d) (cmove eax edx)
    (mov @full_output r11d) (jmp r11)))

; preserve the dos ax result on success, including the last matched
; current directory byte and the colon/slash pair for a bare device.
(fn full_status () (declare (naked) (link-name "full_status"))
  (asm
    (mov 0x3a2f edx) (cmp 47 byte[rsi+2]) (mov @full_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[rsi] eax) (sub 64 eax) (mov @drive_text r11d) (call r11)
    (mov @dir_full edi) (add 2 edi) (xor edx edx) (mov @full_prefix r11d) (jmp r11)))

(fn full_prefix () (declare (naked) (link-name "full_prefix"))
  (asm
    (cmp 0 byte[rsi]) (mov @full_boundary r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmpsb) (mov @full_output r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @full_prefix r11d) (jmp r11)))

(fn full_boundary () (declare (naked) (link-name "full_boundary"))
  (asm
    (cmp 92 byte[rsi-1]) (mov @full_match r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 byte[rdi]) (mov @full_match r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rdi]) (mov @full_output r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @full_match r11d) (jmp r11)))

(fn full_match () (declare (naked) (link-name "full_match"))
  (asm
    (movzx byte[rsi-1] edx) (mov @full_output r11d) (jmp r11)))

; verify length and reject wildcards before another component. keep
; every byte of the destination intact on failure.
(fn full_output () (declare (naked) (link-name "full_output"))
  (asm
    (mov @dir_full esi) (xor ecx ecx) (xor ebx ebx) (mov @full_check r11d) (jmp r11)))

(fn full_check () (declare (naked) (link-name "full_check"))
  (asm
    (cmp 128 ecx) (mov @full_file_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (inc ecx) (test al al) (mov @full_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 edi) (cmp 63 al) (cmove edi ebx) (cmp 42 al) (cmove edi ebx)
    (cmp 92 al) (mov @full_check r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ebx ebx) (mov @full_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi]) (mov @full_path_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @full_check r11d) (jmp r11)))

(fn full_copy () (declare (naked) (link-name "full_copy"))
  (asm
    (pop r15) (movzx word[r15+20] edi) (shl 4 edi)
    (movzx word[r15+14] eax) (add eax edi) (and 0xfffff edi)
    (cmp 0xfff80 edi) (mov @bad_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add 0x600000 edi) (mov @dir_full esi) (rep movsb) (mov edx eax) (ret)))

(fn full_invalid () (declare (naked) (link-name "full_invalid"))
  (asm
    (lodsb) (cmp 92 al) (mov @full_path_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al) (mov @full_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @full_file_error r11d) (jmp r11)))

(fn full_file_error () (declare (naked) (link-name "full_file_error"))
  (asm
    (pop r15) (mov @unknown_file r11d) (jmp r11)))

(fn full_path_error () (declare (naked) (link-name "full_path_error"))
  (asm
    (pop r15) (mov @bad_path r11d) (jmp r11)))

; fold a previously bounded guest path for ah=56h and ah=60h.
(fn fold_path () (declare (naked) (link-name "fold_path"))
  (asm
    (mov @dir_raw edi) (mov 0 word[rdi]) (mov @full_input r11d) (jmp r11)))

(fn full_input () (declare (naked) (link-name "full_input"))
  (asm
    (lodsb) (mov @uppercase r11d) (call r11) (cmp 47 al) (mov 92 edx) (cmove edx eax) (stosb)
    (test al al) (mov @full_input r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))
