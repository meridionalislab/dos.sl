; Copyright (c) 2026 David Lucius Severus

; keep the psp of each independent open across dup and exec.
(static mft_pids (Array u16 255) (declare (section ".data") (mutable) (used) (link-name "mft_pids")))

; int 21h/5d02h through 5d04h. only uid zero has local opens.
(fn mft_bulk () (declare (naked) (link-name "mft_bulk"))
  (asm
    (cmp 0 dword[@mft_base]) (mov @write_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @data_pointer r11d) (call r11) (cmp 22 eax) (mov @write_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 2 byte[r15]) (mov @mft_request r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rsi+18] r9d) (mov r9d eax) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+20] r8d) (mov @mft_release_group r11d) (jmp r11)))

; compare the exact name from openbuf. the request's ds:dx is in
; the parameter list and wraps on the guest bus.
(fn mft_request () (declare (naked) (link-name "mft_request"))
  (asm
    (movzx word[rsi+12] r8d) (shl 4 r8d) (movzx word[rsi+6] eax) (add eax r8d)
    (mov dword[@mft_base] esi) (mov @mft_locate r11d) (jmp r11)))

(fn mft_locate () (declare (naked) (link-name "mft_locate"))
  (asm
    (mov -3 eax) (cmp 0x9bfffd esi) (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 word[rsi+2]) (mov @mft_more r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r8d ecx) (lea [rsi+12] edi) (mov @mft_compare r11d) (jmp r11)))

(fn mft_compare () (declare (naked) (link-name "mft_compare"))
  (asm
    (and 0xfffff ecx) (mov byte[rcx+0x600000] al)
    (cmp al byte[rdi]) (mov @mft_more r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ecx) (inc edi) (test al al) (mov @mft_compare r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rsi+4] r8d) (mov 3 r9d) (mov @mft_release_group r11d) (jmp r11)))

(fn mft_more () (declare (naked) (link-name "mft_more"))
  (asm
    (movzx word[rsi] eax) (add eax esi) (mov @mft_locate r11d) (jmp r11)))

; close each system descriptor once. a redirected input uses a
; memory reader with a separate physical entry saved at redirection.
(fn mft_release_group () (declare (naked) (link-name "mft_release_group"))
  (asm
    (mov @descriptors ebx) (mov @mft_candidate r11d) (jmp r11)))

(fn mft_candidate () (declare (naked) (link-name "mft_candidate"))
  (asm
    (cmp 0 dword[rbx+12]) (mov @mft_continue r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rbx] eax) (cmp 8 byte[rbx+10]) (cmove dword[@mft_source] eax)
    (test eax eax) (mov @mft_continue r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 byte[r15]) (mov @mft_named r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 byte[r15]) (mov @mft_force r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx edx) (sub @descriptors edx) (shr 3 edx) (add @mft_pids edx)
    (cmp r8w word[rdx]) (mov @mft_continue r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mft_force r11d) (jmp r11)))

(fn mft_named () (declare (naked) (link-name "mft_named"))
  (asm
    (cmp r8d eax) (mov @mft_continue r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mft_force r11d) (jmp r11)))

(fn mft_force () (declare (naked) (link-name "mft_force"))
  (asm
    (push r8) (push r9) (mov @share_drop r11d) (call r11) (pop r9) (pop r8)
    (mov 0 dword[rbx]) (mov 0 dword[rbx+12]) (mov @mft_continue r11d) (jmp r11)))

(fn mft_continue () (declare (naked) (link-name "mft_continue"))
  (asm
    (add 16 ebx) (mov @descriptors eax) (add 4080 eax)
    (cmp eax ebx) (mov @mft_candidate r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0x5b0000 ebx) (mov @mft_scan_psp r11d) (jmp r11)))

; ah=55h tables also survive a switch back to the parent via ah=50h.
(fn mft_scan_psp () (declare (naked) (link-name "mft_scan_psp"))
  (asm
    (mov r9d eax) (cmp 0x5d7fc0 ebx)
    (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ebx edi) (add 4 ebx) (cmp 0 word[rdi])
    (mov @mft_scan_psp r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @prefix_jobs r11d) (call r11)
    (mov @mft_prune r11d) (jmp r11)))

; clear every job alias to a released descriptor, including the
; private copies for suspended parents. keep the public tables in sync.
(fn mft_prune () (declare (naked) (link-name "mft_prune"))
  (asm
    (movzx byte[rsi] eax) (cmp 255 eax) (mov @mft_keep_job r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 4 eax) (add @descriptors eax) (cmp 0 dword[rax+12]) (mov @mft_keep_job r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 255 byte[rsi]) (mov 255 byte[rdi]) (mov @mft_keep_job r11d) (jmp r11)))

(fn mft_keep_job () (declare (naked) (link-name "mft_keep_job"))
  (asm
    (inc esi) (inc edi) (dec ecx) (mov @mft_prune r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mft_scan_psp r11d) (jmp r11)))
