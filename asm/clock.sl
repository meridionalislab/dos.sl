; Copyright (c) 2026 David Lucius Severus

; the rtc is read only. a signed offset in hundredths of a second
; belongs to this boot and is shared by command and dos programs.
(static clock_offset i64 (declare (section ".data") (mutable) (used) (link-name "clock_offset")))
(static clock_days u32 (declare (section ".data") (mutable) (used) (link-name "clock_days")))
(static clock_ticks u32 (declare (section ".data") (mutable) (used) (link-name "clock_ticks")))
(static clock_months (Array u8 12) (declare (used) (link-name "clock_months"))
  (arr (31 28 31 30 31 30 31 31 30 31 30 31)))

; the supported interval includes the leap year 2000 and ends before 2100.
; ebx is the year, ecx the one based month. preserve the other fields.
(fn clock_month_days () (declare (naked) (link-name "clock_month_days"))
  (asm
    (mov @clock_months eax) (movzx byte[rax+rcx-1] eax)
    (cmp 2 ecx)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 3 ebx)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc eax) (ret)))

; days before january 1 of ebx, measured from tuesday, january 1, 1980.
(fn clock_year_base () (declare (naked) (link-name "clock_year_base"))
  (asm
    (lea [rbx-1980] eax) (lea [rax+3] edx) (shr 2 edx)
    (imul 365 eax eax) (add edx eax) (ret)))

; convert ebx, ecx and edi to a day index. reject invalid fields before use.
(fn clock_day_index () (declare (naked) (link-name "clock_day_index"))
  (asm
    (lea [rbx-1980] eax) (cmp 119 eax)
    (mov @clock_no_day r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rcx-1] eax) (cmp 11 eax)
    (mov @clock_no_day r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @clock_month_days r11d) (call r11)
    (dec edi) (cmp eax edi)
    (mov @clock_no_day r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @clock_year_base r11d) (call r11) (add eax edi)
    (mov @clock_add_month r11d) (jmp r11)))

(fn clock_no_day () (declare (naked) (link-name "clock_no_day"))
  (asm (mov -1 eax) (ret)))

(fn clock_add_month () (declare (naked) (link-name "clock_add_month"))
  (asm
    (mov edi eax) (dec ecx)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @clock_month_days r11d) (call r11) (add eax edi)
    (mov @clock_add_month r11d) (jmp r11)))

; four years occupy 1461 days with the extra day in the first year.
; the quotient below changes at days 366, 731, 1096 and 1461.
(fn clock_date_parts () (declare (naked) (link-name "clock_date_parts"))
  (asm
    (mov dword[@clock_days] edi) (mov edi eax) (shl 2 eax)
    (xor edx edx) (mov 1461 ecx) (div ecx) (lea [rax+1980] ebx)
    (mov @clock_year_base r11d) (call r11)
    (sub eax edi) (mov 1 ecx)
    (mov @clock_find_month r11d) (jmp r11)))

(fn clock_find_month () (declare (naked) (link-name "clock_find_month"))
  (asm
    (mov @clock_month_days r11d) (call r11)
    (cmp eax edi)
    (mov @clock_weekday r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (sub eax edi) (inc ecx)
    (mov @clock_find_month r11d) (jmp r11)))

(fn clock_weekday () (declare (naked) (link-name "clock_weekday"))
  (asm
    (inc edi) (mov dword[@clock_days] eax) (add 2 eax)
    (xor edx edx) (mov 7 r8d) (div r8d) (ret)))

; decode packed decimal only when cmos register b requests it.
(fn clock_rtc () (declare (naked) (link-name "clock_rtc"))
  (asm
    (out al 0x70) (in 0x71 al) (movzx al eax)
    (test 4 r8d)
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax edx) (and 15 eax) (shr 4 edx) (imul 10 edx edx) (add edx eax) (ret)))

(fn clock_expand_year () (declare (naked) (link-name "clock_expand_year"))
  (asm
    (cmp 100 eax)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lea [rax+1900] edx) (add 2000 eax) (cmp 2080 eax) (cmovae edx eax) (ret)))

; check for an rtc update on both sides of the snapshot. a second
; rollover invalidates the calendar fields as well as the time.
(fn clock_refresh () (declare (naked) (link-name "clock_refresh"))
  (asm
    (mov 10 al) (out al 0x70) (in 0x71 al) (test 128 al)
    (mov @clock_refresh r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 11 al) (out al 0x70) (in 0x71 al) (movzx al r8d)
    (mov 0 al) (mov @clock_rtc r11d) (call r11) (mov eax r9d)
    (mov 2 al) (mov @clock_rtc r11d) (call r11) (imul 60 eax ebp) (add r9d ebp)
    (mov 4 al) (mov @clock_rtc r11d) (call r11) (imul 3600 eax eax) (add eax ebp)
    (imul 100 ebp ebp))
  (asm
    (mov 9 al) (mov @clock_rtc r11d) (call r11)
    (mov @clock_expand_year r11d) (call r11) (mov eax ebx)
    (mov 8 al) (mov @clock_rtc r11d) (call r11) (mov eax ecx)
    (mov 7 al) (mov @clock_rtc r11d) (call r11) (mov eax edi)
    (mov 0 al) (mov @clock_rtc r11d) (call r11) (cmp r9d eax)
    (mov @clock_refresh r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 10 al) (out al 0x70) (in 0x71 al) (test 128 al)
    (mov @clock_refresh r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @clock_day_index r11d) (call r11)
    (test eax eax)
    (mov @clock_refresh r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (imul 8640000 rax rax) (add rbp rax) (add qword[@clock_offset] rax)
    (xor edx edx) (mov 8640000 ecx) (div rcx)
    (mov eax dword[@clock_days]) (mov edx dword[@clock_ticks]) (ret)))

; use ebx, ecx, edi and esi for hours, minutes, seconds and hundredths.
(fn clock_time_parts () (declare (naked) (link-name "clock_time_parts"))
  (asm
    (mov dword[@clock_ticks] eax)
    (mov 100 ecx) (xor edx edx) (div ecx) (mov edx esi)
    (mov 60 ecx) (xor edx edx) (div ecx) (mov edx edi)
    (xor edx edx) (div ecx) (mov edx ecx) (mov eax ebx) (ret)))

(fn clock_set_date () (declare (naked) (link-name "clock_set_date"))
  (asm
    (mov @clock_day_index r11d) (call r11) (test eax eax)
    (mov @clock_invalid r11d) (lea [rip+7] r10) (cmovs r11d r10d) (jmp r10)
    (mov dword[@clock_days] edx) (sub rdx rax)
    (imul 8640000 rax rax) (add rax qword[@clock_offset])
    (xor eax eax) (ret)))

(fn clock_set_time () (declare (naked) (link-name "clock_set_time"))
  (asm
    (cmp 23 ebx)
    (mov @clock_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 59 ecx)
    (mov @clock_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 59 edi)
    (mov @clock_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (cmp 99 esi)
    (mov @clock_invalid r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 60 ebx eax) (add ecx eax)
    (imul 60 eax eax) (add edi eax)
    (imul 100 eax eax) (add esi eax)
    (mov dword[@clock_ticks] edx) (sub rdx rax) (add rax qword[@clock_offset])
    (xor eax eax) (ret)))

(fn clock_invalid () (declare (naked) (link-name "clock_invalid"))
  (asm (mov 255 eax) (ret)))

; int 21h functions 2ah through 2dh leave carry and ah untouched.
(fn clock_service () (declare (naked) (link-name "clock_service"))
  (asm
    (mov @clock_refresh r11d) (call r11)
    (mov byte[r15+1] al) (cmp 0x2a al)
    (mov @clock_get_date r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x2c al)
    (mov @clock_get_time r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx byte[r15+4] edi) (movzx byte[r15+5] ecx)
    (movzx word[r15+2] ebx) (cmp 0x2b al)
    (mov @clock_change_date r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov edi esi) (mov ecx edi) (movzx bl ecx) (shr 8 ebx)
    (mov @clock_set_time r11d) (call r11)
    (mov @clock_result r11d) (jmp r11)))

(fn clock_change_date () (declare (naked) (link-name "clock_change_date"))
  (asm
    (mov @clock_set_date r11d) (call r11)
    (mov @clock_result r11d) (jmp r11)))

(fn clock_get_date () (declare (naked) (link-name "clock_get_date"))
  (asm
    (mov @clock_date_parts r11d) (call r11)
    (mov bx word[r15+2]) (mov cl byte[r15+5]) (mov dil byte[r15+4])
    (mov dl al) (mov @clock_result r11d) (jmp r11)))

(fn clock_get_time () (declare (naked) (link-name "clock_get_time"))
  (asm
    (mov @clock_time_parts r11d) (call r11)
    (mov bl byte[r15+3]) (mov cl byte[r15+2])
    (mov dil byte[r15+5]) (mov sil byte[r15+4])
    (mov @fetch r11d) (jmp r11)))

(fn clock_result () (declare (naked) (link-name "clock_result"))
  (asm
    (mov al byte[r15])
    (mov @fetch r11d) (jmp r11)))

; date and time share the register conventions and validation above.
(static clock_kind u8 (declare (section ".data") (mutable) (used) (link-name "clock_kind")))
(static clock_reply (Array u8 33) (declare (section ".data") (mutable) (used) (link-name "clock_reply")))
(static clock_names (Str 24) (declare (used) (link-name "clock_names")) "SunMonTueWedThuFriSat")
(static clock_now_date (Str 24) (declare (used) (link-name "clock_now_date")) "Current date is ")
(static clock_now_time (Str 24) (declare (used) (link-name "clock_now_time")) "Current time is ")
(static clock_new_date (Str 32) (declare (used) (link-name "clock_new_date")) "Enter new date (mm-dd-yy): ")
(static clock_new_time (Str 24) (declare (used) (link-name "clock_new_time")) "Enter new time: ")
(static clock_bad_date (Str 24) (declare (used) (link-name "clock_bad_date")) "Invalid date\r\n")
(static clock_bad_time (Str 24) (declare (used) (link-name "clock_bad_time")) "Invalid time\r\n")

(fn date_command () (declare (naked) (link-name "date_command"))
  (asm
    (mov 1 byte[@clock_kind])
    (cmp 0 byte[rsi])
    (mov @clock_parse r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @clock_now_date esi) (mov @write r11d) (call r11)
    (mov @show_date r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @clock_request r11d) (jmp r11)))

(fn show_date () (declare (naked) (link-name "show_date"))
  (asm
    (mov @clock_refresh r11d) (call r11)
    (mov @clock_date_parts r11d) (call r11)
    (mov @clock_names esi) (lea [rdx+rdx*2] edx) (add edx esi)
    (lodsb) (mov @putc r11d) (call r11)
    (lodsb) (mov @putc r11d) (call r11)
    (lodsb) (mov @putc r11d) (call r11)
    (mov 32 al) (mov @putc r11d) (call r11))
  (asm
    (mov 48 r9d) (mov ecx eax) (mov @clock_pair r11d) (call r11)
    (mov 45 al) (mov @putc r11d) (call r11)
    (mov edi eax) (mov @clock_pair r11d) (call r11)
    (mov 45 al) (mov @putc r11d) (call r11)
    (mov ebx eax) (xor edx edx) (mov 100 ecx) (div ecx)
    (mov edx eax) (mov @clock_pair r11d) (call r11)
    (ret)))

(fn time_command () (declare (naked) (link-name "time_command"))
  (asm
    (mov 0 byte[@clock_kind])
    (cmp 0 byte[rsi])
    (mov @clock_parse r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @clock_now_time esi) (mov @write r11d) (call r11)
    (mov @show_time r11d) (call r11)
    (mov @newline r11d) (call r11)
    (mov @clock_request r11d) (jmp r11)))

(fn show_time () (declare (naked) (link-name "show_time"))
  (asm
    (mov @clock_refresh r11d) (call r11)
    (mov @clock_time_parts r11d) (call r11)
    (lea [rbx+11] eax) (xor edx edx) (mov 12 r8d) (div r8d)
    (lea [rdx+1] eax) (mov 32 r9d) (mov @clock_pair r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (mov 48 r9d) (mov ecx eax) (mov @clock_pair r11d) (call r11)
    (mov 58 al) (mov @putc r11d) (call r11)
    (mov edi eax) (mov @clock_pair r11d) (call r11)
    (mov 46 al) (mov @putc r11d) (call r11)
    (mov esi eax) (mov @clock_pair r11d) (call r11)
    (mov 97 eax) (mov 112 edx) (cmp 12 ebx) (cmovae edx eax)
    (mov @putc r11d) (call r11)
    (ret)))

; print a two digit field with the padding character in r9d.
(fn clock_pair () (declare (naked) (link-name "clock_pair"))
  (asm
    (xor edx edx) (mov 10 r8d) (div r8d) (add 48 eax)
    (cmp 48 eax) (cmove r9d eax) (mov @putc r11d) (call r11)
    (lea [rdx+48] eax) (mov @putc r11d) (jmp r11)))

; read one unsigned field. use 10000 for a missing or oversized field
; so neither a long string of digits nor a missing zero can wrap to zero.
(fn clock_number () (declare (naked) (link-name "clock_number"))
  (asm
    (mov esi r8d) (xor eax eax)
    (mov @clock_digit r11d) (jmp r11)))

(fn clock_digit () (declare (naked) (link-name "clock_digit"))
  (asm
    (movzx byte[rsi] edx) (sub 48 edx) (cmp 9 edx)
    (mov @clock_field_end r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (inc esi) (imul 10 eax eax) (add edx eax)
    (mov 10000 edx) (cmp edx eax) (cmova edx eax)
    (mov @clock_digit r11d) (jmp r11)))

(fn clock_field_end () (declare (naked) (link-name "clock_field_end"))
  (asm
    (mov 10000 edx) (cmp r8d esi) (cmove edx eax) (ret)))

(fn clock_parse () (declare (naked) (link-name "clock_parse"))
  (asm
    (mov @clock_refresh r11d) (call r11)
    (mov @clock_number r11d) (call r11)
    (cmp 0 byte[@clock_kind])
    (mov @clock_hour r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax ecx) (movzx byte[rsi] r9d)
    (cmp 45 r9d)
    (mov @clock_day r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 47 r9d)
    (mov @clock_day r11d) (mov @clock_retry r10d) (cmove r11d r10d) (jmp r10)))

(fn clock_day () (declare (naked) (link-name "clock_day"))
  (asm
    (inc esi) (mov @clock_number r11d) (call r11) (mov eax edi)
    (cmp r9b byte[rsi])
    (mov @clock_retry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @clock_number r11d) (call r11)
    (mov @clock_expand_year r11d) (call r11) (mov eax ebx)
    (mov @skip_spaces r11d) (call r11) (cmp 0 byte[rsi])
    (mov @clock_retry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @clock_set_date r11d) (call r11)
    (mov @clock_check r11d) (jmp r11)))

(fn clock_hour () (declare (naked) (link-name "clock_hour"))
  (asm
    (mov eax ebx) (cmp 58 byte[rsi])
    (mov @clock_retry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @clock_number r11d) (call r11) (mov eax ecx)
    (xor edi edi) (xor ebp ebp)
    (cmp 58 byte[rsi])
    (mov @clock_fraction r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @clock_number r11d) (call r11) (mov eax edi)
    (mov @clock_fraction r11d) (jmp r11)))

(fn clock_fraction () (declare (naked) (link-name "clock_fraction"))
  (asm
    (cmp 46 byte[rsi])
    (mov @clock_suffix r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc esi) (mov @clock_number r11d) (call r11)
    (mov esi edx) (sub r8d edx) (dec edx) (cmp 1 edx)
    (mov @clock_retry r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (imul 10 eax ebp) (test edx edx) (cmovne eax ebp)
    (mov @clock_suffix r11d) (jmp r11)))

; in twelve hour notation, 12a starts the day and 12p starts the afternoon.
(fn clock_suffix () (declare (naked) (link-name "clock_suffix"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (lodsb) (test al al)
    (mov @clock_accept_time r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rbx-1] edx) (cmp 11 edx)
    (mov @clock_retry r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (xor edx edx) (cmp 12 ebx) (cmove edx ebx)
    (or 32 al) (cmp 97 al)
    (mov @clock_suffix_end r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 112 al)
    (mov @clock_retry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 12 ebx)
    (mov @clock_suffix_end r11d) (jmp r11)))

(fn clock_suffix_end () (declare (naked) (link-name "clock_suffix_end"))
  (asm
    (mov @skip_spaces r11d) (call r11)
    (cmp 0 byte[rsi])
    (mov @clock_retry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @clock_accept_time r11d) (jmp r11)))

(fn clock_accept_time () (declare (naked) (link-name "clock_accept_time"))
  (asm
    (mov ebp esi) (mov @clock_set_time r11d) (call r11)
    (mov @clock_check r11d) (jmp r11)))

(fn clock_check () (declare (naked) (link-name "clock_check"))
  (asm
    (test eax eax)
    (mov @prompt r11d) (mov @clock_retry r10d) (cmove r11d r10d) (jmp r10)))

(fn clock_retry () (declare (naked) (link-name "clock_retry"))
  (asm
    (mov @clock_bad_time esi) (mov @clock_bad_date edx)
    (cmp 0 byte[@clock_kind]) (cmovne edx esi)
    (mov @write r11d) (call r11)
    (mov @clock_request r11d) (jmp r11)))

; read a bounded console reply even when command output is redirected.
(fn clock_request () (declare (naked) (link-name "clock_request"))
  (asm
    (mov @clock_new_time esi) (mov @clock_new_date edx)
    (cmp 0 byte[@clock_kind]) (cmovne edx esi)
    (mov @write r11d) (call r11)
    (mov 9 byte[@filter_wait]) (mov @clock_reply edi)
    (mov @poll r11d) (jmp r11)))

(fn clock_key () (declare (naked) (link-name "clock_key"))
  (asm
    (cmp 3 al)
    (mov @clock_cancel r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 13 al)
    (mov @clock_enter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 al)
    (mov @clock_enter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 27 al)
    (mov @clock_reset r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 8 al)
    (mov @clock_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 127 al)
    (mov @clock_erase r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 32 al)
    (mov @poll r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10))
  (asm
    (mov edi ecx) (sub @clock_reply ecx) (cmp 32 ecx)
    (mov @clock_bell r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (stosb) (mov @putc r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn clock_bell () (declare (naked) (link-name "clock_bell"))
  (asm
    (mov 7 al) (mov @putc r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn clock_erase () (declare (naked) (link-name "clock_erase"))
  (asm
    (cmp @clock_reply edi)
    (mov @poll r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec edi) (mov @erase_key esi) (mov @write r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn clock_reset () (declare (naked) (link-name "clock_reset"))
  (asm
    (mov @clock_reply edi) (mov @newline r11d) (call r11)
    (mov @poll r11d) (jmp r11)))

(fn clock_cancel () (declare (naked) (link-name "clock_cancel"))
  (asm
    (mov @clock_reply edi)
    (mov @clock_enter r11d) (jmp r11)))

(fn clock_enter () (declare (naked) (link-name "clock_enter"))
  (asm
    (mov 0 byte[@filter_wait]) (mov 0 byte[rdi])
    (mov @newline r11d) (call r11)
    (mov @clock_reply esi) (cmp esi edi)
    (mov @prompt r11d) (mov @clock_parse r10d) (cmove r11d r10d) (jmp r10)))

; stamp the entry in r10 with the date and time from one clock sample.
; preserve the caller's file and transfer registers across the rtc read.
(fn fat_stamp () (declare (naked) (link-name "fat_stamp"))
  (asm
    (push rax) (push rbx) (push rcx) (push rdx) (push rbp)
    (push rsi) (push rdi) (push r8) (push r9) (push r10)
    (mov @clock_refresh r11d) (call r11)
    (mov @clock_date_parts r11d) (call r11)
    (sub 1980 ebx) (shl 9 ebx) (shl 5 ecx) (or ecx ebx) (or edi ebx)
    (push rbx)
    (mov @clock_time_parts r11d) (call r11)
    (shl 11 ebx) (shl 5 ecx) (shr 1 edi) (or ecx ebx) (or edi ebx)
    (pop rax) (pop r10) (mov bx word[r10+22]) (mov ax word[r10+24])
    (pop r9) (pop r8) (pop rdi) (pop rsi)
    (pop rbp) (pop rdx) (pop rcx) (pop rbx) (pop rax) (ret)))
