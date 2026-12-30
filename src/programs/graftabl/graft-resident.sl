; Copyright (c) 2026 David Lucius Severus

(include "graft-rules.sl")
(static graft-resident i64 (declare (mutable)) 0)

; mirror the firmware font on the private bus before exposing its far pointer
; an installed page takes precedence even after another program moved its vector
(fn graft-firmware () -> i64
  (let* ((vector (rd32 0x7c)) (physical (+ (* (ash vector -16) 16) (& vector 65535))))
    (when (graft-rom physical)
      (copy-bytes (+ 0x800000 physical) physical 1024)
      (unless graft-resident (wr32 0x80007c vector))) 0))

; return the original table even if the guest replaced the vector
; two word stores wrap their starting offsets independently
(fn graft-multiplex ((ax i64)) -> i64
  (when (= (ash ax -8) 0xb0)
    (let ((op (& ax 255)) (bx (cpu-get 3)))
      (when (graft-locator graft-resident op)
        (cpu-write (data-address bx) 1 0)
        (cpu-write (|> bx graft-segment-slot data-address) 1 0x200))
      (set-al (graft-reply graft-resident op)))) 0)
