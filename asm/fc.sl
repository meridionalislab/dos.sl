; Copyright (c) 2026 David Lucius Severus

; fc after ibm and microsoft ms-dos 4.00, cmd/fc/fc.c and messages.asm.
; each window holds a source pointer, end, line number and count, followed
; by the original path and 227 records of 132 bytes each.
(static fc_left (Array u8 30108) (declare (section ".data") (mutable) (used) (link-name "fc_left")))
(static fc_right (Array u8 30108) (declare (section ".data") (mutable) (used) (link-name "fc_right")))
(static fc_flags u8 (declare (section ".data") (mutable) (used) (link-name "fc_flags")))
(static fc_seen u8 (declare (section ".data") (mutable) (used) (link-name "fc_seen")))
(static fc_limit u32 (declare (section ".data") (mutable) (used) (link-name "fc_limit")))
(static fc_sync u32 (declare (section ".data") (mutable) (used) (link-name "fc_sync")))
(static fc_use (Str 80) (declare (used) (link-name "fc_use")) "usage: fc [/a] [/b] [/c] [/l] [/lbNN] [/w] [/t] [/n] [/NNNN] file1 file2\r\n")
(static fc_incompatible (Str 32) (declare (used) (link-name "fc_incompatible")) "fc: Incompatible switches\r\n")
(static fc_missing (Str 40) (declare (used) (link-name "fc_missing")) " - No such file or directory\r\n")
(static fc_denied (Str 32) (declare (used) (link-name "fc_denied")) " - Permission denied\r\n")
(static fc_cannot (Str 24) (declare (used) (link-name "fc_cannot")) "fc: cannot open ")
(static fc_memory (Str 32) (declare (used) (link-name "fc_memory")) "fc: out of memory\r\n\r\n")
(static fc_same (Str 40) (declare (used) (link-name "fc_same")) "fc: no differences encountered\r\n")
(static fc_prefix (Str 8) (declare (used) (link-name "fc_prefix")) "fc: ")
(static fc_longer (Str 16) (declare (used) (link-name "fc_longer")) " longer than ")
(static fc_extensions (Str 32) (declare (used) (link-name "fc_extensions")) ".exe.obj.lib.com.bin.sys")
(static fc_heading (Str 8) (declare (used) (link-name "fc_heading")) "***** ")
(static fc_end (Str 16) (declare (used) (link-name "fc_end")) "*****\r\n\r\n")
(static fc_ellipsis (Str 8) (declare (used) (link-name "fc_ellipsis")) "...\r\n")
(static fc_resync (Str 48) (declare (used) (link-name "fc_resync")) "Resync failed.  Files are too different\\n")
(static fc_colon (Str 4) (declare (used) (link-name "fc_colon")) ":  ")

; switch bits a, b, c, l, w, t, n in ascending order.
(fn fc_command () (declare (naked) (link-name "fc_command"))
  (asm
    (mov 1 byte[@errorlevel]) (mov 0 byte[@fc_flags]) (mov 0 byte[@fc_seen])
    (mov 2 dword[@fc_sync]) (mov 100 dword[@fc_limit])
    (mov dword[@cmd_start] esi) (add 2 esi) (xor ebp ebp)
    (mov @fc_argument r11d) (jmp r11)))

(fn fc_argument () (declare (naked) (link-name "fc_argument"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @fc_parsed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 byte[rsi])
    (mov @fc_option r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 ebp)
    (mov @fc_usage r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @fc_left edi) (mov @fc_right eax) (test ebp ebp) (cmovne eax edi)
    (add 16 edi) (inc ebp) (xor ebx ebx)
    (mov @fc_filename r11d) (jmp r11)))

(fn fc_filename () (declare (naked) (link-name "fc_filename"))
  (asm
    (lodsb) (test al al)
    (mov @fc_terminate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 34 al)
    (mov @fc_quote r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @fc_terminate r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ebx ebx)
    (mov @fc_save r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @fc_terminate r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @fc_save r11d) (jmp r11)))

(fn fc_quote () (declare (naked) (link-name "fc_quote"))
  (asm
    (xor 1 ebx)
    (mov @fc_filename r11d) (jmp r11)))

(fn fc_save () (declare (naked) (link-name "fc_save"))
  (asm
    (stosb)
    (mov @fc_filename r11d) (jmp r11)))

(fn fc_terminate () (declare (naked) (link-name "fc_terminate"))
  (asm
    (dec esi) (mov 0 byte[rdi])
    (mov @fc_argument r11d) (jmp r11)))

(fn fc_option () (declare (naked) (link-name "fc_option"))
  (asm
    (inc esi) (mov byte[rsi] al)
    (mov @uppercase r11d) (call r11)
    (cmp 76 al)
    (mov @fc_line_opt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 dl) (cmp 65 al)
    (mov @fc_set_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 2 dl) (cmp 66 al)
    (mov @fc_set_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 4 dl) (cmp 67 al)
    (mov @fc_set_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 16 dl) (cmp 87 al)
    (mov @fc_set_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 32 dl) (cmp 84 al)
    (mov @fc_set_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 64 dl) (cmp 78 al)
    (mov @fc_set_flag r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fc_sync_opt r11d) (jmp r11)))

(fn fc_line_opt () (declare (naked) (link-name "fc_line_opt"))
  (asm
    (mov byte[rsi+1] al) (or 32 al) (cmp 98 al) (mov 8 dl)
    (mov @fc_set_flag r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 2 esi)
    (mov @fc_digits r11d) (call r11)
    (mov 100 eax) (cmp 65535 ecx) (cmove eax ecx) (mov ecx dword[@fc_limit])
    (mov @fc_skip_opt r11d) (jmp r11)))

(fn fc_sync_opt () (declare (naked) (link-name "fc_sync_opt"))
  (asm
    (mov @fc_digits r11d) (call r11)
    (cmp 32 byte[rsi])
    (mov @fc_usage r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 65535 ecx)
    (mov @fc_argument r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ecx dword[@fc_sync]) (mov 8 dl)
    (mov @fc_set_flag r11d) (jmp r11)))

(fn fc_digits () (declare (naked) (link-name "fc_digits"))
  (asm
    (mov 65535 ecx)
    (movzx byte[rsi] eax) (sub 48 eax) (cmp 9 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor ecx ecx)
    (mov @fc_accumulate r11d) (jmp r11)))

(fn fc_accumulate () (declare (naked) (link-name "fc_accumulate"))
  (asm
    (imul 10 ecx ecx) (add eax ecx) (and 65535 ecx)
    (inc esi) (movzx byte[rsi] eax) (sub 48 eax) (cmp 9 eax)
    (mov @fc_accumulate r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (ret)))

(fn fc_set_flag () (declare (naked) (link-name "fc_set_flag"))
  (asm
    (or dl byte[@fc_flags])
    (mov @fc_skip_opt r11d) (jmp r11)))

(fn fc_skip_opt () (declare (naked) (link-name "fc_skip_opt"))
  (asm
    (cmp 32 byte[rsi])
    (mov @fc_argument r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 byte[rsi])
    (mov @fc_argument r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc esi)
    (mov @fc_skip_opt r11d) (jmp r11)))

(fn fc_usage () (declare (naked) (link-name "fc_usage"))
  (asm
    (mov @fc_use esi) (mov @message r11d) (jmp r11)))

; only the first extension sets the default. numeric sync implies /l.
(fn fc_parsed () (declare (naked) (link-name "fc_parsed"))
  (asm
    (cmp 2 ebp)
    (mov @fc_usage r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 10 byte[@fc_flags])
    (mov @fc_check r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fc_left edi) (add 16 edi) (xor eax eax) (mov 128 ecx) (repne scasb)
    (cmp 123 ecx)
    (mov @fc_check r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[rdi-5] eax) (or 0x20202000 eax)
    (mov @fc_extensions edi) (mov 6 ecx) (repne scasd)
    (mov @fc_check r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (or 2 byte[@fc_flags])
    (mov @fc_check r11d) (jmp r11)))

(fn fc_check () (declare (naked) (link-name "fc_check"))
  (asm
    (test 2 byte[@fc_flags])
    (mov @fc_load r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 72 byte[@fc_flags]) (mov @fc_incompatible esi)
    (mov @message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fc_load r11d) (jmp r11)))

; stage checked sources in the file and input buffers. fc does not consume stdin.
(fn fc_load () (declare (naked) (link-name "fc_load"))
  (asm
    (mov @fc_left r15d) (mov 0xc00000 edi)
    (mov @fc_open r11d) (call r11)
    (test eax eax)
    (mov @fc_open_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fc_right r15d) (mov 0x1400000 edi)
    (mov @fc_open r11d) (call r11)
    (test eax eax)
    (mov @fc_open_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 2 byte[@fc_flags])
    (mov @fc_binary r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 227 dword[@fc_limit])
    (mov @fc_text r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov 52 byte[@errorlevel])
    (mov @fc_memory esi) (mov @message r11d) (jmp r11)))

(fn fc_open () (declare (naked) (link-name "fc_open"))
  (asm
    (mov edi dword[r15]) (mov 0 dword[r15+8]) (mov 0 dword[r15+12])
    (lea [r15+16] esi) (mov dword[rsi] eax) (or 0x202020 eax)
    (cmp 0x6c756e eax)
    (mov @fc_opened r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push r15) (push rdi)
    (mov @append_source r11d) (call r11)
    (pop rdi) (pop r15) (test eax eax)
    (mov @fc_unavailable r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @read_file r11d) (call r11)
    (mov @fc_opened r11d) (jmp r11)))

(fn fc_opened () (declare (naked) (link-name "fc_opened"))
  (asm
    (mov edi dword[r15+4]) (xor eax eax) (ret)))

(fn fc_unavailable () (declare (naked) (link-name "fc_unavailable"))
  (asm
    (lea [r15+16] esi) (mov 2 r12d) (push r15)
    (mov @parse_name r11d) (call r11)
    (pop r15) (test eax eax)
    (mov @fc_missing eax) (mov @fc_denied edx) (cmovne edx eax) (ret)))

(fn fc_open_error () (declare (naked) (link-name "fc_open_error"))
  (asm
    (push rax)
    (mov @fc_cannot esi) (mov @write r11d) (call r11)
    (lea [r15+16] esi)
    (mov @write r11d) (call r11)
    (pop rsi)
    (mov @message r11d) (jmp r11)))

; byte comparison keeps both sizes so mismatches precede the length report.
(fn fc_binary () (declare (naked) (link-name "fc_binary"))
  (asm
    (mov @fc_left esi) (mov @fc_right edi)
    (mov dword[rsi+4] r14d) (sub dword[rsi] r14d)
    (mov dword[rdi+4] r15d) (sub dword[rdi] r15d)
    (mov r14d r13d) (cmp r15d r13d) (cmova r15d r13d) (xor r12d r12d)
    (mov @fc_scan r11d) (jmp r11)))

(fn fc_scan () (declare (naked) (link-name "fc_scan"))
  (asm
    (cmp r13d r12d)
    (mov @fc_sizes r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r12+0xc00000] esi) (lea [r12+0x1400000] edi)
    (mov r13d ecx) (sub r12d ecx) (repe cmpsb)
    (mov @fc_sizes r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi-0xc00001] r12d) (mov 1 byte[@fc_seen])
    (mov r12d edx) (shr 16 edx)
    (mov @hex_word r11d) (call r11)
    (mov r12d edx)
    (mov @hex_word r11d) (call r11)
    (mov 58 al)
    (mov @putc r11d) (call r11)
    (movzx byte[r12+0xc00000] edx)
    (mov @fc_byte r11d) (call r11)
    (movzx byte[r12+0x1400000] edx)
    (mov @fc_byte r11d) (call r11)
    (mov @newline r11d) (call r11)
    (inc r12d)
    (mov @fc_scan r11d) (jmp r11)))

(fn fc_byte () (declare (naked) (link-name "fc_byte"))
  (asm
    (mov 32 al)
    (mov @putc r11d) (call r11)
    (shl 8 edx) (mov @hex_digits esi) (mov 2 ecx)
    (mov @hex_more r11d) (jmp r11)))

(fn fc_sizes () (declare (naked) (link-name "fc_sizes"))
  (asm
    (cmp r14d r15d)
    (mov @fc_different_length r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@fc_seen])
    (mov @prompt r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fc_identical r11d) (jmp r11)))

(fn fc_different_length () (declare (naked) (link-name "fc_different_length"))
  (asm
    (mov @fc_left ebx) (mov @fc_right ebp)
    (cmp r14d r15d)
    (mov @fc_longer_first r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (xchg ebx ebp)
    (mov @fc_longer_first r11d) (jmp r11)))

(fn fc_longer_first () (declare (naked) (link-name "fc_longer_first"))
  (asm
    (mov @fc_prefix esi) (mov @write r11d) (call r11)
    (lea [rbx+16] esi)
    (mov @write r11d) (call r11)
    (mov @fc_longer esi) (mov @write r11d) (call r11)
    (lea [rbp+16] esi)
    (mov @write r11d) (call r11)
    (mov @blank r11d) (jmp r11)))

(fn fc_identical () (declare (naked) (link-name "fc_identical"))
  (asm
    (mov 0 byte[@errorlevel])
    (mov @fc_same esi) (mov @message r11d) (jmp r11)))

; each attempt consumes at most 127 expanded bytes. /w can discard
; a blank record and still consume one read attempt.
(fn fc_fill () (declare (naked) (link-name "fc_fill"))
  (asm
    (mov dword[@fc_limit] r14d) (sub dword[r15+12] r14d)
    (mov dword[r15] esi)
    (mov @fc_row r11d) (jmp r11)))

(fn fc_row () (declare (naked) (link-name "fc_row"))
  (asm
    (test r14d r14d)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[r15+4] esi)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (dec r14d)
    (mov dword[r15+12] eax) (imul 132 eax eax)
    (lea [r15+rax+144] r13d) (lea [r13+4] r12d)
    (mov r12d edi) (lea [r12+127] ebp)
    (mov @fc_read r11d) (jmp r11)))

(fn fc_read () (declare (naked) (link-name "fc_read"))
  (asm
    (cmp ebp edi)
    (mov @fc_finish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[r15+4] esi)
    (mov @fc_last r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (test 32 byte[@fc_flags])
    (mov @fc_raw r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @fc_finish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @fc_read r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @fc_tab r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb)
    (mov @fc_read r11d) (jmp r11)))

; the binary fgets variant retains cr and drops the last byte even
; at end of file or when the record filled before a line feed.
(fn fc_raw () (declare (naked) (link-name "fc_raw"))
  (asm
    (stosb) (cmp 10 al)
    (mov @fc_finish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fc_read r11d) (jmp r11)))

(fn fc_last () (declare (naked) (link-name "fc_last"))
  (asm
    (cmp r12d edi)
    (mov @fc_finish r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi dword[r15]) (ret)))

(fn fc_tab () (declare (naked) (link-name "fc_tab"))
  (asm
    (mov edi ecx) (sub r12d ecx) (and -8 ecx) (add 8 ecx) (add r12d ecx)
    (cmp ebp ecx) (cmova ebp ecx) (sub edi ecx)
    (mov 32 al) (rep stosb)
    (mov @fc_read r11d) (jmp r11)))

(fn fc_finish () (declare (naked) (link-name "fc_finish"))
  (asm
    (mov esi dword[r15]) (mov 0 byte[rdi])
    (test 32 byte[@fc_flags])
    (mov @fc_accept r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r12d edi) (mov 128 ecx) (xor eax eax) (repne scasb)
    (cmp 127 ecx)
    (mov @fc_accept r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[rdi-2])
    (mov @fc_accept r11d) (jmp r11)))

(fn fc_accept () (declare (naked) (link-name "fc_accept"))
  (asm
    (test 16 byte[@fc_flags])
    (mov @fc_keep r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r12d esi)
    (mov @fc_letter r11d) (call r11)
    (mov dword[r15] esi) (test al al)
    (mov @fc_row r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fc_keep r11d) (jmp r11)))

(fn fc_keep () (declare (naked) (link-name "fc_keep"))
  (asm
    (inc dword[r15+8]) (mov dword[r15+8] eax) (mov eax dword[r13])
    (inc dword[r15+12])
    (mov @fc_row r11d) (jmp r11)))

; return the next significant byte from esi in al.
(fn fc_letter () (declare (naked) (link-name "fc_letter"))
  (asm
    (lodsb) (test 16 byte[@fc_flags])
    (mov @fc_fold r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @fc_letter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @fc_fold r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @fc_letter r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @fc_fold r11d) (jmp r11)))

(fn fc_fold () (declare (naked) (link-name "fc_fold"))
  (asm
    (test 4 byte[@fc_flags])
    (mov @nls_upper r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

; compare ecx records starting at eax and edx, bounded by both counts.
; r12 and r13 hold the live window sizes.
(fn fc_match () (declare (naked) (link-name "fc_match"))
  (asm
    (mov r12d ebx) (sub eax ebx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp ebx ecx) (cmova ebx ecx)
    (mov r13d ebx) (sub edx ebx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp ebx ecx) (cmova ebx ecx) (test ecx ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (imul 132 eax eax) (imul 132 edx edx)
    (mov @fc_left r8d) (mov @fc_right r9d)
    (lea [r8+rax+148] r8d) (lea [r9+rdx+148] r9d)
    (mov @fc_compare r11d) (jmp r11)))

(fn fc_compare () (declare (naked) (link-name "fc_compare"))
  (asm
    (mov r8d esi) (mov r9d edi)
    (mov @fc_compare_byte r11d) (jmp r11)))

(fn fc_compare_byte () (declare (naked) (link-name "fc_compare_byte"))
  (asm
    (mov @fc_letter r11d) (call r11)
    (mov al dl) (xchg esi edi)
    (mov @fc_letter r11d) (call r11)
    (xchg esi edi) (cmp al dl)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test al al)
    (mov @fc_compare_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 132 r8d) (add 132 r9d) (dec ecx)
    (mov @fc_compare r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

; discard eax complete records and preserve the original line numbers.
(fn fc_advance () (declare (naked) (link-name "fc_advance"))
  (asm
    (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub eax dword[r15+12])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r15+12] ecx) (imul 132 ecx ecx)
    (imul 132 eax eax) (lea [r15+144] edi) (lea [rdi+rax] esi)
    (rep movsb) (ret)))

(fn fc_windows () (declare (naked) (link-name "fc_windows"))
  (asm
    (mov @fc_left r15d)
    (mov @fc_fill r11d) (call r11)
    (mov @fc_right r15d)
    (mov @fc_fill r11d) (call r11)
    (mov dword[r15+12] r13d) (mov @fc_left eax) (mov dword[rax+12] r12d) (ret)))

(fn fc_text () (declare (naked) (link-name "fc_text"))
  (asm
    (mov @fc_windows r11d) (call r11)
    (mov r12d eax) (or r13d eax)
    (mov @fc_complete r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor r14d r14d)
    (mov @fc_prefix_scan r11d) (jmp r11)))

(fn fc_prefix_scan () (declare (naked) (link-name "fc_prefix_scan"))
  (asm
    (cmp r12d r14d)
    (mov @fc_trim r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp r13d r14d)
    (mov @fc_trim r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov r14d eax) (mov eax edx) (mov 1 ecx)
    (mov @fc_match r11d) (call r11)
    (test eax eax)
    (mov @fc_context r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r14d)
    (mov @fc_prefix_scan r11d) (jmp r11)))

(fn fc_context () (declare (naked) (link-name "fc_context"))
  (asm
    (test r14d r14d)
    (mov @fc_trim r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec r14d)
    (mov @fc_trim r11d) (jmp r11)))

(fn fc_trim () (declare (naked) (link-name "fc_trim"))
  (asm
    (mov @fc_left r15d) (mov r14d eax)
    (mov @fc_advance r11d) (call r11)
    (mov @fc_right r15d) (mov r14d eax)
    (mov @fc_advance r11d) (call r11)
    (sub r14d r12d) (sub r14d r13d) (or r13d r12d)
    (mov @fc_text r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fc_windows r11d) (call r11)
    (mov 1 r14d) (mov 1 r15d)
    (mov @fc_search r11d) (jmp r11)))

; each expanding square checks the new row before the new column.
; both searches start at one, leaving the first record for the report.
(fn fc_search () (declare (naked) (link-name "fc_search"))
  (asm
    (cmp r12d r14d)
    (mov @fc_candidate r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp r13d r14d)
    (mov @fc_failed r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @fc_candidate r11d) (jmp r11)))

(fn fc_candidate () (declare (naked) (link-name "fc_candidate"))
  (asm
    (mov r14d eax) (mov r15d edx) (mov dword[@fc_sync] ecx)
    (mov @fc_match r11d) (call r11)
    (test eax eax)
    (mov @fc_aligned r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r15d eax) (mov r14d edx) (mov dword[@fc_sync] ecx)
    (mov @fc_match r11d) (call r11)
    (test eax eax)
    (mov @fc_swapped r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc r15d) (cmp r14d r15d)
    (mov @fc_candidate r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (inc r14d) (mov 1 r15d)
    (mov @fc_search r11d) (jmp r11)))

(fn fc_swapped () (declare (naked) (link-name "fc_swapped"))
  (asm
    (xchg r14d r15d)
    (mov @fc_aligned r11d) (jmp r11)))

; each dump includes the first line of the matching run. keep it
; for the next scan to give adjacent differences shared context.
(fn fc_aligned () (declare (naked) (link-name "fc_aligned"))
  (asm
    (mov 1 byte[@fc_seen])
    (push r14) (push r15)
    (lea [r14+1] r12d) (lea [r15+1] r13d)
    (mov @fc_report r11d) (call r11)
    (pop rdx) (pop rax)
    (mov @fc_left r15d)
    (mov @fc_advance r11d) (call r11)
    (mov @fc_right r15d) (mov edx eax)
    (mov @fc_advance r11d) (call r11)
    (mov @fc_text r11d) (jmp r11)))

(fn fc_failed () (declare (naked) (link-name "fc_failed"))
  (asm
    (mov dword[@fc_limit] eax) (cmp eax r12d)
    (mov @fc_warn r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp eax r13d)
    (mov @fc_final r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fc_warn r11d) (jmp r11)))

(fn fc_warn () (declare (naked) (link-name "fc_warn"))
  (asm
    (mov @fc_resync esi) (mov @write r11d) (call r11)
    (mov @fc_final r11d) (jmp r11)))

(fn fc_final () (declare (naked) (link-name "fc_final"))
  (asm
    (mov @fc_report r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn fc_complete () (declare (naked) (link-name "fc_complete"))
  (asm
    (cmp 0 byte[@fc_seen])
    (mov @fc_identical r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))

(fn fc_report () (declare (naked) (link-name "fc_report"))
  (asm
    (mov @fc_left r15d) (mov r12d r14d)
    (mov @fc_dump r11d) (call r11)
    (mov @fc_right r15d) (mov r13d r14d)
    (mov @fc_dump r11d) (call r11)
    (mov @fc_end esi)
    (mov @write r11d) (jmp r11)))

(fn fc_dump () (declare (naked) (link-name "fc_dump"))
  (asm
    (mov @fc_heading esi) (mov @write r11d) (call r11)
    (lea [r15+16] esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (test r14d r14d)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [r15+144] ebp)
    (test 1 byte[@fc_flags])
    (mov @fc_lines r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 r14d)
    (mov @fc_lines r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @fc_line r11d) (call r11)
    (mov @fc_ellipsis esi) (mov @write r11d) (call r11)
    (dec r14d) (imul 132 r14d eax) (add eax ebp)
    (mov @fc_line r11d) (jmp r11)))

(fn fc_lines () (declare (naked) (link-name "fc_lines"))
  (asm
    (mov @fc_line r11d) (call r11)
    (add 132 ebp) (dec r14d)
    (mov @fc_lines r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

(fn fc_line () (declare (naked) (link-name "fc_line"))
  (asm
    (test 64 byte[@fc_flags])
    (mov @fc_print r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rbp] eax) (mov 4 ecx) (mov 10 edi) (xor ebx ebx)
    (test 32768 eax)
    (mov @fc_width r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (neg eax) (and 65535 eax) (mov 1 ebx) (dec ecx)
    (mov @fc_width r11d) (jmp r11)))

(fn fc_width () (declare (naked) (link-name "fc_width"))
  (asm
    (xor edx edx) (div edi) (test eax eax)
    (mov @fc_pad r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ecx)
    (mov @fc_number r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fc_width r11d) (jmp r11)))

(fn fc_pad () (declare (naked) (link-name "fc_pad"))
  (asm
    (mov 32 al)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @fc_pad r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fc_number r11d) (jmp r11)))

(fn fc_number () (declare (naked) (link-name "fc_number"))
  (asm
    (movzx word[rbp] eax) (test ebx ebx)
    (mov @fc_positive r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 45 al)
    (mov @putc r11d) (call r11)
    (movzx word[rbp] eax) (neg eax) (and 65535 eax)
    (mov @fc_positive r11d) (jmp r11)))

(fn fc_positive () (declare (naked) (link-name "fc_positive"))
  (asm
    (mov @decimal r11d) (call r11)
    (mov @fc_colon esi) (mov @write r11d) (call r11)
    (mov @fc_print r11d) (jmp r11)))

(fn fc_print () (declare (naked) (link-name "fc_print"))
  (asm
    (lea [rbp+4] esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (jmp r11)))
