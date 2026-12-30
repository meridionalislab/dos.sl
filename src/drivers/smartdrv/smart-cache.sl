; Copyright (c) 2026 David Lucius Severus

; the first 40 bytes match int13$ioctl_read. a nonzero capacity publishes
; smartaar. two dwords hold the resident bases. a third gives the
; sector count of an optional, explicitly attached primary slave.
(include "smartdrv-rules.sl")
(fn smart-active () -> i64 (rd16 0x9ec01a))
(fn smart-clear () -> i64 (zero-bytes 0x9ec500 20) (wr32 0x9ec01c 0))
(fn smart-tag ((i i64)) -> i64 (+ 0x9ec040 (* 4 i)))
(fn smart-find ((track i64) (i i64) (used i64)) -> i64
  (? (or (>= i used) (= (rd32 (smart-tag i)) track)) i
    (musttail smart-find track (+ i 1) used)))

; TODO: flush dirty tracks on int 1ch ticks when write-behind is enabled.

; the disk and its write-through cache share resident sectors. keep direct
; track references so writes through other dos paths stay visible. lock
; freezes only the lines present at the time of the request. new tracks
; compete for the remaining slots in most-recently-used order.
(fn smart-track ((track i64)) -> i64
  (declare (noinline))
  (let* ((capacity (smart-active)) (used (rd16 0x9ec01c)) (locked (rd16 0x9ec01e))
         (i (smart-find track 0 used)) (line (? (< i used) (rd32 (smart-tag i)) track)))
    (when (and (>= i locked) (< locked capacity))
      (do ((j (smart-slot i capacity) (- j 1))) ((<= j locked) 0)
        (wr32 (smart-tag j) (rd32 (smart-tag (- j 1)))))
      (wr32 (smart-tag locked) line)
      (when (and (= i used) (< used capacity)) (wr16 0x9ec01c (+ used 1))))
    line))

; the caller has validated the entire range. a cross-track transfer also
; fills each subsequent track. the shared resident bytes are contiguous.
(fn smart-window ((disk i64) (n i64)) -> i64
  (declare (noinline))
  (let ((base (& disk 0xff000000)))
    (? (and (> n 0) (rd 0x9ec002)
             (or (= base (rd32 0x9ec028)) (= base (rd32 0x9ec02c))))
      (let* ((offset (% (- disk base) 32256)) (start (- disk offset))
             (hit (smart-track start)))
        (do ((next (+ start 32256) (+ next 32256))) ((>= next (+ disk n)) 0)
          (smart-track next))
        (+ hit offset))
      disk)))
