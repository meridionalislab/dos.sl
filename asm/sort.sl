; Copyright (c) 2026 David Lucius Severus

; the input snapshot has room above the dos segment for records and keys
; two tables of 32768 record addresses alternate between merge passes
(static sort_offset u32 (declare (section ".data") (mutable) (used) (link-name "sort_offset")))
(static sort_reverse u8 (declare (section ".data") (mutable) (used) (link-name "sort_reverse")))
(static sort_tail u32 (declare (section ".data") (mutable) (used) (link-name "sort_tail")))
(static sort_sink u32 (declare (section ".data") (mutable) (used) (link-name "sort_sink")))
(static sort_missing (Str 40) (declare (used) (link-name "sort_missing")) "SORT: Required parameter missing\r\n")
(static sort_format (Str 40) (declare (used) (link-name "sort_format")) "SORT: Parameter format not correct\r\n")
(static sort_range (Str 48) (declare (used) (link-name "sort_range")) "SORT: Parameter value not in allowed range\r\n")
(static sort_extra (Str 32) (declare (used) (link-name "sort_extra")) "SORT: Too many parameters\r\n")
(static sort_switch (Str 32) (declare (used) (link-name "sort_switch")) "SORT: Invalid switch\r\n")
(static sort_memory (Str 32) (declare (used) (link-name "sort_memory")) "SORT: Insufficient memory\r\n")

(fn sort () (declare (naked) (link-name "sort"))
  (asm
    (mov 2 dword[@sort_offset]) (mov 0 byte[@sort_reverse])
    (mov @sort_options r11d) (jmp r11)))

(fn sort_options () (declare (naked) (link-name "sort_options"))
  (asm
    (lodsb) (test al al)
    (mov @sort_input r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @sort_options r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @sort_extra edx) (cmp 47 al)
    (mov @sort_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lodsb) (or 32 al) (cmp 43 al)
    (mov @sort_column r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sort_switch edx) (cmp 114 al)
    (mov @sort_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[@sort_reverse]) (cmp 32 byte[rsi])
    (mov @sort_options r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 byte[rsi])
    (mov @sort_options r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sort_format eax) (cmp 58 byte[rsi]) (cmove eax edx)
    (mov @sort_error r11d) (jmp r11)))

(fn sort_column () (declare (naked) (link-name "sort_column"))
  (asm
    (mov @sort_missing edx) (cmp 32 byte[rsi])
    (mov @sort_error r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 byte[rsi])
    (mov @sort_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+1] eax) (cmp 58 byte[rsi]) (cmove eax esi)
    (mov @sort_format edx) (xor ecx ecx)
    (mov @sort_digit r11d) (jmp r11)))

(fn sort_digit () (declare (naked) (link-name "sort_digit"))
  (asm
    (movzx byte[rsi] eax) (sub 48 eax) (cmp 9 eax)
    (mov @sort_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rcx+rcx*4] ecx) (lea [rax+rcx*2] ecx) (inc esi)
    (mov @sort_range edx) (cmp 65535 ecx)
    (mov @sort_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @sort_format edx) (cmp 32 byte[rsi])
    (mov @sort_set_column r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 byte[rsi])
    (mov @sort_digit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sort_set_column r11d) (jmp r11)))

; the offset includes the length word and wraps at the last column
(fn sort_set_column () (declare (naked) (link-name "sort_set_column"))
  (asm
    (mov @sort_range edx) (test ecx ecx)
    (mov @sort_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc cx) (mov ecx dword[@sort_offset])
    (mov @sort_options r11d) (jmp r11)))

(fn sort_error () (declare (naked) (link-name "sort_error"))
  (asm
    (mov edx esi)
    (mov @filter_detach r11d) (call r11)
    (mov @write r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov 1 byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))

(fn sort_input () (declare (naked) (link-name "sort_input"))
  (asm
    (mov 0x1410002 dword[@sort_tail]) (mov 0 word[0x1410000])
    (cmp 0 dword[@stream_pos])
    (mov @sort_data r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 4 byte[@filter_console]) (mov 4 byte[@filter_kind])
    (mov @filter_line r11d) (jmp r11)))

; reject a full segment before trimming the first text end mark
(fn sort_data () (declare (naked) (link-name "sort_data"))
  (asm
    (mov dword[@stream_pos] esi) (mov dword[@stream_end] ecx) (sub esi ecx)
    (mov dword[@sort_tail] edi) (lea [rdi+rcx] eax)
    (mov @sort_memory edx) (cmp 0x141ff00 eax)
    (mov @sort_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (rep movsb) (mov edi dword[@sort_tail])
    (cmp 0 byte[@filter_console])
    (mov @filter_line r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sort_terminate r11d) (jmp r11)))

; BUG: dos includes a stale byte after unterminated input
; clear it so no bytes from the previous command escape
(fn sort_terminate () (declare (naked) (link-name "sort_terminate"))
  (asm
    (mov 0 byte[rdi]) (mov edi ecx) (mov 0x1410002 edi) (sub edi ecx)
    (mov @sort_index r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 26 al) (repne scasb)
    (lea [rdi-1] eax) (cmove eax edi)
    (cmp 0x0a0d word[rdi-2])
    (mov @sort_trim r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rdi+1] eax) (cmp 26 byte[rdi]) (cmovne eax edi)
    (mov @sort_index r11d) (jmp r11)))

(fn sort_trim () (declare (naked) (link-name "sort_trim"))
  (asm
    (sub 2 edi)
    (mov @sort_index r11d) (jmp r11)))

; replace each delimiter with the length word for the following record
(fn sort_index () (declare (naked) (link-name "sort_index"))
  (asm
    (mov 0 word[rdi]) (mov edi ebp)
    (mov 0x1410000 ebx) (mov 0x1430000 r12d) (mov r12d edi)
    (mov @sort_record r11d) (jmp r11)))

(fn sort_record () (declare (naked) (link-name "sort_record"))
  (asm
    (mov ebx eax) (stosd) (lea [rbx+2] esi)
    (mov @sort_scan r11d) (jmp r11)))

(fn sort_scan () (declare (naked) (link-name "sort_scan"))
  (asm
    (mov esi eax) (sub ebx eax) (cmp ebp esi)
    (mov @sort_keys r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 0x0a0d word[rsi]) (lea [rsi+1] esi)
    (mov @sort_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ax word[rbx]) (lea [rsi-1] ebx)
    (mov @sort_record r11d) (jmp r11)))

; us collation weights for code page 437
(static sort_us (Array u8 256) (declare (used) (link-name "sort_us"))
  (arr (0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15
        16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31
        32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47
        48 49 50 51 52 53 54 55 56 57 58 59 60 61 62 63
        64 65 66 67 68 69 70 71 72 73 74 75 76 77 78 79
        80 81 82 83 84 85 86 87 88 89 90 91 92 93 94 95
        96 65 66 67 68 69 70 71 72 73 74 75 76 77 78 79
        80 81 82 83 84 85 86 87 88 89 90 123 124 125 126 127
        67 85 69 65 65 65 65 67 69 69 69 73 73 73 65 65
        69 65 65 79 79 79 85 85 89 79 85 36 36 36 36 36
        65 73 79 85 78 78 166 167 63 169 170 171 172 33 34 34
        176 177 178 179 180 181 182 183 184 185 186 187 188 189 190 191
        192 193 194 195 196 197 198 199 200 201 202 203 204 205 206 207
        208 209 210 211 212 213 214 215 216 217 218 219 220 221 222 223
        224 83 226 227 228 229 230 231 232 233 234 235 236 237 238 239
        240 241 242 243 244 245 246 247 248 249 250 251 252 253 254 255)))

; keep original text for output and translate a copy for unsigned comparisons
(fn sort_keys () (declare (naked) (link-name "sort_keys"))
  (asm
    (mov ax word[rbx]) (mov edi r14d) (sub r12d r14d)
    (mov 0x1450000 r13d) (mov 4 r15d)
    (mov 0x142ff00 edi) (mov 256 ecx) (mov 32 al) (rep stosb)
    (mov 0x1410000 esi) (mov 0x1420000 edi) (mov @sort_us ebx)
    (mov 0x990236 eax) (cmp 0 word[@country_page]) (cmovne eax ebx)
    (mov @sort_weight r11d) (jmp r11)))

(fn sort_weight () (declare (naked) (link-name "sort_weight"))
  (asm
    (movzx byte[rsi] eax) (inc esi) (mov byte[rbx+rax] al) (stosb)
    (cmp ebp esi)
    (mov @sort_weight r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @sort_pass r11d) (jmp r11)))

; r12 and r13 hold the tables while r14 and r15 count bytes
(fn sort_pass () (declare (naked) (link-name "sort_pass"))
  (asm
    (cmp r14d r15d)
    (mov @sort_output r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov r12d ebx) (mov r13d dword[@sort_sink])
    (mov @sort_run r11d) (jmp r11)))

; merge the runs from ebx to ebp and r8 to r9
(fn sort_run () (declare (naked) (link-name "sort_run"))
  (asm
    (lea [r12+r14] ecx) (cmp ecx ebx)
    (mov @sort_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rbx+r15] ebp) (cmp ecx ebp) (cmova ecx ebp)
    (mov ebp r8d) (lea [rbp+r15] r9d) (cmp ecx r9d) (cmova ecx r9d)
    (mov @sort_merge r11d) (jmp r11)))

; a key beyond the record uses the same block of 256 spaces
(fn sort_merge () (declare (naked) (link-name "sort_merge"))
  (asm
    (mov r8d esi) (mov r9d ecx) (cmp ebp ebx)
    (mov @sort_rest r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx esi) (mov ebp ecx) (cmp r9d r8d)
    (mov @sort_rest r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[rbx] esi) (mov dword[r8] edi)
    (movzx word[rsi] eax) (movzx word[rdi] edx)
    (mov dword[@sort_offset] ecx) (add 65536 esi) (add 65536 edi)
    (add ecx esi) (add ecx edi)
    (mov 256 r10d) (mov 0x142ff00 r11d)
    (sub ecx eax) (cmovbe r10d eax) (cmovbe r11d esi)
    (sub ecx edx) (cmovbe r10d edx) (cmovbe r11d edi)
    (cmp edi esi)
    (mov @sort_left r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax ecx) (cmp edx ecx) (cmova edx ecx)
    (repe cmpsb)
    (mov @sort_choose r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp edx eax)
    (mov @sort_choose r11d) (jmp r11)))

; the left record wins a tie so the ascending result is stable
(fn sort_choose () (declare (naked) (link-name "sort_choose"))
  (asm
    (mov @sort_left r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov dword[r8] eax) (add 4 r8d)
    (mov @sort_append r11d) (jmp r11)))

(fn sort_left () (declare (naked) (link-name "sort_left"))
  (asm
    (mov dword[rbx] eax) (add 4 ebx)
    (mov @sort_append r11d) (jmp r11)))

(fn sort_append () (declare (naked) (link-name "sort_append"))
  (asm
    (mov dword[@sort_sink] edi) (stosd) (mov edi dword[@sort_sink])
    (mov @sort_merge r11d) (jmp r11)))

(fn sort_rest () (declare (naked) (link-name "sort_rest"))
  (asm
    (mov dword[@sort_sink] edi) (sub esi ecx) (rep movsb)
    (mov edi dword[@sort_sink]) (mov r9d ebx)
    (mov @sort_run r11d) (jmp r11)))

(fn sort_next () (declare (naked) (link-name "sort_next"))
  (asm
    (mov r12d eax) (mov r13d r12d) (mov eax r13d) (add r15d r15d)
    (mov @sort_pass r11d) (jmp r11)))

; walking backwards reverses ties as well as distinct keys
(fn sort_output () (declare (naked) (link-name "sort_output"))
  (asm
    (lea [r12+r14-4] eax) (mov 4 ebp) (mov -4 edx)
    (cmp 0 byte[@sort_reverse]) (cmovne eax r12d) (cmovne edx ebp)
    (mov @sort_line r11d) (jmp r11)))

(fn sort_line () (declare (naked) (link-name "sort_line"))
  (asm
    (mov dword[r12] esi) (movzx word[rsi] ecx) (add 2 esi) (sub 2 ecx)
    (mov @sort_crlf r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sort_byte r11d) (jmp r11)))

(fn sort_byte () (declare (naked) (link-name "sort_byte"))
  (asm
    (lodsb)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @sort_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sort_crlf r11d) (jmp r11)))

(fn sort_crlf () (declare (naked) (link-name "sort_crlf"))
  (asm
    (mov @newline r11d) (call r11)
    (add ebp r12d) (sub 4 r14d)
    (mov @sort_line r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @filter_success r11d) (jmp r11)))
