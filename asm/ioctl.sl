; Copyright (c) 2026 David Lucius Severus

; use the handle for character requests and bl for drive requests
(fn device_info () (declare (naked) (link-name "device_info"))
  (asm
    (mov byte[r15] al)
    (cmp 8 al)
    (mov @drive_info r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @drive_info r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 14 al) (mov @drv_owner r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @drive_control r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @get_handle r11d) (call r11)
    (cmp -1 eax)
    (mov @bad_handle r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[r15] cl)
    (movzx byte[rbx+11] eax) (test cl cl)
    (mov @read_info r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 cl)
    (mov @set_info r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 cl)
    (mov @handle_info r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 10 byte[rbx+10]) (mov @ems_ioctl r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 byte[rbx+10])
    (mov @smart_ioctl r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 255 eax) (cmp 7 cl)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 cl)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 6 byte[rbx+10])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @handle_status r11d) (jmp r11)))

; the low flags are shared between duplicates and the high byte belongs to the driver
(fn read_info () (declare (naked) (link-name "read_info"))
  (asm
    (mov 0x8000 ecx) (mov 0xa000 edx) (cmp 5 byte[rbx+10]) (cmove edx ecx)
    (mov 0xc000 edx) (cmp 10 byte[rbx+10]) (cmove edx ecx)
    (mov 0xc800 edx) (cmp 9 byte[rbx+10]) (cmove edx ecx)
    (xor edx edx) (test 128 al) (cmove edx ecx) (or ecx eax)
    (mov ax word[r15+4]) (ret)))

(fn set_info () (declare (naked) (link-name "set_info"))
  (asm
    (movzx word[r15+4] edx) (cmp 511 edx)
    (mov @invalid_info r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov edx ecx) (shr 8 ecx) (or cl byte[rbx+9])
    (or 128 edx) (test 128 al) (cmove eax edx)
    (mov dl byte[rbx+11]) (or 0x4400 eax) (ret)))

(fn invalid_info () (declare (naked) (link-name "invalid_info"))
  (asm
    (mov -13 eax) (ret)))

(fn handle_info () (declare (naked) (link-name "handle_info"))
  (asm
    (movzx byte[rbx+9] ecx) (and 1 ecx) (shl 8 ecx)
    (or ecx eax) (mov ax word[r15+4]) (mov 0x4400 eax) (ret)))

(fn drive_info () (declare (naked) (link-name "drive_info"))
  (asm
    (mov byte[r15+6] dl)
    (mov @drive_present r11d) (call r11)
    (mov @bad_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[r15+6] eax) (mov @volume_drive r11d) (call r11)
    (cmp 8 byte[r15])
    (mov @volume_fixed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@volume_id] eax) (shl 5 eax)
    (mov 0x0842 ecx) (mov 0x0840 edx) (cmp 0 byte[rax+0x9e5408])
    (cmovne edx ecx) (mov cx word[r15+4])
    (mov @fail r11d) (jmp r11)))

(fn volume_fixed () (declare (naked) (link-name "volume_fixed"))
  (asm
    (mov dword[@volume_base] eax) (cmp 248 byte[rax+21]) (sete al) (movzx al eax) (ret)))

; the media record is identical for ioctl category eight and function 69h
(fn drive_control () (declare (naked) (link-name "drive_control"))
  (asm
    (cmp 0x0860 word[r15+2]) (mov @drv_parameters r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ebp ebp) (cmp 0x0866 word[r15+2])
    (mov @media_record r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ebp) (cmp 0x0846 word[r15+2])
    (mov @media_record r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @write_denied r11d) (jmp r11)))

(fn media_id () (declare (naked) (link-name "media_id"))
  (asm
    (movzx byte[r15] ebp)
    (mov @media_record r11d) (jmp r11)))

(fn media_record () (declare (naked) (link-name "media_record"))
  (asm
    (mov byte[r15+6] dl)
    (mov @drive_present r11d) (call r11)
    (mov @bad_drive r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[r15+6] eax) (mov @volume_drive r11d) (call r11)
    (cmp 1 ebp)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @data_pointer r11d) (call r11)
    (cmp 25 eax)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0 word[rsi])
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@volume_base] edx) (cmp 41 byte[rdx+38])
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test ebp ebp)
    (mov @set_serial r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rsi+2] edi) (lea [rdx+39] esi) (mov 23 ecx) (rep movsb)
    (mov @fail r11d) (jmp r11)))

(fn set_serial () (declare (naked) (link-name "set_serial"))
  (asm
    (mov dword[rsi+2] eax) (mov eax dword[rdx+39])
    (mov @fail r11d) (jmp r11)))
