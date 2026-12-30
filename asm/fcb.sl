; Copyright (c) 2026 David Lucius Severus

(static fcb_delimiters (Array u8 14) (declare (used) (link-name "fcb_delimiters"))
  (arr (43 44 58 59 60 61 62 124 34 46 47 91 92 93)))

; int 21h ah=29h consumes ds:si through a delimiter and fills es:di.
; both the source and the 16 byte result must fit the current segment.
(fn fcb_parse () (declare (naked) (link-name "fcb_parse"))
  (asm
    (movzx word[r15+14] eax) (cmp 0xfff0 eax)
    (mov @fcb_bad_buffer r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[r15+20] edi) (shl 4 edi) (add eax edi)
    (and 0xfffff edi) (add 0x600000 edi) (cmp 0x6ffff0 edi)
    (mov @fcb_bad_buffer r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[r15+12] eax) (movzx word[r15+16] esi)
    (shl 4 esi) (add eax esi) (and 0xfffff esi) (add 0x600000 esi)
    (lea [rsi+65536] ebp) (sub eax ebp) (mov 0x700000 eax)
    (cmp eax ebp) (cmova eax ebp)
    (movzx byte[r15] r8d) (push rsi)
    (mov @fcb_make r11d) (call r11)
    (pop rdx) (sub edx esi) (add si word[r15+12])
    (mov r9b byte[r15])
    (mov @fetch r11d) (jmp r11)))

(fn fcb_bad_buffer () (declare (naked) (link-name "fcb_bad_buffer"))
  (asm
    (push rdx) (mov 9 eax) (mov @record_disk_error r11d) (call r11) (pop rdx) (mov 255 byte[r15])
    (mov @fetch r11d) (jmp r11)))

; command constructs two adjacent default fcbs from the tail at psp:81h.
(fn fcb_defaults () (declare (naked) (link-name "fcb_defaults"))
  (asm
    (mov dword[@task_base] eax) (lea [rax+129] esi) (lea [rax+256] ebp) (lea [rax+92] edi) (mov 1 r8d)
    (mov @fcb_make r11d) (call r11)
    (mov dword[@task_base] edi) (add 108 edi)
    (mov @fcb_make r11d) (call r11)
    (mov @launch_image r11d) (jmp r11)))

; keep the original si until the complete name has been consumed.
; ebp bounds the input, r8 holds preservation flags and r9 the result.
(fn fcb_make () (declare (naked) (link-name "fcb_make"))
  (asm
    (push rsi) (xor r9d r9d)
    (mov 0 dword[rdi+12]) (test 2 r8b)
    (mov @fcb_start r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[rdi])
    (mov @fcb_start r11d) (jmp r11)))

(fn fcb_start () (declare (naked) (link-name "fcb_start"))
  (asm
    (mov @fcb_spaces r11d) (call r11)
    (test 1 r8b)
    (mov @fcb_drive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp ebp esi)
    (mov @fcb_exhausted r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 32 byte[rsi])
    (mov @fcb_name r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov 8 ecx)
    (mov @fcb_stop r11d) (call r11)
    (mov @fcb_drive r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi)
    (mov @fcb_spaces r11d) (call r11)
    (mov @fcb_drive r11d) (jmp r11)))

(fn fcb_drive () (declare (naked) (link-name "fcb_drive"))
  (asm
    (lea [rsi+1] eax) (cmp ebp eax)
    (mov @fcb_name r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 58 byte[rsi+1])
    (mov @fcb_name r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 14 ecx)
    (mov @fcb_stop r11d) (call r11)
    (mov @fcb_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (add 2 esi) (sub 64 al) (mov al byte[rdi])
    (dec al) (cmp 1 al)
    (mov @fcb_name r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (movzx byte[rdi] eax) (mov @map_drive r11d) (call r11)
    (cmp 1 eax)
    (mov @fcb_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 255 r9d)
    (mov @fcb_name r11d) (jmp r11)))

(fn fcb_name () (declare (naked) (link-name "fcb_name"))
  (asm
    (inc edi) (mov 8 edx)
    (mov 14 ecx)
    (mov @fcb_stop r11d) (call r11)
    (mov @fcb_read_name r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 4 r8b)
    (mov @fcb_read_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 8 edi)
    (mov @fcb_extension r11d) (jmp r11)))

(fn fcb_read_name () (declare (naked) (link-name "fcb_read_name"))
  (asm
    (mov @fcb_field r11d) (call r11)
    (mov @fcb_extension r11d) (jmp r11)))

(fn fcb_extension () (declare (naked) (link-name "fcb_extension"))
  (asm
    (cmp ebp esi)
    (mov @fcb_exhausted r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov 3 edx) (cmp 46 byte[rsi])
    (mov @fcb_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 8 r8b)
    (mov @fcb_done r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fcb_pad r11d) (call r11)
    (mov @fcb_done r11d) (jmp r11)))

(fn fcb_suffix () (declare (naked) (link-name "fcb_suffix"))
  (asm
    (inc esi)
    (mov @fcb_field r11d) (call r11)
    (cmp ebp esi)
    (mov @fcb_exhausted r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @fcb_done r11d) (jmp r11)))

(fn fcb_done () (declare (naked) (link-name "fcb_done"))
  (asm
    (pop rax) (ret)))

(fn fcb_exhausted () (declare (naked) (link-name "fcb_exhausted"))
  (asm
    (pop rsi) (mov 255 r9d) (ret)))

(fn fcb_spaces () (declare (naked) (link-name "fcb_spaces"))
  (asm
    (cmp ebp esi)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 32 byte[rsi])
    (mov @fcb_space r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 byte[rsi])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fcb_space r11d) (jmp r11)))

(fn fcb_space () (declare (naked) (link-name "fcb_space"))
  (asm
    (inc esi)
    (mov @fcb_spaces r11d) (jmp r11)))

; the first eight bytes are the optional single leading separators.
; return zf for a delimiter, a control byte or exhausted input.
(fn fcb_stop () (declare (naked) (link-name "fcb_stop"))
  (asm
    (cmp ebp esi)
    (mov @fcb_eof r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov byte[rsi] al) (cmp 32 al)
    (mov @fcb_eof r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (push rdi) (mov @fcb_delimiters edi) (repne scasb) (pop rdi)
    (ret)))

(fn fcb_eof () (declare (naked) (link-name "fcb_eof"))
  (asm
    (xor eax eax) (ret)))

; consume excess input without advancing the destination past its field.
(fn fcb_field () (declare (naked) (link-name "fcb_field"))
  (asm
    (mov 14 ecx)
    (mov @fcb_stop r11d) (call r11)
    (mov @fcb_pad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi) (test edx edx)
    (mov @fcb_field r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 42 al)
    (mov @fcb_star r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (cmp 63 al)
    (mov @fcb_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 1 r9b)
    (mov @fcb_copy r11d) (jmp r11)))

(fn fcb_copy () (declare (naked) (link-name "fcb_copy"))
  (asm
    (stosb) (dec edx)
    (mov @fcb_field r11d) (jmp r11)))

(fn fcb_star () (declare (naked) (link-name "fcb_star"))
  (asm
    (or 1 r9b) (mov 63 al) (mov edx ecx) (rep stosb) (xor edx edx)
    (mov @fcb_field r11d) (jmp r11)))

(fn fcb_pad () (declare (naked) (link-name "fcb_pad"))
  (asm
    (mov 32 al) (mov edx ecx) (rep stosb) (ret)))
