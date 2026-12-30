; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft dos 4.00 ramdrive.sys. config.sys names a built-in
; block driver. do not fetch code or boot records from the named path.
(static ram_header (Str 56) (declare (used) (link-name "ram_header")) "\r\nMicrosoft RAMDrive version 2.12 virtual disk ")
(static ram_bad (Str 32) (declare (used) (link-name "ram_bad")) "RAMDrive: Invalid parameter\r\n")
(static ram_short (Str 40) (declare (used) (link-name "ram_short")) "RAMDrive: Insufficient memory\r\n")
(static ram_ems (Str 56) (declare (used) (link-name "ram_ems")) "RAMDrive: Expanded Memory Manager not present\r\n")
(static ram_large (Str 80) (declare (used) (link-name "ram_large")) "\r\nSector size too large in file RAMDRIVE.SYS\r\nError in CONFIG.SYS line ")
(static ram_size (Str 24) (declare (used) (link-name "ram_size")) "    Disk size: ")
(static ram_sector (Str 24) (declare (used) (link-name "ram_sector")) "k\r\n    Sector size: ")
(static ram_unit (Str 32) (declare (used) (link-name "ram_unit")) " bytes\r\n    Allocation unit: ")
(static ram_root (Str 40) (declare (used) (link-name "ram_root")) " sectors\r\n    Directory entries: ")
(static ram_oem (Str 12) (declare (used) (link-name "ram_oem")) "RDV 1.20")
(static ram_name (Str 16) (declare (used) (link-name "ram_name")) "RAMDRIVE.SYS")
(static ram_label (Str 12) (declare (used) (link-name "ram_label")) "MS-RAMDRIVE")

; esi points at the first nonblank character of a config.sys line.
(fn config_device () (declare (naked) (link-name "config_device"))
  (asm
    (mov dword[rsi] eax) (or 0x20202020 eax) (cmp 0x69766564 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+4] eax) (or 0x2020 eax) (cmp 0x6563 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 6 esi) (mov @skip_spaces r11d) (call r11) (lodsb) (cmp 61 al)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @skip_spaces r11d) (call r11) (mov esi edi)
    (movzx byte[rsi] eax) (or 32 eax) (sub 97 eax) (cmp 25 eax)
    (mov @config_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rsi+2] eax) (cmp 58 byte[rsi+1]) (cmove eax edi) (mov edi esi)
    (mov @config_path r11d) (jmp r11)))

(fn config_path () (declare (naked) (link-name "config_path"))
  (asm
    (lodsb) (cmp 32 al)
    (mov @config_driver r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @config_driver r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 al) (cmove esi edi) (cmp 47 al)
    (mov @config_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rdi+11] eax) (cmp eax esi)
    (mov @config_slash r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+6] eax) (or 0x20202020 eax) (cmp 0x7379732e eax)
    (mov @config_driver r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @config_slash r11d) (jmp r11)))

(fn config_slash () (declare (naked) (link-name "config_slash"))
  (asm
    (mov esi edi)
    (mov @config_path r11d) (jmp r11)))

; TODO: load external device drivers as sysconf does. pass the init
; request to the strategy and interrupt entries before linking the driver.
(fn config_driver () (declare (naked) (link-name "config_driver"))
  (asm
    (dec esi) (lea [rdi+9] eax) (cmp eax esi)
    (mov @xmaem_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rdi+11] eax) (cmp eax esi)
    (mov @xma2ems_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rdi+10] eax) (cmp eax esi)
    (mov @emm_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rdi+12] eax) (cmp eax esi)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi] eax) (or 0x20202020 eax) (cmp 0x72616d73 eax)
    (mov @smart_driver r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x646d6172 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+4] eax) (or 0x20202020 eax) (cmp 0x65766972 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[rdi+8] eax) (or 0x20202020 eax) (cmp 0x7379732e eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @ram_request r11d) (jmp r11)))

; [rbp] is the number of backed slots, +4 installed units, +8 low kib,
; +12 line. the four dwords at +16..+28 hold the new request in isolation.
(fn ram_request () (declare (naked) (link-name "ram_request"))
  (asm
    (mov 0x9e5300 ebp) (push rsi)
    (mov @ram_header esi) (mov @write r11d) (call r11)
    (mov @next_block r11d) (call r11) (mov eax dword[rbp+76]) (add 64 eax) (mov @putc r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11) (mov @newline r11d) (call r11)
    (pop rsi) (lea [rbp+16] ebx)
    (mov 64 dword[rbx]) (mov 512 dword[rbx+4]) (mov 64 dword[rbx+8]) (mov 0 dword[rbx+12])
    (mov @ram_option r11d) (jmp r11)))

(fn ram_option () (declare (naked) (link-name "ram_option"))
  (asm
    (mov @skip_spaces r11d) (call r11) (lodsb)
    (cmp 44 al)
    (mov @ram_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @ram_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al)
    (mov @ram_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @ram_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @ram_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 al)
    (mov @ram_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 48 al) (cmp 9 al)
    (mov @ram_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rbp+28] ecx) (cmp ecx ebx)
    (mov @ram_invalid r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 10 ecx) (xor edx edx) (mov @ram_digit r11d) (jmp r11)))

(fn ram_digit () (declare (naked) (link-name "ram_digit"))
  (asm
    (imul ecx edx) (movzx al eax) (add eax edx) (and 65535 edx)
    (lodsb) (sub 48 al) (cmp 9 al)
    (mov @ram_digit r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (dec esi) (mov edx dword[rbx]) (add 4 ebx) (mov @ram_option r11d) (jmp r11)))

(fn ram_switch () (declare (naked) (link-name "ram_switch"))
  (asm
    (cmp 0 dword[rbp+28])
    (mov @ram_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lodsb) (or 32 al) (xor edx edx) (mov 1 ecx) (cmp 101 al) (cmove ecx edx)
    (inc ecx) (cmp 97 al) (cmove ecx edx) (mov edx dword[rbp+28]) (test edx edx)
    (mov @ram_option r11d) (mov @ram_invalid r10d) (cmovne r11d r10d) (jmp r10)))

(fn ram_invalid () (declare (naked) (link-name "ram_invalid"))
  (asm (mov @ram_bad esi) (mov @write r11d) (jmp r11)))

(fn ram_no_room () (declare (naked) (link-name "ram_no_room"))
  (asm (mov @ram_short esi) (mov @write r11d) (jmp r11)))

(fn ram_check () (declare (naked) (link-name "ram_check"))
  (asm
    (mov dword[rbp+16] eax) (lea [rax-16] edx) (cmp 4080 edx)
    (mov @ram_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[rbp+24] edi) (lea [rdi-2] edx) (cmp 1022 edx)
    (mov @ram_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[rbp+20] ebx) (lea [rbx-128] edx) (cmp 896 edx)
    (mov @ram_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rbx-1] edx) (test edx ebx)
    (mov @ram_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 2 dword[rbp+28])
    (mov @ram_above r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ram_space r11d) (jmp r11)))

(fn ram_space () (declare (naked) (link-name "ram_space"))
  (asm
    (mov dword[rbp+4] ecx) (cmp dword[rbp] ecx)
    (mov @ram_no_room r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (xor ecx ecx) (cmp 0 dword[rbp+28]) (cmove eax ecx)
    (add dword[rbp+8] ecx) (cmp 525 ecx)
    (mov @ram_no_room r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ram_geometry r11d) (jmp r11)))

; compute total and directory sectors. fall back to sixteen entries when
; the requested directory would leave no room for a data cluster.
(fn ram_geometry () (declare (naked) (link-name "ram_geometry"))
  (asm
    (shl 10 eax) (xor edx edx) (div ebx) (mov eax dword[rbp+32])
    (shl 5 edi) (lea [rdi+rbx-1] eax) (xor edx edx) (div ebx)
    (mov eax dword[rbp+36]) (imul ebx eax) (shr 5 eax) (mov eax dword[rbp+24])
    (mov dword[rbp+36] eax) (add 2 eax) (cmp dword[rbp+32] eax)
    (mov @ram_fit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov 16 dword[rbp+24]) (lea [rbx+511] eax) (xor edx edx) (div ebx)
    (mov eax dword[rbp+36]) (mov @ram_fit r11d) (jmp r11)))

(fn ram_fit () (declare (naked) (link-name "ram_fit"))
  (asm
    (mov 64 ecx) (mov 0 dword[rbp+40]) (mov 1 dword[rbp+44])
    (mov @ram_iteration r11d) (jmp r11)))

; iterate fat12 sector count and allocation unit size to a fixed point.
(fn ram_iteration () (declare (naked) (link-name "ram_iteration"))
  (asm
    (mov dword[rbp+32] eax) (dec eax) (sub dword[rbp+36] eax) (sub dword[rbp+44] eax)
    (mov 1 edi) (mov 2 edx) (cmp 4086 eax) (cmovae edx edi)
    (mov 4 edx) (cmp 8172 eax) (cmovae edx edi)
    (mov 8 edx) (cmp 16344 eax) (cmovae edx edi)
    (mov 16 edx) (cmp 32688 eax) (cmovae edx edi)
    (xor edx edx) (div edi) (lea [rax+1] edx) (shr 1 edx)
    (add edx eax) (lea [rax+rbx+2] eax) (xor edx edx) (div ebx)
    (mov dword[rbp+40] edx) (mov edi dword[rbp+40]) (xor edi edx)
    (mov dword[rbp+44] esi) (mov eax dword[rbp+44]) (xor eax esi) (or esi edx)
    (mov @ram_details r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ecx)
    (mov @ram_iteration r11d) (mov @ram_details r10d) (cmovne r11d r10d) (jmp r10)))

(fn ram_details () (declare (naked) (link-name "ram_details"))
  (asm
    (mov @ram_size esi) (mov @write r11d) (call r11)
    (mov dword[rbp+16] eax) (mov @decimal r11d) (call r11)
    (mov @ram_sector esi) (mov @write r11d) (call r11)
    (mov dword[rbp+20] eax) (mov @decimal r11d) (call r11)
    (mov @ram_unit esi) (mov @write r11d) (call r11)
    (mov dword[rbp+40] eax) (mov @decimal r11d) (call r11)
    (mov @ram_root esi) (mov @write r11d) (call r11)
    (mov dword[rbp+24] eax) (mov @decimal r11d) (call r11)
    (mov @newline r11d) (call r11)
    (cmp 512 dword[rbp+20])
    (mov @ram_format r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @ram_large esi) (mov @write r11d) (call r11)
    (mov dword[rbp+12] eax) (mov @decimal r11d) (call r11)
    (mov @newline r11d) (jmp r11)))

; the single fat and volume label follow the initialized bpb. the port
; clears all sectors, including unallocated clusters, at every cold boot.
(fn ram_format () (declare (naked) (link-name "ram_format"))
  (asm
    (cmp 26 dword[rbp+76]) (mov @ram_no_room r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @ram_register r11d) (call r11)
    (mov dword[rbp+4] ebx) (shl 22 ebx) (add 0x3000000 ebx)
    (mov ebx edi) (mov dword[rbp+16] ecx) (shl 8 ecx) (xor eax eax) (rep stosd)
    (mov ebx edi) (mov 0x1deb ax) (stosw) (mov 0x90 al) (stosb)
    (mov @ram_oem esi) (mov 8 ecx) (rep movsb)
    (mov dword[rbp+20] eax) (stosw) (bsf eax edx) (dec edx)
    (mov dword[rbp+40] eax) (stosb) (mov 1 eax) (stosw) (stosb)
    (mov dword[rbp+24] eax) (stosw) (mov dword[rbp+32] eax) (stosw)
    (mov 248 al) (stosb) (mov dword[rbp+44] eax) (stosw)
    (mov 1 eax) (stosw) (stosw) (xor eax eax) (stosw)
    (mov dl al) (stosb) (mov 0xfeeb ax) (stosw)
    (mov 65 al) (mov 95 ecx) (rep stosb))
  (asm
    (mov dword[rbp+20] eax) (lea [rbx+rax] edi) (mov 0xfffff8 dword[rdi])
    (imul dword[rbp+44] eax) (add eax edi)
    (mov @ram_label esi) (mov 11 ecx) (rep movsb)
    (mov 8 byte[rdi]) (mov 0x0ac9c000 dword[rdi+11])
    (mov ebx dword[@volume_base]) (mov dword[rbp+16] eax)
    (shl 10 eax) (mov eax dword[@disk_size])
    (mov dword[rbp+4] edx) (add 3 edx) (mov dword[rbp+76] eax)
    (mov dl byte[rax+0x9e53c0]) (mov al byte[rdx+0x9e53e0])
    (mov eax dword[@volume_id])
    (mov @mount_volume r11d) (call r11)
    (mov dword[rbp+76] eax) (cmp dword[@physical_count] eax)
    (mov @ram_no_room r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp byte[@last_drive] al) (movzx byte[@last_drive] ecx)
    (cmovb ecx eax) (mov al byte[@last_drive])
    (inc dword[rbp+4]) (xor eax eax) (cmp 0 dword[rbp+28])
    (cmove dword[rbp+16] eax) (add eax dword[rbp+8])
    (shl 10 eax) (sub eax dword[@arena_top]) (ret)))

; above board memory is allocated in full pages. use the existing handle
; allocator before publishing the dos volume. no guest runs during setup.
(fn ram_above () (declare (naked) (link-name "ram_above"))
  (asm
    (mov @ram_ems esi) (cmp 0 dword[0x9e53b0]) (mov @write r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[0x3810004] ecx) (test ecx ecx) (mov @ram_no_room r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 4 ecx) (add 15 eax) (and -16 eax) (cmp ecx eax) (cmova ecx eax)
    (mov eax dword[rbp+16]) (mov @ram_space r11d) (jmp r11)))

(fn ram_register () (declare (naked) (link-name "ram_register"))
  (asm
    (cmp 2 dword[rbp+28]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push r13) (push r14) (push rbp)
    (mov dword[rbp+16] ebx) (shr 4 ebx)
    (mov 0x3810000 ebp) (movzx word[rbp+8] r13d)
    (imul 4224 r13d r14d) (add 0x3820000 r14d)
    (mov @ems_resize r11d) (call r11) (mov 1 byte[r14]) (inc word[rbp+8]) (pop rbp)
    (mov dword[rbp+4] edx) (shl 8 edx) (xor ecx ecx) (mov @ram_register_page r11d) (jmp r11)))

(fn ram_register_page () (declare (naked) (link-name "ram_register_page"))
  (asm
    (movzx word[r14+rcx*2+32] eax) (inc edx) (mov dx word[rax*2+0x3815000])
    (inc ecx) (cmp ebx ecx) (mov @ram_register_page r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (pop r14) (pop r13) (ret)))
