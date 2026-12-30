; Copyright (c) 2026 David Lucius Severus

; chcp keeps the last program status and sends diagnostics to the console
(static chcp_active (Str 24) (declare (used) (link-name "chcp_active")) "Active code page: ")
(static chcp_missing (Str 32) (declare (used) (link-name "chcp_missing")) "NLSFUNC not installed")
(static chcp_range (Str 40) (declare (used) (link-name "chcp_range")) "Parameter value not in allowed range - ")
(static chcp_format (Str 32) (declare (used) (link-name "chcp_format")) "Parameter format not correct - ")
(static chcp_switch (Str 24) (declare (used) (link-name "chcp_switch")) "Invalid switch - ")
(static chcp_keyword (Str 24) (declare (used) (link-name "chcp_keyword")) "Invalid keyword - ")
(static chcp_extra (Str 24) (declare (used) (link-name "chcp_extra")) "Too many parameters - ")

; r8 keeps leading whitespace after the command name or a comma
(fn chcp () (declare (naked) (link-name "chcp"))
  (asm
    (mov dword[@cmd_start] r8d) (add 4 r8d) (mov 1 ebp) (xor r13d r13d)
    (mov @chcp_next r11d) (jmp r11)))

(fn chcp_next () (declare (naked) (link-name "chcp_next"))
  (asm
    (mov esi edx) (lodsb) (test al al)
    (mov @chcp_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @chcp_next r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @chcp_omitted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chcp_scan r11d) (jmp r11)))

; a comma consumes a parameter even if the value is omitted
(fn chcp_omitted () (declare (naked) (link-name "chcp_omitted"))
  (asm
    (mov @chcp_extra ebx) (test ebp ebp)
    (mov @chcp_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ebp ebp) (mov esi r8d)
    (mov @chcp_next r11d) (jmp r11)))

(fn chcp_scan () (declare (naked) (link-name "chcp_scan"))
  (asm
    (mov byte[rsi] al)
    (cmp 32 al)
    (mov @chcp_token r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @chcp_token r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 al)
    (mov @chcp_advance r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    ; a slash between digits belongs to the parameter
    (movzx byte[rsi-1] eax) (sub 48 eax) (cmp 9 eax)
    (mov @chcp_token r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx byte[rsi+1] eax) (sub 48 eax) (cmp 9 eax)
    (mov @chcp_token r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @chcp_advance r11d) (jmp r11)))

(fn chcp_advance () (declare (naked) (link-name "chcp_advance"))
  (asm
    (inc esi)
    (mov @chcp_scan r11d) (jmp r11)))

; switches and keywords take precedence over the parameter count
(fn chcp_token () (declare (naked) (link-name "chcp_token"))
  (asm
    (mov @chcp_switch eax) (mov @chcp_keyword ebx)
    (cmp 47 byte[rdx]) (cmove eax ebx)
    (mov edx edi) (mov esi ecx) (sub edi ecx)
    (mov 61 al) (repne scasb) (sete r9b)
    (mov @chcp_finish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 byte[rdx])
    (mov @chcp_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chcp_extra ebx) (test ebp ebp)
    (mov @chcp_finish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chcp_format ebx) (mov edx edi) (xor ecx ecx)
    (mov @chcp_digit r11d) (jmp r11)))

; reject unsigned dword overflow before testing the code page range
(fn chcp_digit () (declare (naked) (link-name "chcp_digit"))
  (asm
    (movzx byte[rdi] eax) (sub 48 eax) (cmp 9 eax)
    (mov @chcp_finish r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 10 rcx rcx) (add rax rcx) (mov ecx eax) (cmp rax rcx)
    (mov @chcp_finish r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc edi) (cmp esi edi)
    (mov @chcp_digit r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ecx r13d) (mov @chcp_range ebx) (sub 100 ecx) (cmp 899 ecx)
    (mov @chcp_finish r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor ebp ebp) (xor ebx ebx)
    (mov @chcp_finish r11d) (jmp r11)))

(static chcp_bad (Str 24) (declare (used) (link-name "chcp_bad")) "Invalid code page")
(static chcp_file (Str 24) (declare (used) (link-name "chcp_file")) "File not found")
(static chcp_code (Str 16) (declare (used) (link-name "chcp_code")) "Code page ")
(static chcp_unready (Str 32) (declare (used) (link-name "chcp_unready")) " not prepared for system")

(fn chcp_end () (declare (naked) (link-name "chcp_end"))
  (asm
    (test ebp ebp) (mov @chcp_show r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx r8d) (mov edx esi) (mov @chcp_missing ebx)
    (cmp 0 byte[@country_installed]) (mov @chcp_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rdx) (mov r13d eax) (mov @country_change r11d) (call r11)
    (pop r8) (mov r8d esi)
    (test eax eax) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chcp_file ebx) (cmp 3 eax) (mov @chcp_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chcp_bad ebx) (cmp 2 eax) (mov @chcp_report r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @filter_detach r11d) (call r11)
    (mov @chcp_code esi) (mov @write r11d) (call r11)
    (mov r13d eax) (mov @decimal r11d) (call r11)
    (mov @chcp_unready esi) (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn chcp_show () (declare (naked) (link-name "chcp_show"))
  (asm
    (mov @chcp_active esi) (mov @write r11d) (call r11)
    (mov @country_current r11d) (call r11)
    (mov @decimal r11d) (call r11)
    (mov @blank r11d) (jmp r11)))

; include whitespace before a trailing comma in positional diagnostics
(fn chcp_finish () (declare (naked) (link-name "chcp_finish"))
  (asm
    (mov esi edi)
    (mov @chcp_separator r11d) (jmp r11)))

(fn chcp_separator () (declare (naked) (link-name "chcp_separator"))
  (asm
    (mov byte[rdi] al) (inc edi)
    (cmp 32 al)
    (mov @chcp_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 9 al)
    (mov @chcp_separator r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    ; keyword errors include every following comma
    (cmp 44 al) (cmove edi esi)
    (mov @chcp_decide r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r9b r9b)
    (mov @chcp_separator r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chcp_decide r11d) (jmp r11)))

(fn chcp_decide () (declare (naked) (link-name "chcp_decide"))
  (asm
    (test ebx ebx)
    (mov @chcp_report r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rdi-1] esi) (cmp 44 al) (cmove edi esi) (mov esi r8d)
    (mov @chcp_next r11d) (jmp r11)))

(fn chcp_report () (declare (naked) (link-name "chcp_report"))
  (asm
    (mov 0 byte[rsi]) (mov r8d edx)
    (mov @filter_detach r11d) (call r11)
    (mov ebx esi)
    (mov @write r11d) (call r11)
    (mov edx esi)
    (mov @write r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @filter_attach r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

; the old country record starts after the country and code page words
; both records point to the same far procedure in guest segment 0100
(static nls_country (Array u8 38) (declare (used) (link-name "nls_country"))
  (arr (1 0 181 1 0 0 36 0 0 0 0 44 0 46 0 45 0 58 0 0 2 0
        32 0 0 1 44 0 0 0 0 0 0 0 0 0 0 0)))
(static nls_offsets (Array u16 8) (declare (used) (link-name "nls_offsets"))
  (arr (0 0 0x100 0 0x182 0x204 0x234 0x336)))
(static nls_files (Array u8 22) (declare (used) (link-name "nls_files"))
  (arr (1 0 255 0 0 32 2 14 46 34 47 92 91 93 58 124 60 62 43 61 59 44)))
(static nls_oem (Array u8 128) (declare (used) (link-name "nls_oem"))
  (arr (128 154 69 65 142 65 143 128 69 69 69 73 73 73 142 143
        144 146 146 79 153 79 85 85 89 153 154 155 156 157 158 159
        65 73 79 85 165 165 166 167 168 169 170 171 172 173 174 175
        176 177 178 179 180 181 182 183 184 185 186 187 188 189 190 191
        192 193 194 195 196 197 198 199 200 201 202 203 204 205 206 207
        208 209 210 211 212 213 214 215 216 217 218 219 220 221 222 223
        224 225 226 227 228 229 230 231 232 233 234 235 236 237 238 239
        240 241 242 243 244 245 246 247 248 249 250 251 252 253 254 255)))

; preserve ascii and use xlat with a cs override for bytes above 127
; bx holds the offset of the first map byte minus 128
(static nls_mapper (Array u8 12) (declare (used) (link-name "nls_mapper"))
  (arr (0x3c 0x80 0x72 7 0x53 0xbb 0x82 0 0x2e 0xd7 0x5b 0xcb)))

(fn nls_install () (declare (naked) (link-name "nls_install"))
  (asm
    (push rcx) (push rdi)
    (mov @nls_mapper esi) (mov 0x601020 edi) (mov 12 ecx) (rep movsb)
    (mov @nls_oem esi) (mov 128 ecx)
    (mov 0x990102 edi) (cmp 0 word[@country_page]) (cmovne edi esi) (mov 0x601100 edi)
    (mov cx word[rdi]) (add 2 edi) (rep movsb)
    (pop rdi) (pop rcx) (mov @nls_country esi)
    (mov 0x990040 edx) (cmp 0 word[@country_page]) (cmovne edx esi) (ret)))

(fn nls_invalid () (declare (naked) (link-name "nls_invalid"))
  (asm
    (mov -1 eax)
    (mov @service_status r11d) (jmp r11)))

; the country record can be shared by several country/page pairs.
(fn country_active () (declare (naked) (link-name "country_active"))
  (asm
    (mov 1 edx) (movzx word[0x990040] r10d) (cmp 0 word[@country_page])
    (cmovne r10d edx) (ret)))

; ah=38h reads a requested country without changing the resident tables.
; with dx=-1 it selects that country's first page.
(fn nls_legacy () (declare (naked) (link-name "nls_legacy"))
  (asm
    (movzx byte[r15] eax) (movzx word[r15+6] ebx)
    (cmp 255 eax) (cmove ebx eax) (mov @country_active r11d) (call r11)
    (cmp 65535 word[r15+4]) (mov @nls_select r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test eax eax) (cmove edx eax) (cmp edx eax) (mov @nls_legacy_other r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ax word[r15+6]) (mov @nls_install r11d) (call r11) (mov @nls_legacy_copy r11d) (jmp r11)))

(fn nls_legacy_other () (declare (naked) (link-name "nls_legacy_other"))
  (asm
    (cmp 0 byte[@country_installed]) (mov @nls_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (push rax) (mov eax edx) (xor eax eax) (mov 2 ecx) (mov @country_request r11d) (call r11) (pop rbx)
    (test eax eax) (mov @country_failure r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov bx word[r15+6]) (mov @nls_install r11d) (call r11) (mov 0x990440 esi) (mov @nls_legacy_copy r11d) (jmp r11)))

(fn nls_legacy_copy () (declare (naked) (link-name "nls_legacy_copy"))
  (asm
    (movzx word[r15+16] r8d) (shl 4 r8d)
    (movzx word[r15+4] edi) (mov 24 ecx) (add 4 esi) (mov @nls_copy r11d) (call r11)
    (movzx word[r15+6] eax) (mov @dos_ok r11d) (jmp r11)))

(fn nls_select () (declare (naked) (link-name "nls_select"))
  (asm
    (cmp edx eax) (mov @dos_ok r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@country_installed]) (mov @nls_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (xor eax eax) (xor ecx ecx) (mov @country_request r11d) (call r11)
    (test eax eax) (mov @country_failure r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dos_ok r11d) (jmp r11)))

(fn nls_page () (declare (naked) (link-name "nls_page"))
  (asm
    (movzx word[r15] eax) (cmp 2 al)
    (mov @country_dos r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 1 al)
    (mov @nls_invalid r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @country_current r11d) (call r11)
    (mov ax word[r15+6]) (mov 437 word[r15+4]) (mov 0x6601 eax)
    (mov @dos_ok r11d) (jmp r11)))

; the single byte build leaves the interim console functions unchanged
(fn nls_dbcs () (declare (naked) (link-name "nls_dbcs"))
  (asm
    (movzx word[r15] eax) (test al al)
    (mov @dos_ok r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x100 word[r15+16]) (mov 0x338 word[r15+12])
    (mov 0x601336 edi)
    (mov @nls_zero r11d) (call r11)
    (mov 0x6300 eax)
    (mov @dos_ok r11d) (jmp r11)))

(fn nls_zero () (declare (naked) (link-name "nls_zero"))
  (asm
    (xor eax eax) (mov 18 ecx) (rep stosb)
    (cmp 0 word[@country_page]) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov qword[0x990336] rax) (mov rax qword[0x601336]) (ret)))

(fn nls_extended () (declare (naked) (link-name "nls_extended"))
  (asm
    (movzx byte[r15] eax)
    (cmp 0x20 al)
    (mov @nls_single r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x21 al)
    (mov @nls_string r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x22 al)
    (mov @nls_string r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x23 al)
    (mov @nls_answer r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 eax)
    (mov @nls_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @nls_info r11d) (jmp r11)))

; ffffh selects the active value separately in each field. cx below
; five fails before nlsfunc tries to open a file.
(fn nls_info () (declare (naked) (link-name "nls_info"))
  (asm
    (cmp 5 word[r15+2]) (mov @nls_invalid r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @country_current r11d) (call r11) (mov @country_active r11d) (call r11)
    (movzx word[r15+4] ebx) (movzx word[r15+6] ecx)
    (cmp 65535 ebx) (cmove edx ebx) (cmp 65535 ecx) (cmove eax ecx)
    (cmp edx ebx) (mov @nls_info_other r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp eax ecx) (mov @nls_info_other r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @nls_destination r11d) (call r11)
    (cmp 1 eax) (mov @nls_record r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @nls_table r11d) (jmp r11)))

(fn nls_info_other () (declare (naked) (link-name "nls_info_other"))
  (asm
    (cmp 0 byte[@country_installed]) (mov @nls_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx edx) (mov ecx eax) (movzx byte[r15] ecx) (inc ecx)
    (mov @country_request r11d) (call r11) (test eax eax) (mov @country_failure r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @nls_destination r11d) (call r11)
    (cmp 1 eax) (mov @nls_other_record r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 5 word[r15+2]) (mov @nls_put r11d) (call r11)
    (mov 0xd00 edx) (mov 0x01000d00 eax) (mov 4 ecx) (mov @nls_pointer r11d) (jmp r11)))

(fn nls_other_record () (declare (naked) (link-name "nls_other_record"))
  (asm
    (mov @nls_install r11d) (call r11) (mov 0x990440 esi) (mov @nls_record_copy r11d) (jmp r11)))

(fn nls_destination () (declare (naked) (link-name "nls_destination"))
  (asm
    (movzx byte[r15] eax) (movzx word[r15+2] ecx)
    (mov 41 edx) (cmp edx ecx) (cmova edx ecx)
    (mov 5 edx) (cmp 1 eax) (cmovne edx ecx)
    (movzx word[r15+20] r8d) (shl 4 r8d)
    (movzx word[r15+14] edi) (ret)))

; string copies wrap the index independently of the physical address
(fn nls_put () (declare (naked) (link-name "nls_put"))
  (asm
    (lea [r8+rdi] r9d) (and 0xfffff r9d)
    (mov al byte[r9+0x600000]) (inc di) (ret)))

(fn nls_copy () (declare (naked) (link-name "nls_copy"))
  (asm
    (lodsb)
    (mov @nls_put r11d) (call r11)
    (dec ecx)
    (mov @nls_copy r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (ret)))

; the length word uses one offset and the payload resumes at the next offset
(fn nls_record () (declare (naked) (link-name "nls_record"))
  (asm
    (mov @nls_install r11d) (call r11)
    (mov @nls_record_copy r11d) (jmp r11)))

(fn nls_record_copy () (declare (naked) (link-name "nls_record_copy"))
  (asm
    (mov cx word[r15+2])
    (mov @nls_put r11d) (call r11)
    (sub 3 ecx) (mov ecx eax)
    (mov @nls_put r11d) (call r11)
    (inc r9d) (and 0xfffff r9d) (mov 0 byte[r9+0x600000]) (inc di)
    (mov @nls_copy r11d) (call r11)
    (mov 437 eax)
    (mov @dos_ok r11d) (jmp r11)))

; the other information types return a far pointer to a length word
(fn nls_table () (declare (naked) (link-name "nls_table"))
  (asm
    (mov @nls_offsets edx) (movzx word[rdx+rax*2] edx) (test edx edx)
    (mov @nls_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 5 word[r15+2])
    (mov @nls_put r11d) (call r11)
    (mov edx eax) (or 0x01000000 eax) (mov 4 ecx)
    (mov @nls_pointer r11d) (jmp r11)))

(fn nls_pointer () (declare (naked) (link-name "nls_pointer"))
  (asm
    (mov @nls_put r11d) (call r11)
    (shr 8 eax) (dec ecx)
    (mov @nls_pointer r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0xd00 edx) (mov @nls_system_page r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rdx+0x601000] edi) (mov byte[r15] al)
    (cmp 7 al)
    (mov @nls_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @nls_oem esi) (mov 128 ecx)
    (mov @nls_files edx) (mov 22 ebx) (cmp 5 al) (cmove edx esi) (cmove ebx ecx)
    (mov @sort_us edx) (mov 256 ebx) (cmp 6 al) (cmove edx esi) (cmove ebx ecx)
    (lea [rdi+0x38f002] edx) (cmp 0 word[@country_page]) (cmovne edx esi)
    (mov cx word[rdi]) (add 2 edi) (rep movsb) (mov 437 eax)
    (mov @dos_ok r11d) (jmp r11)))

(fn nls_empty () (declare (naked) (link-name "nls_empty"))
  (asm
    (mov @nls_zero r11d) (call r11)
    (mov @nls_system_page r11d) (jmp r11)))

(fn nls_system_page () (declare (naked) (link-name "nls_system_page"))
  (asm
    (mov 437 eax)
    (mov @dos_ok r11d) (jmp r11)))

(fn nls_answer () (declare (naked) (link-name "nls_answer"))
  (asm
    (mov byte[r15+4] dl) (or 32 dl)
    (mov 2 eax) (mov 1 ecx) (cmp 121 dl) (cmove ecx eax)
    (xor ecx ecx) (cmp 110 dl) (cmove ecx eax)
    (mov @dos_ok r11d) (jmp r11)))

(fn nls_upper () (declare (naked) (link-name "nls_upper"))
  (asm
    (cmp 128 al)
    (mov @uppercase r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx al r10d) (mov @nls_oem r11d)
    (mov byte[r11+r10-128] al) (movzx byte[r10+0x990082] r11d)
    (cmp 0 word[@country_page]) (cmovne r11d eax) (ret)))

(fn nls_single () (declare (naked) (link-name "nls_single"))
  (asm
    (mov byte[r15+4] al)
    (mov @nls_upper r11d) (call r11)
    (mov al byte[r15+4]) (or 0x6500 eax)
    (mov @dos_ok r11d) (jmp r11)))

; wrap each offset at sixteen bits and each bus address at twenty bits
(fn nls_string () (declare (naked) (link-name "nls_string"))
  (asm
    (movzx word[r15+16] ebx) (shl 4 ebx)
    (movzx word[r15+4] edx) (movzx word[r15+2] ecx)
    (cmp 0x21 al)
    (mov @nls_counted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ecx ecx)
    (mov @nls_scan r11d) (jmp r11)))

; find the terminator before modifying any byte of the string
(fn nls_scan () (declare (naked) (link-name "nls_scan"))
  (asm
    (lea [rdx+rcx] edi) (and 65535 edi) (add ebx edi) (and 0xfffff edi)
    (cmp 0 byte[rdi+0x600000])
    (mov @nls_counted r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ecx) (cmp 65536 ecx)
    (mov @nls_scan r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @nls_invalid r11d) (jmp r11)))

(fn nls_counted () (declare (naked) (link-name "nls_counted"))
  (asm
    (test ecx ecx)
    (mov @nls_done r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @nls_convert r11d) (jmp r11)))

(fn nls_convert () (declare (naked) (link-name "nls_convert"))
  (asm
    (lea [rbx+rdx] edi) (and 0xfffff edi)
    (mov byte[rdi+0x600000] al)
    (mov @nls_upper r11d) (call r11)
    (mov al byte[rdi+0x600000]) (inc dx) (dec ecx)
    (mov @nls_convert r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @nls_done r11d) (jmp r11)))

; a counted string returns the last converted byte or the unchanged subfunction
(fn nls_done () (declare (naked) (link-name "nls_done"))
  (asm
    (cmp 0x22 byte[r15]) (cmove ecx eax) (or 0x6500 eax)
    (mov @dos_ok r11d) (jmp r11)))
