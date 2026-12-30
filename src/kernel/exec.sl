; Copyright (c) 2026 David Lucius Severus

; preserve each installed table across top-level program launches.
(fn guest-clear () -> i64
  ; Only the first 16 KiB can contain resident bytes. The EMS bindings
  ; have already been detached, so the remaining pages are disjoint.
  (dotimes (i 30720) (region-at guest-low u64 (+ i 2048) 0))
  (dotimes (i 90112) (region-at guest-middle u64 i 0))
  (dotimes (i 8192) (region-at guest-high u64 i 0))
  (let* ((tail (? (< append-state 0) 0x804000 0x803200))
         (end (? assign-resident 0x803103 tail)))
    (when (>= append-state 0) (zero-bytes 0x803280 (- 0x804000 0x803280)))
    (when assign-resident (zero-bytes 0x80311d (- tail 0x80311d)))
    (? graft-resident
      (progn
        (zero-bytes 0x800000 0x7c)
        (zero-bytes 0x800080 (- 0x2000 0x80))
        (zero-bytes 0x802410 (- end 0x802410)))
      (zero-bytes 0x800000 (- end 0x800000))))
  (graft-firmware))

(include "cpu/bios.sl")
(include "resident.sl")
(static process-depth i64 (declare (mutable)) 0)
(static process-segment i64 (declare (mutable)) 0x1000)

; both the loader and mem start from the next top-level allocation.
; a terminated guest may have resized or freed its own mcb.
(static shell-psp i64 0x0e00)
(static shell-environment i64 0x0f00)
(static application-psp i64 0x1000)

; keep the first environment below the allocation arena
; the command tail includes the separating space and ends with carriage return
(fn prepare-psp ((name i64) (args i64)) -> i64
  (cpu-reset)
  ; WARNING: detach ems aliases before clearing ram. otherwise a write to
  ; the page frame can erase a resident program's expanded memory.
  (ems-rebind 0)
  (guest-clear)
  (ems-rebind 1)
  (kb-mirror)
  (bios-init)
  ; leave callable old vectors for chained guest handlers.
  (wr32 0x800044 0x05000111)
  (wr32 0x800048 0x05000112)
  (wr32 0x800068 0x0500011a)
  (wr32 0x800084 0x05000121)
  (wr32 0x8000a0 0x05000128)
  (wr32 0x8000a4 0x05000129)
  (wr32 0x8000bc 0x0500012f)
  (resident-restore)
  (set process-depth 0)
  (set process-segment transient-base)
  (set return-code 0)
  (set allocation-policy 0)
  (set psp transient-base)
  (auto base (cpu-address psp 0))
  (set dta (+ (* psp 65536) 128))
  (set last-error 0) (set last-detail 0) (set last-pointer 0)
  (mcb-write (- psp 1) psp (- transient-end psp))
  (unless resident-active (dotimes (i 32768) (region-at psp-records u64 i 0)))
  (prefix-header base psp transient-end)
  (wr16 (+ base 22) shell-psp)
  (handle-init)
  ; a guest can seek and duplicate a redirected file before writing
  (when stdout-file
    (let ((row (handle-row 1)))
      (wr32 row stdout-file) (wr32 (+ row 4) stdout-start)
      (wr (+ row 8) 2) (wr (+ row 10) 0)))
  (when share-limit
    (pool-stream 0x900800 0)
    (pool-stream 0x900600 1))
  (wr16 (+ base 44) shell-environment)
  (record-jobs)
  (let ((n (+ 1 (- (env-end) 0x940000))))
    (copy-bytes 0x80f000 0x940000 n)
    (wr16 (+ 0x80f000 n) 1)
    (copy-bytes (+ 0x80f002 n) name (+ 1 (length-of name))))
  (let* ((space (? (rd args) 1 0)) (n (tail-size (+ space (length-of args)))))
    (wr (+ base 128) n) (wr (+ base 129) 32)
    (copy-bytes (+ base 130) args (- n space))
    (wr (+ base 129 n) 13))
  (let ((parsed (fcb-parse-name (+ base 129) (+ base 256) (+ base 92) 1)))
    (fcb-parse-name (+ (+ base 129) (/ parsed 256)) (+ base 256) (+ base 108) 1))
  (wr16 0x800600 0)
  (cpu-set 8 psp) (cpu-set 11 psp) 0)

; |> passes the block size to com-stack after partial fixes its first
; argument to n. copy the image only after the stack check succeeds.
(fn load-com ((src i64) (n i64)) -> i64
  (match (|> (- psp 1) mcb-size (partial com-stack n))
    ((<-> e) (- 0 e))
    ((<+> sp)
      (copy-bytes (cpu-address psp 256) src n)
      (cpu-set 9 psp) (cpu-set 10 psp)
      (cpu-set 12 0x100) (cpu-set 4 sp) (wr16 (cpu-address psp sp) 0) 0)))

; the original loader reserves complete pages and tolerates a short final read
; the relocation table belongs to the header and targets words in the load module
(fn load-mz ((src i64) (n i64)) -> i64
  (declare (noinline))
  (block fail
    (when (< n 28) (return fail -11))
    (let* ((last (rd16 (+ src 2))) (pages (rd16 (+ src 4)))
           (size (* pages 512)) (count (rd16 (+ src 6)))
           (header (* 16 (rd16 (+ src 8)))) (span (- size header))
           (bytes (- (mz-image-end n pages) header))
           (extra (rd16 (+ src 10))) (limit (rd16 (+ src 12)))
           (start (rd16 (+ src 24))) (available (mcb-size (- psp 1)))
           (ceiling (+ psp available)) (base (mz-origin psp ceiling span limit))
           (cs (rd16 (+ src 22))) (ip (rd16 (+ src 20))))
      (when (or (> last 511) (mz-short pages n) (< header 28) (<= bytes 0)
                (>= (+ (* cs 16) ip) bytes)
                (and count (or (< start 28) (> (+ start (* count 4)) header))))
        (return fail -11))
      (when (or (< base (+ psp 16)) (> (program-end base span (? limit extra 0)) ceiling)) (return fail -8))
      (let ((end (? limit (fat-lesser ceiling (program-end base span (? (< limit extra) extra limit))) ceiling)))
        (mcb-take (- psp 1) available (- end psp))
        (prefix-header (cpu-address psp 0) psp end))
      (copy-bytes (cpu-address base 0) (+ src header) bytes)
      (dotimes (i count)
        (let* ((pair (+ src start (* 4 i)))
               (target (+ (rd16 pair) (* 16 (rd16 (+ pair 2)))))
               (p (+ (cpu-address base 0) target)))
          (when (>= (+ target 1) bytes) (return fail -11))
          (wr16 p (+ (rd16 p) base))))
      (cpu-set 9 (+ base cs)) (cpu-set 12 ip)
      (cpu-set 10 (+ base (rd16 (+ src 14)))) (cpu-set 4 (rd16 (+ src 16)))
      0)))

(include "process.sl")

; each interrupt suspends the interpreter at its next instruction
; bound guest compute and service loops independently
(fn run-process () -> i64
  (declare (noinline))
  (block stop
    (dotimes (i 65536)
      (let ((vector (cpu-run 200000)))
        (case vector
          (0x67 (? (ems-active) (ems-interrupt) (return stop -11)))
          (0x27 (let ((code (keep-process (paragraphs (cpu-get 2)) 0)))
                  (? process-depth (resume-parent code) (return stop 0))))
          (0x20 (? process-depth (resume-parent 0) (return stop 0)))
          ((0x25 0x26) (dos-absolute (= vector 0x26)))
          (0x28 0)
          (0x29 (console-char (& (cpu-get 0) 255)))
          (0x2f (dos-multiplex))
          (0x21 (let* ((ax (cpu-get 0)) (saved (dos-stack (ash ax -8))))
                  (case (ash ax -8)
                    (0x31 (let ((code (keep-process (cpu-get 2) (& ax 255))))
                            (? process-depth (resume-parent code) (return stop (& code 255)))))
                    ((0 0x4c)
                     (let ((code (? (< ax 256) 0 (& ax 255))))
                       (? process-depth (resume-parent code) (return stop code))))
                    (0x4b (let ((rc (exec-request (& ax 255))))
                            (when (< rc 0) (return-ax rc))
                            ; 4b00h returns through resume-parent.
                            (when (or (< rc 0) (& ax 255)) (dos-frame))))
                    (otherwise (int21 ax (cpu-get 3) (cpu-get 1) (cpu-get 2))
                               (when saved (dos-frame))))))
          (0x10 (bios-video (cpu-get 0) (cpu-get 3) (cpu-get 1) (cpu-get 2)))
          (0x11 (cpu-set 0 (rd16 0x800410)))
          (0x13 (smart-bios))
          (0x14 (cpu-set 0 (bios-serial (cpu-get 0) (cpu-get 2))))
          (0x16 (bios-key (ash (cpu-get 0) -8)))
          (0x1a (bios-time (ash (cpu-get 0) -8)))
          (0x12 (cpu-set 0 (rd16 0x800413)))
          (0x15 (bios-system (cpu-get 0)))
          (otherwise (return stop -11)))))
    -11))

(fn execute-file ((entry i64) (name i64) (args i64)) -> i64
  (declare (noinline))
  (block done
    (when (and resident-active (< (- transient-end transient-base) 17)) (return done -8))
    (auto n (fat-read entry 0 0xa00000 (fat-length entry)))
    (when (< n 1) (return done -11))
    (prepare-psp name args)
    (auto mz (and (>= n 2) (or (= (rd16 0xa00000) 0x5a4d) (= (rd16 0xa00000) 0x4d5a))))
    (auto status (? mz (load-mz 0xa00000 n) (load-com 0xa00000 n)))
    (when (< status 0) (return done status))
    (auto code (run-process))
    (resident-save)
    (when resident-active (set psp shell-psp))
    code))
