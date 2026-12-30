; Copyright (c) 2026 David Lucius Severus

(fn serial-start () -> i64
  (port-io
    (x86::out8 0x3f9 0) (x86::out8 0x3fb 128)
    (x86::out8 0x3f8 1) (x86::out8 0x3f9 0)
    (x86::out8 0x3fb 3) (x86::out8 0x3fa 7) (x86::out8 0x3fc 11))
  0)
(fn serial-send ((c i64)) -> i64
  (port-io
    (do () ((/= (& (->i64 (x86::in8 0x3fd)) 32) 0) 0) (x86::pause))
    (x86::out8 0x3f8 (->u8 c))
    (x86::out8 0xe9 (->u8 c)))
  0)
