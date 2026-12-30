; Copyright (c) 2026 David Lucius Severus

; dl is zero for the current drive and one for the first physical drive
; carry or zero means that the drive is available
(fn drive_present () (declare (naked) (link-name "drive_present"))
  (asm
    (movzx dl eax)
    (mov @map_drive r11d) (call r11)
    (cmp 1 eax) (ret)))

(fn select_dpb () (declare (naked) (link-name "select_dpb"))
  (asm
    (mov byte[r15+4] dl)
    (mov @drive_present r11d) (call r11)
    (mov @default_dpb r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov 255 byte[r15])
    (mov @fetch r11d) (jmp r11)))

(fn default_dpb () (declare (naked) (link-name "default_dpb"))
  (asm
    (movzx byte[r15+4] eax) (xor edx edx)
    (cmp 0x1b byte[r15+1]) (cmove edx eax)
    (cmp 0x1f byte[r15+1]) (cmove edx eax)
    (mov @volume_drive r11d) (call r11)
    (mov @refresh_dpb r11d) (call r11)
    (mov edi eax) (sub 0x600000 eax) (shr 4 eax) (mov ax word[r15+16]) (mov 0 word[r15+6]) (mov 0 byte[r15])
    (cmp 0x1c byte[r15+1])
    (mov @fetch r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 23 word[r15+6]) (mov dword[@sector_width] eax) (mov ax word[r15+2])
    (mov @disk_clusters r11d) (call r11) (mov ax word[r15+4])
    (mov byte[rdi+4] al) (inc al) (mov al byte[r15])
    (mov @fetch r11d) (jmp r11)))

; total data clusters and safely allocatable ramdrive links can differ.
(fn disk_clusters () (declare (naked) (link-name "disk_clusters"))
  (asm
    (mov dword[@fat_limit] eax) (sub 2 eax) (cmp 3 dword[@volume_id])
    (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[@disk_size] eax) (add dword[@volume_base] eax) (sub dword[@data_area] eax)
    (xor edx edx) (div dword[@unit]) (ret)))

; publish guest addresses only and recalculate free space after file or sector writes
(fn refresh_dpb () (declare (naked) (link-name "refresh_dpb"))
  (asm
    (mov dword[@volume_id] eax) (mov @drv_dpb r11d) (call r11)
    (shr 12 eax) (lea [rax+0x600000] edi)
    (mov dword[@volume_id] eax) (dec eax) (mov al byte[rdi]) (cmp 1 eax) (sete al) (mov al byte[rdi+1])
    (mov dword[@sector_width] ebx) (mov bx word[rdi+2])
    (mov dword[@unit] eax) (xor edx edx) (div ebx)
    (bsf eax ecx) (dec eax) (mov al byte[rdi+4]) (mov cl byte[rdi+5])
    (mov dword[@fat_table] eax) (sub dword[@volume_base] eax) (xor edx edx) (div ebx)
    (mov ax word[rdi+6])
    (mov dword[@root_dir] eax) (sub dword[@fat_table] eax)
    (xor edx edx) (div dword[@fat_stride]) (mov al byte[rdi+8])
    (mov dword[@root_end] eax) (sub dword[@root_dir] eax) (shr 5 eax)
    (mov ax word[rdi+9])
    (mov dword[@data_area] eax) (sub dword[@volume_base] eax) (xor edx edx) (div ebx)
    (mov ax word[rdi+11])
    (mov @disk_clusters r11d) (call r11) (inc eax) (mov ax word[rdi+13]))
  (asm
    (mov dword[@fat_stride] eax) (xor edx edx) (div ebx) (mov ax word[rdi+15])
    (mov dword[@root_dir] eax) (sub dword[@volume_base] eax) (xor edx edx) (div ebx)
    (mov ax word[rdi+17])
    (mov dword[@volume_id] eax) (mov @dpb_device r11d) (call r11) (mov eax dword[rdi+19])
    (mov dword[@fat_table] eax) (movzx byte[rax] eax) (mov ax word[rdi+23])
    (mov dword[@volume_id] eax) (mov @drv_next_dpb r11d) (call r11)
    (mov eax dword[rdi+25]) (mov 2 word[rdi+29])
    (mov @free_clusters r11d) (call r11)
    (mov ax word[rdi+31])
    (mov -1 dword[0x600a00]) (mov 0x0842 word[0x600a04])
    (cmp 0 dword[0x9e5180]) (setne al) (inc al) (mov al byte[0x600a0a])
    (mov 3 ecx)
    (mov @dpb_headers r11d) (jmp r11)))

; the most recently installed ramdrive is the first block driver after
; nul. each one-unit header links to its predecessor via a guest address.
(fn dpb_device () (declare (naked) (link-name "dpb_device"))
  (asm
    (mov 2 edx) (cmp edx eax) (cmovb edx eax)
    (sub 2 eax) (shl 17 eax) (add 0x00a00000 eax) (ret)))

(fn dpb_headers () (declare (naked) (link-name "dpb_headers"))
  (asm
    (cmp dword[@physical_count] ecx)
    (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rcx-1] eax) (mov @dpb_device r11d) (call r11)
    (mov ecx edx) (shl 5 edx) (add 0x6009c0 edx)
    (mov eax dword[rdx]) (mov ecx eax) (shl 5 eax)
    (cmp 0 byte[rax+0x9e5408]) (setne al) (movzx al eax) (shl 6 eax)
    (add 0x0800 eax) (mov ax word[rdx+4]) (mov 0 dword[rdx+6])
    (mov 1 byte[rdx+10]) (inc ecx) (mov @dpb_headers r11d) (jmp r11)))

(fn dos_variables () (declare (naked) (link-name "dos_variables"))
  (asm
    (mov dword[@physical_count] eax)
    (mov @refresh_drive r11d) (jmp r11)))

(fn refresh_drive () (declare (naked) (link-name "refresh_drive"))
  (asm
    (cmp 1 eax)
    (mov @primary_dpb r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (push rax) (mov @volume_select r11d) (call r11)
    (mov @refresh_dpb r11d) (call r11)
    (pop rax) (dec eax) (mov @refresh_drive r11d) (jmp r11)))

(fn primary_dpb () (declare (naked) (link-name "primary_dpb"))
  (asm
    (mov 1 eax) (mov @volume_select r11d) (call r11)
    (mov @refresh_dpb r11d) (call r11)
    (mov 0x0fff word[0x6008fe]) (mov 0x00800000 dword[0x600900])
    (mov dword[@sector_width] eax) (mov ax word[0x600910])
    (mov 0x01400000 dword[0x600916]) (mov @subst_cds r11d) (call r11)
    (cmp 0 dword[@joined]) (setne al) (mov al byte[0x600934])
    (mov byte[@physical_count] al) (mov al byte[0x600920]) (mov byte[@last_drive] al) (mov al byte[0x600921])
    (mov dword[@physical_count] eax) (mov @dpb_device r11d) (call r11)
    (mov @resident_header r11d) (call r11) (mov eax dword[0x600922])
    (mov 0x8004 word[0x600926]) (mov 0x204c554e dword[0x60092c])
    (mov 0x20202020 dword[0x600930]) (mov 1 byte[0x600943]) (mov 0xfc00 word[0x600945])
    (mov -1 dword[0x60093b])
    (mov 0x90 word[r15+20]) (mov 0 word[r15+6])
    (mov @fetch r11d) (jmp r11)))

; the caller must pop the saved flags for both absolute disk interrupts
(fn absolute_disk () (declare (naked) (link-name "absolute_disk"))
  (asm
    (movzx al ebp)
    (sub 2 word[r15+8])
    (mov @stack_word r11d) (call r11)
    (test eax eax)
    (mov @format_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov word[r15+18] dx) (mov dx word[rax])
    (movzx byte[r15] eax) (inc eax)
    (mov @assigned_drive r11d) (call r11)
    (mov @volume_valid r11d) (call r11)
    (mov @absolute_drive_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@joined] eax)
    (mov @absolute_drive_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @volume_select r11d) (call r11)
    (movzx word[r15+16] edi) (shl 4 edi)
    (movzx word[r15+6] eax) (add eax edi) (and 0xfffff edi) (add 0x600000 edi)
    (movzx word[r15+4] eax) (movzx word[r15+2] ecx)
    (cmp 65535 ecx)
    (mov @sector_range r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (cmp 0x6ffff6 edi)
    (mov @absolute_drive_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[rdi] eax) (movzx word[rdi+4] ecx)
    (movzx word[rdi+8] edx) (shl 4 edx) (movzx word[rdi+6] edi)
    (add edx edi) (and 0xfffff edi) (add 0x600000 edi)
    (mov @sector_range r11d) (jmp r11)))

; use the mounted geometry even if a program overwrote the boot sector
; reject ranges before multiplication or addition can wrap
(fn sector_range () (declare (naked) (link-name "sector_range"))
  (asm
    (mov dword[@sector_total] edx) (sub eax edx)
    (mov @absolute_range_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp ecx edx)
    (mov @absolute_range_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (imul dword[@sector_width] ecx)
    (mov 0x700000 edx) (sub edi edx) (cmp ecx edx)
    (mov @absolute_range_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (imul dword[@sector_width] eax) (add dword[@volume_base] eax)
    (mov @smart_window r11d) (call r11)
    (mov eax esi) (cmp 0x26 ebp) (cmove edi esi) (cmove eax edi)
    ; absolute writes can replace either a fat link or a directory entry.
    (mov dword[@fast_used] edx) (mov 0 eax) (cmove eax edx) (mov edx dword[@fast_used])
    (rep movsb) (and 0xfffe word[r15+18])
    (mov @fetch r11d) (jmp r11)))

(fn absolute_drive_error () (declare (naked) (link-name "absolute_drive_error"))
  (asm
    (mov -513 eax)
    (mov @service_status r11d) (jmp r11)))

(fn absolute_range_error () (declare (naked) (link-name "absolute_range_error"))
  (asm
    (mov -1032 eax)
    (mov @service_status r11d) (jmp r11)))
