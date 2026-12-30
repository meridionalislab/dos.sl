; Copyright (c) 2026 David Lucius Severus

; format and select build bootable floppies from the same layout.
(include "format-rules.sl")

; qualify both root names with the validated destination, independent of the source.
(fn sys-root-path ((id i64) (suffix i64)) -> i64
  (wr16 0x9e6300 (+ 0x3a40 id))
  (copy-bytes 0x9e6302 suffix (+ (length-of suffix) 1))
  0x9e6300)

(static fmt-alias (Str 64) "\rCannot format an ASSIGNed, SUBSTed, or JOINed drive. \r\n")
(static fmt-missing (Str 32) "\rCannot find System Files\r\n")

(static fmt-fat (Str 12) "FAT12   ")
(static fmt-command (Str 16) "\\COMMAND.COM")
(static fmt-files (Str 40) "IO      SYSMSDOS   SYSCOMMAND COM")

; the 102 byte dos /b loader is the only initialized part of bogusdos.
; do not expose memory following that stub in either placeholder.
(fn fmt-bpb ((kb i64)) -> i64
  (let ((base 0xc00000) (table 0xc00200))
    (zero-bytes base (* 512 (fmt-data kb)))
    (copy-bytes base 0x9efe00 512)
    (wr (+ base 13) (fmt-span kb)) (wr16 (+ base 17) (fmt-entries kb))
    (wr16 (+ base 19) (* kb 2)) (wr (+ base 21) (fmt-media kb))
    (wr16 (+ base 22) (fmt-stride kb)) (wr16 (+ base 24) (fmt-width kb))
    (wr16 (+ base 26) (fmt-sides kb)) (zero-bytes (+ base 28) 10)
    (copy-bytes (+ base 43) (addr label-none) 11) (copy-bytes (+ base 54) (addr fmt-fat) 8)
    (wr table (fmt-media kb)) (wr16 (+ table 1) 65535)
    (+ base (* 512 (fmt-root kb)))))

(fn fmt-link ((head i64) (end i64)) -> i64
  (when (< head end)
    (let ((p (+ 0xc00200 (fat-offset 12 head))) (next (+ head 1)))
      (wr16 p (fat-pack 12 head (rd16 p) (? (= next end) 4095 next)))
      (musttail fmt-link next end))))

(type fmt-source (-> (i64 i64 i64 i64) (<?> i64)))
(fn fmt-source (slot reserve dest entry)
  (? reserve
    (let ((n (? slot 37000 35000)))
      (zero-bytes dest n)
      (unless slot (copy-bytes dest 0x9efd00 102))
      (<+> n))
    (let* ((path (case slot (0 (addr sys-bios)) (1 (addr sys-dos)) (otherwise (addr fmt-command))))
           (file (fat-lookup (sys-root-path 1 path))) (n (? file (fat-length file) 0)))
      (? (and (sys-size n (? slot 1 1536)) (= (fat-read file 0 dest n) n)
               (or slot (= (rd16 (+ dest 3)) 4)))
        (progn (copy-bytes (+ entry 22) (+ file 22) 4) (<+> n))
        (<-> (addr fmt-missing))))))

(type fmt-install (-> (i64 i64 i64 i64 i64) (<?> i64)))
(fn fmt-install (kb reserve slot entry used)
  (? (= slot (? reserve 2 3)) (<+> used)
    (let* ((unit (* 512 (fmt-span kb))) (head (+ 2 used))
           (dest (+ 0xc00000 (* 512 (fmt-data kb)) (* used unit))))
      (? (> (+ used (fat-ceil 65536 unit)) (fmt-units kb)) (<-> (addr fmt-unsupported))
        (match (fmt-source slot reserve dest entry)
          ((<-> msg) (<-> msg))
          ((<+> n)
           (let ((next (+ used (fat-ceil n unit))))
             (copy-bytes entry (+ (addr fmt-files) (* slot 11)) 11)
             (wr (+ entry 11) (? reserve 38 (? (= slot 2) 32 39)))
             (when reserve (wr16 (+ entry 22) fat-time) (wr16 (+ entry 24) fat-date))
             (wr16 (+ entry 26) head) (wr32 (+ entry 28) n)
             (fmt-link head (+ 2 next))
             (musttail fmt-install kb reserve (+ slot 1) (+ entry 32) next))))))))
