; Copyright (c) 2026 David Lucius Severus

; translate create, open and create new to the action codes for ah=6ch.
; the low nibble selects what to do if the file exists, the next if absent.
(static open_request u8 (declare (section ".data") (mutable) (used) (link-name "open_request")))
(static open_flags u8 (declare (section ".data") (mutable) (used) (link-name "open_flags")))
(static open_result u8 (declare (section ".data") (mutable) (used) (link-name "open_result")))

(fn open_file () (declare (naked) (link-name "open_file"))
  (asm
    (mov 2 edx) (mov 18 ecx) (mov 16 ebx)
    (cmp 0x5b byte[r15+1]) (cmove ebx ecx)
    (movzx byte[r15] eax) (mov 1 ebx)
    (cmp 0x3d byte[r15+1]) (cmove eax edx) (cmove ebx ecx)
    (movzx word[r15+4] esi)
    (mov @open_mode r11d) (jmp r11)))

; dx bit eight suppresses a code page check and the higher bits are reserved
(fn extended_open () (declare (naked) (link-name "extended_open"))
  (asm
    (cmp 0 byte[r15])
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+4] ecx) (cmp 511 ecx)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test cl cl)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 18 cl)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ecx eax) (and 15 eax) (cmp 2 eax)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[r15+6] edx) (movzx word[r15+12] esi)
    (mov @open_mode r11d) (jmp r11)))

; reserve a number and a descriptor before changing the directory
(fn open_mode () (declare (naked) (link-name "open_mode"))
  (asm
    (mov cl byte[@open_request]) (mov 1 byte[@open_result])
    (mov dl byte[@open_flags]) (and 127 edx) (cmp 66 edx)
    (mov @invalid_mode r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (and 15 edx) (cmp 2 edx)
    (mov @invalid_mode r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dl byte[@access_mode])
    (mov @find_number r11d) (call r11)
    (cmp -1 eax)
    (mov @no_numbers r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax dword[@chosen])
    (mov @descriptors ebx) (mov dword[@system_limit] ecx)
    (mov @find_descriptor r11d) (jmp r11)))

(fn find_descriptor () (declare (naked) (link-name "find_descriptor"))
  (asm
    (cmp 0 dword[rbx+12])
    (mov @descriptor_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 16 ebx) (dec ecx)
    (mov @find_descriptor r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @no_numbers r11d) (jmp r11)))

(fn descriptor_ready () (declare (naked) (link-name "descriptor_ready"))
  (asm
    (mov ebx dword[@descriptor])
    (mov @path_from_si r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x6ffffc esi)
    (mov @append_disk r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[rsi] eax) (or 0x202020 eax)
    (mov 6 dl) (cmp 0x6c756e eax)
    (mov @open_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 7 dl) (cmp 0x6e6f63 eax)
    (mov @open_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 4 dl) (cmp 0x787561 eax)
    (mov @open_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 5 dl) (cmp 0x6e7270 eax)
    (mov @open_device r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @ems_open r11d) (jmp r11)))

(fn path_from_si () (declare (naked) (link-name "path_from_si"))
  (asm
    (movzx word[r15+16] eax) (shl 4 eax) (add eax esi)
    (and 0xfffff esi) (add 0x600000 esi)
    (mov 0x700000 eax) (sub esi eax)
    (mov @checked_path r11d) (jmp r11)))

(fn open_local () (declare (naked) (link-name "open_local"))
  (asm
    (mov @single_name r11d) (call r11)
    (test eax eax)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fast_lookup r11d) (call r11)
    (test eax eax)
    (mov @handle_create r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @open_existing r11d) (jmp r11)))

(fn open_existing () (declare (naked) (link-name "open_existing"))
  (asm
    (cmp 16 byte[@open_request])
    (mov @already_exists r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @share_open r11d) (call r11) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mft_prepare r11d) (call r11) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 2 byte[@open_request])
    (mov @handle_replace r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 16 byte[r14+11])
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@access_mode])
    (mov @register_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 1 byte[r14+11])
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @register_file r11d) (jmp r11)))

(fn handle_create () (declare (naked) (link-name "handle_create"))
  (asm
    (test 16 byte[@open_request])
    (mov @unknown_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor r14d r14d) (mov @mft_prepare r11d) (call r11) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 2 byte[@open_result])
    (mov @create_blank r11d) (jmp r11)))

(fn handle_replace () (declare (naked) (link-name "handle_replace"))
  (asm
    (mov 3 byte[@open_result])
    (mov @create_blank r11d) (jmp r11)))

(fn create_blank () (declare (naked) (link-name "create_blank"))
  (asm
    (test 24 byte[r15+2])
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_meta edi) (mov edi r15d)
    (xor eax eax) (mov 32 ecx) (rep stosb)
    (mov r15d r10d) (mov @fat_stamp r11d) (call r11)
    (mov 0xc00000 ebp)
    (mov @store_file r11d) (call r11)
    (cmp 1 eax)
    (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r13d r14d) (mov @regs r15d)
    (mov byte[r15+2] al) (and 7 al) (or al byte[r14+11])
    (mov @register_file r11d) (jmp r11)))

(fn register_file () (declare (naked) (link-name "register_file"))
  (asm
    (mov dword[@descriptor] eax) (mov @mft_work esi) (mov word[@psp] r9w)
    (mov @mft_bind r11d) (call r11)
    (mov dword[@descriptor] ebx) (mov 0 byte[rbx+10])
    (mov r14d dword[rbx]) (mov 0 dword[rbx+4])
    (mov 0x40 byte[rbx+11])
    (mov @register_open r11d) (jmp r11)))

; bit seven of the mode controls inheritance and bit zero here records
; the disk full exception flag set by ioctl on this descriptor
(fn register_open () (declare (naked) (link-name "register_open"))
  (asm
    (mov byte[@access_mode] al) (mov al byte[rbx+8])
    (mov byte[@open_flags] al) (mov al byte[rbx+9])
    (mov 0 dword[rbx+12])
    (cmp 0x6c byte[r15+1])
    (mov @bind_handle r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[@open_result] eax) (mov ax word[r15+2])
    (mov @bind_handle r11d) (jmp r11)))

; dos/file.asm createtempfile. validate the entire output span before
; modifying the caller's directory, including the optional separator.
(fn temporary_file () (declare (naked) (link-name "temporary_file"))
  (asm
    (test 0xffd8 word[r15+2]) (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @data_pointer r11d) (call r11)
    (cmp 128 eax) (mov @bad_path r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov esi edi) (xor eax eax) (mov 120 ecx) (repne scasb)
    (mov @bad_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rsi+1] eax) (cmp eax edi) (mov @temp_check r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 92 byte[rdi-2]) (mov @temp_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 byte[rdi-2]) (mov @temp_check r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @temp_separator r11d) (jmp r11)))

(fn temp_separator () (declare (naked) (link-name "temp_separator"))
  (asm
    (dec edi)
    (mov @temp_check r11d) (jmp r11)))

(fn temp_check () (declare (naked) (link-name "temp_check"))
  (asm
    (mov edi eax) (sub esi eax) (cmp 119 eax) (mov @bad_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[r15+4] edx) (add edx eax) (cmp 65527 eax) (mov @bad_path r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 byte[rdi-1]) (mov @temp_start r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 92 byte[rdi-1])
    (mov @temp_start r11d) (jmp r11)))

(fn temp_start () (declare (naked) (link-name "temp_start"))
  (asm
    (mov 0 byte[rdi+8]) (push rdi)
    (mov @clock_refresh r11d) (call r11)
    (pop rdi) (mov dword[@clock_ticks] eax)
    (mov @temp_candidate r11d) (jmp r11)))

; keep the candidate time local so a retry never resets the dos clock.
(fn temp_candidate () (declare (naked) (link-name "temp_candidate"))
  (asm
    (push rdi) (push rax)
    (mov 100 ecx) (xor edx edx) (div ecx) (mov edx ebx)
    (mov 60 ecx) (xor edx edx) (div ecx) (shl 8 edx) (or edx ebx)
    (xor edx edx) (div ecx) (shl 16 edx) (or edx ebx)
    (shl 24 eax) (or eax ebx) (mov 8 ecx)
    (mov @temp_digit r11d) (jmp r11)))

(fn temp_digit () (declare (naked) (link-name "temp_digit"))
  (asm
    (rol 4 ebx) (mov ebx eax) (and 15 eax)
    (lea [rax+48] edx) (add 55 eax) (cmp 58 edx) (cmovb edx eax)
    (stosb) (dec ecx) (mov @temp_digit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[r15+4] esi) (mov 16 ecx) (mov 2 edx)
    (mov @open_mode r11d) (call r11)
    (pop rdx) (pop rdi)
    (cmp -80 eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc edx) (xor eax eax) (cmp 8640000 edx) (cmovb edx eax)
    (mov @temp_candidate r11d) (jmp r11)))
