; Copyright (c) 2026 David Lucius Severus

; ms-dos 4.00 mem, ibm and microsoft. report the guest address space.
(include "mem-rules.sl")
(static key-mem (Str 4) "MEM")
(static mem-program (Str 12) "/PROGRAM")
(static mem-debug (Str 8) "/DEBUG")
(static mem-title (Str 64) "\r\n  Address     Name          Size       Type \r\n")
(static mem-rule (Str 56) "  \xc4\xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4\r\n")
(static mem-extended (Str 40) " bytes total extended memory\r\n")
(static mem-ext-free (Str 40) " bytes available extended memory\r\n")
(static mem-total (Str 32) " bytes total memory\r\n")
(static mem-available (Str 32) " bytes available\r\n")
(static mem-largest (Str 40) " largest executable program size\r\n")
(static mem-ems-title (Str 96) "\r\n  Handle      EMS Name      Size   \r\n  \xc4\xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4\xc4\xc4     \xc4\xc4\xc4\xc4\xc4\xc4  \r\n")
(static mem-ems-total (Str 32) " bytes total EMS memory\r\n")
(static mem-ems-free (Str 32) " bytes free EMS memory\r\n")
(static mem-empty (Str 4) "")
(static mem-io (Str 4) "IO")
(static mem-dos (Str 8) "MSDOS")
(static mem-shell (Str 8) "COMMAND")
(static mem-vectors (Str 24) "Interrupt Vector")
(static mem-rom (Str 24) "ROM Communication Area")
(static mem-comm (Str 24) "DOS Communication Area")
(static mem-system (Str 16) "System Program")
(static mem-reserved (Str 16) "System Data")
(static mem-data (Str 12) "Data      ")
(static mem-code (Str 12) "Program   ")
(static mem-env (Str 12) "Environment")
(static mem-free (Str 12) "-- Free --")
(static mem-clock (Str 8) "CLOCK$")
(static mem-drive (Str 4) "A:")
(static mem-driver (Str 32) "System Device Driver \r\n")

; the 4.00 parser accepts only the full spellings. a second switch must
; parse successfully before the utility can diagnose an extra argument.
(type mem-option (-> (i64 i64) (<?> i64)))
(fn mem-option (p width)
  (cond ((and (= width 8) (equal-name p (addr mem-program) width)) (<+> 1))
        ((and (= width 6) (equal-name p (addr mem-debug) width)) (<+> 2))
        (t (<-> (addr file-switch)))))
(type mem-bare (-> (i64 i64) (<?> i64)))
(fn mem-bare (suffix level)
  (? suffix (<-> (addr file-format)) (pure level)))
(type mem-single (-> (i64 i64) (<?> i64)))
(fn mem-single (seen level)
  (? seen (<-> (addr file-extra)) (pure level)))
(type mem-token (-> (i64 i64 i64) (<?> i64)))
(fn mem-token (p end seen)
  (? (= (rd p) 47)
    (let ((colon (parameter-colon p end)))
      ((inst validate <?>) (mem-option p (- colon p))
        (partial mem-bare (- end colon)) (partial mem-single seen)))
    (<-> (? (< (find-char p 61) end) (addr file-keyword) (addr file-extra)))))

; six hex digits for both address and byte count. the field width is a
; minimum for types and an exact width for each eight-byte owner name.
(fn mem-hex ((n i64)) -> i64
  (dotimes (i 2)
    (let ((d (& (ash n (- (* i 4) 20)) 15)))
      (emit-char (+ d (? (> d 9) 55 48)))))
  (hex-word n))
(fn mem-row ((base i64) (bytes i64) (owner i64) (kind i64)) -> i64
  (fill-spaces 2) (mem-hex base) (fill-spaces 6)
  (write-str owner) (fill-spaces (- 13 (length-of owner)))
  (mem-hex bytes) (fill-spaces 5) (write-str kind) (crlf))
(fn mem-device ((name i64)) -> i64
  (fill-spaces 18) (write-str name) (fill-spaces (- 22 (length-of name)))
  (say mem-driver))

; account for the gaps between resident tables only once. installing a
; table below the psp cannot reduce the top-level allocation a second time.
(fn mem-gap ((base i64) (end i64)) -> i64
  (when (< base end) (mem-row base (- end base) (addr mem-dos) (addr mem-reserved))) 0)
(fn mem-resident ((cursor i64) (active i64) (base i64) (bytes i64) (owner i64)) -> i64
  (when active (mem-gap cursor base) (mem-row base bytes owner (addr mem-data)))
  (mem-next cursor active base bytes))
(static mem-tsr (Str 12) "Resident")
; walk the validated post-exit snapshot. the current guest arena may
; have been reused by a built-in utility since the last program ran.
(fn mem-blocks ((s i64)) -> i64
  (? (= s conventional-top) 0
    (let* ((p (+ 0x600000 (* s 16))) (owner (rd16 (+ p 1))) (size (rd16 (+ p 3))))
      (mem-row (* 16 s) (* 16 size) (? owner (addr mem-tsr) (addr mem-dos))
               (? owner (addr mem-code) (addr mem-free)))
      (musttail mem-blocks (mcb-next s size)))))

(fn mem-detail ((level i64) (largest i64)) -> i64
  (say mem-title) (say mem-rule)
  (mem-row 0 0x400 (addr mem-empty) (addr mem-vectors))
  (mem-row 0x400 0x100 (addr mem-empty) (addr mem-rom))
  (mem-row 0x500 0x200 (addr mem-empty) (addr mem-comm))
  (crlf)
  ; the system variables returned by int 21h/52h start at 0090:0000.
  (mem-row 0x700 (- 0x900 0x700) (addr mem-io) (addr mem-system))
  (when (= level 2)
    (mem-device (addr device-con)) (mem-device (addr device-aux))
    (mem-device (addr device-prn)) (mem-device (addr mem-clock)) (mem-device (addr mem-drive)))
  (crlf)
  (mem-row 0x900 (- 0x2000 0x900) (addr mem-dos) (addr mem-system))
  (crlf)
  (let* ((graphics (mem-resident 0x2000 graft-resident 0x2000 1040 (addr key-graftabl)))
         (drives (mem-resident graphics assign-resident 0x3103 26 (addr key-assign)))
         (paths (mem-resident drives (>= append-state 0) 0x3200 128 (addr key-append)))
         (keyboard (mem-resident paths kb-size 0x44dc kb-size (addr key-keyb)))
         (shell (* 16 shell-psp)) (env (* 16 shell-environment))
         (header (* 16 (- application-psp 1))))
    (mem-gap keyboard shell)
    (mem-row shell (- env shell) (addr mem-shell) (addr mem-code))
    (mem-row env (- header env) (addr mem-shell) (addr mem-env))
    (? resident-active (mem-blocks (- application-psp 1))
      (mem-row header largest (addr mem-dos) (addr mem-free)))
    (when (ram-low) (mem-row (* 16 conventional-top) (* 1024 (ram-low)) (addr config-ram) (addr mem-data))) 0))

(fn mem-ems-row ((id i64)) -> i64
  (let* ((row (ems-row id)) (name (+ row 4))
         (width (do ((i 0 (+ i 1))) ((or (= i 8) (= (rd (+ name i)) 0)) i))))
    (decimal id 8 32) (fill-spaces 6)
    (dotimes (i width) (emit-char (rd (+ name i))))
    (fill-spaces (- 13 width))
    (mem-hex (* (rd16 (+ row 2)) 16384)) (crlf)))

(fn mem-expanded ((level i64)) -> i64
  (when (= level 2)
    (say mem-ems-title)
    (dotimes (id 255) (when (ems-valid id) (mem-ems-row id))))
  (crlf)
  (decimal-row (* (ems-total) 16384) (addr mem-ems-total))
  (decimal-row (* (ems-free) 16384) (addr mem-ems-free)))

(fn mem-report ((level i64)) -> i64
  (let ((total (* 16 0xa000)) (largest (? resident-active
                 (mem-capacity transient-end transient-base)
                 (mem-capacity conventional-top application-psp))))
    (when level (mem-detail level largest))
    (crlf) (crlf)
    (decimal-row total (addr mem-total)) (decimal-row (* 1024 (conventional-kib)) (addr mem-available))
    (decimal-row largest (addr mem-largest))
    (when (ems-active) (mem-expanded level))
    (crlf)
    (decimal-row (* 0xfc00 1024) (addr mem-extended))
    (decimal-row (* 0xfc00 1024) (addr mem-ext-free))
    ; the rebuilt void main leaves d4h after printing the handle table.
    (? (and (ems-active) (= level 2)) 0xd4 0x66)))

(fn mem-parse ((raw i64) (seen i64)) -> i64
  (let ((p (parser-skip raw)))
    (? (= (rd p) 0) (mem-report seen)
      (let ((end (parameter-end p)))
        (match (mem-token p end seen)
          ((<-> msg)
           (let ((stop (mem-clip raw (parameter-last p end))))
             (filename-report msg raw stop) 1))
          ((<+> level) (musttail mem-parse (parser-skip end) level)))))))

; sys_parse closes spaces around equals signs before substituting a
; rejected keyword. preserve the shell line for nested redirections.
(fn mem-copy-tail ((p i64) (dst i64)) -> i64
  (let* ((blank-end (skip-space p)) (eq (= (rd blank-end) 61))
         (width (? eq 0 (- blank-end p))) (out (+ dst width)))
    (copy-bytes dst p width)
    (wr out (rd blank-end))
    (cond ((= (rd blank-end) 0) 0x95a000)
          (eq (musttail mem-copy-tail (skip-space (+ blank-end 1)) (+ out 1)))
          (t (musttail mem-copy-tail (+ blank-end 1) (+ out 1))))))
(fn mem-command ((tail i64)) -> i64
  (declare (noinline))
  (mem-parse (? (rd (find-char tail 61)) (mem-copy-tail tail 0x95a000) tail) 0))
