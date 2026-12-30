; Copyright (c) 2026 David Lucius Severus

; dos/misc setmem. ax is the new segment, dx is the first unavailable
; paragraph and edi addresses the prefix. only three bytes at 50h change.
(fn prefix_header () (declare (naked) (link-name "prefix_header"))
  (asm
    (mov 0x20cd word[rdi]) (mov dx word[rdi+2])
    (mov 0x9a byte[rdi+5]) (mov ax word[rdi+54])
    (mov 20 word[rdi+50]) (mov 24 word[rdi+52]) (mov -1 dword[rdi+56])
    (mov 0x21cd word[rdi+80]) (mov 0xcb byte[rdi+82])
    (mov qword[0x600088] rcx) (mov rcx qword[rdi+10])
    (mov dword[0x600090] ecx) (mov ecx dword[rdi+18])
    (sub ax dx) (mov 0xfff ecx) (cmp cx dx) (cmova cx dx)
    (sub 16 dx) (mov 12 eax) (sub dx ax) (mov ax word[rdi+8])
    (shl 4 dx) (mov dx word[rdi+6]) (mov dx ax) (ret)))

; private records at 5b0000h hold the count and segment chosen by dos.
; the shadow of conventional ram occupies 510000h through 5affffh.
; only the fixed inline offset can be adopted from an unregistered psp.
(fn record_jobs () (declare (naked) (link-name "record_jobs"))
  (asm
    (movzx word[@psp] eax) (mov dword[@handle_limit] ecx)
    (mov dword[@handle_map] edx) (sub 0x600000 edx) (shr 4 edx)
    (cmp 20 ecx) (cmove eax edx)
    (mov cx word[rax*4+0x5b0000]) (mov dx word[rax*4+0x5b0002]) (ret)))

(fn prefix_jobs () (declare (naked) (link-name "prefix_jobs"))
  (asm
    (movzx word[rdi] ecx) (movzx word[rdi+2] edi) (shl 4 edi)
    (add 0x600000 edi) (lea [rdi+24] eax) (cmp 20 ecx) (cmove eax edi)
    (lea [rdi-0xf0000] esi) (ret)))

(fn select_psp () (declare (naked) (link-name "select_psp"))
  (asm
    (mov ax word[@psp]) (lea [rax*4+0x5b0000] edi)
    (cmp 0 word[rdi]) (mov @adopt_jobs r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @prefix_jobs r11d) (call r11)
    (mov ecx dword[@handle_limit]) (mov edi dword[@handle_map])
    (mov esi dword[@handle_shadow]) (ret)))

; ah=26h and hand-built psps copy numbers without adding references.
; validate the inline layout and every system slot before first use.
(fn adopt_jobs () (declare (naked) (link-name "adopt_jobs"))
  (asm
    (cmp 0x9ff0 eax) (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax edx) (shl 4 edx) (add 0x600000 edx)
    (cmp 20 word[rdx+50]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 24 word[rdx+52]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp ax word[rdx+54]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 20 word[rdi]) (mov ax word[rdi+2])
    (lea [rdx+24] esi) (mov esi dword[@handle_map])
    (lea [rsi-0xf0000] edi) (mov edi dword[@handle_shadow])
    (mov 20 ecx) (mov ecx dword[@handle_limit]) (mov @adopt_slot r11d) (jmp r11)))

(fn adopt_slot () (declare (naked) (link-name "adopt_slot"))
  (asm
    (movzx byte[rsi] eax) (inc esi)
    (cmp 255 eax) (mov @adopt_store r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (shl 4 edx) (add @descriptors edx)
    (cmp 0 dword[rdx+12]) (mov 255 edx) (cmove edx eax) (mov @adopt_store r11d) (jmp r11)))

(fn adopt_store () (declare (naked) (link-name "adopt_store"))
  (asm
    (stosb) (dec ecx) (mov @adopt_slot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn set_psp () (declare (naked) (link-name "set_psp"))
  (asm
    (movzx word[r15+6] eax) (mov @select_psp r11d) (call r11)
    (mov @fetch r11d) (jmp r11)))

(fn get_psp () (declare (naked) (link-name "get_psp"))
  (asm
    (mov word[@psp] ax) (mov ax word[r15+6])
    (mov @fetch r11d) (jmp r11)))

; stage the complete prefix before writing dx:0. ah=26h reads cs,
; whereas ah=55h takes the current psp and the end paragraph in si.
(fn create_psp () (declare (naked) (link-name "create_psp"))
  (asm
    (movzx word[r15+24] esi) (movzx word[@psp] ecx)
    (cmp 0x55 al) (cmove ecx esi) (shl 4 esi) (mov 0x5f0000 edi)
    (mov @prefix_read r11d) (jmp r11)))

(fn prefix_read () (declare (naked) (link-name "prefix_read"))
  (asm
    (and 0xfffff esi) (mov byte[rsi+0x600000] al) (stosb) (inc esi)
    (cmp 0x5f0100 edi) (mov @prefix_read r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 0x5f0018 edi) (cmp 0x55 byte[r15+1])
    (mov @prefix_child r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[0x5f0036] edx) (shl 4 edx) (movzx word[0x5f0034] ecx)
    (mov @prefix_numbers r11d) (jmp r11)))

; the legacy copy uses the public jfn pointer, even for an expanded
; table. si wraps as a word independently of the physical bus.
(fn prefix_numbers () (declare (naked) (link-name "prefix_numbers"))
  (asm
    (lea [rdx+rcx] esi) (and 0xfffff esi) (mov byte[rsi+0x600000] al)
    (stosb) (inc cx) (cmp 0x5f002c edi)
    (mov @prefix_numbers r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov word[0x5f0002] dx) (mov @prefix_finish r11d) (jmp r11)))

(fn prefix_child () (declare (naked) (link-name "prefix_child"))
  (asm
    (mov word[@psp] ax) (mov ax word[0x5f0016])
    (mov dword[@handle_shadow] esi) (mov 20 ecx) (rep movsb)
    (mov word[r15+12] dx) (mov @prefix_finish r11d) (jmp r11)))

(fn prefix_finish () (declare (naked) (link-name "prefix_finish"))
  (asm
    (mov 0x5f0000 edi) (mov word[r15+4] ax) (mov @prefix_header r11d) (call r11)
    (mov al byte[r15]) (mov edi esi) (movzx word[r15+4] edi) (shl 4 edi)
    (mov @prefix_write r11d) (jmp r11)))

(fn prefix_write () (declare (naked) (link-name "prefix_write"))
  (asm
    (and 0xfffff edi) (lodsb) (mov al byte[rdi+0x600000]) (inc edi)
    (cmp 0x5f0100 esi) (mov @prefix_write r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x55 byte[r15+1]) (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+4] eax) (cmp 0x9ff0 eax)
    (mov @fetch r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ax word[@psp]) (shl 4 eax) (lea [rax+0x600018] edi)
    (mov 0x5f0018 esi) (mov @inherit_jobs r11d) (call r11)
    (mov @fetch r11d) (jmp r11)))

; disp save_world publishes the register image below the interrupt
; frame. keep the fast service paths out of this stack switch.
(static dos_pending u8 (declare (section ".data") (mutable) (used) (link-name "dos_pending")))
(fn dos_stack () (declare (naked) (link-name "dos_stack"))
  (asm
    (mov byte[r15+1] al)
    (cmp 0x6c al) (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0x33 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x50 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x51 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x62 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x64 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 byte[@dos_pending])
    (mov @dos_frame r11d) (call r11)
    (movzx word[@psp] edx) (shl 4 edx) (mov 46 esi) (mov 4 ecx)
    (mov @copy_guest_out r11d) (jmp r11)))

; at return, update the saved registers and flags in the caller's
; frame. a psp change must not publish the pointer a second time.
(fn dos_leave () (declare (naked) (link-name "dos_leave"))
  (asm
    (mov 0 byte[@dos_pending])
    (mov @dos_frame r11d) (call r11)
    (mov @fetch r11d) (jmp r11)))

(fn dos_frame () (declare (naked) (link-name "dos_frame"))
  (asm
    (mov 0x5f0280 edi)
    (mov word[r15] ax) (stosw) (mov word[r15+6] ax) (stosw)
    (mov dword[r15+2] eax) (stosd) (mov dword[r15+12] eax) (stosd)
    (mov word[r15+10] ax) (stosw) (mov word[r15+16] ax) (stosw)
    (mov word[r15+20] ax) (stosw)
    (movzx word[r15+24] edx) (shl 4 edx) (mov r12d eax) (sub edx eax) (stosw)
    (mov word[r15+24] ax) (stosw) (mov word[r15+18] ax) (stosw)
    (movzx word[r15+8] esi) (sub 24 si) (mov si word[rdi])
    (movzx word[r15+22] edx) (mov dx word[rdi+2]) (shl 4 edx)
    (mov 0x5f0280 edi) (mov 24 ecx)
    (mov @copy_guest_out r11d) (jmp r11)))

; call 5 hands the caller's cs to ax before replacing ah with cl.
(fn call_five () (declare (naked) (link-name "call_five"))
  (asm
    (movzx word[r15+22] edx) (shl 4 edx) (movzx word[r15+8] esi)
    (mov 0x5f0280 edi) (mov 6 ecx) (mov @copy_guest_in r11d) (call r11)
    (add 6 word[r15+8]) (movzx word[rdi-4] eax) (mov ax word[r15+24])
    (mov ax word[r15]) (shl 4 eax) (movzx word[rdi-2] edx)
    (add edx eax) (and 0xfffff eax) (lea [rax+0x600000] r12d)
    (mov byte[r15+2] al) (cmp 0x24 al) (mov @cpm_zero r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov al byte[r15+1]) (mov @int21 r11d) (jmp r11)))
