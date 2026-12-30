; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft dos 4.00 smartdrive 2.10. config.sys checks the
; component length and first four bytes before entering this routine.
(static smart_title (Str 48) (declare (used) (link-name "smart_title")) "\r\nMicrosoft SMARTDrive Disk Cache v2.10\r\n")
(static smart_bad (Str 40) (declare (used) (link-name "smart_bad")) "SMARTDrive : Invalid parameter\r\n")
(static smart_ems (Str 56) (declare (used) (link-name "smart_ems")) "SMARTDrive : Expanded Memory Manager not present\r\n")
(static smart_missing (Str 48) (declare (used) (link-name "smart_missing")) "SMARTDrive : No hard drives on system\r\n")
(static smart_size (Str 24) (declare (used) (link-name "smart_size")) "    Cache size: ")
(static smart_memory (Str 56) (declare (used) (link-name "smart_memory")) "K in Extended Memory\r\n    Room for ")
(static smart_room (Str 40) (declare (used) (link-name "smart_room")) " tracks of 63 sectors each\r\n")

(fn smart_driver () (declare (naked) (link-name "smart_driver"))
  (asm
    (mov dword[rdi+4] eax) (or 0x20202020 eax) (cmp 0x76726474 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+8] eax) (or 0x20202020 eax) (cmp 0x7379732e eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push rsi) (mov @smart_title esi) (mov @write r11d) (call r11) (pop rsi)
    (xor ebp ebp) (xor ebx ebx)
    (mov @smart_argument r11d) (jmp r11)))

(fn smart_argument () (declare (naked) (link-name "smart_argument"))
  (asm
    (mov @skip_spaces r11d) (call r11) (lodsb)
    (cmp 44 al)
    (mov @smart_argument r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @smart_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al)
    (mov @smart_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @smart_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @smart_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 al)
    (mov @smart_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ebp ebp)
    (mov @smart_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 10 ecx) (sub 48 al) (cmp 9 al)
    (mov @smart_digit r11d) (mov @smart_invalid r10d) (cmovbe r11d r10d) (jmp r10)))

(fn smart_digit () (declare (naked) (link-name "smart_digit"))
  (asm
    (imul ecx ebp) (movzx al eax) (add eax ebp) (and 65535 ebp)
    (lodsb) (sub 48 al) (cmp 9 al)
    (mov @smart_digit r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (dec esi) (lea [rbp-128] eax) (cmp 8064 eax)
    (mov @smart_argument r11d) (mov @smart_invalid r10d) (cmovbe r11d r10d) (jmp r10)))

; TODO: allocate the /a cache from expanded memory when emm386 is
; active. this path still reports that the memory manager is absent.
(fn smart_switch () (declare (naked) (link-name "smart_switch"))
  (asm
    (test ebx ebx)
    (mov @smart_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc ebx) (lodsb) (or 32 al) (cmp 97 al)
    (mov @smart_argument r11d) (mov @smart_invalid r10d) (cmove r11d r10d) (jmp r10)))

(fn smart_invalid () (declare (naked) (link-name "smart_invalid"))
  (asm (mov @smart_bad esi) (mov @write r11d) (jmp r11)))

; translate a mounted fixed base to a validated sector count. the private
; rows stay authoritative if an absolute write changes the guest bpb.
(fn smart_fixed () (declare (naked) (link-name "smart_fixed"))
  (asm
    (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (shr 18 edx) (add 0x9e5100 edx)
    (cmp eax dword[rdx])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 512 dword[rdx+4])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 248 byte[rax+21]) (mov 0 eax) (cmove dword[rdx+8] eax) (ret)))

(fn smart_check () (declare (naked) (link-name "smart_check"))
  (asm
    (mov @smart_ems esi) (test ebx ebx)
    (mov @write r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 256 eax) (test ebp ebp) (cmove eax ebp)
    (mov 0x1000000 eax) (mov @smart_fixed r11d) (call r11)
    (mov 0x1000000 edx) (test eax eax) (cmovne edx ebx)
    (mov 0x2000000 eax) (mov @smart_fixed r11d) (call r11)
    (xor ecx ecx) (mov 0x2000000 edx) (test eax eax) (cmovne edx ecx)
    (xor edx edx) (test ebx ebx) (cmove ecx ebx) (cmove edx ecx)
    (mov ebx dword[0x9ec028]) (mov ecx dword[0x9ec02c]))
  (asm
    (xor edi edi) (xor esi esi) (xor edx edx) (mov @fd_io r11d) (call r11)
    (mov eax dword[0x9ec030]) (mov @smart_missing esi) (or ebx eax)
    (mov @write r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @smart_clear r11d) (call r11)
    (mov 0x9ec000 edi) (mov 10 ecx) (xor eax eax) (rep stosd))
  (asm
    (mov 1 byte[0x9ec002]) (mov 1092 word[0x9ec004]) (mov 1 byte[0x9ec008])
    (lea [rbp+rbp] eax) (xor edx edx) (mov 63 ecx) (div ecx)
    (mov ax word[0x9ec01a])
    (mov @smart_size esi) (mov @write r11d) (call r11)
    (mov ebp eax) (mov @decimal r11d) (call r11)
    (mov @smart_memory esi) (mov @write r11d) (call r11)
    (movzx word[0x9ec01a] eax) (mov @decimal r11d) (call r11)
    (mov @smart_room esi) (mov @write r11d) (jmp r11)))

; dos calls through the handle, never through untrusted guest pointers.
(fn smart_header () (declare (naked) (link-name "smart_header"))
  (asm
    (cmp 0 word[0x9ec01a])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax dword[0x600dc0]) (mov 0xc800 word[0x600dc4]) (mov 0 dword[0x600dc6])
    (mov 0x52414d53 dword[0x600dca]) (mov 0x52414154 dword[0x600dce])
    (mov 0x00dc0000 eax) (ret)))

(fn smart_open () (declare (naked) (link-name "smart_open"))
  (asm
    (cmp 0 word[0x9ec01a])
    (mov @append_disk r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x6ffff7 esi)
    (mov @append_disk r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[rsi] eax) (or 0x20202020 eax) (cmp 0x72616d73 eax)
    (mov @append_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rsi+4] eax) (or 0x20202020 eax) (cmp 0x72616174 eax)
    (mov @append_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 9 dl) (cmp 0 byte[rsi+8])
    (mov @open_device r11d) (mov @append_disk r10d) (cmove r11d r10d) (jmp r10)))

(fn smart_stream () (declare (naked) (link-name "smart_stream"))
  (asm
    (mov -5 eax) (xor edx edx) (cmp 0 word[r15+2]) (cmove edx eax) (ret)))

(fn smart_ioctl () (declare (naked) (link-name "smart_ioctl"))
  (asm
    (mov 255 eax) (cmp 6 cl)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 511 eax) (cmp 7 cl)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @data_pointer r11d) (call r11)
    (movzx word[r15+2] ecx) (cmp 3 byte[r15])
    (mov @smart_control r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 byte[r15])
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 40 ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 40 eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov esi edi) (mov 0x9ec000 esi) (mov 40 ecx) (rep movsb) (mov 40 eax) (ret)))

; a short packet or invalid setting consumes no bytes. unsupported
; requests, including ems resize on extended memory, fail with dos 5.
(fn smart_control () (declare (naked) (link-name "smart_control"))
  (asm
    ; zero-length requests still select a command using ds:dx.
    (mov 3 edx) (cmp edx ecx) (cmovb ecx edx) (cmp edx eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx byte[rsi] edx) (mov ecx eax)
    (cmp 10 edx)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 9 edx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 edx)
    (mov @smart_flush r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 3 edx)
    (mov @smart_enable r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 edx)
    (mov @smart_flush r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 7 edx)
    (mov @smart_unlock r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 5 edx)
    (mov @smart_tick r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx byte[rsi+1] ecx) (cmp 4 edx)
    (mov @smart_mode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (shr 1 edx) (mov cl byte[rdx+0x9ec003]) (ret)))

; TODO: flush dirty tracks on int 1ch ticks when write-behind is enabled.

; submit changed sectors to the caller's private ata image before
; invalidating, locking or changing buffering mode. keep state on failure.
(fn smart_flush () (declare (naked) (link-name "smart_flush"))
  (asm
    (push rdx) (push rcx) (push rbp) (mov rsp rbp) (and -16 rsp)
    (mov dword[0x4ffff0] r11d) (call r11) (mov rbp rsp) (pop rbp) (pop rcx) (pop rdx)
    (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (movzx word[r15+2] eax) (test edx edx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 edx)
    (mov @smart_lock r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 edx)
    (mov @smart_set_mode r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @smart_clear r11d) (call r11) (cmp 1 edx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[0x9ec002]) (ret)))

(fn smart_clear () (declare (naked) (link-name "smart_clear"))
  (asm
    (mov 0 dword[0x9ec01c]) (mov 0 dword[0x9ec500])
    (mov 0 dword[0x9ec504]) (mov 0 dword[0x9ec508])
    (mov 0 dword[0x9ec50c]) (mov 0 dword[0x9ec510]) (ret)))

(fn smart_enable () (declare (naked) (link-name "smart_enable"))
  (asm (mov 1 byte[0x9ec002]) (ret)))

(fn smart_lock () (declare (naked) (link-name "smart_lock"))
  (asm (mov 1 byte[0x9ec006]) (mov word[0x9ec01c] dx) (mov dx word[0x9ec01e]) (ret)))

(fn smart_unlock () (declare (naked) (link-name "smart_unlock"))
  (asm (mov 0 byte[0x9ec006]) (mov 0 word[0x9ec01e]) (ret)))

(fn smart_tick () (declare (naked) (link-name "smart_tick"))
  (asm
    (cmp 3 ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov word[rsi+1] dx) (mov dx word[0x9ec004]) (ret)))

(fn smart_mode () (declare (naked) (link-name "smart_mode"))
  (asm
    (cmp 3 ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 2 ecx)
    (mov @smart_flush r11d) (mov @smart_set_mode r10d) (cmovae r11d r10d) (jmp r10)))

(fn smart_set_mode () (declare (naked) (link-name "smart_set_mode"))
  (asm
    (mov ecx edx) (shr 1 edx) (and 1 ecx) (mov cl byte[rdx+0x9ec000]) (ret)))

; eax names the first byte of a checked range of ecx bytes. each cached
; dword is the address of a complete track in the resident volume. the
; filesystem, absolute transfers and fixed bios writes share these bytes.
(fn smart_window () (declare (naked) (link-name "smart_window"))
  (asm
    (cmp 0 byte[0x9ec002])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax r10d) (and 0xff000000 r10d) (cmp dword[0x9ec028] r10d)
    (mov @smart_access r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax r10d) (and 0xff000000 r10d) (cmp dword[0x9ec02c] r10d)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @smart_access r11d) (jmp r11)))

(fn smart_access () (declare (naked) (link-name "smart_access"))
  (asm
    (push rcx) (push rdx) (push rbx) (push rsi) (push rdi) (push r8) (push r9) (push rbp)
    (lea [rax+rcx] r9d) (mov eax r8d) (and 0xffffff eax)
    (xor edx edx) (mov 32256 ecx) (div ecx) (sub edx r8d)
    (push rdx) (mov @smart_track r11d) (call r11) (pop rdx)
    (lea [r8+rdx] eax) (push rax) (mov @smart_cross r11d) (jmp r11)))

(fn smart_cross () (declare (naked) (link-name "smart_cross"))
  (asm
    (add 32256 r8d) (cmp r9d r8d)
    (mov @smart_end r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @smart_track r11d) (call r11)
    (mov @smart_cross r11d) (jmp r11)))

(fn smart_end () (declare (naked) (link-name "smart_end"))
  (asm
    (pop rax) (pop rbp) (pop r9) (pop r8) (pop rdi) (pop rsi) (pop rbx) (pop rdx) (pop rcx)
    (ret)))

; [0, locked) stays pinned. within [locked, used) move hits to the
; front and replace the least recently used entry on a full miss.
(fn smart_track () (declare (naked) (link-name "smart_track"))
  (asm
    (movzx word[0x9ec01a] ebp) (movzx word[0x9ec01c] ecx)
    (movzx word[0x9ec01e] ebx) (xor esi esi)
    (mov @smart_find r11d) (jmp r11)))

(fn smart_find () (declare (naked) (link-name "smart_find"))
  (asm
    (cmp ecx esi)
    (mov @smart_miss r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[rsi*4+0x9ec040] eax) (cmp eax r8d)
    (mov @smart_hit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (mov @smart_find r11d) (jmp r11)))

(fn smart_hit () (declare (naked) (link-name "smart_hit"))
  (asm
    (mov eax r8d) (cmp ebx esi)
    (mov @return r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @smart_shift r11d) (jmp r11)))

(fn smart_miss () (declare (naked) (link-name "smart_miss"))
  (asm
    (cmp ebp ebx)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (inc ecx) (cmp ebp ecx) (cmova ebp ecx) (mov cx word[0x9ec01c])
    (lea [rcx-1] esi) (mov @smart_shift r11d) (jmp r11)))

(fn smart_shift () (declare (naked) (link-name "smart_shift"))
  (asm
    (cmp ebx esi)
    (mov @smart_place r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rsi*4+0x9ec03c] eax) (mov eax dword[rsi*4+0x9ec040])
    (dec esi) (mov @smart_shift r11d) (jmp r11)))

(fn smart_place () (declare (naked) (link-name "smart_place"))
  (asm (mov r8d dword[rbx*4+0x9ec040]) (ret)))

; int 13h for the mounted fixed disks. check all sector and guest
; spans before a transfer. never follow a guest address into host ram.
(fn smart_bios () (declare (naked) (link-name "smart_bios"))
  (asm
    (cmp 0 word[0x9ec01a])
    (mov @smart_function r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r15+4] eax) (sub 128 eax)
    (mov @smart_function r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0 dword[0x9ec030])
    (mov @smart_resident r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 1 eax)
    (mov @smart_resident r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (xor ebp ebp) (mov dword[0x9ec030] eax)
    (mov @smart_bios_request r11d) (jmp r11)))

(fn smart_resident () (declare (naked) (link-name "smart_resident"))
  (asm
    (cmp 1 eax)
    (mov @smart_function r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[rax*4+0x9ec028] ebp) (mov ebp eax)
    (mov @smart_fixed r11d) (call r11)
    (mov @smart_bios_request r11d) (jmp r11)))

(fn smart_bios_request () (declare (naked) (link-name "smart_bios_request"))
  (asm
    (test eax eax)
    (mov @smart_function r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r15+1] edx) (cmp 8 edx)
    (mov @smart_geometry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test edx edx)
    (mov @smart_reset r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 2 edx) (cmp 2 edx)
    (mov @smart_function r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (mov eax ebx) (movzx byte[r15+5] edx) (cmp 15 edx)
    (mov @smart_bad_sector r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[r15+2] eax) (mov eax ecx) (and 63 ecx)
    (mov @smart_bad_sector r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edi) (and 192 edi) (shr 8 eax) (lea [rax+rdi*4] eax)
    (shl 4 eax) (add edx eax) (mov 63 edx) (imul edx eax)
    (add ecx eax) (dec eax)
    (movzx byte[r15] ecx) (lea [rcx-1] edx) (cmp 126 edx)
    (mov @smart_bad_sector r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rax+rcx] edx) (cmp ebx edx)
    (mov @smart_bad_sector r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 4 byte[r15+1])
    (mov @smart_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (movzx word[r15+20] edi) (shl 4 edi)
    (movzx word[r15+6] edx) (add edx edi) (and 0xfffff edi) (add 0x600000 edi)
    (shl 9 ecx) (lea [rdi+rcx] edx) (cmp 0x700000 edx)
    (mov @smart_dma r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test ebp ebp)
    (mov @smart_raw r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 9 eax) (add ebp eax) (mov @smart_window r11d) (call r11)
    (mov eax esi) (cmp 3 byte[r15+1]) (cmove edi esi) (cmove eax edi)
    (mov dword[@fast_used] edx) (mov 0 eax) (cmove eax edx) (mov edx dword[@fast_used])
    (rep movsb) (mov @smart_ok r11d) (jmp r11)))

(fn smart_geometry () (declare (naked) (link-name "smart_geometry"))
  (asm
    (dec eax) (xor edx edx) (mov 1008 ecx) (div ecx)
    (mov eax edx) (shr 2 edx) (and 192 edx) (shl 8 eax) (or edx eax) (or 63 eax)
    (mov ax word[r15+2]) (mov 0x0f00 eax) (xor edx edx)
    (cmp 0 dword[0x9ec028]) (setne dl) (add edx eax)
    (cmp 0 dword[0x9ec02c]) (setne dl) (add edx eax)
    (cmp 0 dword[0x9ec030]) (setne dl) (add edx eax) (mov ax word[r15+4])
    (mov @smart_reset r11d) (jmp r11)))

(fn smart_reset () (declare (naked) (link-name "smart_reset"))
  (asm (mov 0 byte[r15]) (mov @smart_ok r11d) (jmp r11)))

(fn smart_ok () (declare (naked) (link-name "smart_ok"))
  (asm (mov 0 byte[r15+1]) (and 0xfffe word[r15+18]) (mov @fetch r11d) (jmp r11)))

(fn smart_dma () (declare (naked) (link-name "smart_dma"))
  (asm (mov 0x900 eax) (mov @smart_fault r11d) (jmp r11)))

(fn smart_bad_sector () (declare (naked) (link-name "smart_bad_sector"))
  (asm (mov 0x400 eax) (mov @smart_fault r11d) (jmp r11)))

(fn smart_function () (declare (naked) (link-name "smart_function"))
  (asm (mov 0x100 eax) (mov @smart_fault r11d) (jmp r11)))

(fn smart_fault () (declare (naked) (link-name "smart_fault"))
  (asm (mov ax word[r15]) (or 1 word[r15+18]) (mov @fetch r11d) (jmp r11)))

; the opt-in primary slave has no resident volume. keep four actual
; 512-byte data lines, each tagged with lba + 1 and backed by checked
; ata operations. reserve slot zero for bypass requests. r12..r14 hold
; lba, guest buffer address and bytes left across each callback.
(fn smart_raw () (declare (naked) (link-name "smart_raw"))
  (asm
    (push r12) (push r13) (push r14)
    (mov eax r12d) (mov edi r13d) (mov ecx r14d)
    (mov @smart_raw_next r11d) (jmp r11)))

(fn smart_raw_next () (declare (naked) (link-name "smart_raw_next"))
  (asm
    (xor ebp ebp) (cmp 0 byte[0x9ec002])
    (mov @smart_raw_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r12d eax) (xor edx edx) (mov 63 ecx) (div ecx)
    (mov r12d r8d) (sub edx r8d) (shl 9 r8d) (add 0x40000000 r8d)
    (mov @smart_track r11d) (call r11)
    ; a miss with all tracks locked leaves esi at capacity.
    (mov r12d eax) (and 3 eax) (inc eax) (xor edx edx)
    (cmp ebp esi) (cmovae edx eax) (mov eax ebp)
    (mov @smart_raw_line r11d) (jmp r11)))

(fn smart_raw_line () (declare (naked) (link-name "smart_raw_line"))
  (asm
    (mov ebp ebx) (shl 9 ebx) (add 0x9ec600 ebx)
    (cmp 3 byte[r15+1])
    (mov @smart_raw_write r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r12+1] eax) (cmp dword[rbp*4+0x9ec500] eax)
    (mov @smart_raw_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 4 edi) (mov @smart_raw_io r11d) (jmp r11)))

(fn smart_raw_write () (declare (naked) (link-name "smart_raw_write"))
  (asm
    (mov r13d esi) (mov ebx edi) (mov 512 ecx) (rep movsb)
    (mov 5 edi) (mov @smart_raw_io r11d) (jmp r11)))

(fn smart_raw_io () (declare (naked) (link-name "smart_raw_io"))
  (asm
    (mov 0 dword[rbp*4+0x9ec500])
    (mov r12d esi) (mov ebp edx) (mov @fd_io r11d) (call r11)
    (test eax eax)
    (mov @smart_raw_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r12+1] eax) (xor edx edx) (test ebp ebp) (cmove edx eax)
    (mov eax dword[rbp*4+0x9ec500])
    (cmp 3 byte[r15+1])
    (mov @smart_raw_step r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @smart_raw_copy r11d) (jmp r11)))

(fn smart_raw_copy () (declare (naked) (link-name "smart_raw_copy"))
  (asm
    (mov ebx esi) (mov r13d edi) (mov 512 ecx) (rep movsb)
    (mov @smart_raw_step r11d) (jmp r11)))

(fn smart_raw_step () (declare (naked) (link-name "smart_raw_step"))
  (asm
    (inc r12d) (add 512 r13d) (sub 512 r14d)
    (mov @smart_raw_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 3 byte[r15+1])
    (mov @smart_raw_done r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 3 edi) (xor esi esi) (xor edx edx) (mov @fd_io r11d) (call r11)
    (test eax eax)
    (mov @smart_raw_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @smart_raw_done r11d) (jmp r11)))

(fn smart_raw_done () (declare (naked) (link-name "smart_raw_done"))
  (asm (pop r14) (pop r13) (pop r12) (mov @smart_ok r11d) (jmp r11)))

(fn smart_raw_error () (declare (naked) (link-name "smart_raw_error"))
  (asm
    (pop r14) (pop r13) (pop r12)
    (mov @smart_clear r11d) (call r11)
    (mov 0x2000 eax) (mov @smart_fault r11d) (jmp r11)))
