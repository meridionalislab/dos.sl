; Copyright (c) 2026 David Lucius Severus

; use the same boot path as the native kernel
(image (target x86-64) (origin 0x100000) (entry "boot32")
  (section ".multiboot" (align 4) (keep))
  (section ".bss" (align 4096) (zero))
  (stack "bootstrap" 16384) (stack "kernel" 524288)
  (assert (<= (address "kernel.end") 0x400000) "reserve memory for the test vectors"))

(include "../../src/platform.sl")
(include "../../src/drivers/ata/ata.sl")
(include "../../src/kernel/cpu/cpu.sl")

; each record supplies a budget and expected stop reason
; two register images precede the flags mask and program
; a zero length program resumes the previous machine state
(fn cpu-case ((p i64)) -> i64
  (auto length (rd16 (+ p 70)))
  (block failed
    (when (> length 56) (return failed 1))
    (when length
      (cpu-reset)
      (zero-bytes 0x800000 1024)
      (dotimes (index 16) (cpu-set index (rd16 (+ p 4 (* index 2)))))
      (dotimes (index length)
        (wr (cpu-address (cpu-get 9) (+ (cpu-get 12) index)) (rd (+ p 72 index)))))
    (auto status (cpu-run (rd16 p)))
    (when (/= (& status 65535) (rd16 (+ p 2))) (return failed 2))
    (dotimes (index 16)
      (auto mask (? (= index 13) (rd16 (+ p 68)) 65535))
      (auto expected (rd16 (+ p 36 (* index 2))))
      (when (& mask (^ expected (cpu-get index))) (return failed (+ index 3))))
    0))

(fn cpu-tests ((n i64)) -> i64
  (block done
    (when (/= (% n 128) 0) (return done 1))
    (dotimes (index (/ n 128))
      (auto failure (cpu-case (+ 0x1000000 (* index 128))))
      (when failure (return done (+ (* index 256) failure))))
    0))

(fn dos-main ((n i64)) -> i64
  (auto result (cpu-tests n))
  (unsafe
    (dotimes (i 4) (x86::out8 0xe9 (->u8 (& (ash result (* -8 i)) 255))))
    (x86::out32 0xf4 (? result (->u32 1) (->u32 0))))
  0)

(include "../../src/boot.sl")
