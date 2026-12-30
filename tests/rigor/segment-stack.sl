; Copyright (c) 2026 David Lucius Severus

; the boot sector copies the stack segment into es
(asm (push ss) (pop es))
