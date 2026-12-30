; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft cmd/mode/modepars.asm and modecom.asm, serial device.
(static mode_bad (Str 24) (declare (used) (link-name "mode_bad")) "Invalid parameter - ")
(static mode_switch (Str 24) (declare (used) (link-name "mode_switch")) "Invalid switch - ")
(static mode_unsupported (Str 48) (declare (used) (link-name "mode_unsupported")) "Function not supported on this computer - ")
(static mode_missing (Str 24) (declare (used) (link-name "mode_missing")) "Baud rate required")
(static mode_extra (Str 32) (declare (used) (link-name "mode_extra")) "Invalid number of parameters")
(static mode_format (Str 32) (declare (used) (link-name "mode_format")) "Parameter format not correct - ")
(static mode_absent (Str 32) (declare (used) (link-name "mode_absent")) "Illegal device name - COM")
(static mode_label (Str 8) (declare (used) (link-name "mode_label")) "COM1: ")
(static mode_status (Str 64) (declare (used) (link-name "mode_status")) "Status for device COM1:\r\n-----------------------\r\nRETRY=")
(static mode_none (Str 8) (declare (used) (link-name "mode_none")) "NONE")
(static mode_parity (Str 8) (declare (used) (link-name "mode_parity")) "eeon")
(static mode_retry (Str 8) (declare (used) (link-name "mode_retry")) "--pber")
(static mode_query (Str 8) (declare (used) (link-name "mode_query")) "--BBER")
(static mode_devices (Str 48) (declare (used) (link-name "mode_devices")) "com     com1    com2    com3    com4    ")
(static mode_switches (Str 32) (declare (used) (link-name "mode_switches")) "/sta    /stat   /status ")
(static mode_keys (Str 48) (declare (used) (link-name "mode_keys")) "baud    parity  data    stop    retry   ")
(static mode_rates (Str 152) (declare (used) (link-name "mode_rates")) "110     150     300     600     1200    2400    4800    9600    11      15      30      60      12      24      48      96      19      19200   ")
(static mode_checks (Str 88) (declare (used) (link-name "mode_checks")) "e       o       n       even    odd     none    m       s       mark    space   ")
(static mode_widths (Str 40) (declare (used) (link-name "mode_widths")) "7       8       5       6       ")
(static mode_stops (Str 32) (declare (used) (link-name "mode_stops")) "1       2       1.5     ")
(static mode_retries (Str 56) (declare (used) (link-name "mode_retries")) "n       p       b       e       r       none    ")

(static mode_args (Array u8 8) (declare (section ".data") (mutable) (used) (link-name "mode_args")))
(static mode_saved u8 (declare (section ".data") (mutable) (used) (link-name "mode_saved")))
(static mode_blanks (Str 16) (declare (used) (link-name "mode_blanks")) "        ")
(static mode_masks (Array u8 5) (declare (used) (link-name "mode_masks")) (arr (1 2 4 8 16)))
(static mode_speeds (Array u16 8) (declare (used) (link-name "mode_speeds"))
  (arr (110 150 300 600 1200 2400 4800 9600)))

; match edx..esi against padded slots at edi, retaining the raw token.
(fn mode_find () (declare (naked) (link-name "mode_find"))
  (asm
    (mov esi ecx) (sub edx ecx) (mov @mode_miss r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 ecx) (mov @mode_miss r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov qword[@mode_blanks] rax) (mov @mode_pack r11d) (jmp r11)))

(fn mode_pack () (declare (naked) (link-name "mode_pack"))
  (asm
    (shl 8 rax) (dec ecx) (mov byte[rdx+rcx] al) (or 32 al)
    (test ecx ecx) (mov @mode_pack r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ecx) (mov @mode_lookup r11d) (jmp r11)))

(fn mode_lookup () (declare (naked) (link-name "mode_lookup"))
  (asm
    (cmp 0 byte[rdi]) (mov @mode_miss r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rdi] rax) (mov @mode_hit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 8 edi) (inc ecx) (mov @mode_lookup r11d) (jmp r11)))

(fn mode_hit () (declare (naked) (link-name "mode_hit"))
  (asm
    (mov ecx eax) (ret)))

(fn mode_miss () (declare (naked) (link-name "mode_miss"))
  (asm
    (xor eax eax) (ret)))

(fn mode_key_end () (declare (naked) (link-name "mode_key_end"))
  (asm
    (mov 61 edi) (mov @mode_word r11d) (jmp r11)))

(fn mode_value_end () (declare (naked) (link-name "mode_value_end"))
  (asm
    (xor edi edi) (mov @mode_word r11d) (jmp r11)))

(fn mode_word () (declare (naked) (link-name "mode_word"))
  (asm
    (movzx byte[rsi] eax) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp edi eax) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @mode_word r11d) (jmp r11)))

; r12 counts positional arguments, r13 records named arguments and
; r15 holds the device. change the uart only after validating all fields.
(fn mode_command () (declare (naked) (link-name "mode_command"))
  (asm
    (mov 1 byte[@errorlevel]) (mov @newline r11d) (call r11)
    (xor eax eax) (mov rax qword[@mode_args])
    (xor r12d r12d) (xor r13d r13d)
    (mov dword[@cmd_start] esi) (add 4 esi) (mov @skip_spaces r11d) (call r11)
    (mov esi ebp) (mov @mode_key_end r11d) (call r11)
    (cmp 47 byte[rbp]) (mov @mode_bad_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebp edx) (mov @mode_devices edi) (mov @mode_find r11d) (call r11)
    (test eax eax) (mov @mode_unknown r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax r15d) (cmp 61 byte[rsi]) (mov @mode_equals r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mode_next r11d) (jmp r11)))

(fn mode_unknown () (declare (naked) (link-name "mode_unknown"))
  (asm
    (cmp 58 byte[rsi]) (mov @mode_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rsi+1]) (mov @mode_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @mode_invalid r11d) (jmp r11)))

(fn mode_equals () (declare (naked) (link-name "mode_equals"))
  (asm
    (mov esi ebp) (mov @mode_value_end r11d) (call r11) (mov @mode_invalid r11d) (jmp r11)))

(fn mode_next () (declare (naked) (link-name "mode_next"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (cmp 44 byte[rsi]) (mov @mode_delimiter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi]) (mov @mode_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mode_delimiter r11d) (jmp r11)))

(fn mode_delimiter () (declare (naked) (link-name "mode_delimiter"))
  (asm
    (inc esi) (mov @skip_spaces r11d) (call r11) (mov @mode_scan r11d) (jmp r11)))

(fn mode_scan () (declare (naked) (link-name "mode_scan"))
  (asm
    (cmp 0 byte[rsi]) (mov @mode_finish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 r12d) (mov @mode_overflow r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov esi ebp) (cmp 44 byte[rsi]) (mov @mode_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 byte[rsi]) (mov @mode_slash r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mode_key_end r11d) (call r11) (mov esi ebx) (mov @skip_spaces r11d) (call r11)
    (cmp 61 byte[rsi]) (mov @mode_keyword r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx esi) (test 31 r13d) (mov @mode_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r12d r14d) (inc r12d) (mov ebp edx) (mov @mode_option r11d) (jmp r11)))

(fn mode_empty () (declare (naked) (link-name "mode_empty"))
  (asm
    (test r12d r12d) (mov @mode_omit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (cmp 0 byte[rsi]) (mov @mode_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mode_bad esi) (mov @write r11d) (call r11) (mov 32 al) (mov @putc r11d) (call r11) (mov @mode_done r11d) (jmp r11)))

(fn mode_omit () (declare (naked) (link-name "mode_omit"))
  (asm
    (inc r12d) (mov @mode_delimiter r11d) (jmp r11)))

(fn mode_slash () (declare (naked) (link-name "mode_slash"))
  (asm
    (mov @mode_value_end r11d) (call r11) (mov ebp edx) (mov @mode_switches edi) (mov @mode_find r11d) (call r11)
    (test eax eax) (mov @mode_bad_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 32 r13d) (mov @mode_overflow r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 32 r13d) (mov @mode_next r11d) (jmp r11)))

(fn mode_keyword () (declare (naked) (link-name "mode_keyword"))
  (asm
    (mov esi r9d) (mov ebx esi) (mov ebp edx) (mov @mode_keys edi) (mov @mode_find r11d) (call r11)
    (dec eax) (mov eax r14d)
    (lea [r9+1] esi) (mov @skip_spaces r11d) (call r11) (mov esi edx) (mov @mode_value_end r11d) (call r11)
    (cmp 4 r14d) (mov @mode_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp edx esi) (mov @mode_no_value r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mode_masks edi) (movzx byte[rdi+r14] ecx)
    (test ecx r13d) (mov @mode_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or ecx r13d) (mov @mode_option r11d) (jmp r11)))

(fn mode_option () (declare (naked) (link-name "mode_option"))
  (asm
    (test r14d r14d) (mov @mode_baud r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 r14d) (mov @mode_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 r14d) (mov @mode_repeat r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mode_widths edi) (mov @mode_stops eax)
    (cmp 3 r14d) (cmove eax edi) (mov @mode_find r11d) (call r11)
    (cmp 2 eax) (mov @mode_not_supported r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @mode_accept r11d) (jmp r11)))

(fn mode_baud () (declare (naked) (link-name "mode_baud"))
  (asm
    (mov @mode_rates edi) (mov @mode_find r11d) (call r11)
    (cmp 16 eax) (mov @mode_not_supported r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 8 eax) (mov @mode_accept r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (sub 8 eax) (mov @mode_accept r11d) (jmp r11)))

(fn mode_check () (declare (naked) (link-name "mode_check"))
  (asm
    (mov @mode_checks edi) (mov @mode_find r11d) (call r11)
    (cmp 6 eax) (mov @mode_not_supported r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 3 eax) (mov @mode_accept r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (sub 3 eax) (mov @mode_accept r11d) (jmp r11)))

(fn mode_repeat () (declare (naked) (link-name "mode_repeat"))
  (asm
    (mov @mode_retries edi) (mov @mode_find r11d) (call r11)
    (mov 1 edx) (cmp 6 eax) (cmove edx eax) (mov @mode_accept r11d) (jmp r11)))

(fn mode_accept () (declare (naked) (link-name "mode_accept"))
  (asm
    (test eax eax) (mov @mode_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mode_args edi) (cmp 0 byte[rdi+r14]) (mov @mode_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov al byte[rdi+r14]) (mov @mode_next r11d) (jmp r11)))

(fn mode_invalid () (declare (naked) (link-name "mode_invalid"))
  (asm
    (mov @mode_bad edi) (mov @mode_error r11d) (jmp r11)))

(fn mode_bad_switch () (declare (naked) (link-name "mode_bad_switch"))
  (asm
    (mov @mode_switch edi) (mov @mode_error r11d) (jmp r11)))

(fn mode_not_supported () (declare (naked) (link-name "mode_not_supported"))
  (asm
    (mov @mode_unsupported edi) (mov @mode_error r11d) (jmp r11)))

(fn mode_no_value () (declare (naked) (link-name "mode_no_value"))
  (asm
    (mov @mode_format edi) (mov @mode_error r11d) (jmp r11)))

(fn mode_error () (declare (naked) (link-name "mode_error"))
  (asm
    (mov esi ebx) (mov edi esi) (mov @write r11d) (call r11) (mov ebp esi) (mov @mode_show r11d) (jmp r11)))

(fn mode_show () (declare (naked) (link-name "mode_show"))
  (asm
    (cmp ebx esi) (mov @mode_done r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (mov @putc r11d) (call r11) (mov @mode_show r11d) (jmp r11)))

(fn mode_overflow () (declare (naked) (link-name "mode_overflow"))
  (asm
    (mov @mode_extra esi) (mov @write r11d) (call r11) (mov @mode_done r11d) (jmp r11)))

(fn mode_finish () (declare (naked) (link-name "mode_finish"))
  (asm
    (mov @mode_args ebx)
    (cmp 0 byte[rbx]) (mov @mode_check_device r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 qword[rbx]) (mov @mode_check_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @mode_missing esi) (mov @write r11d) (call r11) (mov @mode_done r11d) (jmp r11)))

(fn mode_check_device () (declare (naked) (link-name "mode_check_device"))
  (asm
    (cmp 2 r15d) (mov @mode_select r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @mode_absent esi) (mov @write r11d) (call r11) (mov r15d eax) (add 47 al) (mov @putc r11d) (call r11) (mov @mode_done r11d) (jmp r11)))

(fn mode_select () (declare (naked) (link-name "mode_select"))
  (asm
    (mov 0 byte[@errorlevel]) (cmp 0 byte[rbx]) (mov @mode_program r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mode_status esi) (mov @write r11d) (call r11) (movzx byte[@mode_saved] eax)
    (cmp 2 eax) (mov @mode_active r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @mode_none esi) (mov @write r11d) (call r11) (mov @mode_done r11d) (jmp r11)))

(fn mode_active () (declare (naked) (link-name "mode_active"))
  (asm
    (mov @mode_query edi) (mov byte[rdi+rax] al) (mov @putc r11d) (call r11) (mov @mode_done r11d) (jmp r11)))

; the at bios sees an explicit stop=2 in bl only. the implicit 110
; baud default is the case that sets bit two in al for int 14h.
(fn mode_program () (declare (naked) (link-name "mode_program"))
  (asm
    (movzx byte[rbx] eax) (dec eax) (shl 5 eax)
    (cmp 0 byte[rbx+3]) (mov @mode_set_width r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[rbx+3]) (test eax eax) (mov @mode_set_width r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 byte[rbx+3]) (or 4 eax) (mov @mode_set_width r11d) (jmp r11)))

(fn mode_set_width () (declare (naked) (link-name "mode_set_width"))
  (asm
    (or 2 eax) (cmp 2 byte[rbx+2]) (mov @mode_set_parity r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 1 eax) (mov @mode_set_parity r11d) (jmp r11)))

(fn mode_set_parity () (declare (naked) (link-name "mode_set_parity"))
  (asm
    (cmp 3 byte[rbx+1]) (mov @mode_install r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 8 eax) (cmp 2 byte[rbx+1]) (mov @mode_install r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (or 16 eax) (mov @mode_install r11d) (jmp r11)))

(fn mode_install () (declare (naked) (link-name "mode_install"))
  (asm
    (mov @uart_init r11d) (call r11) (mov byte[rbx+4] al) (mov al byte[@mode_saved])
    (mov @mode_label esi) (mov @write r11d) (call r11)
    (movzx byte[rbx] eax) (dec eax) (mov @mode_speeds edi)
    (movzx word[rdi+rax*2] eax) (mov @decimal r11d) (call r11)
    (mov 44 al) (mov @putc r11d) (call r11) (movzx byte[rbx+1] eax)
    (mov @mode_parity edi) (mov byte[rdi+rax] al) (mov @putc r11d) (call r11)
    (mov 44 al) (mov @putc r11d) (call r11) (mov 55 eax) (mov 56 edx) (cmp 2 byte[rbx+2]) (cmove edx eax) (mov @putc r11d) (call r11)
    (mov 44 al) (mov @putc r11d) (call r11) (mov byte[rbx+3] al) (add 48 al) (mov @putc r11d) (call r11)
    (mov 44 al) (mov @putc r11d) (call r11) (movzx byte[rbx+4] eax)
    (mov @mode_retry edi) (mov byte[rdi+rax] al) (mov @putc r11d) (call r11) (mov @mode_done r11d) (jmp r11)))

(fn mode_done () (declare (naked) (link-name "mode_done"))
  (asm
    (mov @newline r11d) (call r11) (mov @prompt r11d) (jmp r11)))
