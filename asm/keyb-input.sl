; Copyright (c) 2026 David Lucius Severus

; keybi9 for the dos 4.00 enhanced at keyboard.
(static kb_extra u16 (declare (section ".data") (mutable) (used) (link-name "kb_extra")))
(static kb_error u16 (declare (section ".data") (mutable) (used) (link-name "kb_error")))
(static kb_dead u8 (declare (section ".data") (mutable) (used) (link-name "kb_dead")))
(static kb_prefix u8 (declare (section ".data") (mutable) (used) (link-name "kb_prefix")))
(static kb_alt u8 (declare (section ".data") (mutable) (used) (link-name "kb_alt")))
(static kb_locks u8 (declare (section ".data") (mutable) (used) (link-name "kb_locks")))
(static kb_flags (Array u8 8) (declare (section ".data") (mutable) (used) (link-name "kb_flags")))

; pass both bytes of the translated word to bios. the command editor
; and dos streams take its character byte.
(fn kb_pop () (declare (naked) (link-name "kb_pop"))
  (asm
    (movzx word[@kb_extra] eax) (mov 0 word[@kb_extra]) (mov @kb_deliver r11d) (jmp r11)))

(fn kb_deliver () (declare (naked) (link-name "kb_deliver"))
  (asm
    (test ax ax) (mov @poll r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@bios_wait]) (mov @key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ax word[@bios_pending]) (mov @bios_deliver r11d) (jmp r11)))

(fn kb_scancode () (declare (naked) (link-name "kb_scancode"))
  (asm
    (movzx byte[@kb_prefix] ecx) (cmp 224 eax) (sete dl) (mov dl byte[@kb_prefix])
    (mov eax edx) (and 127 edx)
    (cmp 29 edx) (mov @control_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 edx) (mov @shift_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 54 edx) (mov @shift_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 56 edx) (mov @kb_alt_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 128 eax) (mov @poll r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 58 eax) (mov @kb_caps_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 69 eax) (mov @kb_num_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rbx) (push rbp) (push rsi) (push rdi) (push r8)
    (push r9) (push r12) (push r13) (push r14))
  (asm
    (mov eax r12d) (mov @kb_input r11d) (call r11)
    (pop r14) (pop r13) (pop r12) (pop r9)
    (pop r8) (pop rdi) (pop rsi) (pop rbp) (pop rbx) (mov @kb_deliver r11d) (jmp r11)))

(fn kb_alt_key () (declare (naked) (link-name "kb_alt_key"))
  (asm
    (inc ecx) (xor edx edx) (test 128 al) (cmovne edx ecx)
    (mov cl byte[@kb_alt]) (mov @poll r11d) (jmp r11)))

(fn kb_caps_key () (declare (naked) (link-name "kb_caps_key"))
  (asm
    (xor 64 byte[@kb_locks]) (mov @poll r11d) (jmp r11)))

(fn kb_num_key () (declare (naked) (link-name "kb_num_key"))
  (asm
    (xor 32 byte[@kb_locks]) (mov @poll r11d) (jmp r11)))

; ctrl + alt + f1 selects the us firmware map. f2 restores national mode.
(fn kb_input () (declare (naked) (link-name "kb_input"))
  (asm
    (mov 0 word[@kb_error])
    (cmp 0 byte[@kb_alt]) (mov @kb_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@control_down]) (mov @kb_start r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r12-59] eax) (cmp 1 eax) (mov @kb_start r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov al byte[@kb_national]) (mov 0 byte[@kb_dead]) (mov @fail r11d) (jmp r11)))

; iff and andf address a byte of the bios flags or keyb's private
; shift-state and dead-key bytes. the latter lasts for one make code.
(fn kb_start () (declare (naked) (link-name "kb_start"))
  (asm
    (cmp 0 byte[@kb_national]) (mov @kb_plain r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @kb_flags edi) (movzx byte[@kb_locks] eax)
    (movzx byte[@control_down] edx) (shl 2 edx) (or edx eax)
    (shl 4 edx) (cmp 0 byte[@kb_alt]) (setne bl) (movzx bl ebx)
    (shl 3 ebx) (or ebx eax) (mov al byte[rdi])
    (shl 2 ebx) (or ebx edx)
    (cmp 0 byte[@shifted]) (setne bl) (shl 7 bl) (or bl dl)
    (mov dl byte[rdi+4]) (shl 1 ecx))
  (asm
    (cmp 2 byte[@kb_alt]) (sete bl) (shl 3 bl) (or bl cl) (mov cl byte[rdi+3])
    (mov byte[@kb_dead] al) (mov al byte[rdi+5]) (mov 0 byte[@kb_dead])
    (mov @kb_table r13d) (add 47 r13d)
    (movzx word[r13] r14d) (add r13d r14d) (add 4 r13d)
    (xor ebp ebp) (mov @kb_logic r11d) (jmp r11)))

; r12 scan, r13 program counter, r14 end, ebp inactive nesting depth.
; r9 holds the opcode, r8 its byte operand. goto is forward relative.
(fn kb_logic () (declare (naked) (link-name "kb_logic"))
  (asm
    (cmp r14d r13d) (mov @kb_plain r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[r13] r9d) (movzx byte[r13+1] r8d) (inc r13d)
    (cmp 0x20 r9d) (mov @kb_condition r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x30 r9d) (mov @kb_else r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x40 r9d) (mov @kb_endif r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10))
  (asm
    (cmp 0x80 r9d) (mov @kb_action r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0xa0 r9d) (mov @kb_long r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0xb0 r9d) (mov @kb_logic r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ebp ebp) (mov @kb_logic r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @kb_flags eax) (mov 0 byte[rax+5]) (mov @kb_logic r11d) (jmp r11)))

(fn kb_condition () (declare (naked) (link-name "kb_condition"))
  (asm
    (inc r13d) (cmp r14d r13d) (mov @kb_plain r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test ebp ebp) (mov @kb_test r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 r9d) (mov @kb_logic r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @kb_skip r11d) (jmp r11)))

(fn kb_test () (declare (naked) (link-name "kb_test"))
  (asm
    (mov @kb_flags esi) (mov r9d eax) (and 7 eax)
    (movzx byte[rsi+rax] ecx) (test r8d ecx) (setne al)
    (test 8 r9d) (setne dl) (cmp dl al) (mov @kb_logic r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @kb_skip r11d) (jmp r11)))

(fn kb_skip () (declare (naked) (link-name "kb_skip"))
  (asm
    (inc ebp) (mov @kb_logic r11d) (jmp r11)))

(fn kb_else () (declare (naked) (link-name "kb_else"))
  (asm
    (cmp 1 ebp) (mov @kb_logic r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor 1 ebp) (mov @kb_logic r11d) (jmp r11)))

(fn kb_endif () (declare (naked) (link-name "kb_endif"))
  (asm
    (test ebp ebp) (mov @kb_logic r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ebp) (mov @kb_logic r11d) (jmp r11)))

(fn kb_long () (declare (naked) (link-name "kb_long"))
  (asm
    (add 2 r13d) (cmp r14d r13d) (mov @kb_plain r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0x80 r9d) (mov @kb_ifkbd r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ebp ebp) (mov @kb_logic r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x91 r9d) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x90 r9d) (mov @kb_plain r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (movzx word[r13-2] eax) (add eax r13d) (mov @kb_logic r11d) (jmp r11)))

(fn kb_ifkbd () (declare (naked) (link-name "kb_ifkbd"))
  (asm
    (test ebp ebp) (mov @kb_skip r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[r13-1]) (mov @kb_logic r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @kb_skip r11d) (jmp r11)))

; the release kdf sets exit_if_found. set_flag looks only in the common
; section. xlatt and put_error try the selected page before common.
(fn kb_action () (declare (naked) (link-name "kb_action"))
  (asm
    (inc r13d) (cmp r14d r13d) (mov @kb_plain r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test ebp ebp) (mov @kb_logic r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x50 r9d) (mov @kb_logic r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x60 r9d) (mov @kb_common r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @kb_table esi) (movzx word[rsi+28] eax) (mov @kb_lookup r11d) (call r11))
  (asm
    (test eax eax) (mov @kb_hit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @kb_common r11d) (jmp r11)))

(fn kb_common () (declare (naked) (link-name "kb_common"))
  (asm
    (mov @kb_table esi) (movzx word[rsi+36] eax) (mov @kb_lookup r11d) (call r11)
    (cmp 0x70 r9d) (mov @kb_accent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax) (mov @kb_logic r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @kb_hit r11d) (jmp r11)))

(fn kb_hit () (declare (naked) (link-name "kb_hit"))
  (asm
    (cmp 0x70 r9d) (mov @kb_accent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x60 r9d) (mov @kb_set r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 255 al) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @kb_word r11d) (jmp r11)))

(fn kb_set () (declare (naked) (link-name "kb_set"))
  (asm
    (mov al byte[@kb_dead]) (mov @fail r11d) (jmp r11)))

(fn kb_accent () (declare (naked) (link-name "kb_accent"))
  (asm
    (mov ax word[@kb_error]) (mov @kb_logic r11d) (jmp r11)))

; fallback for keys left to the firmware, including the us layout.
(fn kb_plain () (declare (naked) (link-name "kb_plain"))
  (asm
    (xor eax eax) (cmp 58 r12d) (mov @kb_word r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0 byte[@kb_alt]) (mov @kb_word r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @unshift esi) (movzx byte[rsi+r12] eax)
    (cmp 15 r12d) (mov @kb_tab r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@shifted]) (setne cl)
    (lea [rax-97] edx) (cmp 25 edx) (mov @kb_case r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (cmp 0 byte[@control_down]) (mov @kb_ctrl r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 64 byte[@kb_locks]) (setne dl) (xor dl cl)
    (mov @kb_case r11d) (jmp r11)))

(fn kb_ctrl () (declare (naked) (link-name "kb_ctrl"))
  (asm
    (and 31 eax) (mov @kb_scan_word r11d) (jmp r11)))

(fn kb_tab () (declare (naked) (link-name "kb_tab"))
  (asm
    (mov 9 eax) (mov @kb_scan_word r11d) (jmp r11)))

(fn kb_case () (declare (naked) (link-name "kb_case"))
  (asm
    (test cl cl) (mov @kb_scan_word r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @shift esi) (movzx byte[rsi+r12] eax) (mov @kb_scan_word r11d) (jmp r11)))

(fn kb_scan_word () (declare (naked) (link-name "kb_scan_word"))
  (asm
    (test eax eax) (mov @kb_word r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r12d edx) (shl 8 edx) (or edx eax) (mov @kb_word r11d) (jmp r11)))

(fn kb_word () (declare (naked) (link-name "kb_word"))
  (asm
    (cmp 0 word[@kb_error]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ax word[@kb_extra]) (movzx word[@kb_error] eax) (ret)))

; installation checked every state size and the zero terminator.
(fn kb_lookup () (declare (naked) (link-name "kb_lookup"))
  (asm
    (sub 0x10dc eax) (lea [rsi+rax+4] esi) (mov @kb_state r11d) (jmp r11)))

(fn kb_state () (declare (naked) (link-name "kb_state"))
  (asm
    (movzx word[rsi] edx) (test edx edx) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add esi edx) (movzx byte[rsi+2] eax)
    (cmp r8d eax) (mov @kb_match r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edx esi) (mov @kb_state r11d) (jmp r11)))

(fn kb_match () (declare (naked) (link-name "kb_match"))
  (asm
    (movzx word[rsi+5] eax) (cmp 0x70 r9d) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 7 esi) (cmp 0x60 r9d) (mov @kb_xlat r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi] ecx) (add 2 esi) (mov @kb_triplet r11d) (jmp r11)))

(fn kb_triplet () (declare (naked) (link-name "kb_triplet"))
  (asm
    (test ecx ecx) (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+3] edi) (cmp edx edi) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[rsi] eax) (cmp r12d eax) (mov @kb_dead_key r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi esi) (dec ecx) (mov @kb_triplet r11d) (jmp r11)))

(fn kb_dead_key () (declare (naked) (link-name "kb_dead_key"))
  (asm
    (cmp 5 byte[rsi+1]) (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rsi+2] eax) (ret)))

; a table contains a scan range or a sparse list. always bound the
; latter by both length and count (sp has one inconsistent count).
(fn kb_xlat () (declare (naked) (link-name "kb_xlat"))
  (asm
    (lea [rsi+2] eax) (cmp edx eax) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi] edi) (cmp 5 edi) (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (add esi edi) (cmp edx edi) (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[rsi+2] ebx) (movzx byte[rsi+3] ecx)
    (test 64 ebx) (mov @kb_sparse r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (cmp ecx r12d) (mov @kb_next_table r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx byte[rsi+4] eax) (cmp eax r12d) (mov @kb_next_table r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov r12d eax) (sub ecx eax)
    (test 0xa0 ebx) (lea [rax+rax] ecx) (cmove ecx eax)
    (lea [rsi+rax+5] esi) (lea [rsi+1] eax)
    (cmp edi eax) (mov @kb_next_table r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @kb_entry r11d) (jmp r11)))

(fn kb_sparse () (declare (naked) (link-name "kb_sparse"))
  (asm
    (add 4 esi) (mov @kb_pair r11d) (jmp r11)))

(fn kb_pair () (declare (naked) (link-name "kb_pair"))
  (asm
    (test ecx ecx) (mov @kb_next_table r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+2] eax) (cmp edi eax) (mov @kb_next_table r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[rsi] eax) (inc esi) (cmp eax r12d) (mov @kb_entry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+1] eax) (add 2 esi) (test 0xa0 ebx) (cmovne eax esi)
    (dec ecx) (mov @kb_pair r11d) (jmp r11)))

(fn kb_entry () (declare (naked) (link-name "kb_entry"))
  (asm
    (movzx byte[rsi] eax) (test 32 ebx) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 128 ebx) (mov @kb_with_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rsi+2] eax) (cmp edi eax) (mov @kb_next_table r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi] eax) (ret)))

(fn kb_with_scan () (declare (naked) (link-name "kb_with_scan"))
  (asm
    (mov r12d edx) (shl 8 edx) (or edx eax) (ret)))

(fn kb_next_table () (declare (naked) (link-name "kb_next_table"))
  (asm
    (mov edi esi) (mov @kb_xlat r11d) (jmp r11)))
