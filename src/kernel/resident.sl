; Copyright (c) 2026 David Lucius Severus

; preserve only blocks owned by programs which stayed resident. the
; backing copy starts at 600000h, outside the guest bus and batch areas.
; validate the whole chain before replacing the previous snapshot.
(static transient-base i64 (declare (mutable)) 0x1000)
(static transient-end i64 (declare (mutable)) 0xa000)
(fn resident-gap ((start i64) (stop i64)) -> i64
  (when (< start stop)
    (let ((p (+ 0x600000 (* start 16))))
      (wr p (? (= stop conventional-top) 90 77))
      (wr16 (+ p 3) (- stop (+ start 1)))
      (when (> (- stop (+ start 1)) (- transient-end transient-base))
        (set transient-base (+ start 1)) (set transient-end stop)))) 0)
(fn resident-blocks ((s i64) (gap i64)) -> i64
  (? (= s conventional-top) (resident-gap gap s)
    (let* ((owner (mcb-owner s)) (next (mcb-follow s))
           (keep (and (>= owner 0x1000) (< owner conventional-top) (rd (+ 0x5f1000 owner)))))
      (when keep
        (resident-gap gap s)
        (copy-bytes (+ 0x600000 (* s 16)) (mcb-address s) (* 16 (- next s))))
      (musttail resident-blocks next (? keep next gap)))))
(fn resident-save () -> i64
  (block done
    (unless resident-active (return done 0))
    (do ((s 0x0fff (mcb-follow s))) ((= s conventional-top) 0)
      (unless s (return done -7)))
    ; save the final chain as well as installations, so uninstalling a
    ; handler via ah=25h and ah=49h survives the next guest reset.
    (copy-bytes 0x600000 0x800000 1024)
    (zero-bytes 0x600088 12)
    ; 0fff:0000 through the end of conventional RAM, in aligned words.
    (dotimes (i 73730) (region-at resident-data u64 (+ i 8190) 0))
    (set transient-base 0x1000) (set transient-end 0x1000)
    (resident-blocks 0x0fff 0x0fff)))
(fn resident-restore () -> i64
  (? resident-active
    (progn
      ; A resident copy has the same offset as its guest destination.
      ; Retain the byte dispatcher when an EMS mapping can be live.
      (? (ems-active)
        (copy-bytes 0x80fff0 0x60fff0 (* 16 (- conventional-top 0x0fff)))
        (progn
          (dotimes (i 24578)
            (when (< (+ 8190 i) (* 2 conventional-top))
              (region-at guest-low u64 (+ 8190 i) (region-at resident-data u64 (+ 8190 i)))))
          (dotimes (i 49152)
            (when (< (+ 32768 i) (* 2 conventional-top))
              (region-at guest-middle u64 i (region-at resident-data u64 (+ 32768 i)))))
          0))
      (dotimes (i 256)
        (let ((vector (rd32 (+ 0x600000 (* i 4)))))
          (when vector (wr32 (+ 0x800000 (* i 4)) vector)))))
    (progn (set transient-base 0x1000) (set transient-end conventional-top))) 0)
(fn keep-process ((request i64) (code i64)) -> i64
  (let ((count (keep-size request)))
    (when (and (>= psp 0x1000) (< psp conventional-top))
      ; dos/proc ignores resize failure and leaves the original block.
      (when (>= (arena-request 0x4a count psp) 0)
        (wr16 (cpu-address psp 2) (+ psp count)))
      (unless resident-active (zero-bytes 0x5f1000 0xa000))
      (set resident-active 1) (wr (+ 0x5f1000 psp) 1))
    (+ 0x300 code)))
