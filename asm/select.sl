; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft us select. sstub.asm, scn_parm.asm, caservic.asm,
; gen_coms.asm, macros7.inc and the install list in sel_file.inc.
(static sl_stub (Str 104) (declare (used) (link-name "sl_stub")) "Insert SELECT diskette in drive A:\r\n\r\nPress Enter to continue installing DOS,\r\nor press Esc to exit.\r\n")
(static sl_boot (Str 80) (declare (used) (link-name "sl_boot")) "Invalid SELECT boot media\r\n\r\nInsert INSTALL diskette in drive A:, then retry")
(static sl_media (Str 80) (declare (used) (link-name "sl_media")) "Invalid disk/diskette media\r\n\r\nInsert INSTALL diskette in drive A:, then retry")
(static sl_invalid (Str 136) (declare (used) (link-name "sl_invalid")) "Invalid parameters on SELECT command line\r\n\r\nMake sure the INSTALL diskette is in drive A:,\r\nthen press Ctrl+Alt+Del to restart.")
(static sl_error (Str 48) (declare (used) (link-name "sl_error")) "\x07Unable to install DOS.  Program terminated\r\n")
(static sl_dat (Str 16) (declare (used) (link-name "sl_dat")) "A:\\SELECT.DAT")
(static sl_hlp (Str 16) (declare (used) (link-name "sl_hlp")) "A:\\SELECT.HLP")
(static sl_bad_dat (Str 40) (declare (used) (link-name "sl_bad_dat")) "Missing or unreadable SELECT.DAT file\r\n")
(static sl_bad_hlp (Str 40) (declare (used) (link-name "sl_bad_hlp")) "Missing or unreadable SELECT.HLP file\r\n")
(static sl_continue (Str 40) (declare (used) (link-name "sl_continue")) "Enter    Esc=Cancel    F3=Exit\r\n")
(static sl_keys (Str 56) (declare (used) (link-name "sl_keys")) "F1=Help    F9=Keys    Enter    Esc=Cancel    F3=Exit\r\n")
(static sl_options (Str 96) (declare (used) (link-name "sl_options")) "1. United States (US)   2. United Kingdom (UK)\r\n3. Germany (GR)         4. France (FR)\r\n")
(static sl_choose (Str 16) (declare (used) (link-name "sl_choose")) "Choice: [")
(static sl_close (Str 8) (declare (used) (link-name "sl_close")) "] ")
(static sl_drive (Str 24) (declare (used) (link-name "sl_drive")) "B:   STARTUP diskette\r\n")
(static sl_review (Str 40) (declare (used) (link-name "sl_review")) "Review Selections\r\nDOS function: ")
(static sl_country (Str 16) (declare (used) (link-name "sl_country")) "    Keyboard: ")
(static sl_ask (Str 96) (declare (used) (link-name "sl_ask")) "WARNING! All data on diskette in drive B: will be lost.\r\nDo you wish to continue (Y/N)? [N] ")
(static sl_complete (Str 48) (declare (used) (link-name "sl_complete")) "Installation of MS-DOS 4.0 is complete.\r\n")
(static sl_removed (Str 48) (declare (used) (link-name "sl_removed")) "Remove the STARTUP diskette from drive B.\r\n")
(static sl_exit (Str 32) (declare (used) (link-name "sl_exit")) "F3=Exit    Enter=Continue\r\n")
(static sl_scripts (Str 24) (declare (used) (link-name "sl_scripts")) "CONFIG  SYSAUTOEXECBAT")
(static sl_start (Str 16) (declare (used) (link-name "sl_start")) "BREAK=ON\r\n")
(static sl_minimal (Str 16) (declare (used) (link-name "sl_minimal")) "FILES=8\r\n")
(static sl_balance (Str 24) (declare (used) (link-name "sl_balance")) "BUFFERS=20\r\nFILES=20\r\n")
(static sl_maximum (Str 40) (declare (used) (link-name "sl_maximum")) "BUFFERS=25,8\r\nFCBS=20,8\r\nFILES=20\r\n")
(static sl_shell (Str 56) (declare (used) (link-name "sl_shell")) "LASTDRIVE=E\r\nSHELL=A:\\COMMAND.COM /MSG /P /E:256\r\n")
(static sl_batch (Str 64) (declare (used) (link-name "sl_batch")) "@ECHO OFF\r\nSET COMSPEC=A:\\COMMAND.COM\r\nVERIFY OFF\r\nVER\r\n")
(static sl_us (Str 16) (declare (used) (link-name "sl_us")) "USUKGRFR")
(static sl_cnt (Str 80) (declare (used) (link-name "sl_cnt")) "COUNTRY=44,,COUNTRY.SYS\r\n\0COUNTRY=49,,COUNTRY.SYS\r\n\0COUNTRY=33,,COUNTRY.SYS\r\n\0")
(static sl_kbd (Str 80) (declare (used) (link-name "sl_kbd")) "KEYB UK,,KEYBOARD.SYS\r\n\0KEYB GR,,KEYBOARD.SYS\r\n\0KEYB FR,,KEYBOARD.SYS\r\n\0")
(static sl_files (Str 248) (declare (used) (link-name "sl_files")) "A:\\IO.SYS\0\0\0\0\0\0\0A:\\MSDOS.SYS\0\0\0\0A:\\COMMAND.COM\0\0A:\\KEYB.COM\0\0\0\0\0A:\\KEYBOARD.SYS\0A:\\COUNTRY.SYS\0\0A:\\FORMAT.COM\0\0\0A:\\SYS.COM\0\0\0\0\0\0A:\\DISKCOPY.COM\0A:\\DRIVER.SYS\0\0\0A:\\MODE.COM\0\0\0\0\0A:\\NLSFUNC.EXE\0\0A:\\RAMDRIVE.SYS\0A:\\REPLACE.EXE\0\0A:\\SHARE.EXE\0\0\0\0")

; the shell has an eight-byte command table. recognize only the two
; complete, unqualified installer names at the first period.

(fn sl_extension () (declare (naked) (link-name "sl_extension"))
  (asm
    (cmp 2 ecx)
    (mov @sl_dot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0x454c4553 dword[@token])
    (mov @sl_dot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @token edx) (cmp 0x5443 word[rdx+4])
    (mov @sl_dot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 32 byte[rsi+4])
    (mov @sl_ext r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 47 byte[rsi+4])
    (mov @sl_dot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)))

(fn sl_ext () (declare (naked) (link-name "sl_ext"))
  (asm
    (mov dword[rsi] edx) (and 0xdfdfdfff edx) (add 4 esi)
    (cmp 0x4558452e edx)
    (mov @sl_main r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x4d4f432e edx)
    (mov @sl_insert r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 4 esi)
    (mov @sl_dot r11d) (jmp r11)))

(fn sl_dot () (declare (naked) (link-name "sl_dot"))
  (asm
    (test ecx ecx)
    (mov @external r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 46 al) (stosb) (inc esi) (dec ecx)
    (mov @command_name r11d) (jmp r11)))

; the function keys bypass ordinary keyboard translation only while
; select reads the console. other commands retain their existing map.

(fn sl_scan () (declare (naked) (link-name "sl_scan"))
  (asm
    (mov 63 edx) (cmp 59 eax)
    (mov @sl_special r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 88 edx) (cmp 61 eax)
    (mov @sl_special r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 75 edx) (cmp 67 eax)
    (mov @sl_special r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 24 edx) (cmp 72 eax)
    (mov @sl_special r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 25 edx) (cmp 80 eax)
    (mov @ordinary_key r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sl_special r11d) (jmp r11)))

(fn sl_special () (declare (naked) (link-name "sl_special"))
  (asm
    (mov edx eax)
    (mov @ed_key r11d) (jmp r11)))

(fn sl_read () (declare (naked) (link-name "sl_read"))
  (asm
    (cmp 0 dword[@stream_pos])
    (mov @sl_redirect r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 29 byte[@filter_wait]) (mov @poll r11d) (call r11)
    (mov @sl_case r11d) (jmp r11)))

(fn sl_redirect () (declare (naked) (link-name "sl_redirect"))
  (asm
    (mov @ed_get r11d) (call r11)
    (mov @sl_case r11d) (jmp r11)))

(fn sl_case () (declare (naked) (link-name "sl_case"))
  (asm
    (lea [rax-97] edx) (lea [rax-32] ecx) (cmp 25 edx) (cmovbe ecx eax)
    (mov 13 edx) (cmp 10 eax) (cmove edx eax) (ret)))

(fn sl_insert () (declare (naked) (link-name "sl_insert"))
  (asm
    (cmp 0 byte[@resolving]) (mov @stage_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi dword[0x9fc040]) (mov @sl_stub esi) (mov @write r11d) (call r11)
    (mov @sl_stub_wait r11d) (jmp r11)))

(fn sl_stub_wait () (declare (naked) (link-name "sl_stub_wait"))
  (asm
    (mov @sl_read r11d) (call r11) (mov dword[0x9fc040] esi) (cmp 13 eax)
    (mov @sl_main r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 27 eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 3 eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov 7 al) (mov @putc r11d) (call r11)
    (mov @sl_stub_wait r11d) (jmp r11)))

(fn sl_main () (declare (naked) (link-name "sl_main"))
  (asm
    (cmp 0 byte[@resolving]) (mov @stage_open r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov esi dword[0x9fc040]) (mov 1 eax) (mov @assigned_drive r11d) (call r11)
    (mov @sl_boot esi) (cmp 1 eax)
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@default_drive])
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[0x9e0200])
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[0x9fc040] esi) (mov @skip_spaces r11d) (call r11)
    (mov dword[rsi] eax) (and 0xdfdfdfdf eax) (cmp 0x554e454d eax)
    (mov @sl_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 4 esi) (mov @skip_spaces r11d) (call r11) (cmp 0 byte[rsi]))
  (asm
    (mov @sl_syntax r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sl_dat esi) (mov @sl_load r11d) (call r11) (test eax eax)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9f4000 esi) (lea [rsi+rax] ebp) (mov 0xc00000 edi)
    (mov @sl_expand r11d) (jmp r11)))

(fn sl_syntax () (declare (naked) (link-name "sl_syntax"))
  (asm
    (mov @sl_invalid esi)
    (mov @sl_message r11d) (jmp r11)))

(fn sl_message () (declare (naked) (link-name "sl_message"))
  (asm
    (mov @write r11d) (call r11)
    (mov @filter_success r11d) (jmp r11)))

(fn sl_dat_error () (declare (naked) (link-name "sl_dat_error"))
  (asm
    (mov @sl_bad_dat esi)
    (mov @sl_message r11d) (jmp r11)))

(fn sl_load () (declare (naked) (link-name "sl_load"))
  (asm
    (mov @source_file r11d) (call r11) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] ecx) (dec ecx) (cmp 32767 ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 0x9f4000 edi) (mov @read_file r11d) (call r11) (mov dword[r14+28] eax) (ret)))

; expand the caservic.asm byte runs into the format staging area.
; ff ff, ff 01 and ff 02 quote a literal ff, cr or eof respectively.

(fn sl_expand () (declare (naked) (link-name "sl_expand"))
  (asm
    (cmp ebp esi)
    (mov @sl_expanded r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 1 ecx) (lodsb) (cmp 255 al)
    (mov @sl_emit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp ebp esi)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (cmp 255 al)
    (mov @sl_emit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 al)
    (mov @sl_escape r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (movzx al ecx) (cmp ebp esi)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10))
  (asm
    (lodsb) (cmp 255 al)
    (mov @sl_emit r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp ebp esi)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lodsb) (cmp 255 al)
    (mov @sl_emit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sl_escape r11d) (jmp r11)))

(fn sl_escape () (declare (naked) (link-name "sl_escape"))
  (asm
    (dec al) (cmp 1 al)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov 13 eax) (mov 26 edx) (cmove edx eax)
    (mov @sl_emit r11d) (jmp r11)))

(fn sl_emit () (declare (naked) (link-name "sl_emit"))
  (asm
    (lea [rdi+rcx] edx) (cmp 0xc10000 edx)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (rep stosb)
    (mov @sl_expand r11d) (jmp r11)))

(fn sl_expanded () (declare (naked) (link-name "sl_expanded"))
  (asm
    (sub 0xc00000 edi) (cmp 16 edi)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov edi dword[0x9fc000]) (mov 1 dword[0x9fc004]) (mov 2 dword[0x9fc008]) (mov 1 dword[0x9fc00c])
    (mov @sl_turn r11d) (jmp r11)))

; bound the vector and panel descriptor before following the text
; offset. rebuilt us panels can have a seven-byte border in place of
; the eight bytes in castruc.inc. accept only complete rows.

(fn sl_panel () (declare (naked) (link-name "sl_panel"))
  (asm
    (movzx word[0xc00002] ecx) (cmp ecx eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[0xc00000] edx) (lea [rdx+rax*4] edx) (cmp dword[0x9fc000] edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rdx+0xbffffe] ebx) (lea [rbx+33] edx) (cmp dword[0x9fc000] edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add 0xc00000 ebx) (movzx word[rbx+9] ebp)
    (movzx word[rbx+29] ecx) (movzx word[rbx+31] esi) (mov @sl_valid r11d) (call r11)
    (test eax eax)
    (mov @sl_lines r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rbx+28] ecx) (movzx word[rbx+30] esi))
  (asm
    (mov @sl_text r11d) (jmp r11)))

(fn sl_workspaces () (declare (naked) (link-name "sl_workspaces"))
  (asm
    (movzx word[0xc00004] edx) (add 4 edx) (cmp dword[0x9fc000] edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rdx+0xbffffe] ebx) (lea [rbx+177] edx) (cmp dword[0x9fc000] edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (add 0xc00000 ebx) (movzx word[rbx+18] ebp) (movzx word[rbx+20] ecx)
    (imul ebp ecx) (movzx word[rbx+175] esi)
    (mov @sl_text r11d) (jmp r11)))

(fn sl_text () (declare (naked) (link-name "sl_text"))
  (asm
    (mov @sl_valid r11d) (call r11) (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sl_lines r11d) (jmp r11)))

(fn sl_valid () (declare (naked) (link-name "sl_valid"))
  (asm
    (lea [rbp-1] eax) (cmp 79 eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 25 ebp eax) (cmp eax ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (test ecx ecx)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rsi+rcx] edx) (cmp dword[0x9fc000] edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov ecx eax) (xor edx edx) (div ebp) (test edx edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn sl_lines () (declare (naked) (link-name "sl_lines"))
  (asm
    (add 0xc00000 esi)
    (mov @sl_row r11d) (jmp r11)))

(fn sl_row () (declare (naked) (link-name "sl_row"))
  (asm
    (lea [rsi+rbp] edi) (mov edi ebx)
    (mov @sl_trim r11d) (jmp r11)))

(fn sl_trim () (declare (naked) (link-name "sl_trim"))
  (asm
    (cmp esi ebx)
    (mov @sl_advance r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ebx) (cmp 32 byte[rbx])
    (mov @sl_trim r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sl_character r11d) (jmp r11)))

(fn sl_character () (declare (naked) (link-name "sl_character"))
  (asm
    (lodsb) (cmp 32 al) (mov 32 edx) (cmovb edx eax) (mov @putc r11d) (call r11)
    (cmp ebx esi)
    (mov @sl_character r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11)
    (mov @sl_advance r11d) (jmp r11)))

(fn sl_advance () (declare (naked) (link-name "sl_advance"))
  (asm
    (mov edi esi) (sub ebp ecx)
    (mov @sl_row r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

; the directory in select.hlp holds the topic number, offset and size.

(fn sl_help () (declare (naked) (link-name "sl_help"))
  (asm
    (mov eax dword[0x9fc014]) (mov @sl_hlp esi) (mov @sl_load r11d) (call r11)
    (cmp 12 eax)
    (mov @sl_no_help r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x1234 word[0x9f4000])
    (mov @sl_no_help r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[0x9f4008] ebx) (lea [rbx+4] edx) (cmp eax edx)
    (mov @sl_no_help r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[0x9fc014] ecx) (cmp cx word[rbx+0x9f4000])
    (mov @sl_no_help r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (lea [rdx+rcx*8] edx) (cmp eax edx)
    (mov @sl_no_help r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10))
  (asm
    (add 0x9f3ff8 edx) (cmp ecx dword[rdx])
    (mov @sl_no_help r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rdx+4] esi) (movzx word[rdx+6] ecx)
    (lea [rcx-1] ebx) (cmp 4095 ebx)
    (mov @sl_no_help r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rsi+rcx] ebx) (cmp eax ebx)
    (mov @sl_no_help r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11) (movzx word[rdx+4] esi) (add 0x9f4000 esi)
    (mov @sl_help_char r11d) (jmp r11)))

(fn sl_help_char () (declare (naked) (link-name "sl_help_char"))
  (asm
    (lodsb) (cmp 38 al)
    (mov @sl_help_break r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 32 edx) (cmp 32 al) (cmovb edx eax) (cmp 64 al) (cmove edx eax) (mov @putc r11d) (call r11)
    (mov @sl_help_next r11d) (jmp r11)))

(fn sl_help_break () (declare (naked) (link-name "sl_help_break"))
  (asm
    (push rsi) (mov @newline r11d) (call r11) (pop rsi)
    (mov @sl_help_next r11d) (jmp r11)))

(fn sl_help_next () (declare (naked) (link-name "sl_help_next"))
  (asm
    (dec ecx)
    (mov @sl_help_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @newline r11d) (call r11)
    (mov @sl_help_wait r11d) (jmp r11)))

(fn sl_no_help () (declare (naked) (link-name "sl_no_help"))
  (asm
    (mov @sl_bad_hlp esi) (mov @write r11d) (call r11)
    (mov @sl_help_wait r11d) (jmp r11)))

(fn sl_help_wait () (declare (naked) (link-name "sl_help_wait"))
  (asm
    (mov @sl_continue esi) (mov @write r11d) (call r11) (mov @sl_read r11d) (call r11)
    (mov @sl_turn r11d) (jmp r11)))

; the foreground selection stores the current panel at +04, workspace
; at +08, country at +0c and the panel to resume after f3 at +10.

(fn sl_turn () (declare (naked) (link-name "sl_turn"))
  (asm
    (mov @newline r11d) (call r11)
    (mov dword[0x9fc004] ebx) (mov ebx eax)
    (mov 4 edx) (cmp 3 ebx) (cmove edx eax)
    (mov 5 edx) (cmp 4 ebx) (cmove edx eax)
    (mov 9 edx) (cmp 5 ebx) (cmove edx eax)
    (mov 3 edx) (cmp 6 ebx) (cmove edx eax)
    (mov @sl_panel r11d) (call r11) (test eax eax)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9fc004] ebx) (mov @sl_continue esi) (cmp 3 ebx)
    (mov @sl_legend r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @sl_work r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (cmp 4 ebx)
    (mov @sl_locale r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sl_exit esi) (cmp 6 ebx)
    (mov @sl_legend r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sl_drive esi) (mov @write r11d) (call r11) (mov @sl_review esi) (mov @write r11d) (call r11)
    (mov byte[0x9fc008] al) (add 48 al) (mov @putc r11d) (call r11)
    (mov @sl_country esi) (mov @write r11d) (call r11) (mov dword[0x9fc00c] ecx) (dec ecx))
  (asm
    (mov @sl_us esi) (lea [rsi+rcx*2] esi) (lodsb) (mov @putc r11d) (call r11) (lodsb) (mov @putc r11d) (call r11) (mov @newline r11d) (call r11)
    (mov @sl_keys esi)
    (mov @sl_legend r11d) (jmp r11)))

(fn sl_work () (declare (naked) (link-name "sl_work"))
  (asm
    (mov @sl_workspaces r11d) (call r11) (test eax eax)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9fc008] ebx)
    (mov @sl_choice r11d) (jmp r11)))

(fn sl_locale () (declare (naked) (link-name "sl_locale"))
  (asm
    (mov @sl_options esi) (mov @write r11d) (call r11) (mov dword[0x9fc00c] ebx)
    (mov @sl_choice r11d) (jmp r11)))

(fn sl_choice () (declare (naked) (link-name "sl_choice"))
  (asm
    (mov @sl_keys esi) (mov @write r11d) (call r11) (mov @sl_choose esi) (mov @write r11d) (call r11)
    (lea [rbx+48] eax) (mov @putc r11d) (call r11) (mov @sl_close esi)
    (mov @sl_legend r11d) (jmp r11)))

(fn sl_legend () (declare (naked) (link-name "sl_legend"))
  (asm
    (mov @write r11d) (call r11) (mov @sl_read r11d) (call r11)
    (cmp 3 eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov dword[0x9fc004] ebx) (cmp 6 ebx)
    (mov @sl_confirm_exit r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 88 eax)
    (mov @sl_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 27 eax)
    (mov @sl_previous r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 75 eax)
    (mov @sl_key_help r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 63 eax))
  (asm
    (mov @sl_topic r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 eax)
    (mov @sl_forward r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9fc008 edi) (mov 3 ecx) (cmp 3 ebx)
    (mov @sl_adjust r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0x9fc00c edi) (inc ecx) (cmp 4 ebx)
    (mov @sl_turn r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sl_adjust r11d) (jmp r11)))

(fn sl_adjust () (declare (naked) (link-name "sl_adjust"))
  (asm
    (mov dword[rdi] edx) (cmp 24 eax)
    (mov @sl_up r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 25 eax)
    (mov @sl_down r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 48 eax)
    (mov @sl_select r11d) (jmp r11)))

(fn sl_up () (declare (naked) (link-name "sl_up"))
  (asm
    (lea [rdx-1] eax)
    (mov @sl_select r11d) (jmp r11)))

(fn sl_down () (declare (naked) (link-name "sl_down"))
  (asm
    (lea [rdx+1] eax)
    (mov @sl_select r11d) (jmp r11)))

(fn sl_select () (declare (naked) (link-name "sl_select"))
  (asm
    (test eax eax)
    (mov @sl_turn r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (cmp ecx eax)
    (mov @sl_turn r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov eax dword[rdi])
    (mov @sl_turn r11d) (jmp r11)))

(fn sl_forward () (declare (naked) (link-name "sl_forward"))
  (asm
    (cmp 5 ebx)
    (mov @sl_target r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc dword[0x9fc004])
    (mov @sl_turn r11d) (jmp r11)))

(fn sl_previous () (declare (naked) (link-name "sl_previous"))
  (asm
    (cmp 1 ebx)
    (mov @sl_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec dword[0x9fc004])
    (mov @sl_turn r11d) (jmp r11)))

(fn sl_cancel () (declare (naked) (link-name "sl_cancel"))
  (asm
    (mov ebx dword[0x9fc010]) (mov 6 dword[0x9fc004])
    (mov @sl_turn r11d) (jmp r11)))

(fn sl_confirm_exit () (declare (naked) (link-name "sl_confirm_exit"))
  (asm
    (cmp 88 eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9fc010] eax) (mov eax dword[0x9fc004])
    (mov @sl_turn r11d) (jmp r11)))

(fn sl_key_help () (declare (naked) (link-name "sl_key_help"))
  (asm
    (mov 1 eax)
    (mov @sl_help r11d) (jmp r11)))

(fn sl_topic () (declare (naked) (link-name "sl_topic"))
  (asm
    (mov 1 eax) (mov dword[0x9fc008] edx) (add 2 edx) (cmp 3 ebx) (cmove edx eax)
    (mov 8 edx) (cmp 4 ebx) (cmove edx eax)
    (mov 11 edx) (cmp 5 ebx) (cmove edx eax)
    (mov @sl_help r11d) (jmp r11)))

; recheck the mounted fat mirrors before allowing a raw transfer.
; esi holds the drive base, ecx the available sector count.

(fn sl_mirrors () (declare (naked) (link-name "sl_mirrors"))
  (asm
    (cmp 512 word[rsi+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx word[rsi+14] edx) (test edx edx)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[rsi+16] ebp) (lea [rbp-1] eax) (cmp 3 eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi+22] ebx) (test ebx ebx)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebx eax) (imul ebp eax) (add edx eax) (cmp ecx eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10))
  (asm
    (shl 9 ebx) (shl 9 edx) (lea [rsi+rdx] edx)
    (mov byte[rsi+21] al) (cmp byte[rdx] al)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 65535 word[rdx+1])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (lea [rdx+rbx] edi)
    (mov @sl_mirror r11d) (jmp r11)))

(fn sl_mirror () (declare (naked) (link-name "sl_mirror"))
  (asm
    (dec ebp)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edx esi) (mov ebx ecx) (repe cmpsb)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sl_mirror r11d) (jmp r11)))

; only an ordinary, mounted b or a completely blank image qualifies.

(fn sl_target () (declare (naked) (link-name "sl_target"))
  (asm
    (mov 2 eax) (mov @assigned_drive r11d) (call r11) (mov @fmt_alias esi) (cmp 2 eax)
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@joined])
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[0x9e0400])
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sl_media esi) (cmp 0 dword[@stream_pos])
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@output])
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 dword[@output_file]))
  (asm
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0xaa55 word[0x9efffe])
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 1 eax) (mov @volume_select r11d) (call r11) (mov dword[@disk_size] ecx) (shr 9 ecx)
    (mov 0x1000000 esi) (mov @sl_mirrors r11d) (call r11) (mov @sl_media esi) (test eax eax)
    (mov @sl_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov rsp rbp) (and -16 rsp) (mov dword[0x4ffff8] r11d) (call r11) (mov rbp rsp)
    (mov eax dword[0x9fc018]) (mov @fmt_layouts ebx) (add 60 ebx) (mov 4 ecx)
    (mov @sl_layout r11d) (jmp r11)))

(fn sl_layout () (declare (naked) (link-name "sl_layout"))
  (asm
    (movzx word[rbx+18] edx) (add edx edx)
    (cmp eax edx)
    (mov @sl_target_disk r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (add 20 ebx) (dec ecx)
    (mov @sl_layout r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sl_media esi)
    (mov @sl_message r11d) (jmp r11)))

(fn sl_target_disk () (declare (naked) (link-name "sl_target_disk"))
  (asm
    (mov ebx dword[0x9fc038]) (shl 9 eax) (mov eax ecx) (add 0xc00000 eax)
    (mov eax dword[0x9fc01c])
    (cmp 0 dword[0x9e5180])
    (mov @sl_blank r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x9fc018] ecx) (mov 0x2000000 esi) (mov @sl_mirrors r11d) (call r11)
    (mov @sl_media esi) (test eax eax)
    (mov @sl_message r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sl_ready r11d) (jmp r11)))

(fn sl_blank () (declare (naked) (link-name "sl_blank"))
  (asm
    (xor eax eax) (mov 0x2000000 edi) (repe scasb)
    (mov @sl_media esi)
    (mov @sl_message r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sl_ready r11d) (jmp r11)))

(fn sl_ready () (declare (naked) (link-name "sl_ready"))
  (asm
    (mov 58 eax) (mov @sl_panel r11d) (call r11) (test eax eax)
    (mov @sl_dat_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sl_ask esi) (mov @write r11d) (call r11) (mov @sl_read r11d) (call r11) (push rax) (mov @newline r11d) (call r11) (pop rax)
    (cmp 89 eax)
    (mov @filter_success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 66 eax) (mov @sl_panel r11d) (call r11)
    (mov @sl_configure r11d) (jmp r11)))

; build two independent, zero-terminated startup scripts. verify,
; shell and set comspec refer to the future boot drive a.

(fn sl_concat () (declare (naked) (link-name "sl_concat"))
  (asm
    (lodsb) (mov al byte[rdi]) (test al al)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc edi)
    (mov @sl_concat r11d) (jmp r11)))

(fn sl_configure () (declare (naked) (link-name "sl_configure"))
  (asm
    (mov 0x9fd000 edi) (mov @sl_start esi) (mov @sl_concat r11d) (call r11)
    (mov dword[0x9fc00c] ebx) (sub 2 ebx)
    (mov @sl_profile r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (imul 26 ebx eax) (mov @sl_cnt esi) (add eax esi) (mov @sl_concat r11d) (call r11)
    (mov @sl_profile r11d) (jmp r11)))

(fn sl_profile () (declare (naked) (link-name "sl_profile"))
  (asm
    (mov dword[0x9fc008] eax) (mov @sl_minimal esi)
    (mov @sl_balance edx) (cmp 2 eax) (cmove edx esi)
    (mov @sl_maximum edx) (cmp 3 eax) (cmove edx esi)
    (mov @sl_concat r11d) (call r11) (mov @sl_shell esi) (mov @sl_concat r11d) (call r11)
    (mov 0x9fd100 edi) (mov @sl_batch esi) (mov @sl_concat r11d) (call r11)
    (test ebx ebx)
    (mov @sl_stage r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (imul 24 ebx eax) (mov @sl_kbd esi) (add eax esi) (mov @sl_concat r11d) (call r11)
    (mov @sl_stage r11d) (jmp r11)))

; TODO: implement the fixed-disk branch of gen_coms. the startup
; scripts here assume the new diskette will boot as drive a.

; build all files, the root directory and the fat in the format buffer
; before copying any sector to the target.
(fn sl_stage () (declare (naked) (link-name "sl_stage"))
  (asm
    (xor eax eax) (mov 0xc00000 edi) (mov dword[0x9fc018] ecx) (shl 7 ecx) (rep stosd)
    (mov 0x9efe00 esi) (mov 0xc00000 edi) (mov 128 ecx) (rep movsd)
    (mov dword[0x9fc038] ebx) (mov ebx esi) (mov 0xc0000b edi) (mov 17 ecx) (rep movsb)
    (xor eax eax) (stosd) (stosd) (stosw)
    (mov @label_none esi) (mov 0xc0002b edi) (mov 11 ecx) (rep movsb)
    (mov @fmt_fat esi) (mov 8 ecx) (rep movsb)
    (mov byte[rbx+10] al) (mov al byte[0xc00200]) (mov 65535 word[0xc00201])
    (movzx word[rbx+11] eax) (shl 10 eax) (add 0xc00200 eax) (mov eax dword[0x9fc020]))
  (asm
    (movzx word[rbx+6] edx) (shl 5 edx) (add edx eax) (mov eax dword[0x9fc024])
    (movzx byte[rbx+2] eax) (shl 9 eax) (mov eax dword[0x9fc028])
    (mov 2 dword[0x9fc02c]) (mov 0 dword[0x9fc030])
    (mov @sl_file r11d) (jmp r11)))

; the first three files are the system transfer. slots -2 and -1
; contain the generated scripts. remaining slots follow sel_file.inc.

(fn sl_file () (declare (naked) (link-name "sl_file"))
  (asm
    (mov dword[0x9fc030] ebx) (cmp 15 ebx)
    (mov @sl_publish r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test ebx ebx)
    (mov @sl_script r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov ebx esi) (shl 4 esi) (add @sl_files esi)
    (xor r12d r12d) (mov @parse_name r11d) (call r11) (test eax eax)
    (mov @sl_failed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fast_lookup r11d) (call r11) (test eax eax)
    (mov @sl_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 24 byte[r14+11])
    (mov @sl_failed r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10))
  (asm
    (mov @check_chain r11d) (call r11) (test eax eax)
    (mov @sl_failed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[r14+28] ecx) (lea [rcx-1] eax) (cmp 65535 eax)
    (mov @sl_failed r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[0x9fc024] edi) (lea [rdi+rcx] eax) (cmp dword[0x9fc01c] eax)
    (mov @sl_failed r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @read_file r11d) (call r11)
    (mov dword[0x9fc020] edi) (mov r14d esi) (mov 11 ecx) (rep movsb)
    (mov dword[r14+22] eax) (mov eax dword[rdi+11])
    (mov dword[r14+28] ecx) (mov dword[0x9fc030] ebx)
    (test ebx ebx))
  (asm
    (mov @sl_attribute r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 1536 ecx)
    (mov @sl_absent r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov dword[0x9fc024] eax) (cmp 4 word[rax+3])
    (mov @sl_absent r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @sl_attribute r11d) (jmp r11)))

(fn sl_attribute () (declare (naked) (link-name "sl_attribute"))
  (asm
    (mov 32 eax) (mov 39 edx) (cmp 2 ebx) (cmovb edx eax)
    (mov @sl_entry r11d) (jmp r11)))

(fn sl_missing () (declare (naked) (link-name "sl_missing"))
  (asm
    (mov dword[0x9fc030] eax) (cmp 3 eax)
    (mov @sl_absent r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 6 eax)
    (mov @sl_next r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 1 dword[0x9fc00c])
    (mov @sl_next r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @sl_absent r11d) (jmp r11)))

(fn sl_absent () (declare (naked) (link-name "sl_absent"))
  (asm
    (mov @fmt_missing esi)
    (mov @sl_message r11d) (jmp r11)))

(fn sl_failed () (declare (naked) (link-name "sl_failed"))
  (asm
    (mov @sl_error esi)
    (mov @sl_message r11d) (jmp r11)))

(fn sl_script () (declare (naked) (link-name "sl_script"))
  (asm
    (add 2 ebx) (imul 11 ebx esi) (add @sl_scripts esi) (mov dword[0x9fc020] edi)
    (mov edi r10d) (mov @fat_stamp r11d) (call r11) (mov 11 ecx) (rep movsb)
    (shl 8 ebx) (lea [rbx+0x9fd000] esi) (mov esi edi)
    (xor eax eax) (mov 256 ecx) (repne scasb) (mov 255 eax) (sub ecx eax)
    (mov eax ecx) (mov dword[0x9fc024] edi) (lea [rdi+rcx] eax) (cmp dword[0x9fc01c] eax)
    (mov @sl_failed r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (push rcx) (rep movsb) (pop rcx) (mov 32 eax)
    (mov @sl_entry r11d) (jmp r11)))

(fn sl_entry () (declare (naked) (link-name "sl_entry"))
  (asm
    (mov dword[0x9fc020] edi) (mov al byte[rdi+11]) (mov ecx dword[rdi+28])
    (mov dword[0x9fc02c] ebx) (mov bx word[rdi+26]) (add 32 dword[0x9fc020])
    (mov ecx eax) (add dword[0x9fc028] eax) (dec eax) (xor edx edx) (div dword[0x9fc028])
    (add eax dword[0x9fc02c]) (imul dword[0x9fc028] eax) (add eax dword[0x9fc024])
    (mov @sl_link r11d) (jmp r11)))

(fn sl_link () (declare (naked) (link-name "sl_link"))
  (asm
    (mov ebx edi) (shr 1 edi) (add ebx edi) (add 0xc00200 edi)
    (lea [rbx+1] eax) (mov 4095 edx) (cmp dword[0x9fc02c] eax) (cmove edx eax)
    (test 1 bl)
    (mov @sl_odd r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (and 0xf000 word[rdi])
    (mov @sl_packed r11d) (jmp r11)))

(fn sl_odd () (declare (naked) (link-name "sl_odd"))
  (asm
    (shl 4 eax) (and 15 word[rdi])
    (mov @sl_packed r11d) (jmp r11)))

(fn sl_packed () (declare (naked) (link-name "sl_packed"))
  (asm
    (or ax word[rdi]) (inc ebx) (cmp dword[0x9fc02c] ebx)
    (mov @sl_link r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov @sl_next r11d) (jmp r11)))

(fn sl_next () (declare (naked) (link-name "sl_next"))
  (asm
    (mov dword[0x9fc030] eax) (inc eax)
    (mov 3 edx) (test eax eax) (cmove edx eax)
    (mov -2 edx) (cmp 2 dword[0x9fc030]) (cmove edx eax)
    (mov eax dword[0x9fc030])
    (mov @sl_file r11d) (jmp r11)))

; add the second fat, stamp a new volume serial and publish b once.

(fn sl_publish () (declare (naked) (link-name "sl_publish"))
  (asm
    (movzx word[0xc00016] ecx) (shl 9 ecx) (mov 0xc00200 esi)
    (mov esi edi) (add ecx edi) (rep movsb)
    (mov @clock_refresh r11d) (call r11) (mov @clock_date_parts r11d) (call r11)
    (shl 8 ecx) (add edi ecx) (mov ecx r12d) (mov ebx r13d)
    (mov @clock_time_parts r11d) (call r11)
    (shl 8 edi) (add esi edi) (add r12d edi) (mov edi eax) (mov ax word[0xc00029])
    (shl 8 ebx) (add ecx ebx) (add r13d ebx) (mov bx word[0xc00027])
    (mov 0xc00000 esi) (mov 0x2000000 edi) (mov dword[0x9fc018] ecx)
    (shl 7 ecx) (rep movsd)
    (mov @volume_reload_secondary r11d) (call r11)
    (cmp 0 dword[0x9e5180]))
  (asm
    (mov @sl_failed r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[0x4ffffc] r11d) (mov rsp rbp) (and -16 rsp) (call r11) (mov rbp rsp)
    (test eax eax)
    (mov @sl_failed r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov @sl_complete esi) (mov @write r11d) (call r11) (mov @sl_removed esi)
    (mov @sl_message r11d) (jmp r11)))
