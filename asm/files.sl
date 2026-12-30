; Copyright (c) 2026 David Lucius Severus

; file commands share the source check and reject directory entries
(static missing (Str 24) (declare (used) (link-name "missing")) "File not found\r\n")
(static denied (Str 24) (declare (used) (link-name "denied")) "Access denied\r\n")
(static duplicate (Str 48) (declare (used) (link-name "duplicate")) "Duplicate file name or file not found\r\n")
(static full (Str 24) (declare (used) (link-name "full")) "Disk full\r\n")
(static copied (Str 32) (declare (used) (link-name "copied")) "        1 File(s) copied\r\n")

(fn missing_file () (declare (naked) (link-name "missing_file"))
  (asm
    (mov @missing esi)
    (mov @message r11d) (jmp r11)))

(fn access_denied () (declare (naked) (link-name "access_denied"))
  (asm
    (mov @denied esi)
    (mov @message r11d) (jmp r11)))

(fn disk_full () (declare (naked) (link-name "disk_full"))
  (asm
    (mov @full esi)
    (mov @message r11d) (jmp r11)))

; return a validated source entry in r14 and the rest of the line in rsi
(fn source_file () (declare (naked) (link-name "source_file"))
  (asm
    (xor r12d r12d)
    (mov @parse_name r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fast_lookup r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[r14+11])
    (mov @fail r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (jmp r11)))

; type keeps the folded input for diagnostics and append while it
; looks up the qualified local file. r15d = -1 selects type.
(static invalid_name (Str 40) (declare (used) (link-name "invalid_name")) "Invalid filename or file not found\r\n")
(fn type_file () (declare (naked) (link-name "type"))
  (asm
    (mov 32 byte[@listing_flags]) (mov dword[@cmd_start] esi) (add 4 esi) (mov @listing_init r11d) (jmp r11)))

(fn type_begin () (declare (naked) (link-name "type_begin"))
  (asm
    (mov @dir_raw esi) (cmp 0 byte[rsi]) (mov @del_required r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 58 word[rsi+1]) (mov @type_missing r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @type_scan r11d) (jmp r11)))

(fn type_scan () (declare (naked) (link-name "type_scan"))
  (asm
    (lodsb) (mov @invalid_name edx) (cmp 42 al) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 63 al) (mov @dir_simple r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test al al) (mov @type_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov -1 r15d) (mov @dir_qualify r11d) (jmp r11)))

(fn type_open () (declare (naked) (link-name "type_open"))
  (asm
    (cmp 0 byte[rsi+3]) (mov @type_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @single_name r11d) (call r11) (test eax eax) (mov @type_parent r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x204c554e dword[@name]) (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @fast_lookup r11d) (call r11) (test eax eax) (mov @type_search r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 16 byte[r14+11]) (mov @type_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @check_chain r11d) (call r11) (test eax eax) (mov @type_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @type_ready r11d) (jmp r11)))

(fn type_parent () (declare (naked) (link-name "type_parent"))
  (asm
    (mov @subst_missing ebx) (mov @type_append r11d) (jmp r11)))

(fn type_search () (declare (naked) (link-name "type_search"))
  (asm
    (mov @dir_file ebx) (mov @type_append r11d) (jmp r11)))

(fn type_append () (declare (naked) (link-name "type_append"))
  (asm
    (push rbx) (mov @dir_raw esi) (mov @source_file r9d) (mov @append_walk r11d) (call r11) (pop rbx)
    (test eax eax) (mov @type_ready r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov ebx esi) (mov @dir_with_name r11d) (jmp r11)))

(fn type_denied () (declare (naked) (link-name "type_denied"))
  (asm
    (mov @dir_denied esi) (mov @dir_with_name r11d) (jmp r11)))

(fn type_missing () (declare (naked) (link-name "type_missing"))
  (asm
    (mov @dir_file esi) (mov @dir_with_name r11d) (jmp r11)))

(fn type_path () (declare (naked) (link-name "type_path"))
  (asm
    (mov @subst_missing esi) (mov @dir_with_name r11d) (jmp r11)))

(fn type_ready () (declare (naked) (link-name "type_ready"))
  (asm
    (mov dword[r14+28] r12d) (movzx word[r14+26] r13d)
    (mov @type_cluster r11d) (jmp r11)))

(fn type_cluster () (declare (naked) (link-name "type_cluster"))
  (asm
    (test r12d r12d)
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r13d eax)
    (mov @cluster_address r11d) (call r11)
    (mov eax esi)
    (mov dword[@unit] ecx) (cmp ecx r12d) (cmovb r12d ecx) (sub ecx r12d)
    (mov @type_char r11d) (jmp r11)))

(fn type_char () (declare (naked) (link-name "type_char"))
  (asm
    (lodsb) (cmp 26 al)
    (mov @prompt r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @putc r11d) (call r11)
    (dec ecx)
    (mov @type_char r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r13d eax)
    (mov @fat_read r11d) (call r11)
    (mov eax r13d)
    (mov @type_cluster r11d) (jmp r11)))

(fn release () (declare (naked) (link-name "release"))
  (asm
    (cmp 2 r12d)
    (mov @return r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp dword[@fat_limit] r12d)
    (mov @return r11d) (lea [rip+7] r10) (cmovae r11d r10d) (jmp r10)
    (mov r12d eax)
    (mov @fat_read r11d) (call r11)
    (mov eax r13d) (mov r12d eax) (xor edx edx)
    (mov @fat_write r11d) (call r11)
    (mov r13d r12d)
    (mov @release r11d) (jmp r11)))

(static source_dir u32 (declare (section ".data") (mutable) (used) (link-name "source_dir")))

(fn save_name () (declare (naked) (link-name "save_name"))
  (asm
    (mov @name esi) (mov 11 ecx) (rep movsb) (ret)))

; reserve the requested number of clusters in addition to the directory slot
; a full root cannot grow and an extended directory needs a cluster of its own
(fn reserve_slot () (declare (naked) (link-name "reserve_slot"))
  (asm
    (mov @free_clusters r11d) (call r11)
    (cmp r12d eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (test r13d r13d)
    (mov @slot_found r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (cmp r12d eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0 dword[@scan_cluster])
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @alloc_one r11d) (call r11)
    (mov edi r13d) (mov dword[@scan_cluster] eax) (mov r9d edx)
    (mov @fat_write r11d) (call r11)
    (mov @success r11d) (jmp r11)))

(fn slot_found () (declare (naked) (link-name "slot_found"))
  (asm
    (cmp 0 byte[r13])
    (mov @success r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r13d r14d)
    (mov @advance_entry r11d) (call r11)
    (test eax eax)
    (mov @success r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov 0 byte[r14])
    (mov @success r11d) (jmp r11)))

; allocate and clear one cluster after a capacity check
; return the number in r9 and its address in edi
(fn alloc_one () (declare (naked) (link-name "alloc_one"))
  (asm
    (mov 1 r9d)
    (mov @alloc_scan r11d) (jmp r11)))

(fn alloc_scan () (declare (naked) (link-name "alloc_scan"))
  (asm
    (inc r9d) (mov r9d eax)
    (mov @fat_read r11d) (call r11)
    (test eax eax)
    (mov @alloc_scan r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov r9d eax) (mov dword[@end_link] edx)
    (mov @fat_write r11d) (call r11)
    (mov r9d eax)
    (mov @cluster_address r11d) (call r11)
    (mov eax edi) (mov dword[@unit] ecx)
    (xor eax eax) (rep stosb) (sub dword[@unit] edi)
    (ret)))

; r15 supplies metadata and ebp supplies the source bytes
; zero means full and a negative result means access denied
(fn store_file () (declare (naked) (link-name "store_file"))
  (asm
    (mov dword[r15+28] eax) (cmp dword[@disk_size] eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmova r11d r10d) (jmp r10)
    (mov @cluster_count r11d) (call r11)
    (mov eax r12d)
    (mov @lookup r11d) (call r11)
    (test eax eax)
    (mov @new_file r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp r15d r14d)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (test 23 byte[r14+11])
    (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @replace_file r11d) (jmp r11)))

(fn write_denied () (declare (naked) (link-name "write_denied"))
  (asm
    (mov -1 eax) (ret)))

(fn new_file () (declare (naked) (link-name "new_file"))
  (asm
    (mov @reserve_slot r11d) (call r11)
    (test eax eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov @copy_start r11d) (jmp r11)))

; no old cluster is released until the entire replacement will fit
(fn replace_file () (declare (naked) (link-name "replace_file"))
  (asm
    (mov @check_chain r11d) (call r11)
    (test eax eax)
    (mov @write_denied r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r8d ebx)
    (mov @free_clusters r11d) (call r11)
    (add ebx eax) (cmp r12d eax)
    (mov @fail r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (push r12) (movzx word[r14+26] r12d)
    (mov @release r11d) (call r11)
    (pop r12) (mov r14d r13d)
    (mov @copy_start r11d) (jmp r11)))

(fn copy_start () (declare (naked) (link-name "copy_start"))
  (asm
    (mov ebp r14d) (mov dword[r15+28] ecx)
    (lea [r14+rcx] edi) (neg ecx)
    (mov dword[@unit] eax) (dec eax) (and eax ecx)
    (xor eax eax) (rep stosb)
    (xor ebx ebx) (xor ebp ebp)
    (mov 2 r8d)
    (mov @copy_next r11d) (jmp r11)))

; ebx is the head and ebp is the tail of the growing chain
(fn copy_next () (declare (naked) (link-name "copy_next"))
  (asm
    (test r12d r12d)
    (mov @publish_copy r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov r8d eax)
    (mov @fat_read r11d) (call r11)
    (test eax eax)
    (mov @copy_cluster r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (inc r8d)
    (mov @copy_next r11d) (jmp r11)))

(fn copy_cluster () (declare (naked) (link-name "copy_cluster"))
  (asm
    (test ebx ebx)
    (mov @copy_head r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebp eax) (mov r8d edx)
    (mov @fat_write r11d) (call r11)
    (mov @copy_block r11d) (jmp r11)))

(fn copy_head () (declare (naked) (link-name "copy_head"))
  (asm
    (mov r8d ebx)
    (mov @copy_block r11d) (jmp r11)))

(fn copy_block () (declare (naked) (link-name "copy_block"))
  (asm
    (mov r8d ebp) (mov r8d eax)
    (mov @cluster_address r11d) (call r11)
    (mov dword[@unit] ecx) (mov @smart_window r11d) (call r11)
    (mov eax edi) (mov r14d esi) (rep movsb)
    (mov esi r14d)
    (inc r8d) (dec r12d)
    (mov @copy_next r11d) (jmp r11)))

(fn publish_copy () (declare (naked) (link-name "publish_copy"))
  (asm
    (test ebp ebp)
    (mov @create_entry r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (mov ebp eax) (mov dword[@end_link] edx)
    (mov @fat_write r11d) (call r11)
    (mov @create_entry r11d) (jmp r11)))

(fn create_entry () (declare (naked) (link-name "create_entry"))
  (asm
    (mov r13d edi) (mov r15d esi) (mov 32 ecx) (rep movsb)
    (mov r13d edi)
    (mov @save_name r11d) (call r11)
    (mov 32 byte[r13+11]) (mov bx word[r13+26])
    (mov @success r11d) (jmp r11)))
