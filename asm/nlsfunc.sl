; Copyright (c) 2026 David Lucius Severus

; nlsfunc installs a pathname, and reads country.sys only on demand.
(static country_installed u8 (declare (section ".data") (mutable) (used) (link-name "country_installed")))
(static country_page u16 (declare (section ".data") (mutable) (used) (link-name "country_page")))
(static country_default (Str 16) (declare (used) (link-name "country_default")) "\\COUNTRY.SYS")
(static country_duplicate (Str 32) (declare (used) (link-name "country_duplicate")) "NLSFUNC already installed")
(static country_missing (Str 24) (declare (used) (link-name "country_missing")) "File not found - ")
(static country_widths (Array u16 8) (declare (used) (link-name "country_widths"))
  (arr (0 38 128 0 128 22 256 0)))
(static country_slots (Array u16 8) (declare (used) (link-name "country_slots"))
  (arr (0 64 0x102 0 0x184 0x206 0x236 0x338)))

(fn country_query () (declare (naked) (link-name "country_query"))
  (asm
    (cmp 0 byte[@country_installed]) (mov @fetch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 255 byte[r15]) (mov @fetch r11d) (jmp r11)))

(fn nlsfunc_command () (declare (naked) (link-name "nlsfunc_command"))
  (asm
    (mov dword[@cmd_start] esi) (add 7 esi) (xor ebp ebp)
    (mov @country_arg r11d) (jmp r11)))

(fn country_arg () (declare (naked) (link-name "country_arg"))
  (asm
    (mov esi r12d) (mov @parser_skip r11d) (call r11)
    (lodsb) (test al al) (mov @country_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rbp+1] r13d) (mov 0x990c00 edi) (mov @file_argument r11d) (call r11)
    (test edx edx) (mov @country_bad_arg r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @file_after r11d) (call r11)
    (mov @country_arg r11d) (jmp r11)))

(fn country_bad_arg () (declare (naked) (link-name "country_bad_arg"))
  (asm
    (mov r12d r8d) (mov esi ebp) (mov edx r9d) (xor edx edx)
    (mov @assign_error r11d) (jmp r11)))

(fn country_path () (declare (naked) (link-name "country_path"))
  (asm
    (mov @country_default esi) (mov 0x990900 edx) (cmp 0 byte[rdx]) (cmovne edx esi)
    (test ebp ebp) (mov @country_install r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x990c00 esi) (mov @source_file r11d) (call r11)
    (mov 0x990c00 esi) (test eax eax) (mov @country_install r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi r8d) (mov esi ebp)
    (mov @country_path_end r11d) (jmp r11)))

(fn country_path_end () (declare (naked) (link-name "country_path_end"))
  (asm
    (inc ebp) (cmp 0 byte[rbp]) (mov @country_path_end r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @country_missing r9d) (mov 2 edx) (mov @assign_error r11d) (jmp r11)))

(fn country_install () (declare (naked) (link-name "country_install"))
  (asm
    (mov 0x990800 edi) (cmp 0 byte[@country_installed]) (mov @country_save r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x990c00 r8d) (mov r8d ebp)
    (mov @country_duplicate r9d) (mov 80 edx) (mov @assign_error r11d) (jmp r11)))

(fn country_save () (declare (naked) (link-name "country_save"))
  (asm
    (lodsb) (stosb) (test al al) (mov @country_save r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 byte[@country_installed]) (mov 0 byte[@errorlevel])
    (mov @prompt r11d) (jmp r11)))

; report 437 until the first successful switch. this keeps the system
; page separate from the active page returned in bx.
(fn country_current () (declare (naked) (link-name "country_current"))
  (asm
    (movzx word[@country_page] eax) (mov 437 edx)
    (test eax eax) (cmove edx eax) (ret)))

(fn country_dos () (declare (naked) (link-name "country_dos"))
  (asm
    (cmp 0 byte[@country_installed]) (mov @nls_invalid r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r15+6] eax) (mov @country_change r11d) (call r11)
    (test eax eax) (mov @country_failure r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0x3e00 eax) (mov @dos_ok r11d) (jmp r11)))

; country/page lookup failure is extended error 13, primary error 2.
; a missing file reports 2 through both interfaces.
(fn country_failure () (declare (naked) (link-name "country_failure"))
  (asm
    (mov 13 edx) (cmp 2 eax) (cmove edx eax)
    (mov 2 edx) (cmp 3 eax) (cmove edx eax)
    (mov @record_disk_error r11d) (call r11)
    (mov 2 edx) (cmp 13 eax) (cmove edx eax) (mov @dos_error r11d) (jmp r11)))

; accept the requested page in eax. preserve interpreter registers.
(fn country_change () (declare (naked) (link-name "country_change"))
  (asm
    (mov @country_active r11d) (call r11) (xor ecx ecx) (mov @country_request r11d) (jmp r11)))

; edx is the country. ecx is zero for a change or one plus the
; requested information type for a nonresident query.
(fn country_request () (declare (naked) (link-name "country_request"))
  (asm
    (push rbx) (push rbp) (push r12) (push r13) (push r14) (push r15)
    (cmp 0 byte[@country_installed]) (mov @country_malformed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov -1 rbx) (mov dx bx) (mov eax r8d)
    (shl 16 eax) (mov dx ax) (test r8d r8d) (cmovne rax rbx)
    (mov 0x990800 esi) (mov @country_open r11d) (jmp r11)))

; the startup path enters here with a preselected key. only a
; successful full load reaches the publication step.
(fn country_open () (declare (naked) (link-name "country_open"))
  (asm
    (push rcx) (mov @country_locate r11d) (call r11) (pop r15)
    (test eax eax) (mov @country_return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi r13d) (lea [r15-1] ebx) (mov 1 edx) (test r15d r15d) (cmove edx ebx)
    (test ebx ebx) (mov @country_malformed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 ebx) (mov @country_malformed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 7 ebx) (mov @country_malformed r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @country_stage r11d) (jmp r11)))

(fn country_locate () (declare (naked) (link-name "country_locate"))
  (asm
    (push rbx) (mov @source_file r11d) (call r11)
    (pop rbp) (mov eax edx)
    (mov 3 eax) (test edx edx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] r12d) (mov 1 eax)
    (cmp 23 r12d) (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 65535 r12d) (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x9a0000 edi) (mov @read_file r11d) (call r11)
    (mov 1 eax)
    (cmp 0x554f43ff dword[0x9a0000]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x5952544e dword[0x9a0004]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 1 byte[0x9a0012]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9a0013] esi) (mov 14 edi)
    (mov rbp rbx)
    (mov @country_lookup r11d) (jmp r11)))

; the staging buffer uses the same layout as the resident tables.
; check every record length and offset before publishing any changes.
(fn country_stage () (declare (naked) (link-name "country_stage"))
  (asm
    (mov r13d esi) (mov 8 edi) (mov @country_lookup r11d) (call r11)
    (test eax eax) (mov @country_malformed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @country_widths edx) (movzx word[rdx+rbx*2] ecx)
    (lea [rsi+rcx+10] rdx) (cmp r12 rdx) (mov @country_malformed r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add 0x9a0000 esi)
    (cmp 255 byte[rsi]) (mov @country_malformed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 7 ebx) (mov @country_leads r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp cx word[rsi+8]) (mov @country_malformed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test r15d r15d) (mov @country_remote r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @country_slots edi) (movzx word[rdi+rbx*2] edi)
    (add 0x990400 edi) (add 10 esi) (rep movsb)
    (inc ebx) (mov 4 edx) (cmp 3 ebx) (cmove edx ebx)
    (mov @country_stage r11d) (jmp r11)))

; id 7 has a length word, zero to two lead-byte ranges and a terminator.
; rdx already points one byte beyond the record header in the file.
(fn country_leads () (declare (naked) (link-name "country_leads"))
  (asm
    (movzx word[rsi+8] ecx) (test ecx ecx) (mov @country_leads_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 4 ecx) (mov @country_leads_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 6 ecx) (mov @country_malformed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @country_leads_end r11d) (jmp r11)))

(fn country_leads_end () (declare (naked) (link-name "country_leads_end"))
  (asm
    (add rcx rdx) (cmp r12 rdx) (mov @country_malformed r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 0 word[rsi+rcx+8]) (mov @country_malformed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @country_leads_copy r11d) (jmp r11)))

(fn country_leads_copy () (declare (naked) (link-name "country_leads_copy"))
  (asm
    (test r15d r15d) (mov @country_remote r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor eax eax) (mov rax qword[0x990736]) (add 8 esi)
    (add 2 ecx) (mov 0x990736 edi) (rep movsb) (mov @country_publish r11d) (jmp r11)))

; keep nonresident table data separate from every active pointer.
; the temporary guest buffer follows the 26 directory structures.
(fn country_remote () (declare (naked) (link-name "country_remote"))
  (asm
    (cmp 1 ebx) (mov @country_remote_record r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 8 esi) (add 2 ecx) (mov 0x601d00 edi) (rep movsb)
    (xor eax eax) (mov @country_return r11d) (jmp r11)))

(fn country_remote_record () (declare (naked) (link-name "country_remote_record"))
  (asm
    (add 10 esi) (mov 0x990440 edi) (rep movsb)
    (mov bp word[0x990442]) (mov 0x01000020 dword[0x990456])
    (xor eax eax) (mov @country_return r11d) (jmp r11)))

(fn country_publish () (declare (naked) (link-name "country_publish"))
  (asm
    (mov 0x990400 esi) (mov 0x990000 edi) (mov 0x340 ecx) (rep movsb)
    (mov bp word[0x990042]) (mov 0x01000020 dword[0x990056])
    ; refresh any pointers returned before the guest switched pages.
    (mov 0x990102 esi) (mov 0x601102 edi) (mov 128 ecx) (rep movsb)
    (mov 0x990184 esi) (mov 0x601184 edi) (mov 128 ecx) (rep movsb)
    (mov 0x990206 esi) (mov 0x601206 edi) (mov 22 ecx) (rep movsb)
    (mov 0x990236 esi) (mov 0x601236 edi) (mov 256 ecx) (rep movsb)
    (mov qword[0x990336] rax) (mov rax qword[0x601336])
    (mov bp word[@country_page]) (xor eax eax)
    (mov @country_return r11d) (jmp r11)))

(fn country_malformed () (declare (naked) (link-name "country_malformed"))
  (asm
    (mov 1 eax) (mov @country_return r11d) (jmp r11)))

(fn country_return () (declare (naked) (link-name "country_return"))
  (asm
    (pop r15) (pop r14) (pop r13) (pop r12) (pop rbp) (pop rbx) (ret)))

; validate the complete directory before searching. esi is an offset,
; edi the stride and ebx a country/page pair or a table identifier.
(fn country_lookup () (declare (naked) (link-name "country_lookup"))
  (asm
    (mov 1 eax) (lea [rsi+2] rdx) (cmp r12 rdx) (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi+0x9a0000] ecx) (mov ecx r8d) (imul edi r8d)
    (add r8 rdx) (cmp r12 rdx) (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add 0x9a0002 esi) (lea [rdi-2] r9d)
    ; nlsfunc's find_cty repeats a row on the second and later
    ; control buffer refills. config reads the entire directory.
    (cmp 14 edi) (mov @country_search r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@country_installed]) (mov @country_search r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 36 ecx) (mov @country_search r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov ecx eax) (xor edx edx) (mov 18 r8d) (div r8d) (inc ecx) (sub eax ecx)
    (mov @country_search r11d) (jmp r11)))

(fn country_search () (declare (naked) (link-name "country_search"))
  (asm
    (mov 2 eax) (test ecx ecx) (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 eax) (cmp r9w word[rsi]) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+2] edx) (cmp 14 edi) (cmove dword[rsi+2] edx)
    (mov edx r10d) (or 0xffff0000 r10d) (test rbx rbx) (cmovs r10d edx)
    (add edi esi) (dec ecx) (cmp ebx edx) (mov @country_search r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi-10] edx) (cmp 14 edi) (cmove edx ebp)
    (mov dword[rsi-4] esi) (xor eax eax) (ret)))
