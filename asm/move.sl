; Copyright (c) 2026 David Lucius Severus

; dos/file and dos/rename. ah=56h takes a destination in es:di and
; a source in ds:dx. retain the logical spelling for the fat walk.
(static move_name (Array u8 160) (declare (section ".data") (mutable) (used) (link-name "move_name")))
(static move_id u8 (declare (section ".data") (mutable) (used) (link-name "move_id")))
(static move_close u8 (declare (used) (link-name "move_close")) 2)

(fn service_rename () (declare (naked) (link-name "service_rename"))
  (asm
    (movzx word[r15+20] esi) (shl 4 esi)
    (movzx word[r15+14] eax) (add eax esi) (and 0xfffff esi)
    (add 0x600000 esi) (mov 0x700000 eax) (sub esi eax)
    (mov @checked_path r11d) (call r11) (test eax eax) (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @move_path r11d) (call r11) (test eax eax) (mov @bad_path r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov al byte[@move_id]) (mov @dir_path esi) (mov @move_name edi) (mov 128 ecx) (rep movsb)
    (mov @guest_path r11d) (call r11) (test eax eax) (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @move_path r11d) (call r11) (test eax eax) (mov @bad_path r11d) (lea [rip+7] r10) (cmovle r11d r10d) (jmp r10)
    (mov eax ebx) (movzx byte[@dir_path] eax) (sub 64 eax) (mov @drive_text r11d) (call r11)
    (mov @dir_path edi) (add 2 edi) (mov @move_cwd r11d) (jmp r11)))

; mode eight uses the same canonical spelling and alias resolution
; as truename. leave the guest buffers untouched on both paths.
(fn move_path () (declare (naked) (link-name "move_path"))
  (asm
    (mov @fold_path r11d) (call r11) (mov @dir_raw esi) (push r15) (mov 8 r15d)
    (cmp 0x5c5c word[rsi]) (mov @full_path_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 byte[rsi+1]) (mov @dir_qualify r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 0 byte[rsi+2]) (mov @full_path_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov byte[rsi] al) (mov @drive_letter r11d) (call r11) (mov @full_path_error r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_qualify r11d) (jmp r11)))

(fn move_ready () (declare (naked) (link-name "move_ready"))
  (asm
    (pop r15) (mov @dir_path esi) (mov 128 ecx) (mov @move_scan r11d) (jmp r11)))

(fn move_scan () (declare (naked) (link-name "move_scan"))
  (asm
    (lodsb) (cmp 63 al) (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al) (mov @move_letter r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (dec ecx) (mov @move_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @bad_path r11d) (jmp r11)))

(fn move_letter () (declare (naked) (link-name "move_letter"))
  (asm
    (movzx byte[@dir_full] eax) (ret)))

(fn move_cwd () (declare (naked) (link-name "move_cwd"))
  (asm
    (lodsb) (cmp byte[rdi] al) (mov @move_source r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (inc edi) (test al al) (mov @move_cwd r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @move_current r11d) (jmp r11)))

(fn move_current () (declare (naked) (link-name "move_current"))
  (asm
    (mov -16 eax) (ret)))

(fn move_other_disk () (declare (naked) (link-name "move_other_disk"))
  (asm
    (mov -17 eax) (ret)))

(fn move_source () (declare (naked) (link-name "move_source"))
  (asm
    (cmp byte[@move_id] bl) (mov @move_other_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @dir_path esi) (cmp 0 byte[rsi+3]) (mov @unknown_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @move_key r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11) (test eax eax) (mov @unknown_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov dword[@parent_dir] eax) (mov eax dword[@source_dir])
    (test 16 byte[r14+11]) (mov @move_folder r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11) (test eax eax) (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[@share_limit]) (mov @move_target r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 byte[@share_quiet]) (mov @move_target r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov 0 byte[@open_flags]) (mov @share_open r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (push r14) (mov @move_close r15d) (mov r14d r8d) (xor r9d r9d)
    (mov @mft_release_group r11d) (call r11) (pop r14) (mov @move_target r11d) (jmp r11)))

(fn move_folder () (declare (naked) (link-name "move_folder"))
  (asm
    (mov @check_child r11d) (call r11) (test eax eax) (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (movzx word[r14+26] r12d) (mov @drive_busy r11d) (call r11) (mov @move_current r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @move_target r11d) (jmp r11)))

; a root destination keeps the leaf of the source.
(fn move_target () (declare (naked) (link-name "move_target"))
  (asm
    (mov r14d r15d) (mov @move_name edi)
    (cmp 0 byte[rdi+3]) (mov @move_entry r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add 3 edi) (mov @dir_path esi) (mov @move_leaf r11d) (call r11) (mov @move_keep r11d) (jmp r11)))

(fn move_keep () (declare (naked) (link-name "move_keep"))
  (asm
    (lodsb) (stosb) (test al al) (mov @move_keep r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @move_entry r11d) (jmp r11)))

(fn move_key () (declare (naked) (link-name "move_key"))
  (asm
    (push rsi) (mov @single_name r11d) (call r11) (pop rsi) (test eax eax) (mov @bad_path r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @move_leaf r11d) (call r11) (mov @shell_device r11d) (call r11) (test eax eax) (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fail r11d) (jmp r11)))

(fn move_leaf () (declare (naked) (link-name "move_leaf"))
  (asm
    (mov esi edx) (mov @move_part r11d) (jmp r11)))

(fn move_part () (declare (naked) (link-name "move_part"))
  (asm
    (lodsb) (cmp 92 al) (cmove esi edx) (test al al) (mov @move_part r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov edx esi) (ret)))

(fn move_entry () (declare (naked) (link-name "move_entry"))
  (asm
    (mov @move_name esi) (mov @move_key r11d) (call r11) (test eax eax) (mov @return r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r15d eax) (mov @volume_of_entry r11d) (call r11) (cmp dword[@volume_id] eax) (mov @move_other_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @fat_mirrors r11d) (call r11) (test eax eax) (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @lookup r11d) (call r11) (test eax eax) (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov dword[@source_dir] eax) (cmp dword[@parent_dir] eax) (mov @rename_here r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[r15+11]) (mov @service_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (xor r12d r12d) (mov @reserve_slot r11d) (call r11) (test eax eax) (mov @service_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r15d esi) (mov r13d edi) (mov 32 ecx) (rep movsb)
    (mov 229 byte[r15]) (mov @descriptors edi) (mov 255 ecx) (mov @move_rebind r11d) (jmp r11)))

; without share an open handle follows the moved entry.
(fn move_rebind () (declare (naked) (link-name "move_rebind"))
  (asm
    (mov dword[rdi] eax) (cmp r15d eax) (cmove r13d eax) (mov eax dword[rdi])
    (add 16 edi) (dec ecx) (mov @move_rebind r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r13d r15d) (mov @rename_here r11d) (jmp r11)))

(fn rename_here () (declare (naked) (link-name "rename_here"))
  (asm
    (mov r15d edi) (mov @save_name r11d) (call r11) (mov 0x12 eax) (ret)))
