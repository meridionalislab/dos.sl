; Copyright (c) 2026 David Lucius Severus

; validate each extent against the module before reading the tables
; the allocation limit excludes reserved link values
(static disk_error (Str 32) (declare (used) (link-name "disk_error")) "Invalid media type\r\n")
(static sector_width u32 (declare (section ".data") (mutable) (used) (link-name "sector_width")))
(static sector_total u32 (declare (section ".data") (mutable) (used) (link-name "sector_total")))
(static disk_size u32 (declare (section ".data") (mutable) (used) (link-name "disk_size")))
(static fat_table u32 (declare (section ".data") (mutable) (used) (link-name "fat_table")))
(static fat_stride u32 (declare (section ".data") (mutable) (used) (link-name "fat_stride")))
(static root_dir u32 (declare (section ".data") (mutable) (used) (link-name "root_dir")))
(static root_end u32 (declare (section ".data") (mutable) (used) (link-name "root_end")))
(static data_area u32 (declare (section ".data") (mutable) (used) (link-name "data_area")))
(static unit u32 (declare (section ".data") (mutable) (used) (link-name "unit")))
(static fat_limit u32 (declare (section ".data") (mutable) (used) (link-name "fat_limit")))
(static end_link u32 (declare (section ".data") (mutable) (used) (link-name "end_link")))

(fn mount () (declare (naked) (link-name "mount"))
  (asm
    (mov 1 dword[@volume_id]) (mov 0x1000000 dword[@volume_base])
    (mov @mount_volume r11d) (call r11)
    (mov @autoexec r11d) (jmp r11)))

(fn mount_volume () (declare (naked) (link-name "mount_volume"))
  (asm
    (mov dword[@volume_base] esi)
    (mov dword[@disk_size] edi) (cmp 512 edi)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 0x400000 edi)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi+11] ebx)
    (mov 512 eax) (mov 128 edx) (cmp 0x3000000 esi) (cmovae edx eax)
    (cmp eax ebx)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 4096 ebx)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rbx-1] eax) (test eax ebx)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (movzx byte[rsi+13] eax) (test eax eax)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (lea [rax-1] edx) (test eax edx)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (imul ebx eax) (mov eax dword[@unit])
    (movzx word[rsi+19] eax) (test eax eax)
    (mov dword[rsi+32] edx) (cmove edx eax)
    (mov eax dword[@sector_total]) (mov ebx dword[@sector_width])
    (mul ebx) (test edx edx))
  (asm
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp edi eax)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (lea [rsi+rax] edi)
    (movzx word[rsi+14] eax) (test eax eax)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (imul ebx eax) (add esi eax) (mov eax dword[@fat_table])
    (movzx byte[rsi+16] ecx) (lea [rcx-1] edx) (cmp 3 edx)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (movzx word[rsi+22] edx) (imul ebx edx)
    (mov edx dword[@fat_stride]) (imul edx ecx)
    (add ecx eax) (mov eax dword[@root_dir])
    (movzx word[rsi+17] edx) (test edx edx)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (shl 5 edx) (add edx eax) (mov eax dword[@root_end])
    (lea [rax+rbx-1] eax) (neg ebx) (and ebx eax)
    (cmp edi eax))
  (asm
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov eax dword[@data_area])
    (sub eax edi) (mov edi eax) (xor edx edx)
    (mov dword[@unit] ecx) (div ecx)
    (test eax eax)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x3000000 esi)
    (mov @mount_ram r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 4085 eax)
    (mov @mount_large r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov @mount_small r11d) (jmp r11)))

; the last ramdrive sizing pass can leave one data cluster without a
; table entry. bound allocation by the number of complete fat12 links.
(fn mount_ram () (declare (naked) (link-name "mount_ram"))
  (asm
    (mov eax ecx) (mov dword[@fat_stride] eax) (shl 1 eax)
    (xor edx edx) (mov 3 r8d) (div r8d)
    (cmp 2 eax)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (sub 2 eax) (cmp ecx eax) (cmova ecx eax)
    (mov @mount_small r11d) (jmp r11)))

(fn mount_small () (declare (naked) (link-name "mount_small"))
  (asm
    (mov 4095 dword[@end_link])
    (inc eax) (mov eax edx) (shr 1 edx) (lea [rdx+rax+2] edx)
    (inc eax) (mov 4080 ecx) (cmp ecx eax) (cmova ecx eax)
    (mov @mount_check r11d) (jmp r11)))

(fn mount_large () (declare (naked) (link-name "mount_large"))
  (asm
    (mov 65535 dword[@end_link])
    (add 2 eax) (lea [rax+rax] edx)
    (mov @mount_check r11d) (jmp r11)))

(fn mount_check () (declare (naked) (link-name "mount_check"))
  (asm
    (mov eax dword[@fat_limit])
    (cmp dword[@fat_stride] edx)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@fat_table] edi)
    (mov byte[rsi+21] al) (cmp byte[rdi] al)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 65535 word[rdi+1])
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add dword[@fat_stride] edi)
    (mov @mirror_check r11d) (jmp r11)))

(fn mirror_check () (declare (naked) (link-name "mirror_check"))
  (asm
    (cmp dword[@root_dir] edi)
    (mov @volume_ready r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[@fat_table] esi) (mov dword[@fat_stride] ecx)
    (repe cmpsb)
    (mov @invalid_disk r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @mirror_check r11d) (jmp r11)))

(fn invalid_disk () (declare (naked) (link-name "invalid_disk"))
  (asm
    (cmp 1 dword[@volume_id])
    (mov @volume_boot r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @disk_error esi)
    (mov @write r11d) (call r11)
    (cli) (hlt)))

; compare every fat copy immediately before repair.
(fn fat_mirrors () (declare (naked) (link-name "fat_mirrors"))
  (asm
    (cmp 8192 dword[@fat_limit])
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov dword[@fat_table] edi) (mov dword[@volume_base] eax) (mov byte[rax+21] al) (cmp al byte[rdi])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 65535 word[rdi+1])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (add dword[@fat_stride] edi)
    (mov @fat_mirror r11d) (jmp r11)))

(fn fat_mirror () (declare (naked) (link-name "fat_mirror"))
  (asm
    (cmp dword[@root_dir] edi)
    (mov @success r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov dword[@fat_table] esi) (mov dword[@fat_stride] ecx)
    (repe cmpsb)
    (mov @fail r11d) (mov @fat_mirror r10d) (cmovne r11d r10d) (jmp r10)))

; links take a word or a word shared with a neighbouring nibble
; the read and write routines clobber only eax ecx and edx
(fn fat_read () (declare (naked) (link-name "fat_read"))
  (asm
    (mov dword[@fat_table] edx)
    (cmp 4095 dword[@end_link])
    (mov @read_word r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov eax ecx) (shr 1 ecx) (add ecx edx)
    (push rax) (add edx eax) (mov 2 ecx)
    (mov @smart_window r11d) (call r11) (movzx word[rax] ecx) (pop rax)
    (mov ecx edx) (shr 4 edx) (and 4095 ecx)
    (test 1 eax) (cmovne edx ecx)
    (mov ecx eax) (ret)))

(fn read_word () (declare (naked) (link-name "read_word"))
  (asm
    (push rcx) (lea [rdx+rax*2] eax) (mov 2 ecx)
    (mov @smart_window r11d) (call r11) (pop rcx)
    (movzx word[rax] eax) (ret)))

; mount verified equal mirrors so the merged word is valid in every copy
(fn fat_write () (declare (naked) (link-name "fat_write"))
  (asm
    ; a link edit invalidates all extents. a freed cluster may be a directory.
    (movzx word[@fast_used] ecx) (test edx edx) (cmove edx ecx)
    (mov ecx dword[@fast_used])
    (mov dword[@fat_table] ecx)
    (cmp 4095 dword[@end_link])
    (mov @write_word r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    ; A wider marker must not set bits in the neighbouring FAT12 entry.
    (and 4095 edx)
    (add eax ecx) (shr 1 eax) (lea [rcx+rax] ecx)
    (mov @odd_link r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (movzx word[rcx] eax) (and 0xf000 eax) (or edx eax)
    (mov @save_link r11d) (jmp r11)))

(fn odd_link () (declare (naked) (link-name "odd_link"))
  (asm
    (movzx word[rcx] eax) (and 15 eax) (shl 4 edx) (or edx eax)
    (mov @save_link r11d) (jmp r11)))

(fn write_word () (declare (naked) (link-name "write_word"))
  (asm
    (lea [rcx+rax*2] ecx) (mov edx eax)
    (mov @save_link r11d) (jmp r11)))

(fn save_link () (declare (naked) (link-name "save_link"))
  (asm
    (mov ax word[rcx]) (add dword[@fat_stride] ecx)
    (cmp dword[@root_dir] ecx)
    (mov @save_link r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (ret)))

(fn cluster_address () (declare (naked) (link-name "cluster_address"))
  (asm
    (sub 2 eax) (imul dword[@unit] eax) (add dword[@data_area] eax) (ret)))

(fn cluster_count () (declare (naked) (link-name "cluster_count"))
  (asm
    (mov dword[@unit] ecx) (lea [rax+rcx-1] eax)
    (xor edx edx) (div ecx) (ret)))

; each step consumes one of the available cluster numbers
; reject bad links and cycles before any output or change to the volume
(fn chain_length () (declare (naked) (link-name "chain_length"))
  (asm
    (xor r8d r8d) (test eax eax)
    (mov @return r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @chain_step r11d) (jmp r11)))

(fn chain_step () (declare (naked) (link-name "chain_step"))
  (asm
    (cmp 2 eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@fat_limit] eax)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (lea [r8+2] ecx) (cmp dword[@fat_limit] ecx)
    (mov @bad_chain r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (inc r8d)
    (mov @fat_read r11d) (call r11)
    (mov dword[@end_link] edx) (sub 7 edx)
    (cmp edx eax)
    (mov @chain_end r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (cmp 4080 eax)
    (mov @chain_step r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp 4095 dword[@end_link])
    (mov @chain_step r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @chain_end r11d) (jmp r11)))

(fn chain_end () (declare (naked) (link-name "chain_end"))
  (asm
    (mov r8d eax) (ret)))

(fn bad_chain () (declare (naked) (link-name "bad_chain"))
  (asm
    (mov -1 eax) (ret)))

(fn check_chain () (declare (naked) (link-name "check_chain"))
  (asm
    (mov r14d eax) (mov @volume_owner r11d) (call r11)
    (mov dword[r14+28] eax) (cmp dword[@disk_size] eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @cluster_count r11d) (call r11)
    (mov eax r9d) (movzx word[r14+26] eax)
    (mov @chain_length r11d) (call r11)
    (cmp r9d eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @success r11d) (jmp r11)))

(fn success () (declare (naked) (link-name "success"))
  (asm
    (mov 1 eax) (ret)))

(fn fail () (declare (naked) (link-name "fail"))
  (asm
    (xor eax eax) (ret)))

(fn free_clusters () (declare (naked) (link-name "free_clusters"))
  (asm
    (mov 2 r8d) (xor r9d r9d)
    (mov @free_loop r11d) (jmp r11)))

(fn free_loop () (declare (naked) (link-name "free_loop"))
  (asm
    (mov r8d eax)
    (mov @fat_read r11d) (call r11)
    (cmp 1 eax) (adc 0 r9d)
    (inc r8d) (cmp dword[@fat_limit] r8d)
    (mov @free_loop r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov r9d eax) (ret)))
