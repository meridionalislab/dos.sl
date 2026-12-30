; Copyright (c) 2026 David Lucius Severus

; NOTE: each name occupies eight bytes. its index selects a 32-bit
; address in handlers, including entries in the other assembly units.
; TODO: add ctty and rebind stdin, stdout and stderr only after opening
; a valid character device. tcmd2b uses message 1051 on failure.
(static names (Str 152) (declare (used) (link-name "names"))
  "VER     ECHO    CLS     DIR     TYPE    VOL     CD      CHDIR   A:      REM     DEL     ERASE   REN     RENAME  COPY    ECHO.   DATE    TIME    ")
(static more_names (Str 152) (declare (used) (link-name "more_names"))
  "IF      MD      MKDIR   RD      RMDIR   TRUENAMESET     PROMPT  PATH    SHIFT   GOTO    BREAK   VERIFY  CALL    PAUSE   EXIT    FOR     CHCP    ")
(static utility_names (Str 248) (declare (used) (link-name "utility_names"))
  "MORE    FIND    SORT    TREE    LABEL   ATTRIB  COMP    EXE2BIN GRAFTABLASSIGN  APPEND  EDLIN   XCOPY   CHKDSK  NLSFUNC MEM     FC      REPLACE SHARE   SUBST   FASTOPENRECOVER SYS     DISKCOMPDISKCOPYKEYB    FORMAT  JOIN    IFSFUNC FILESYS ")
; the scanner limits each literal to 255 decoded bytes.
(static utility_tail (Str 56) (declare (used) (link-name "utility_tail"))
  "BACKUP  RESTORE MODE    DEBUG   FDISK   SELECT  ")
(static handlers (Array u32 72) (declare (used) (link-name "handlers"))
  (arr ((link u32 (address "ver")) (link u32 (address "echo"))
        (link u32 (address "cls")) (link u32 (address "dir"))
        (link u32 (address "type")) (link u32 (address "vol"))
        (link u32 (address "cd")) (link u32 (address "cd"))
        (link u32 (address "prompt")) (link u32 (address "prompt"))
        (link u32 (address "del")) (link u32 (address "del"))
        (link u32 (address "ren")) (link u32 (address "ren"))
        (link u32 (address "copy")) (link u32 (address "blank"))
        (link u32 (address "date_command")) (link u32 (address "time_command"))
        (link u32 (address "condition")) (link u32 (address "md"))
        (link u32 (address "md")) (link u32 (address "rd"))
        (link u32 (address "rd")) (link u32 (address "truename"))
        (link u32 (address "set_env")) (link u32 (address "set_prompt"))
        (link u32 (address "set_path")) (link u32 (address "shift_args"))
        (link u32 (address "goto_label")) (link u32 (address "set_break"))
        (link u32 (address "set_verify")) (link u32 (address "call_batch"))
        (link u32 (address "pause_command")) (link u32 (address "shell_exit"))
        (link u32 (address "for_start")) (link u32 (address "chcp"))
        (link u32 (address "more")) (link u32 (address "find"))
        (link u32 (address "sort")) (link u32 (address "tree"))
        (link u32 (address "label_command")) (link u32 (address "attrib_command"))
        (link u32 (address "comp_command")) (link u32 (address "exe2bin_command"))
        (link u32 (address "graft_command")) (link u32 (address "assign_command"))
        (link u32 (address "append_command")) (link u32 (address "edlin"))
        (link u32 (address "xcopy_command")) (link u32 (address "chkdsk_command"))
        (link u32 (address "nlsfunc_command")) (link u32 (address "mem_command"))
        (link u32 (address "fc_command")) (link u32 (address "replace_command"))
        (link u32 (address "share_command")) (link u32 (address "subst_command"))
        (link u32 (address "fastopen_command"))
        (link u32 (address "recover_command"))
        (link u32 (address "sys_command"))
        (link u32 (address "diskcomp_command")) (link u32 (address "diskcopy_command"))
        (link u32 (address "keyb_command"))
        (link u32 (address "format_command")) (link u32 (address "join_command"))
        (link u32 (address "ifsfunc_command"))
        (link u32 (address "filesys_command"))
        (link u32 (address "backup_command")) (link u32 (address "restore_command"))
        (link u32 (address "mode_command"))
        (link u32 (address "debug_command")) (link u32 (address "fdisk_command"))
        (link u32 (address "select_command")))))
; resolve the five graphics tables in the image translation unit
(static graft_tables (Array u32 5) (declare (used) (link-name "graft_tables"))
  (arr ((link u32 (address "glyphs437")) (link u32 (address "glyphs850"))
        (link u32 (address "glyphs860")) (link u32 (address "glyphs863"))
        (link u32 (address "glyphs865")))))
(static token u64 (declare (mutable) (section ".data") (used) (link-name "token")))
(static version (Str 32) (declare (used) (link-name "version")) "\r\nMS-DOS Version 4.00\r\n")
(static unknown (Str 32) (declare (used) (link-name "unknown")) "Bad command or file name\r\n")
(static syntax (Str 24) (declare (used) (link-name "syntax")) "Syntax error\r\n")
(static invalid (Str 24) (declare (used) (link-name "invalid")) "Invalid directory\r\n")
(static enabled u8 (declare (mutable) (section ".data") (used) (link-name "enabled")) 1)
(static echo_on (Str 16) (declare (used) (link-name "echo_on")) "ECHO is on\r\n")
(static echo_off (Str 16) (declare (used) (link-name "echo_off")) "ECHO is off\r\n")

(fn prompt () (declare (naked) (link-name "prompt"))
  (asm
    (mov 0 byte[@resolving])
    (mov 0 byte[@calling])
    (cmp 0 dword[@output])
    (mov @finish_redirect r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 dword[@stream_pos]) (mov 0 dword[@stream_end])
    (mov 0 dword[@pipe_rest]) (mov 0 byte[@filter_console])
    (cmp 0 byte[@for_variable])
    (mov @for_resume r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @prompt_batch r11d) (jmp r11)))

(fn prompt_batch () (declare (naked) (link-name "prompt_batch"))
  (asm
    (cmp 0 dword[@batch_pos])
    (mov @batch_line r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (sub 8 rsp) (mov dword[0x4ffff0] r11d)
    (call r11) (add 8 rsp)
    (mov @print_prompt r11d) (call r11)
    (mov @read_line r11d) (jmp r11)))

(fn submit () (declare (naked) (link-name "submit"))
  (asm
    (mov @newline r11d) (call r11)
    (mov @is_for r11d) (call r11)
    (mov @split_line r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @expand_line r11d) (call r11)
    (mov @split_line r11d) (jmp r11)))

(fn interpret () (declare (naked) (link-name "interpret"))
  (asm
    (mov @line esi)
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi])
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 64 byte[rsi]) (lea [rsi+1] eax) (cmove eax esi)
    (mov @skip_spaces r11d) (call r11)
    (mov esi dword[@cmd_start])
    (cmp 58 byte[rsi+1]) (mov @start_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[rsi] al) (mov @drive_letter r11d) (call r11)
    (mov @shell_bad_drive r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rsi+2]) (mov @start_token r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@resolving]) (mov @stage_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @shell_drive r11d) (jmp r11)))

(fn start_token () (declare (naked) (link-name "start_token"))
  (asm
    (mov @token edi) (mov 0x20202020 eax) (stosd) (stosd)
    (mov @token edi) (mov 8 ecx)
    (mov @command_name r11d) (jmp r11)))

; preserve the input byte and report either separator in the zero flag
(fn word_space () (declare (naked) (link-name "word_space"))
  (asm
    (cmp 9 al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al) (ret)))

(fn skip_spaces () (declare (naked) (link-name "skip_spaces"))
  (asm
    (cmp 9 byte[rsi])
    (mov @next_space r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 byte[rsi])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @next_space r11d) (jmp r11)))

(fn next_space () (declare (naked) (link-name "next_space"))
  (asm
    (inc esi)
    (mov @skip_spaces r11d) (jmp r11)))

(fn command_name () (declare (naked) (link-name "command_name"))
  (asm
    (movzx byte[rsi] eax)
    (cmp 32 al)
    (mov @dispatch r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 4 ecx)
    (mov @internal_tail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @name_byte r11d) (jmp r11)))

; an internal command receives its original tail including the separator
(static chcp_delimiters (Array u8 11) (declare (used) (link-name "chcp_delimiters"))
  (arr (34 43 44 46 47 58 59 61 91 92 93)))
(fn internal_tail () (declare (naked) (link-name "internal_tail"))
  (asm
    (cmp 0x50434843 dword[@token])
    (mov @name_byte r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chcp_delimiters edi) (mov 11 ecx) (repne scasb)
    (mov @dispatch r11d) (mov @external r10d) (cmove r11d r10d) (jmp r10)))

; select.com starts the diskette prompt and select.exe enters setup directly.
(fn select_command () (declare (naked) (link-name "select_command"))
  (asm (mov dword[@cmd_start] esi) (add 6 esi) (mov @sl_insert r11d) (jmp r11)))

; keep the raw separator for the internal commands that scan it.
(fn name_byte () (declare (naked) (link-name "name_byte"))
  (asm
    (mov qword[@token] rdx) (mov @names ebx)
    (cmp qword[rbx+40] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rbx+32] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rbx+24] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rbx+8] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rbx+80] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rbx+88] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rbx+96] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rbx+104] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rbx+112] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @more_names ebx) (cmp qword[rbx+88] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp qword[rbx+96] rdx) (mov @switch_suffix r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_attached r11d) (jmp r11)))

(fn switch_suffix () (declare (naked) (link-name "switch_suffix"))
  (asm
    (push rdi) (push rcx) (mov @chcp_delimiters edi) (mov 11 ecx)
    (repne scasb) (pop rcx) (pop rdi)
    (mov @dispatch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @dir_attached r11d) (jmp r11)))

(fn ordinary_byte () (declare (naked) (link-name "ordinary_byte"))
  (asm
    (cmp 46 al)
    (mov @sl_extension r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 47 al)
    (mov @filter_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 44 al)
    (mov @file_utility r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 59 al)
    (mov @file_utility r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 61 al)
    (mov @dispatch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @external r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rax-97] edx) (lea [rax-32] ebx) (cmp 25 edx) (cmovbe ebx eax)
    (stosb) (inc esi) (dec ecx)
    (mov @command_name r11d) (jmp r11)))

(fn dispatch () (declare (naked) (link-name "dispatch"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (mov @names edi) (mov qword[@token] rax) (mov 18 ecx) (repne scasq)
    (mov @first_table r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @more_names edi) (mov 18 ecx) (repne scasq)
    (mov @filter_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 35 eax)
    (mov @run_action r11d) (jmp r11)))

; scan the requested suffix before the continuation table. each table
; uses its own last handler index and the remaining slot count in ecx.
(fn utility_table () (declare (naked) (link-name "utility_table"))
  (asm
    (repne scasq)
    (mov @utility_more r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 65 eax)
    (mov @run_action r11d) (jmp r11)))

(fn utility_more () (declare (naked) (link-name "utility_more"))
  (asm
    (mov @utility_tail edi) (mov 6 ecx) (repne scasq)
    (mov @external r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 71 eax)
    (mov @run_action r11d) (jmp r11)))

(fn first_table () (declare (naked) (link-name "first_table"))
  (asm
    (mov 17 eax)
    (mov @run_action r11d) (jmp r11)))

(fn run_action () (declare (naked) (link-name "run_action"))
  (asm
    (cmp 0 byte[@resolving]) (mov @stage_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (sub ecx eax)
    (mov @handlers edx) (mov dword[rdx+rax*4] r11d) (jmp r11)))

(fn bad_command () (declare (naked) (link-name "bad_command"))
  (asm
    (mov @unknown esi) (mov @label_diagnostic r11d) (call r11) (mov @prompt r11d) (jmp r11)))

(fn bad_syntax () (declare (naked) (link-name "bad_syntax"))
  (asm
    (mov @syntax esi)
    (mov @message r11d) (jmp r11)))

(fn message () (declare (naked) (link-name "message"))
  (asm
    (mov @write r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn ver () (declare (naked) (link-name "ver"))
  (asm
    (mov @version esi)
    (mov @message r11d) (jmp r11)))

(fn cls () (declare (naked) (link-name "cls"))
  (asm
    (mov @clear r11d) (call r11)
    (mov @prompt r11d) (jmp r11)))

(fn echo () (declare (naked) (link-name "echo"))
  (asm
    (mov @enabled ebx) (mov dword[@cmd_start] esi) (add 4 esi)
    (mov @set_switch r11d) (jmp r11)))

(fn echo_state () (declare (naked) (link-name "echo_state"))
  (asm
    (cmp 0 byte[@enabled])
    (mov @echo_off esi) (mov @echo_on edi) (cmovne edi esi)
    (mov @message r11d) (jmp r11)))

(fn echo_text () (declare (naked) (link-name "echo_text"))
  (asm
    (mov @write r11d) (call r11)
    (mov @blank r11d) (jmp r11)))

(fn blank () (declare (naked) (link-name "blank"))
  (asm
    (mov @crlf esi)
    (mov @message r11d) (jmp r11)))

(static check_break u8 (declare (section ".data") (mutable) (used) (link-name "check_break")))
(static verify u8 (declare (section ".data") (mutable) (used) (link-name "verify")))
(static paused u8 (declare (section ".data") (mutable) (used) (link-name "paused")))
(static pause_text (Str 40) (declare (used) (link-name "pause_text")) "Press any key to continue . . .")
(static break_text (Str 16) (declare (used) (link-name "break_text")) "BREAK is ")
(static verify_text (Str 16) (declare (used) (link-name "verify_text")) "VERIFY is ")
(static switch_error (Str 32) (declare (used) (link-name "switch_error")) "Must specify ON or OFF\r\n")
(static on_text (Str 8) (declare (used) (link-name "on_text")) "on\r\n")
(static off_text (Str 8) (declare (used) (link-name "off_text")) "off\r\n")

(fn set_break () (declare (naked) (link-name "set_break"))
  (asm
    (mov @check_break ebx) (mov @break_text ebp)
    (mov dword[@cmd_start] esi) (add 5 esi) (mov @set_switch r11d) (jmp r11)))

(fn set_verify () (declare (naked) (link-name "set_verify"))
  (asm
    (mov @verify ebx) (mov @verify_text ebp)
    (mov dword[@cmd_start] esi) (add 6 esi) (mov @set_switch r11d) (jmp r11)))

; save the original text at the second character of the command tail.
; the on/off parser consumes one optional equals and one final comma.
(fn set_switch () (declare (naked) (link-name "set_switch"))
  (asm
    (lea [rsi+1] r8d) (mov @skip_spaces r11d) (call r11)
    (cmp 61 byte[rsi]) (mov @switch_value r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @skip_spaces r11d) (call r11) (mov @switch_value r11d) (jmp r11)))

(fn switch_value () (declare (naked) (link-name "switch_value"))
  (asm
    (cmp 0 byte[rsi]) (mov @show_switch r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[rsi] eax) (or 0x2020 eax) (add 2 esi)
    (mov 1 edx) (cmp 0x6e6f eax) (mov @switch_tail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x666f eax) (mov @bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lodsb) (or 32 al) (cmp 102 al) (mov @bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor edx edx) (mov @switch_tail r11d) (jmp r11)))

(fn switch_tail () (declare (naked) (link-name "switch_tail"))
  (asm
    (mov @skip_spaces r11d) (call r11) (cmp 44 byte[rsi]) (mov @switch_end r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @skip_spaces r11d) (call r11) (mov @switch_end r11d) (jmp r11)))

(fn switch_end () (declare (naked) (link-name "switch_end"))
  (asm
    (cmp 0 byte[rsi]) (mov @bad_switch r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dl byte[rbx]) (mov @prompt r11d) (jmp r11)))

(fn bad_switch () (declare (naked) (link-name "bad_switch"))
  (asm
    (mov r8d esi) (cmp @enabled ebx) (mov @echo_text r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @switch_error esi) (mov @label_diagnostic r11d) (call r11) (mov @prompt r11d) (jmp r11)))

(fn show_switch () (declare (naked) (link-name "show_switch"))
  (asm
    (cmp @enabled ebx) (mov @echo_state r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebp esi) (mov @write r11d) (call r11)
    (cmp 0 byte[rbx]) (mov @on_text esi) (mov @off_text edi) (cmove edi esi)
    (mov @message r11d) (jmp r11)))

(fn pause_command () (declare (naked) (link-name "pause_command"))
  (asm
    (mov @pause_text esi)
    (mov @write r11d) (call r11)
    (mov 1 byte[@paused])
    (mov @poll r11d) (jmp r11)))

(fn pause_done () (declare (naked) (link-name "pause_done"))
  (asm
    (cmp 2 byte[@paused]) (mov @listing_resume r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[@paused])
    (mov @blank r11d) (jmp r11)))

(fn shell_exit () (declare (naked) (link-name "shell_exit"))
  (asm
    (sub 8 rsp) (mov dword[0x4ffff0] r11d)
    (call r11)
    (cli) (hlt)))

(fn shell_bad_drive () (declare (naked) (link-name "shell_bad_drive"))
  (asm
    (mov @invalid_drive esi) (mov @label_diagnostic r11d) (call r11) (mov @prompt r11d) (jmp r11)))
