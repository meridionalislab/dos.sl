; Copyright (c) 2026 David Lucius Severus

; the original loader clears ax then places sp below the boot sector
(asm (xor ax ax) (mov 0x7c00 sp))
