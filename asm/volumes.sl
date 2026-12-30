; Copyright (c) 2026 David Lucius Severus

; keep each validated fat geometry in a separate row. select by physical
; volume on path traversal and by entry address on a saved file handle.
(static volume_base u32 (declare (section ".data") (mutable) (used) (link-name "volume_base")))
(static volume_id u32 (declare (section ".data") (mutable) (used) (link-name "volume_id")))
(static physical_count u32 (declare (section ".data") (mutable) (used) (link-name "physical_count")))
(static joined u32 (declare (section ".data") (mutable) (used) (link-name "joined")))
(static join_host u32 (declare (section ".data") (mutable) (used) (link-name "join_host")))
(static join_point u32 (declare (section ".data") (mutable) (used) (link-name "join_point")))
(static join_parent u32 (declare (section ".data") (mutable) (used) (link-name "join_parent")))
(static join_length u32 (declare (section ".data") (mutable) (used) (link-name "join_length")))

(fn volume_ready () (declare (naked) (link-name "volume_ready"))
  (asm
    (mov dword[@volume_id] eax) (mov dword[@physical_count] edx)
    (cmp eax edx) (cmovb eax edx) (mov edx dword[@physical_count])
    (mov @volume_slot r11d) (call r11) (shl 6 eax) (add 0x9e5100 eax)
    (mov dword[@volume_base] edx) (mov edx dword[rax+0])
    (mov dword[@sector_width] edx) (mov edx dword[rax+4])
    (mov dword[@sector_total] edx) (mov edx dword[rax+8])
    (mov dword[@disk_size] edx) (mov edx dword[rax+12])
    (mov dword[@fat_table] edx) (mov edx dword[rax+16])
    (mov dword[@fat_stride] edx) (mov edx dword[rax+20])
    (mov dword[@root_dir] edx) (mov edx dword[rax+24])
    (mov dword[@root_end] edx) (mov edx dword[rax+28])
    (mov dword[@data_area] edx) (mov edx dword[rax+32])
    (mov dword[@unit] edx) (mov edx dword[rax+36])
    (mov dword[@fat_limit] edx) (mov edx dword[rax+40])
    (mov dword[@end_link] edx) (mov edx dword[rax+44]))
  (asm
    (cmp 1 dword[@volume_id])
    (mov @volume_boot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @volume_reload_secondary r11d) (jmp r11)))

; a raw replacement invalidates directory clusters, subst and join.
(fn volume_forget_paths () (declare (naked) (link-name "volume_forget_paths"))
  (asm
    (mov @smart_clear r11d) (call r11)
    (xor eax eax) (mov 0x9e0000 edi) (mov 3456 ecx) (rep stosd)
    (mov al byte[@default_drive]) (mov eax dword[@fast_used])
    (mov eax dword[@joined]) (mov eax dword[@join_point]) (mov eax dword[@join_host])
    (mov 1 eax) (mov @volume_select r11d) (jmp r11)))

; preserve r15 across a remount. a failed bpb or fat check leaves a active.
(fn volume_forget_secondary () (declare (naked) (link-name "volume_forget_secondary"))
  (asm
    (mov @volume_forget_paths r11d) (call r11)
    (mov 0 dword[0x9e5180])
    (mov dword[@physical_count] eax) (mov 1 edx) (cmp 2 eax) (cmove edx eax)
    (mov eax dword[@physical_count]) (ret)))

(fn volume_reload_secondary () (declare (naked) (link-name "volume_reload_secondary"))
  (asm
    (mov @volume_forget_secondary r11d) (call r11)
    (mov rsp rbp) (and -16 rsp) (mov dword[0x4ffff8] r11d) (call r11) (mov rbp rsp)
    (test eax eax)
    (mov @volume_boot r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 9 eax) (mov eax dword[@disk_size])
    (mov 2 dword[@volume_id]) (mov 0x2000000 dword[@volume_base])
    (mov @mount_volume r11d) (jmp r11)))

(fn volume_boot () (declare (naked) (link-name "volume_boot"))
  (asm
    (mov 1 eax) (mov @volume_select r11d) (jmp r11)))

; selectors change only eax, r10 and r11.
; WARNING: b can be absent while c or d is mounted. check the cached
; base for the second floppy before using its volume row.
(fn volume_valid () (declare (naked) (link-name "volume_valid"))
  (asm
    (mov eax r10d) (dec r10d) (cmp dword[@physical_count] r10d)
    (mov @volume_unmounted r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (push rax) (mov @volume_slot r11d) (call r11)
    (dec eax) (cmp 4 eax)
    (mov @volume_missing r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (shl 6 eax) (cmp 0 dword[rax+0x9e5140]) (pop rax) (ret)))

(fn volume_missing () (declare (naked) (link-name "volume_missing"))
  (asm (pop rax) (xor r10d r10d) (ret)))

(fn volume_unmounted () (declare (naked) (link-name "volume_unmounted"))
  (asm (xor r10d r10d) (ret)))

(fn volume_of_entry () (declare (naked) (link-name "volume_of_entry"))
  (asm
    (mov eax r10d) (shr 24 eax) (mov 4 r11d)
    (cmp 0x3400000 r10d) (cmovae r11d eax)
    (cmp 3 eax) (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx byte[rax+0x9e53e0] eax) (ret)))

(fn volume_owner () (declare (naked) (link-name "volume_owner"))
  (asm
    (mov @volume_of_entry r11d) (call r11)
    (mov @volume_select r11d) (jmp r11)))

(fn volume_select () (declare (naked) (link-name "volume_select"))
  (asm
    (mov @volume_valid r11d) (call r11)
    (mov 1 r10d) (cmove r10d eax) (cmp dword[@volume_id] eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 dword[@fast_used])
    (mov eax dword[@volume_id]) (mov @volume_slot r11d) (call r11) (shl 6 eax) (add 0x9e5100 eax))
  (asm
    (mov dword[rax+0] r10d) (mov r10d dword[@volume_base])
    (mov dword[rax+4] r10d) (mov r10d dword[@sector_width])
    (mov dword[rax+8] r10d) (mov r10d dword[@sector_total])
    (mov dword[rax+12] r10d) (mov r10d dword[@disk_size])
    (mov dword[rax+16] r10d) (mov r10d dword[@fat_table])
    (mov dword[rax+20] r10d) (mov r10d dword[@fat_stride])
    (mov dword[rax+24] r10d) (mov r10d dword[@root_dir])
    (mov dword[rax+28] r10d) (mov r10d dword[@root_end])
    (mov dword[rax+32] r10d) (mov r10d dword[@data_area])
    (mov dword[rax+36] r10d) (mov r10d dword[@unit])
    (mov dword[rax+40] r10d) (mov r10d dword[@fat_limit])
    (mov dword[rax+44] r10d) (mov r10d dword[@end_link])
    (ret)))

; input is the address of the cluster field, at row+4 or row+8.
(fn volume_path () (declare (naked) (link-name "volume_path"))
  (asm
    (push rax) (mov eax r10d) (and 12 r10d) (shr 2 r10d)
    (and -512 eax) (movzx byte[rax+r10] r10d)
    (sub 0x9e0000 eax) (shr 9 eax)
    (test r10d r10d) (cmovne r10d eax)
    (mov @volume_select r11d) (call r11) (pop rax) (ret)))

(fn volume_drive () (declare (naked) (link-name "volume_drive"))
  (asm
    (mov @drive_row r11d) (call r11) (add 4 eax)
    (mov @volume_path r11d) (jmp r11)))
