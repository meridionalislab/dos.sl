; Copyright (c) 2026 David Lucius Severus

; resolve the new directory in temporary storage before changing the drive
(static drive_prefix (Str 4) (declare (used) (link-name "drive_prefix")) "A:")
(static root_text (Str 4) (declare (used) (link-name "root_text")) "\\")

(fn cd () (declare (naked) (link-name "cd"))
  (asm (mov 1 r15d) (mov @dir_tail r11d) (jmp r11)))

(fn change_dir () (declare (naked) (link-name "change_dir"))
  (asm
    (mov 2 r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@path_drive] edi)
    (mov byte[@volume_id] al) (mov al byte[rdi+2])
    (mov dword[@parent_dir] eax) (mov eax dword[rdi+8])
    (mov @resolved esi) (add 144 edi) (mov 128 ecx) (rep movsb)
    (mov @success r11d) (jmp r11)))

(fn show_cd () (declare (naked) (link-name "show_cd"))
  (asm
    (mov @print_cwd r11d) (call r11)
    (mov @blank r11d) (jmp r11)))

(fn print_cwd () (declare (naked) (link-name "print_cwd"))
  (asm
    (mov byte[@default_drive] al) (add 65 al)
    (mov @print_drive_cwd r11d) (jmp r11)))

(fn print_drive_cwd () (declare (naked) (link-name "print_drive_cwd"))
  (asm
    (push rax) (mov @putc r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (pop rax) (movzx al eax) (sub 64 eax)
    (mov @drive_text r11d) (call r11)
    (mov @write r11d) (jmp r11)))

(fn single_name () (declare (naked) (link-name "single_name"))
  (asm
    (xor r12d r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rsi])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

; build the two dot entries before publishing a new directory in its parent
(fn md () (declare (naked) (link-name "md"))
  (asm (mov 2 r15d) (mov @dir_tail r11d) (jmp r11)))

(fn make_dir () (declare (naked) (link-name "make_dir"))
  (asm
    (mov @single_name r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 r12d)
    (mov @reserve_slot r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @alloc_one r11d) (call r11)
    (mov edi r14d) (mov r9d eax)
    (mov @dot_entry r11d) (call r11)
    (mov 46 byte[r14]) (add 32 r14d)
    (mov dword[@parent_dir] eax)
    (mov @dot_entry r11d) (call r11)
    (mov 0x2e2e word[r14])
    (mov r13d r14d) (mov r9d eax))
  (asm
    (mov @dot_entry r11d) (call r11)
    (mov r13d edi)
    (mov @save_name r11d) (call r11)
    (mov @success r11d) (jmp r11)))

(fn dot_entry () (declare (naked) (link-name "dot_entry"))
  (asm
    (mov ax word[r14+26])
    (mov r14d edi) (mov 11 ecx) (mov 32 al) (rep stosb)
    (mov 16 byte[r14+11])
    (xor eax eax) (lea [r14+12] edi) (mov 12 ecx) (rep stosb)
    (mov r14d r10d) (mov @fat_stamp r11d) (call r11) (mov 0 dword[r14+28])
    (ret)))

; keep the directory if any active entry follows the dot entries
(fn rd () (declare (naked) (link-name "rd"))
  (asm (mov 3 r15d) (mov @dir_tail r11d) (jmp r11)))

(fn remove_dir () (declare (naked) (link-name "remove_dir"))
  (asm
    (mov @single_name r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 byte[r14+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_child r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] r12d)
    (mov @drive_busy r11d) (call r11)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r14d r15d) (mov r12d dword[@parent_dir])
    (mov @start_scan r11d) (call r11)
    (add 32 r14d)
    (mov @check_empty_dir r11d) (jmp r11)))

(fn check_empty_dir () (declare (naked) (link-name "check_empty_dir"))
  (asm
    (mov @advance_entry r11d) (call r11)
    (test eax eax)
    (mov @remove_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[r14])
    (mov @remove_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 229 byte[r14])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_empty_dir r11d) (jmp r11)))

(fn remove_empty () (declare (naked) (link-name "remove_empty"))
  (asm
    (mov 229 byte[r15])
    (mov @release r11d) (call r11)
    (mov @success r11d) (jmp r11)))

(fn truename () (declare (naked) (link-name "truename"))
  (asm (mov 4 r15d) (mov @dir_tail r11d) (jmp r11)))
