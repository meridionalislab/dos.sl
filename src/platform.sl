; Copyright (c) 2026 David Lucius Severus

; Ordinary metal for the loader, mx wrapper and standalone hardware tests.
; This adapter is never included in the strict DOS translation unit.
(macro processor (syntax-rules () ((_ operation) (unsafe operation))))
(macro port-io (syntax-rules () ((_ body ...) (unsafe body ...))))
(macro addr (syntax-rules () ((_ s) (unsafe (ptr->i s)))))
; NOTE: ^# marks a volatile pointer. at* reads one element, or writes it
; when given a value. byte accesses also work for unaligned dos fields.
(fn rd ((p i64)) -> i64 (unsafe (->i64 (at* (i->ptr (^# u8) p) 0))))
(fn wr ((p i64) (v i64)) -> i64
  (unsafe (at* (i->ptr (^# u8) p) 0 (->u8 (& v 255)))) 0)

; Shared helpers use the same element widths as their strict counterparts.
(macro region-at (syntax-rules ()
  ((_ name element i value ...)
   (unsafe (at* (i->ptr (^# element) name) i value ...)))))
(static sys i64 0x9efe00)
(static format i64 0x9efd00)
(static fdisk i64 0x9efc00)
(static cpu-cells i64 0x910000)
(static guest-low i64 0x800000)
(static guest-high i64 0x8f0000)
(static primary-live i64 0x1000000)
(static primary-shadow i64 0x1800000)
(static secondary-live i64 0x2000000)
(static secondary-shadow i64 0x2400000)
(include "memory.sl")
(fn frame-reset () -> i64 0)
(fn boot-copy ((start i64) (n i64)) -> i64 (copy-bytes 0x1000000 start n))
