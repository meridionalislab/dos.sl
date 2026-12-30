; Copyright (c) 2026 David Lucius Severus

; maintain the double terminated environment used for expansion and program startup
(static environment (Array u8 3584) (declare (section ".data") (mutable) (used) (link-name "environment")))
(static setting (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "setting")))
(static unexpanded (Array u8 136) (declare (section ".data") (mutable) (used) (link-name "unexpanded")))
(static comspec (Str 32) (declare (used) (link-name "comspec")) "COMSPEC=A:\\COMMAND.COM")
(static prompt_key (Str 8) (declare (used) (link-name "prompt_key")) "PROMPT=")
(static path_key (Str 8) (declare (used) (link-name "path_key")) "PATH=")
(static no_path (Str 16) (declare (used) (link-name "no_path")) "No Path\r\n")
(static no_room (Str 32) (declare (used) (link-name "no_room")) "Insufficient memory\r\n")
(static short_version (Str 24) (declare (used) (link-name "short_version")) "MS-DOS Version 4.00")

(fn env_reset () (declare (naked) (link-name "env_reset"))
  (asm
    (mov @environment edi) (mov @path_key esi) (mov 6 ecx) (rep movsb)
    (mov @comspec esi) (mov 23 ecx) (rep movsb)
    (ret)))

(fn uppercase () (declare (naked) (link-name "uppercase"))
  (asm
    (cmp 97 al)
    (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 122 al)
    (mov @return r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (sub 32 al) (ret)))

; look up the ecx byte key at esi and leave the row in edi
(fn env_find () (declare (naked) (link-name "env_find"))
  (asm
    (mov @environment edi)
    (mov @env_row r11d) (jmp r11)))

(fn env_row () (declare (naked) (link-name "env_row"))
  (asm
    (cmp 0 byte[rdi])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor edx edx)
    (mov @env_key r11d) (jmp r11)))

(fn env_key () (declare (naked) (link-name "env_key"))
  (asm
    (cmp ecx edx)
    (mov @env_equal r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rsi+rdx] al)
    (mov @uppercase r11d) (call r11)
    (cmp byte[rdi+rdx] al)
    (mov @env_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc edx)
    (mov @env_key r11d) (jmp r11)))

(fn env_equal () (declare (naked) (link-name "env_equal"))
  (asm
    (cmp 61 byte[rdi+rdx])
    (mov @env_next r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rdi+rdx+1] eax) (ret)))

(fn env_next () (declare (naked) (link-name "env_next"))
  (asm
    (push rcx)
    (mov @after_row r11d) (call r11)
    (pop rcx)
    (mov @env_row r11d) (jmp r11)))

(fn after_row () (declare (naked) (link-name "after_row"))
  (asm
    (xor eax eax) (mov 3584 ecx) (repne scasb) (ret)))

(fn env_end () (declare (naked) (link-name "env_end"))
  (asm
    (cmp 0 byte[rdi])
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @after_row r11d) (call r11)
    (mov @env_end r11d) (jmp r11)))

; include the executable name after the inherited environment
(fn inherit_environment () (declare (naked) (link-name "inherit_environment"))
  (asm
    (mov @environment edi)
    (mov @env_end r11d) (call r11)
    (mov edi ecx) (inc ecx) (sub @environment ecx)
    (mov @environment esi) (mov 0x60f000 edi) (rep movsb)
    (cmp 0 byte[@environment])
    (mov @inherit_path r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 al) (stosb)
    (mov @inherit_path r11d) (jmp r11)))

(fn inherit_path () (declare (naked) (link-name "inherit_path"))
  (asm
    (mov 1 ax) (stosw)
    (mov 0x3a41 ax) (stosw)
    (mov @resolved esi) (mov dword[@path_len] ecx) (rep movsb)
    (cmp 0 dword[@parent_dir])
    (mov @inherit_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 92 al) (stosb)
    (mov @inherit_name r11d) (jmp r11)))

(fn inherit_name () (declare (naked) (link-name "inherit_name"))
  (asm
    (mov @name esi) (mov 8 ecx)
    (mov @inherit_char r11d) (jmp r11)))

(fn inherit_char () (declare (naked) (link-name "inherit_char"))
  (asm
    (lodsb) (cmp 32 al)
    (mov @inherit_extension r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (dec ecx)
    (mov @inherit_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @inherit_extension r11d) (jmp r11)))

(fn inherit_extension () (declare (naked) (link-name "inherit_extension"))
  (asm
    (mov @name esi) (add 8 esi)
    (cmp 32 byte[rsi])
    (mov @inherit_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 46 al) (stosb) (mov 3 ecx)
    (mov @inherit_suffix r11d) (jmp r11)))

(fn inherit_suffix () (declare (naked) (link-name "inherit_suffix"))
  (asm
    (lodsb) (cmp 32 al)
    (mov @inherit_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (stosb) (dec ecx)
    (mov @inherit_suffix r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @inherit_end r11d) (jmp r11)))

(fn inherit_end () (declare (naked) (link-name "inherit_end"))
  (asm
    (mov 0 byte[rdi])
    (ret)))

; set requires exactly one equals sign and deletes the name on an empty value
(fn set_env () (declare (naked) (link-name "set_env"))
  (asm
    (cmp 0 byte[rsi])
    (mov @list_env r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (xor ecx ecx)
    (mov @set_key r11d) (jmp r11)))

(fn set_key () (declare (naked) (link-name "set_key"))
  (asm
    (mov byte[rsi+rcx] al) (test al al)
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 61 al)
    (mov @set_equal r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (mov al byte[rsi+rcx]) (inc ecx)
    (mov @set_key r11d) (jmp r11)))

(fn set_equal () (declare (naked) (link-name "set_equal"))
  (asm
    (test ecx ecx)
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rcx+1] r12d) (mov r12d ebp)
    (mov @set_value r11d) (jmp r11)))

(fn set_value () (declare (naked) (link-name "set_value"))
  (asm
    (mov byte[rsi+rbp] al) (cmp 61 al)
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ebp) (test al al)
    (mov @set_value r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @env_find r11d) (call r11)
    (mov edi r13d) (test eax eax)
    (mov @set_ready r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @after_row r11d) (call r11)
    (mov @set_ready r11d) (jmp r11)))

; compute the final size before moving any existing row
(fn set_ready () (declare (naked) (link-name "set_ready"))
  (asm
    (mov edi r14d)
    (mov @env_end r11d) (call r11)
    (mov edi ecx) (sub r14d ecx) (inc ecx)
    (lea [r13+rcx] edx) (sub @environment edx)
    (cmp 0 byte[rsi+r12])
    (mov @set_append r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp @setting esi)
    (mov @set_erase r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 5 r12d)
    (mov @set_append r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @set_erase r11d) (jmp r11)))

(fn set_append () (declare (naked) (link-name "set_append"))
  (asm
    (add ebp edx) (cmp 3584 edx)
    (mov @env_full r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @set_compact r11d) (jmp r11)))

(fn set_erase () (declare (naked) (link-name "set_erase"))
  (asm
    (xor ebp ebp)
    (mov @set_compact r11d) (jmp r11)))

(fn set_compact () (declare (naked) (link-name "set_compact"))
  (asm
    (mov esi edx) (mov r14d esi) (mov r13d edi) (rep movsb)
    (dec edi) (mov edx esi) (mov ebp ecx) (rep movsb)
    (mov 0 byte[rdi])
    (mov @prompt r11d) (jmp r11)))

(fn env_full () (declare (naked) (link-name "env_full"))
  (asm
    (mov @no_room esi)
    (mov @message r11d) (jmp r11)))

(fn list_env () (declare (naked) (link-name "list_env"))
  (asm
    (mov @environment esi)
    (mov @list_row r11d) (jmp r11)))

(fn list_row () (declare (naked) (link-name "list_row"))
  (asm
    (cmp 0 byte[rsi])
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @write r11d) (call r11)
    (push rsi)
    (mov @newline r11d) (call r11)
    (pop rsi)
    (mov @list_row r11d) (jmp r11)))

(fn set_prompt () (declare (naked) (link-name "set_prompt"))
  (asm
    (mov @prompt_key edx) (mov 7 ecx)
    (mov @assign_key r11d) (jmp r11)))

(fn set_path () (declare (naked) (link-name "set_path"))
  (asm
    (cmp 61 byte[rsi]) (lea [rsi+1] eax) (cmove eax esi)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @display_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 word[rsi]) (lea [rsi+1] eax) (cmove eax esi)
    (mov esi edi)
    (mov @path_upper r11d) (jmp r11)))

(fn path_upper () (declare (naked) (link-name "path_upper"))
  (asm
    (mov byte[rdi] al) (cmp 32 al)
    (mov @path_complete r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (stosb)
    (mov @path_upper r11d) (jmp r11)))

(fn path_complete () (declare (naked) (link-name "path_complete"))
  (asm
    (mov esi ebp) (mov edi esi)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @bad_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[rdi]) (mov ebp esi)
    (mov @path_key edx) (mov 5 ecx)
    (mov @assign_key r11d) (jmp r11)))

(fn assign_key () (declare (naked) (link-name "assign_key"))
  (asm
    (mov esi ebp) (mov edx esi) (mov @setting edi) (rep movsb)
    (mov ebp esi)
    (mov @assign_more r11d) (jmp r11)))

(fn assign_more () (declare (naked) (link-name "assign_more"))
  (asm
    (lodsb) (stosb) (test al al)
    (mov @assign_more r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @setting esi)
    (mov @set_env r11d) (jmp r11)))

(fn find_path () (declare (naked) (link-name "find_path"))
  (asm
    (mov @path_key esi) (mov 4 ecx)
    (mov @env_find r11d) (jmp r11)))

(fn display_path () (declare (naked) (link-name "display_path"))
  (asm
    (mov @find_path r11d) (call r11)
    (test eax eax)
    (mov @path_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[rax])
    (mov @path_empty r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi esi)
    (mov @echo_text r11d) (jmp r11)))

(fn path_empty () (declare (naked) (link-name "path_empty"))
  (asm
    (mov @no_path esi)
    (cmp 0 dword[@output])
    (mov @echo_text r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @message r11d) (jmp r11)))

; prompt uses the same environment row as set
(static prompt_codes (Str 12) (declare (used) (link-name "prompt_codes")) "BEGHLNQ$")
(static prompt_chars (Array u8 8) (declare (used) (link-name "prompt_chars"))
  (arr (124 27 62 8 60 65 61 36)))

(fn print_prompt () (declare (naked) (link-name "print_prompt"))
  (asm
    (mov @prompt_key esi) (mov 6 ecx)
    (mov @env_find r11d) (call r11)
    (test eax eax)
    (mov @default_prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax esi)
    (mov @prompt_more r11d) (jmp r11)))

(fn default_prompt () (declare (naked) (link-name "default_prompt"))
  (asm
    (mov byte[@default_drive] al) (add 65 al)
    (mov @putc r11d) (call r11)
    (mov 62 al) (mov @putc r11d) (jmp r11)))

(fn prompt_more () (declare (naked) (link-name "prompt_more"))
  (asm
    (lodsb) (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 36 al)
    (mov @prompt_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lodsb) (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @uppercase r11d) (call r11)
    (cmp 80 al)
    (mov @prompt_cwd r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 86 al)
    (mov @prompt_version r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 95 al)
    (mov @prompt_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 68 al)
    (mov @prompt_date r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 84 al)
    (mov @prompt_time r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @prompt_codes edi) (mov 8 ecx) (repne scasb)
    (mov @prompt_more r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @prompt_chars edi) (add 7 edi) (sub ecx edi) (mov byte[rdi] al)
    (mov byte[@default_drive] dl) (add 65 dl) (cmp 65 al) (cmove edx eax))
  (asm
    (mov @prompt_char r11d) (jmp r11)))

(fn prompt_char () (declare (naked) (link-name "prompt_char"))
  (asm
    (mov @putc r11d) (call r11)
    (mov @prompt_more r11d) (jmp r11)))

(fn prompt_date () (declare (naked) (link-name "prompt_date"))
  (asm
    (push rsi) (mov @show_date r11d) (call r11) (pop rsi)
    (mov @prompt_more r11d) (jmp r11)))

(fn prompt_time () (declare (naked) (link-name "prompt_time"))
  (asm
    (push rsi) (mov @show_time r11d) (call r11) (pop rsi)
    (mov @prompt_more r11d) (jmp r11)))

(fn prompt_cwd () (declare (naked) (link-name "prompt_cwd"))
  (asm
    (push rsi)
    (mov @print_cwd r11d) (call r11)
    (pop rsi)
    (mov @prompt_more r11d) (jmp r11)))

(fn prompt_version () (declare (naked) (link-name "prompt_version"))
  (asm
    (push rsi) (mov @short_version esi)
    (mov @write r11d) (call r11)
    (pop rsi)
    (mov @prompt_more r11d) (jmp r11)))

(fn prompt_line () (declare (naked) (link-name "prompt_line"))
  (asm
    (push rsi)
    (mov @newline r11d) (call r11)
    (pop rsi)
    (mov @prompt_more r11d) (jmp r11)))

; expand once into a bounded command buffer before looking for redirection
(fn expand_line () (declare (naked) (link-name "expand_line"))
  (asm
    (mov @line esi) (mov @unexpanded edi) (mov 136 ecx) (rep movsb)
    (mov @line edi) (mov 136 ecx) (xor eax eax) (rep stosb)
    (mov @unexpanded esi) (mov @line edi) (lea [rdi+127] ebp)
    (mov @expand_next r11d) (jmp r11)))

(fn expand_next () (declare (naked) (link-name "expand_next"))
  (asm
    (cmp ebp edi)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 37 al)
    (mov @expand_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi] al) (cmp 37 al)
    (mov @expand_percent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[@batch_pos])
    (mov @expand_name r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 48 al) (cmp 9 al)
    (mov @expand_digit r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @expand_name r11d) (jmp r11)))

(fn expand_percent () (declare (naked) (link-name "expand_percent"))
  (asm
    (inc esi)
    (mov @expand_char r11d) (jmp r11)))

(fn expand_char () (declare (naked) (link-name "expand_char"))
  (asm
    (stosb)
    (mov @expand_next r11d) (jmp r11)))

(fn expand_name () (declare (naked) (link-name "expand_name"))
  (asm
    (xor ecx ecx)
    (mov @expand_end r11d) (jmp r11)))

(fn expand_end () (declare (naked) (link-name "expand_end"))
  (asm
    (cmp 0 byte[rsi+rcx])
    (mov @expand_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 37 byte[rsi+rcx])
    (mov @expand_value r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc ecx)
    (mov @expand_end r11d) (jmp r11)))

(fn expand_value () (declare (naked) (link-name "expand_value"))
  (asm
    (mov edi r12d)
    (mov @env_find r11d) (call r11)
    (lea [rsi+rcx+1] esi) (mov r12d edi)
    (test eax eax)
    (mov @expand_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax edx) (xor ebx ebx)
    (mov @expand_copy r11d) (jmp r11)))

(fn expand_digit () (declare (naked) (link-name "expand_digit"))
  (asm
    (mov dword[@frame] edx)
    (inc esi) (movzx al ecx) (add dword[rdx+8] ecx)
    (add 12 edx) (mov 32 ebx)
    (mov @expand_arg r11d) (jmp r11)))

(fn expand_arg () (declare (naked) (link-name "expand_arg"))
  (asm
    (test ecx ecx)
    (mov @expand_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ecx)
    (mov @skip_arg r11d) (jmp r11)))

(fn skip_arg () (declare (naked) (link-name "skip_arg"))
  (asm
    (cmp 0 byte[rdx])
    (mov @expand_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rdx])
    (mov @arg_space r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc edx)
    (mov @skip_arg r11d) (jmp r11)))

(fn arg_space () (declare (naked) (link-name "arg_space"))
  (asm
    (inc edx) (cmp 32 byte[rdx])
    (mov @arg_space r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @expand_arg r11d) (jmp r11)))

(fn expand_copy () (declare (naked) (link-name "expand_copy"))
  (asm
    (cmp ebp edi)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov byte[rdx] al) (cmp bl al)
    (mov @expand_next r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (inc edx) (stosb)
    (mov @expand_copy r11d) (jmp r11)))
