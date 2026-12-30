; Copyright (c) 2026 David Lucius Severus

; dispatch guest software interrupts without installing host vectors
(static switch_char u8 (declare (section ".data") (mutable) (used) (link-name "switch_char")) 47)
(static last_error u16 (declare (section ".data") (mutable) (used) (link-name "last_error")))

(fn interrupt () (declare (naked) (link-name "interrupt"))
  (asm
    (mov byte[r12] al) (inc r12d)
    (mov @builtin_interrupt r11d) (jmp r11)))

(fn builtin_interrupt () (declare (naked) (link-name "builtin_interrupt"))
  (asm
    (cmp 0x11 al) (mov @bios_equipment r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x12 al) (mov @bios_memory r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x15 al) (mov @bios_system r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x1a al) (mov @bios_time r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x28 al) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x29 al) (mov @fast_console r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x10 al)
    (mov @bios_video r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x13 al)
    (mov @smart_bios r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x14 al)
    (mov @bios_serial r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x16 al)
    (mov @bios_keyboard r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 0x27 al) (mov @legacy_keep r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x20 al)
    (mov @exit_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x2f al)
    (mov @resident_query r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x25 al)
    (mov @absolute_disk r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x26 al)
    (mov @absolute_disk r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x21 al)
    (mov @format_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @int21 r11d) (jmp r11)))

(fn int21 () (declare (naked) (link-name "int21"))
  (asm
    (mov @dos_stack r11d) (call r11)
    (cmp 0x251f word[r15])
    (mov @graft_replace r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x351f word[r15])
    (mov @graft_vector r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15+1] al)
    (cmp 0x18 al) (mov @cpm_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x1d al) (mov @cpm_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x1e al) (mov @cpm_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x20 al) (mov @cpm_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x61 al) (mov @cpm_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x53 al) (mov @build_dpb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al) (mov @aux_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 al) (mov @aux_write r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x0c al) (mov @flush_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x26 al)
    (mov @create_psp r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x55 al)
    (mov @create_psp r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    ; these services return directly, preserving ax and the incoming flags.
    (cmp 0x50 al)
    (mov @set_psp r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x51 al)
    (mov @get_psp r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x62 al)
    (mov @get_psp r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x25 al)
    (mov @set_vector r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x35 al)
    (mov @get_vector r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x0d al)
    (mov @reset_disk r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 0x1b al)
    (mov @default_dpb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x1c al)
    (mov @select_dpb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x1f al)
    (mov @default_dpb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x32 al)
    (mov @select_dpb r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x34 al)
    (mov @get_indos r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x52 al)
    (mov @dos_variables r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 0 al)
    (mov @exit_zero r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x31 al) (mov @keep_process r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4c al)
    (mov @terminate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x30 al)
    (mov @get_version r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x19 al)
    (mov @get_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 al)
    (mov @display_byte r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @display_string r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (movzx al edx) (sub 0x0f edx) (cmp 8 edx)
    (mov @fcb_service r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (movzx al edx) (sub 0x21 edx) (cmp 3 edx)
    (mov @fcb_service r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (sub 6 edx) (cmp 1 edx)
    (mov @fcb_service r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10))
  (asm
    (cmp 0x29 al)
    (mov @fcb_parse r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx al edx) (sub 0x2a edx) (cmp 3 edx)
    (mov @clock_service r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10))
  (asm
    (cmp 1 al)
    (mov @read_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 al)
    (mov @direct_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 al)
    (mov @read_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @read_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @read_buffer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 11 al)
    (mov @input_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x0e al)
    (mov @set_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x2e al)
    (mov @set_verify_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x33 al)
    (mov @break_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x37 al)
    (mov @char_oper r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x54 al)
    (mov @get_verify_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x38 al)
    (mov @nls_legacy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 0x63 al)
    (mov @nls_dbcs r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x65 al)
    (mov @nls_extended r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x66 al)
    (mov @nls_page r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4b al)
    (mov @run_child r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4d al)
    (mov @child_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push r12) (push r13) (push r15)
    (mov @file_service r11d) (call r11)
    (pop r15) (pop r13) (pop r12)
    (mov @service_status r11d) (jmp r11)))

(fn service_status () (declare (naked) (link-name "service_status"))
  (asm
    (test eax eax)
    (mov @dos_ok r11d) (lea [rip+7] r10) (cmovge r11d r10d) (jmp r10)
    (neg eax) (mov @record_dos_error r11d) (call r11)
    (mov 5 edx) (cmp 32 eax) (cmove edx eax) (cmp 83 eax) (cmove edx eax)
    (mov @dos_error r11d) (jmp r11)))

(fn terminate () (declare (naked) (link-name "terminate"))
  (asm
    (mov byte[r15] al)
    (mov @end_task r11d) (jmp r11)))

(fn get_version () (declare (naked) (link-name "get_version"))
  (asm
    (mov 4 word[r15]) (mov 0xff00 word[r15+6]) (mov 0 word[r15+2])
    (mov @fetch r11d) (jmp r11)))

(fn get_drive () (declare (naked) (link-name "get_drive"))
  (asm
    (mov byte[@default_drive] al) (mov al byte[r15])
    (mov @fetch r11d) (jmp r11)))

(fn set_drive () (declare (naked) (link-name "set_drive"))
  (asm
    (mov byte[r15+4] dl)
    (mov @select_drive r11d) (call r11)
    (mov byte[@last_drive] al) (mov al byte[r15])
    (mov @fetch r11d) (jmp r11)))

; commands and interrupts use the same break and verify flags
(fn set_verify_flag () (declare (naked) (link-name "set_verify_flag"))
  (asm
    (mov byte[r15] al) (and 1 al) (mov al byte[@verify])
    (mov @fetch r11d) (jmp r11)))

(fn get_verify_flag () (declare (naked) (link-name "get_verify_flag"))
  (asm
    (mov byte[@verify] al) (mov al byte[r15])
    (mov @fetch r11d) (jmp r11)))

(fn break_flag () (declare (naked) (link-name "break_flag"))
  (asm
    (mov byte[@check_break] dl)
    (mov byte[r15] al) (test al al)
    (mov @return_dl r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 al)
    (mov @change_break r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 5 al)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 1 dl)
    (mov @return_dl r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 255 byte[r15])
    (mov @fetch r11d) (jmp r11)))

(fn change_break () (declare (naked) (link-name "change_break"))
  (asm
    (mov byte[r15+4] cl) (and 1 cl) (mov cl byte[@check_break])
    (cmp 1 al)
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @return_dl r11d) (jmp r11)))

; getset $char_oper stores the switch byte across program loads.
; device names are always available. function 3 ignores the request.
(fn char_oper () (declare (naked) (link-name "char_oper"))
  (asm
    (mov byte[r15] al) (test al al) (mov byte[@switch_char] dl) (mov @return_dl r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 al) (mov @char_set_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al) (mov 255 dl) (mov @return_dl r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dl byte[r15]) (mov @fetch r11d) (jmp r11)))

(fn char_set_switch () (declare (naked) (link-name "char_set_switch"))
  (asm
    (mov byte[r15+4] al) (mov al byte[@switch_char]) (mov @fetch r11d) (jmp r11)))

(fn return_dl () (declare (naked) (link-name "return_dl"))
  (asm
    (mov dl byte[r15+4])
    (mov @fetch r11d) (jmp r11)))

(fn display_byte () (declare (naked) (link-name "display_byte"))
  (asm
    (mov byte[r15+4] al)
    (mov @cooked_print r11d) (call r11)
    (mov al byte[r15])
    (mov @fetch r11d) (jmp r11)))

; translate the guest data segment and offset
; eax reports the number of accessible bytes from rsi
(fn data_pointer () (declare (naked) (link-name "data_pointer"))
  (asm
    (cmp 0 byte[@character_active])
    (mov @character_pointer r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+16] esi) (shl 4 esi)
    (movzx word[r15+4] eax) (add eax esi)
    (and 0xfffff esi) (add 0x600000 esi)
    (mov 0x700000 eax) (sub esi eax) (ret)))

(fn display_string () (declare (naked) (link-name "display_string"))
  (asm
    (mov @data_pointer r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax ecx)
    (mov @display_next r11d) (jmp r11)))

(fn display_next () (declare (naked) (link-name "display_next"))
  (asm
    (lodsb) (cmp 36 al)
    (mov @display_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @cooked_print r11d) (call r11)
    (dec ecx)
    (mov @display_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @format_error r11d) (jmp r11)))

(fn display_end () (declare (naked) (link-name "display_end"))
  (asm
    (mov 36 byte[r15])
    (mov @fetch r11d) (jmp r11)))

; the carry flag and ax carry the result back to the guest
(fn dos_ok () (declare (naked) (link-name "dos_ok"))
  (asm
    (and 0xfffe word[r15+18]) (mov ax word[r15])
    (mov @fetch r11d) (jmp r11)))

(fn dos_error () (declare (naked) (link-name "dos_error"))
  (asm
    (or 1 word[r15+18]) (mov ax word[r15])
    (mov @fetch r11d) (jmp r11)))

; update only the guest interrupt table
(fn set_vector () (declare (naked) (link-name "set_vector"))
  (asm
    (movzx byte[r15] eax) (shl 2 eax)
    (mov word[r15+4] dx) (mov dx word[rax+0x600000])
    (mov word[r15+16] dx) (mov dx word[rax+0x600002])
    (mov @fetch r11d) (jmp r11)))

(fn get_vector () (declare (naked) (link-name "get_vector"))
  (asm
    (movzx byte[r15] eax) (shl 2 eax)
    (mov word[rax+0x600000] dx) (mov dx word[r15+6])
    (mov word[rax+0x600002] dx) (mov dx word[r15+20])
    (mov @fetch r11d) (jmp r11)))

(fn get_indos () (declare (naked) (link-name "get_indos"))
  (asm
    (mov 0x70 word[r15+20]) (mov 0 word[r15+6])
    (mov @fetch r11d) (jmp r11)))

(fn reset_disk () (declare (naked) (link-name "reset_disk"))
  (asm
    (sub 8 rsp) (mov dword[0x4ffff0] r11d)
    (call r11) (add 8 rsp)
    (mov @fetch r11d) (jmp r11)))
