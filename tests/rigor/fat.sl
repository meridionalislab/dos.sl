; Copyright (c) 2026 David Lucius Severus

; exercise both volume layouts through the real boot and module path
(image (target x86-64) (origin 0x100000) (entry "boot32")
  (section ".multiboot" (align 4) (keep))
  (section ".bss" (align 4096) (zero))
  (stack "bootstrap" 16384) (stack "kernel" 65536)
  (assert (<= (address "kernel.end") 0x400000) "reserve memory for the test volume"))

(include "../../src/platform.sl")
(include "../../src/drivers/ata/ata.sl")
(include "../../src/kernel/rules.sl")
(include "../../src/kernel/fs/fat.sl")

(static seed (Str 32) "a:\\seed.bin")
(static root (Str 4) "\\")
(static temp (Str 16) "TEMP")
(static nested (Str 16) "TEMP/CACHE")
(static back (Str 16) "../..")
(static target (Str 16) "Out.Put")
(static final (Str 32) "A:\\RESULT.BIN")
(static invalid (Str 16) "long-name.ext")
(static wrong-drive (Str 16) "B:SEED.BIN")
(static bad-ext (Str 16) "T.A.B")
(static guard (Str 16) "guard")
(static cache-path (Str 16) "\\TEMP\\CACHE")
(static short-name (Str 16) "SEED.BIN")

(fn same-bytes ((a i64) (b i64) (n i64)) -> i64
  (block done
    (dotimes (i n)
      (unless (= (rd (+ a i)) (rd (+ b i))) (return done 0)))
    1))

(fn check-read ((entry i64)) -> i64
  (block done
    (when (or (= entry 0) (/= (fat-length entry) 1536)) (return done 4))
    (unless (and (= (fat-first) entry) (= (fat-next entry) 0)
                 (= (fat-name entry 0x600000) 8)
                 (same-bytes 0x600000 (addr short-name) 9))
      (return done 5))
    (unless (and (= (fat-read entry 1535 0x600000 512) 1) (= (rd 0x600000) 255)
                 (= (fat-read entry 1536 0x600000 1) 0)
                 (= (fat-read entry -1 0x600000 1) -1)
                 (= (fat-read entry 511 0x600000 1000) 1000))
      (return done 6))
    (dotimes (i 1000)
      (unless (= (rd (+ 0x600000 i)) (& (+ i 511) 255)) (return done 7)))
    (auto cluster (fat-head entry))
    (auto successor (fat-link cluster))
    (fat-mark cluster cluster)
    (unless (and (= (fat-read entry 0 0x600000 1) -1)
                 (= (fat-write (addr seed) 0 0 0) 0) (= (fat-erase (addr seed)) 0))
      (return done 8))
    (fat-mark cluster successor)
    (auto attr (fat-attr entry))
    (wr (+ entry 11) (| attr 1))
    (when (or (fat-erase (addr seed)) (fat-write (addr seed) 0 0 0)) (return done 9))
    (wr (+ entry 11) attr)
    0))

(fn check-dirs () -> i64
  (block done
    (auto available (fat-free))
    (unless (and (fat-mkdir (addr temp)) (fat-mkdir (addr nested))
                 (fat-chdir (addr nested)) (= (fat-getcwd 0x600000) 11)
                 (same-bytes 0x600000 (addr cache-path) 12))
      (return done 10))
    (when (or (fat-rmdir (addr cache-path)) (fat-erase (addr cache-path))
              (fat-write (addr cache-path) 0 0 0))
      (return done 11))
    ; force growth past the first directory cluster
    (wr 0x600101 0)
    (dotimes (i 20)
      (wr 0x600100 (+ 65 i))
      (unless (fat-write 0x600100 0 0 0) (return done 12)))
    (unless (and (fat-chdir (addr back)) (= (fat-cwd) 0) (= (fat-rmdir (addr nested)) 0)
                 (fat-chdir (addr nested))) (return done 13))
    (dotimes (i 20)
      (wr 0x600100 (+ 97 i))
      (unless (fat-erase 0x600100) (return done 14)))
    (unless (and (fat-chdir (addr root)) (fat-rmdir (addr nested))
                 (fat-rmdir (addr temp)) (= available (fat-free))) (return done 15))
    0))

(fn test-rename ((old i64) (name i64)) -> i64
  (let* ((key (fat-resolve old 0)) (entry (fat-find old key))
         (origin volume-id) (dest (fat-resolve name 0)))
    (and entry (= origin volume-id) (>= dest 0) (fat-rename entry key name dest))))

(fn check-write () -> i64
  (block done
    (when (or (fat-write (addr invalid) 0 0 0) (fat-write (addr wrong-drive) 0 0 0)
              (fat-write (addr bad-ext) 0 0 0))
      (return done 16))
    (auto available (fat-free))
    (dotimes (i 180000) (wr (+ 0x700000 i) (+ (* 7 i) 11)))
    ; keep a live cluster between the first allocation and the append
    (unless (and (fat-write (addr target) 0x700000 2000 0)
                 (fat-write (addr target) 0x700000 777 0)
                 (fat-write (addr guard) 0x700000 1 0)
                 (fat-write (addr target) 0x700309 179223 1))
      (return done 17))
    (when (or (test-rename (addr target) (addr guard))
              (fat-write (addr target) 0x700000 available 1)
              (fat-write (addr target) 0x700000 (+ available 1) 0))
      (return done 18))
    (unless (and (fat-erase (addr guard)) (test-rename (addr target) (addr final))
                 (= (fat-lookup (addr target)) 0))
      (return done 19))
    (auto entry (fat-lookup (addr final)))
    (unless (and (= (fat-read entry 0 0x800000 180001) 180000)
                 (same-bytes 0x700000 0x800000 180000)
                 (= (fat-free) (- available (* fat-unit (fat-ceil 180000 fat-unit)))))
      (return done 20))
    0))

; exercise the same resize operation used by zero length handle writes
(fn check-truncate () -> i64
  (block done
    (auto available (fat-free))
    (unless (fat-write (addr guard) 0x900000 available 0) (return done 21))
    (when (or (fat-free) (fat-mkdir (addr temp))
              (fat-write (addr guard) 0x900000 1 1))
      (return done 22))
    (auto entry (fat-lookup (addr guard)))
    (auto units (fat-file entry))
    (unless (= (* units fat-unit) available) (return done 23))
    (auto head (fat-resize (fat-head entry) units 2 1))
    (fat-stamp entry head (+ fat-unit 1))
    (unless (and (= (fat-file entry) 2) (= (fat-free) (- available (* fat-unit 2))))
      (return done 24))
    (fat-stamp entry (fat-resize head 2 0 1) 0)
    (unless (and (= (fat-file entry) 0) (= available (fat-free)) (fat-erase (addr guard)))
      (return done 25))
    0))

; each packed word combines an independent payload and adjacent nibble
(fn check-packed () -> i64
  (block done
    (dotimes (word 65536)
      (auto even (& word 4095))
      (auto odd (ash word -4))
      (unless (and (= (fat-unpack 12 340 word) even) (= (fat-unpack 12 341 word) odd)
                   (= (fat-pack 12 340 (^ word 4095) even) word)
                   (= (fat-pack 12 341 (^ word 65520) odd) word))
        (return done 28))
      ; High bits of an incoming marker cannot change either neighbour.
      (unless (and (= (fat-pack 12 340 word (| even 0xf000)) word)
                   (= (fat-pack 12 341 word (| odd 0xf000)) word)
                   (= (fat-pack 16 341 0 (| word 0x10000)) word))
        (return done 30))
      ; Exercise the actual unaligned byte stores and reads. Checking
      ; each byte independently also catches a symmetric endian swap.
      (wr16 0x600001 (fat-pack 16 341 (^ word 65535) word))
      (unless (and (= (rd 0x600001) (% word 256))
                   (= (rd 0x600002) (/ word 256))
                   (= (fat-unpack 16 341 (rd16 0x600001)) word))
        (return done 29)))
    0))

(fn fat-tests ((n i64)) -> i64
  (block done
    (auto packing (check-packed))
    (when packing (return done packing))
    (when (or (fat-mount (- n 1)) (fat-mount 511) (fat-mount 0x400001)) (return done 1))
    (unless (= (fat-mount n) (? (= n 0x400000) 16 12)) (return done 2))
    (auto mirror (+ fat-table fat-stride 5))
    (auto original (rd mirror))
    (wr mirror (^ original 1))
    (when (fat-mount n) (return done 26))
    (wr mirror original)
    (unless (fat-mount n) (return done 27))
    (when (fat-lookup (addr wrong-drive)) (return done 3))
    (auto reads (check-read (fat-lookup (addr seed))))
    (when reads (return done reads))
    (auto dirs (check-dirs))
    (when dirs (return done dirs))
    (auto trunc (check-truncate))
    (? trunc trunc (check-write))))

(fn dos-main ((n i64)) -> i64
  (auto result (fat-tests n))
  (unsafe
    (x86::out8 0xe9 (->u8 result))
    (x86::out32 0xf4 (? result (->u32 1) (->u32 0))))
  0)

(include "../../src/boot.sl")
