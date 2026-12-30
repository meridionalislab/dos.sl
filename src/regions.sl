; Copyright (c) 2026 David Lucius Severus

; The same half-open intervals drive the image contracts and both
; byte dispatchers. Byte operations also cover unaligned DOS fields.
; No general physical address conversion is available to DOS.
(macro port-io (syntax-rules () ((_ body ...) (progn body ...))))
(macro processor (syntax-rules () ((_ operation) operation)))
(macro dos-layout (syntax-rules ()
  ((_ ((id lo hi a) ...) ((rom first limit) ...) rest ...)
   (progn
     (image
       (memory-region id (base lo) (bytes (- hi lo)) (align a)
         (access read-write) (lifetime image) (aliases none)) ...
       (memory-region rom (base first) (bytes (- limit first)) (align 1)
         (access read) (lifetime image) (aliases none)) ...
       rest ...)
     (fn rd ((address i64)) -> i64
       (declare (noinline))
       (auto p (? (and (>= address 0x840000) (< address 0x8f0000)) (frame-address address) address))
       (cond ((>= p 0x6000000) (bank-read (- p 0x6000000)))
             ((and (>= p lo) (< p hi)) (->i64 (region-at id u8 (- p lo)))) ...
             ((and (>= p first) (< p limit)) (->i64 (region-at rom u8 (- p first)))) ...
             (t 0)))
     ; A virtual static handle has a zero sentinel before the next slot.
     (fn string-room ((p i64)) -> i64
       (declare (noinline))
       (cond ((>= p 0x6000000) (- 16384 (& p 16383)))
             ((and (>= p 0x900000) (< p 0x900080)) (- 0x900080 p))
             ((and (>= p 0x900100) (< p 0x900d00)) (- 256 (& p 255)))
             ((and (>= p 0x800000) (< p 0x900000)) (- 0x900000 p))
             ((and (>= p lo) (< p hi)) (- hi p)) ...
             (t 0)))
     (fn wr ((address i64) (v i64)) -> i64
       (declare (noinline))
       (auto p (? (and (>= address 0x840000) (< address 0x8f0000)) (frame-address address) address))
       (cond ((and (>= p lo) (< p hi))
              (region-at id u8 (- p lo) (->u8 (& v 255))) 0) ...
             ((>= p 0x6000000) (bank-write (- p 0x6000000) v))
             (t 0)))))))

; Copy a checked Multiboot module before its pages can enter the EMS pool.
(macro module-copy (syntax-rules ()
  ((_ high limit extent words)
    (fn boot-copy ((start i64) (n i64)) -> i64
      (block fail
        (unless (and (>= n 512) (<= n 0x400000) (>= start high)
                     (<= start (- limit n))) (return fail 0))
        (dotimes (i n)
          (auto k (+ (- start high) i))
          (when (or (< k 0) (>= k extent) (< i 0) (>= i 0x400000)) (return fail 0))
          (region-at primary-live u8 i (region-at expanded-high u8 k)))
        n)))))
(with-high-memory module-copy)
