; Copyright (c) 2026 David Lucius Severus

; eight 4 kib text pages on the guest bus. keep the rendering address in
; private storage because the guest can edit its bios data area directly.
(static bios_kib u32 (declare (section ".data") (mutable) (used) (link-name "bios_kib")) 640)
(static bios_active u32 (declare (section ".data") (mutable) (used) (link-name "bios_active")))

(fn bios_init () (declare (naked) (link-name "bios_init"))
  (asm
    (mov 0 dword[@bios_active])
    (mov 0x3f8 word[0x600400]) (mov word[0x410] ax) (mov ax word[0x600410])
    (mov dword[@bios_kib] eax) (mov ax word[0x600413])
    (mov 640 edx) (sub eax edx) (shl 6 eax)
    (mov 0 ecx) (cmp 0 edx) (cmovne eax ecx) (mov cx word[0x60040e])
    (shl 4 eax) (mov dl byte[rax+0x600000])
    (mov 3 byte[0x600449]) (mov 80 word[0x60044a]) (mov 4096 word[0x60044c])
    (mov 0x607 word[0x600460]) (mov 0x3d4 word[0x600463])
    (mov 24 byte[0x600484]) (mov 16 word[0x600485])
    (mov 0x6b8000 edi) (mov 0x0720 eax) (mov 16384 ecx) (rep stosw)
    (mov @bios_snapshot r11d) (call r11)
    (mov @bios_sync_cursor r11d) (jmp r11)))

; dos also writes to the visible page. mirror the whole screen on cls or
; scroll and only the changed cell for an ordinary console character.
(fn bios_snapshot () (declare (naked) (link-name "bios_snapshot"))
  (asm
    (mov dword[@bios_active] edi) (shl 12 edi) (add 0x6b8000 edi)
    (mov 0xb8000 esi) (mov 2000 ecx) (rep movsw) (ret)))

(fn bios_sync_cursor () (declare (naked) (link-name "bios_sync_cursor"))
  (asm
    (mov dword[@cursor] eax) (xor edx edx) (mov 80 ecx) (div ecx)
    (mov dword[@bios_active] ecx)
    (mov al byte[rcx*2+0x600451]) (mov dl byte[rcx*2+0x600450]) (ret)))

; input dx holds row and column. return 2000 for an invalid position.
(fn bios_cell () (declare (naked) (link-name "bios_cell"))
  (asm
    (movzx dh eax) (imul 80 eax eax) (movzx dl ecx) (add ecx eax)
    (mov 2000 ecx) (cmp 80 dl) (cmovae ecx eax)
    (cmp 25 dh) (cmovae ecx eax) (ret)))

(fn bios_video () (declare (naked) (link-name "bios_video"))
  (asm
    (movzx byte[r15+7] ebp) (and 7 ebp)
    (mov byte[r15+1] al)
    (cmp 15 al)
    (mov @bios_mode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 al)
    (mov @bios_shape r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 al)
    (mov @bios_place r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 al)
    (mov @bios_position r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 al)
    (mov @bios_select r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 al)
    (mov @bios_scroll r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 al)
    (mov @bios_scroll r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (sub 8 al) (cmp 2 al)
    (mov @fetch r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @bios_cursor r11d) (call r11)
    (shl 12 ebp) (lea [rbp+rax*2+0x6b8000] edi)
    (cmp 8 byte[r15+1])
    (mov @bios_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2000 ecx) (sub eax ecx)
    (movzx word[r15+2] edx) (cmp edx ecx) (cmova edx ecx)
    (test ecx ecx)
    (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r15+6] eax) (shl 8 eax) (mov byte[r15] al)
    (cmp 10 byte[r15+1])
    (mov @bios_character r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (rep stosw)
    (mov @bios_present r11d) (jmp r11)))

(fn bios_character () (declare (naked) (link-name "bios_character"))
  (asm
    (stosb) (inc edi) (dec ecx)
    (mov @bios_character r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bios_present r11d) (jmp r11)))

(fn bios_read () (declare (naked) (link-name "bios_read"))
  (asm
    (mov word[rdi] ax) (mov ax word[r15])
    (mov @fetch r11d) (jmp r11)))

(fn bios_mode () (declare (naked) (link-name "bios_mode"))
  (asm
    (mov 0x5003 word[r15]) (mov byte[@bios_active] al)
    (mov al byte[r15+7])
    (mov @fetch r11d) (jmp r11)))

(fn bios_shape () (declare (naked) (link-name "bios_shape"))
  (asm
    (mov word[r15+2] ax) (mov ax word[0x600460])
    (mov @fetch r11d) (jmp r11)))

; an invalid position in the guest cursor table falls back to the origin.
(fn bios_cursor () (declare (naked) (link-name "bios_cursor"))
  (asm
    (mov word[rbp*2+0x600450] dx)
    (mov @bios_cell r11d) (call r11)
    (xor ecx ecx) (cmp 2000 eax) (cmovae ecx eax) (ret)))

(fn bios_position () (declare (naked) (link-name "bios_position"))
  (asm
    (mov word[0x600460] ax) (mov ax word[r15+2])
    (mov @bios_cursor r11d) (call r11)
    (xor edx edx) (mov 80 ecx) (div ecx)
    (mov al byte[r15+5]) (mov dl byte[r15+4])
    (mov @fetch r11d) (jmp r11)))

(fn bios_place () (declare (naked) (link-name "bios_place"))
  (asm
    (mov word[r15+4] dx)
    (mov @bios_cell r11d) (call r11)
    (cmp 2000 eax)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dx word[rbp*2+0x600450]) (cmp dword[@bios_active] ebp)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax ebx)
    (mov @cursor_update r11d) (call r11)
    (mov @fetch r11d) (jmp r11)))

(fn bios_select () (declare (naked) (link-name "bios_select"))
  (asm
    (movzx byte[r15] ebp) (cmp 8 ebp)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov ebp dword[@bios_active]) (mov ebp eax)
    (mov al byte[0x600462]) (shl 12 eax) (mov ax word[0x60044e])
    (mov @bios_cursor r11d) (call r11)
    (mov eax ebx)
    (mov @cursor_update r11d) (call r11)
    (mov @bios_present r11d) (jmp r11)))

(fn bios_present () (declare (naked) (link-name "bios_present"))
  (asm
    (mov dword[@bios_active] esi) (shl 12 esi) (add 0x6b8000 esi)
    (mov 0xb8000 edi) (mov 2000 ecx) (rep movsw)
    (mov @fetch r11d) (jmp r11)))

; validate both corners and traverse toward the source to avoid overwriting
; unread rows. al zero blanks the entire rectangle with the bh attribute.
(fn bios_scroll () (declare (naked) (link-name "bios_scroll"))
  (asm
    (mov word[r15+4] dx)
    (mov @bios_cell r11d) (call r11)
    (cmp 2000 eax)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx dh ebx) (movzx dl r8d)
    (mov word[r15+2] dx)
    (mov @bios_cell r11d) (call r11)
    (cmp 2000 eax)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (movzx dh ecx) (sub ecx ebx)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx dl ecx) (sub ecx r8d)
    (mov @fetch r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (inc ebx) (inc r8d)
    (mov dword[@bios_active] edi) (shl 12 edi)
    (lea [rdi+rax*2+0x6b8000] edi))
  (asm
    (movzx byte[r15] edx) (test edx edx) (cmove ebx edx)
    (imul 160 edx r9d) (mov 160 ebp)
    (movzx byte[r15+7] eax) (shl 8 eax) (add 32 eax)
    (cmp 6 byte[r15+1])
    (mov @bios_row r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (imul 160 ebx ecx) (add ecx edi) (sub 160 edi)
    (neg ebp) (neg r9d)
    (mov @bios_row r11d) (jmp r11)))

(fn bios_row () (declare (naked) (link-name "bios_row"))
  (asm
    (push rdi) (mov r8d ecx) (cmp edx ebx)
    (mov @bios_blank r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov edi esi) (add r9d esi) (rep movsw)
    (mov @bios_next r11d) (jmp r11)))

(fn bios_blank () (declare (naked) (link-name "bios_blank"))
  (asm
    (rep stosw)
    (mov @bios_next r11d) (jmp r11)))

(fn bios_next () (declare (naked) (link-name "bios_next"))
  (asm
    (pop rdi) (add ebp edi) (dec ebx)
    (mov @bios_row r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bios_present r11d) (jmp r11)))

; int 16h shares the console poller. a successful peek retains the key.
(static bios_pending u16 (declare (section ".data") (mutable) (used) (link-name "bios_pending")))
(static bios_wait u8 (declare (section ".data") (mutable) (used) (link-name "bios_wait")))

(fn bios_keyboard () (declare (naked) (link-name "bios_keyboard"))
  (asm
    (mov byte[r15+1] al) (cmp 5 al)
    (mov @bios_insert r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (and 0xef al) (cmp 1 al)
    (mov @fetch r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 word[@bios_pending])
    (mov @bios_deliver r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    ; wait mode one polls once and mode two blocks for a key.
    (mov 2 cl) (sub al cl) (mov cl byte[@bios_wait])
    (mov @poll r11d) (jmp r11)))

(fn bios_insert () (declare (naked) (link-name "bios_insert"))
  (asm
    (mov 1 byte[r15]) (cmp 0 word[@bios_pending])
    (mov @fetch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov word[r15+2] ax) (mov ax word[@bios_pending])
    (mov 0 byte[r15])
    (mov @fetch r11d) (jmp r11)))

(fn bios_empty () (declare (naked) (link-name "bios_empty"))
  (asm
    (mov 0 byte[@bios_wait]) (or 64 word[r15+18])
    (mov @fetch r11d) (jmp r11)))

(fn bios_keycode () (declare (naked) (link-name "bios_keycode"))
  (asm
    (mov @unshift esi) (mov @shift edi) (mov 1 ecx)
    (mov @bios_scan r11d) (jmp r11)))

(fn bios_scan () (declare (naked) (link-name "bios_scan"))
  (asm
    (cmp byte[rsi+rcx] al)
    (mov @bios_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp byte[rdi+rcx] al)
    (mov @bios_found r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ecx) (cmp 58 ecx)
    (mov @bios_scan r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (xor ecx ecx)
    (mov @bios_found r11d) (jmp r11)))

(fn bios_found () (declare (naked) (link-name "bios_found"))
  (asm
    (mov cl ah) (mov ax word[@bios_pending])
    (mov @bios_deliver r11d) (jmp r11)))

(fn bios_deliver () (declare (naked) (link-name "bios_deliver"))
  (asm
    (mov 0 byte[@bios_wait])
    (mov byte[r15+1] cl) (mov word[@bios_pending] ax) (mov ax word[r15])
    (test 1 cl)
    (mov @bios_peek r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 word[@bios_pending])
    (mov @fetch r11d) (jmp r11)))

(fn bios_peek () (declare (naked) (link-name "bios_peek"))
  (asm
    (and -65 word[r15+18])
    (mov @fetch r11d) (jmp r11)))

; equipment and conventional memory come from the guest bios data area.
(fn bios_equipment () (declare (naked) (link-name "bios_equipment"))
  (asm
    (mov word[0x600410] ax) (mov ax word[r15]) (mov @fetch r11d) (jmp r11)))

(fn bios_memory () (declare (naked) (link-name "bios_memory"))
  (asm
    (mov word[0x600413] ax) (mov ax word[r15]) (mov @fetch r11d) (jmp r11)))

; the 96 mib machine exceeds the legacy ah=88h ceiling of 63 mib.
(fn bios_system () (declare (naked) (link-name "bios_system"))
  (asm
    (cmp 0xc1 byte[r15+1]) (mov @bios_ebda r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x88 byte[r15+1]) (mov @bios_unsupported r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0xfc00 word[r15]) (mov @bios_success r11d) (jmp r11)))

(fn bios_ebda () (declare (naked) (link-name "bios_ebda"))
  (asm
    (mov word[0x60040e] ax) (test ax ax) (mov @bios_unsupported r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ax word[r15+20]) (mov 0 dword[r15]) (mov 0 word[r15+4]) (mov @bios_success r11d) (jmp r11)))

(fn bios_unsupported () (declare (naked) (link-name "bios_unsupported"))
  (asm
    (mov 0x86 byte[r15+1]) (mov @bios_carry r11d) (jmp r11)))

(fn bios_carry () (declare (naked) (link-name "bios_carry"))
  (asm
    (or 1 byte[r15+18]) (mov @fetch r11d) (jmp r11)))

(fn bios_success () (declare (naked) (link-name "bios_success"))
  (asm
    (and 254 byte[r15+18]) (mov @fetch r11d) (jmp r11)))

(fn fast_console () (declare (naked) (link-name "fast_console"))
  (asm
    (movzx byte[r15] eax) (mov @putc r11d) (call r11) (mov @fetch r11d) (jmp r11)))

(fn bios_time () (declare (naked) (link-name "bios_time"))
  (asm
    (mov @clock_refresh r11d) (call r11)
    (cmp 2 byte[r15+1]) (mov @bios_rtc_time r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 byte[r15+1]) (mov @bios_rtc_date r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[r15+1]) (mov @bios_carry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@clock_ticks] eax) (imul 1573040 rax rax)
    (xor edx edx) (mov 8640000 ecx) (div rcx)
    (mov ax word[r15+4]) (shr 16 eax) (mov ax word[r15+2])
    (mov 0 byte[r15]) (mov @bios_success r11d) (jmp r11)))

(fn bios_rtc_time () (declare (naked) (link-name "bios_rtc_time"))
  (asm
    (mov @clock_time_parts r11d) (call r11)
    (mov 0 byte[r15+4])
    (mov edi eax) (mov @bios_bcd r11d) (call r11)
    (mov al byte[r15+5]) (mov @bios_rtc_high r11d) (jmp r11)))

(fn bios_rtc_date () (declare (naked) (link-name "bios_rtc_date"))
  (asm
    (mov @clock_date_parts r11d) (call r11)
    (mov edi eax) (mov @bios_bcd r11d) (call r11)
    (mov al byte[r15+4])
    (mov ecx eax) (mov @bios_bcd r11d) (call r11)
    (mov al byte[r15+5])
    (mov ebx eax) (mov 100 ecx) (xor edx edx) (div ecx)
    (mov eax ebx) (mov edx ecx) (mov @bios_rtc_high r11d) (jmp r11)))

(fn bios_rtc_high () (declare (naked) (link-name "bios_rtc_high"))
  (asm
    (mov ecx eax) (mov @bios_bcd r11d) (call r11)
    (mov al byte[r15+2])
    (mov ebx eax) (mov @bios_bcd r11d) (call r11)
    (mov al byte[r15+3]) (mov ax word[r15]) (mov @bios_success r11d) (jmp r11)))

(fn bios_bcd () (declare (naked) (link-name "bios_bcd"))
  (asm
    (mov 10 esi) (xor edx edx) (div esi) (shl 4 eax) (or edx eax) (ret)))
