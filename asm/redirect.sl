; Copyright (c) 2026 David Lucius Severus

(static output_create_error (Str 32) (declare (used) (link-name "output_create_error")) "File creation error\r\n")
; create or truncate the output before the command opens its own files.
; save the initial offset so an empty result needs no second write.
(static output u32 (declare (section ".data") (mutable) (used) (link-name "output")))
(static output_file u32 (declare (section ".data") (mutable) (used) (link-name "output_file")))
(static output_entry (Array u8 32) (declare (section ".data") (mutable) (used) (link-name "output_entry")))

(fn open_target () (declare (naked) (link-name "open_target"))
  (asm
    (mov @stage_target esi)
    (mov @single_name r11d) (call r11)
    (test eax eax)
    (mov @redirect_create r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@parent_dir] eax) (mov eax dword[@output_parent])
    (mov @mft_sink_path edi) (mov @mft_measure r11d) (call r11) (mov ecx dword[@mft_output])
    (mov @output_entry edi)
    (mov @save_name r11d) (call r11)
    (mov @output_entry r15d) (mov r15d r10d) (mov @fat_stamp r11d) (call r11)
    (mov 0 dword[r15+28])
    (cmp 0 byte[@append_mode])
    (mov @save_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10))
  (asm
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @save_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 17 byte[r14+11])
    (mov @access_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @access_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r14d dword[@output_file])
    (mov dword[r14+28] eax) (mov eax dword[r15+28])
    (mov 0x800000 edi)
    (mov @read_file r11d) (call r11)
    (cmp 0x800000 edi) (mov @append_cursor r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 26 byte[rdi-1]) (mov @append_cursor r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (dec edi) (dec dword[r15+28]) (mov @append_cursor r11d) (jmp r11)))

(fn append_cursor () (declare (naked) (link-name "append_cursor"))
  (asm
    (mov edi dword[@output])
    (mov @interpret r11d) (jmp r11)))

(fn redirect_new () (declare (naked) (link-name "redirect_new"))
  (asm
    (mov 0x800000 dword[@output])
    (mov @interpret r11d) (jmp r11)))

(fn redirect_char () (declare (naked) (link-name "redirect_char"))
  (asm
    (cmp 0 byte[@discard_output])
    (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0xc00000 dword[@output])
    (mov @output_full r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[@output] r10d)
    (mov al byte[r10])
    (inc dword[@output])
    (ret)))

(fn output_full () (declare (naked) (link-name "output_full"))
  (asm (mov 0xc00001 dword[@output]) (ret)))

(static output_parent u32 (declare (section ".data") (mutable) (used) (link-name "output_parent")))

(fn finish_redirect () (declare (naked) (link-name "finish_redirect"))
  (asm
    (cmp 0 dword[@pipe_rest])
    (mov @next_stage r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[@discard_output])
    (mov @drop_output r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@output_file] eax) (mov @volume_owner r11d) (call r11)
    (mov dword[@output] eax) (sub 0x800000 eax)
    (mov 0 dword[@output])
    (cmp dword[@disk_size] eax)
    (mov @disk_full r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @output_entry r15d) (cmp dword[r15+28] eax)
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov eax dword[r15+28])
    (mov r15d esi) (mov @name edi) (mov 11 ecx) (rep movsb)
    (mov dword[@output_parent] eax) (mov eax dword[@parent_dir])
    (test eax eax)
    (mov @save_output r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chain_length r11d) (call r11)
    (cmp 1 eax)
    (mov @access_denied r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov @save_output r11d) (jmp r11)))

; only the initial create stores a zero length
(fn save_output () (declare (naked) (link-name "save_output"))
  (asm
    (mov 0x800000 ebp)
    (cmp 0 dword[r15+28]) (mov @output_flush r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @store_file r11d) (call r11)
    (cmp 1 eax) (mov @redirect_create r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r13d dword[@output_file])
    (mov @redirect_new r11d) (jmp r11)))

; append opens an existing file for update, including hidden and
; system entries. recheck the target before replacing its chain.
(fn output_flush () (declare (naked) (link-name "output_flush"))
  (asm
    (mov @lookup r11d) (call r11)
    (test eax eax) (mov @access_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp dword[@output_file] r14d) (mov @access_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (test 17 byte[r14+11]) (mov @access_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov byte[r14+11] al) (mov al byte[r15+11])
    (mov dword[r15+28] eax) (mov @cluster_count r11d) (call r11)
    (mov eax r12d) (mov @replace_file r11d) (call r11)
    (test eax eax) (mov @disk_full r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @access_denied r11d) (lea [rip+7] r10) (cmovl r11d r10d) (jmp r10)
    (mov byte[r15+11] al) (or al byte[r13+11]) (mov @prompt r11d) (jmp r11)))

(fn redirect_create () (declare (naked) (link-name "redirect_create"))
  (asm
    (mov @output_create_error esi) (mov @message r11d) (jmp r11)))
