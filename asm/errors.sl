; Copyright (c) 2026 David Lucius Severus

; dos/ms_table.asm err_table_21 indexed by extended error code.
; the low word contains bh and bl. a zero locus uses the failing operation.
(static error_table (Array u32 91) (declare (used) (link-name "error_table"))
  (arr (0x000000 0x000704 0x020803 0x020803 0x010104 0x000303 0x010704 0x050705
        0x050104 0x050704 0x050704 0x010903 0x010704 0x010904 0x000000 0x020803
        0x020303 0x020d03 0x020803 0x000000 0x000000 0x000000 0x000000 0x000000
        0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000
        0x020a02 0x020a02 0x000000 0x000000 0x050104 0x000000 0x010104 0x010104
        0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000
        0x000000 0x000000 0x030903 0x000000 0x000000 0x000000 0x000000 0x000000
        0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000
        0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000
        0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000 0x000000
        0x020c03 0x000000 0x020104 0x010d04 0x000104 0x030c03 0x010303 0x010903
        0x000000 0x000000 0x020d04)))
(static last_detail u32 (declare (section ".data") (mutable) (used) (link-name "last_detail")))
(static last_pointer u32 (declare (section ".data") (mutable) (used) (link-name "last_pointer")))

; keep the full code in ax until the primary error has been selected.
(fn record_dos_error () (declare (naked) (link-name "record_dos_error"))
  (asm
    (movzx byte[r15+1] edx)
    (cmp 0x56 edx) (mov @record_disk_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x5b edx) (mov @record_disk_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 0x6c edx) (mov @record_disk_error r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (sub 0x39 edx) (cmp 10 edx) (mov @record_disk_error r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (mov 0x10000 edx)
    (mov @record_detail r11d) (jmp r11)))

(fn record_disk_error () (declare (naked) (link-name "record_disk_error"))
  (asm
    (mov 0x20000 edx)
    (mov @record_detail r11d) (jmp r11)))

(fn record_detail () (declare (naked) (link-name "record_detail"))
  (asm
    (mov ax word[@last_error])
    (xor r10d r10d) (cmp 90 eax) (cmovbe eax r10d)
    (mov @error_table r11d) (mov dword[r11+r10*4] r10d)
    (xor r11d r11d)
    (cmp 65536 r10d) (cmovae r11d edx)
    (test r10d r10d) (cmove r11d edx)
    (or edx r10d) (mov r10d dword[@last_detail]) (ret)))

; return the saved far pointer in es:di and leave cl untouched.
(fn get_error () (declare (naked) (link-name "get_error"))
  (asm
    (mov dword[@last_detail] edx) (mov dx word[r15+6])
    (shr 16 edx) (mov dl byte[r15+3])
    (mov dword[@last_pointer] edx) (mov dx word[r15+14])
    (shr 16 edx) (mov dx word[r15+20])
    (movzx word[@last_error] eax) (ret)))

; srvcall.asm uses a dos parameter list at ds:dx.
(fn server_call () (declare (naked) (link-name "server_call"))
  (asm
    (cmp 1 byte[r15]) (mov @commit_all r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 2 byte[r15]) (mov @write_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (cmp 4 byte[r15]) (mov @mft_bulk r11d) (lea [rip+7] r10) (cmovbe r11d r10d) (jmp r10)
    (cmp 5 byte[r15]) (mov @mft_get r11d) (lea [rip+7] r10) (cmove r11d r10d) (jmp r10)
    (cmp 10 byte[r15]) (mov @write_denied r11d) (lea [rip+7] r10) (cmovne r11d r10d) (jmp r10)
    (mov @data_pointer r11d) (call r11)
    (cmp 22 eax) (mov @write_denied r11d) (lea [rip+7] r10) (cmovb r11d r10d) (jmp r10)
    (mov word[rsi] ax) (mov ax word[@last_error])
    (movzx byte[rsi+5] eax) (shl 16 eax) (mov word[rsi+2] ax)
    (mov eax dword[@last_detail])
    (movzx word[rsi+14] eax) (shl 16 eax) (mov word[rsi+10] ax)
    (mov eax dword[@last_pointer])
    (mov 0x5d00 eax) (ret)))

(fn commit_all () (declare (naked) (link-name "commit_all"))
  (asm
    (sub 8 rsp) (mov dword[0x4ffff0] r11d)
    (call r11) (add 8 rsp)
    (mov 0x5d01 edx) (test eax eax) (cmove edx eax) (ret)))
