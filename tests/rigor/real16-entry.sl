; Copyright (c) 2026 David Lucius Severus

; test the mode required at the original boot address
(image (target x86-64) (origin 0x7c00) (entry "start")
  (stack "probe" 512))
(boot-entry start (mode real16)
  (with-stack "probe" (unsafe (x86::out8 0xe9 65))))
