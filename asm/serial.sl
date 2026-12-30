; Copyright (c) 2026 David Lucius Severus

; the emulated 8250 belongs to the guest across program loads.
; registers 8 and 9 are the divisor when line control bit 7 is set.
(static uart (Array u8 10) (declare (section ".data") (mutable) (used) (link-name "uart"))
  (arr (0 0 1 3 8 96 176 0 48 0)))
(static uart_divisors (Array u16 8) (declare (used) (link-name "uart_divisors"))
  (arr (1047 768 384 192 96 48 24 12)))

(fn uart_init () (declare (naked) (link-name "uart_init"))
  (asm
    (mov @uart edi) (mov al byte[rdi+3]) (and 31 byte[rdi+3])
    (movzx al eax) (shr 5 eax) (mov @uart_divisors edx)
    (mov word[rdx+rax*2] ax) (mov ax word[rdi+8]) (ret)))

(fn bios_serial () (declare (naked) (link-name "bios_serial"))
  (asm
    (cmp 0 word[r15+4]) (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @uart edi) (movzx byte[r15+1] eax)
    (cmp 3 eax) (mov @uart_status r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 eax) (mov @uart_send r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 eax) (mov @uart_receive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax) (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[r15] al) (mov @uart_init r11d) (call r11)
    (mov @uart_status r11d) (jmp r11)))

(fn uart_status () (declare (naked) (link-name "uart_status"))
  (asm
    (mov byte[rdi+5] al) (mov al byte[r15+1])
    (mov byte[rdi+6] al) (mov al byte[r15]) (mov @fetch r11d) (jmp r11)))

(fn uart_send () (declare (naked) (link-name "uart_send"))
  (asm
    (mov byte[r15] al) (xor edx edx) (mov @uart_write r11d) (call r11)
    (mov byte[rdi+5] al) (mov al byte[r15+1]) (mov @fetch r11d) (jmp r11)))

(fn uart_receive () (declare (naked) (link-name "uart_receive"))
  (asm
    (mov 0xe0 byte[r15+1]) (test 1 byte[rdi+5]) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[rdi] eax) (mov ax word[r15]) (and 254 byte[rdi+5]) (mov @fetch r11d) (jmp r11)))

; handle e4..e7 and ec..ef on a private bus. word accesses use two
; consecutive byte ports. no guest instruction performs host i/o.
(fn port_io () (declare (naked) (link-name "port_io"))
  (asm
    (mov eax ebx) (movzx word[r15+4] ebp)
    (test 8 al) (mov @port_first r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp r13d r12d) (mov @format_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx byte[r12] ebp) (inc r12d) (mov @port_first r11d) (jmp r11)))

(fn port_first () (declare (naked) (link-name "port_first"))
  (asm
    (mov @uart edi) (mov r15d esi) (mov @port_byte r11d) (call r11)
    (test 1 bl) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc bp) (inc esi) (mov @port_byte r11d) (call r11) (mov @fetch r11d) (jmp r11)))

(fn port_byte () (declare (naked) (link-name "port_byte"))
  (asm
    (movzx bp edx) (sub 0x3f8 edx) (cmp 7 edx) (mov @port_missing r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 2 edx) (mov @port_access r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (test 128 byte[rdi+3]) (mov @port_access r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 8 edx) (mov @port_access r11d) (jmp r11)))

(fn port_missing () (declare (naked) (link-name "port_missing"))
  (asm
    (test 2 bl) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 255 byte[rsi]) (ret)))

(fn port_access () (declare (naked) (link-name "port_access"))
  (asm
    (mov byte[rsi] al) (test 2 bl) (mov @uart_write r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rdi+rdx] al) (mov al byte[rsi]) (test edx edx) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (and 254 byte[rdi+5]) (ret)))

(fn uart_write () (declare (naked) (link-name "uart_write"))
  (asm
    (test edx edx) (mov @uart_transmit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 edx) (mov @uart_fifo r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 edx) (mov @uart_modem r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 edx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 edx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 edx) (mov @uart_store r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (and 15 al) (mov @uart_store r11d) (jmp r11)))

(fn uart_store () (declare (naked) (link-name "uart_store"))
  (asm
    (mov al byte[rdi+rdx]) (ret)))

(fn uart_transmit () (declare (naked) (link-name "uart_transmit"))
  (asm
    (test 16 byte[rdi+4]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov al byte[rdi]) (or 1 byte[rdi+5]) (ret)))

(fn uart_fifo () (declare (naked) (link-name "uart_fifo"))
  (asm
    (test 2 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 254 byte[rdi+5]) (ret)))

(fn uart_modem () (declare (naked) (link-name "uart_modem"))
  (asm
    (and 31 al) (mov al byte[rdi+4]) (mov 176 byte[rdi+6])
    (test 16 al) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (and 12 edx) (shl 4 edx)
    (mov eax ecx) (and 2 ecx) (shl 3 ecx) (or ecx edx)
    (and 1 eax) (shl 5 eax) (or eax edx) (mov dl byte[rdi+6]) (ret)))

; string i/o uses the same private bus as in and out.
(fn port_string () (declare (naked) (link-name "port_string"))
  (asm
    (mov eax ebx)
    (mov 14 r8d) (test 2 bl) (mov @port_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 12 r8d) (mov @source_base r11d) (call r11)
    (mov eax r9d) (mov @port_repeat r11d) (jmp r11)))

(fn port_input () (declare (naked) (link-name "port_input"))
  (asm
    (movzx word[r15+20] r9d) (shl 4 r9d) (mov @port_repeat r11d) (jmp r11)))

(fn port_repeat () (declare (naked) (link-name "port_repeat"))
  (asm
    (cmp 0 byte[@repeat_prefix]) (mov @port_transfer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 word[r15+2]) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec word[r15+2]) (mov @port_transfer r11d) (jmp r11)))

(fn port_transfer () (declare (naked) (link-name "port_transfer"))
  (asm
    (movzx word[r15+4] ebp) (mov @uart edi)
    (movzx word[r15+r8] esi) (add r9d esi) (and 0xfffff esi) (add 0x600000 esi)
    (mov @port_byte r11d) (call r11)
    (test 1 bl) (mov @port_advance r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc bp) (sub 0x5fffff esi) (and 0xfffff esi) (add 0x600000 esi)
    (mov @port_byte r11d) (call r11) (mov @port_advance r11d) (jmp r11)))

(fn port_advance () (declare (naked) (link-name "port_advance"))
  (asm
    (mov ebx eax) (and 1 eax) (inc eax) (mov eax edx) (neg edx)
    (test 0x400 word[r15+18]) (cmovne edx eax) (add ax word[r15+r8])
    (cmp 0 byte[@repeat_prefix]) (mov @port_repeat r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fetch r11d) (jmp r11)))
