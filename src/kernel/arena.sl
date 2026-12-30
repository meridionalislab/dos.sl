; Copyright (c) 2026 David Lucius Severus

; boxed sum values live for one command
; only the outer command loop can reclaim the arena
(static frontier u64 (declare (mutable)) 0x1400000)
(fn reserve ((bytes u64) (alignment u64)) -> VirtAddr
  (? (or (= alignment 0) (> alignment 0x400000) (/= (& alignment (- alignment 1)) 0))
    (virt-address 0)
    (let* ((mask (- alignment 1)) (base (& (+ frontier mask) (! mask))))
      (? (or (> base 0x1700000) (> bytes (- (->u64 0x1700000) base)))
        (virt-address 0)
        (progn (set frontier (+ base bytes)) (virt-address base))))))
(fn release ((p VirtAddr)) -> Unit (unit))
(fn panic ((code u64) (detail u64)) -> Unit
  (x86::out8 0xe9 33))
(platform (allocate reserve) (deallocate release) (panic panic))
