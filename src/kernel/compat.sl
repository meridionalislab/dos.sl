; Copyright (c) 2026 David Lucius Severus

; dos/macro userget and userset keep one local record across processes.
(static local-user (Array u8 16) (declare (mutable))
  (arr (32 32 32 32 32 32 32 32 32 32 32 32 32 32 32 0)))
(static local-number i64 (declare (mutable)) 0)
(fn user-name ((op i64) (cx i64) (dx i64)) -> i64
  (case op
    (0 (cpu-set 1 local-number)
       (dotimes (i 16)
         (cpu-put-byte (data-address (+ dx i)) (rd (+ (addr local-user) i)))) 0)
    (1 (dotimes (i 15)
         (wr (+ (addr local-user) i) (cpu-byte (data-address (+ dx i)))))
       (set local-number cx) 0)
    (otherwise -1)))

; dos/misc setdpb only changes the fields constructed from the bpb.
; snapshot inputs first so the two guest buffers can overlap.
(fn bpb-shift ((n i64) (shift i64)) -> i64
  (? (or (= n 0) (& n 1)) shift (musttail bpb-shift (ash n -1) (+ shift 1))))
(fn dpb-word ((base i64) (offset i64) (v i64)) -> i64
  (cpu-write (cpu-address (cpu-get 8) (+ base offset)) 1 v))
(fn dpb-byte ((base i64) (offset i64) (v i64)) -> i64
  (cpu-put-byte (cpu-address (cpu-get 8) (+ base offset)) v))
(fn make-dpb () -> i64
  (let* ((bp (cpu-get 5)) (si (cpu-get 6))
         (b 0x5f0200))
    (dotimes (i 25) (wr (+ b i) (cpu-byte (data-address (+ si i)))))
    (let* ((sector (rd16 b)) (unit (rd (+ b 2))) (fats (rd (+ b 5)))
           (entries (rd16 (+ b 6))) (size (rd16 (+ b 8)))
           (reserved (rd16 (+ b 3))) (fat (rd16 (+ b 11)))
           (slots (ash sector -5)) (shift (bpb-shift unit 0))
           (directory (& (+ reserved (* fats fat)) 65535))
           (first (& (+ directory (? slots (/ (& (+ entries (- slots 1)) 65535) slots) 0)) 65535))
           (data (? size (& (- size first) 65535) (& (- (rd32 (+ b 21)) first) 0xffffffff)))
           (last (+ 1 (? fats (ash data (- 0 shift)) sector))))
      (dpb-word bp 2 sector) (dpb-byte bp 8 fats)
      (when fats
        (dpb-byte bp 4 (- unit 1)) (dpb-byte bp 5 shift)
        (dpb-word bp 6 reserved) (dpb-word bp 9 entries) (dpb-word bp 11 first)
        (dpb-word bp 15 fat) (dpb-word bp 17 directory) (dpb-byte bp 23 (rd (+ b 10))))
      (dpb-word bp 13 last) (dpb-word bp 29 0) (dpb-word bp 31 65535)
      (set-al last))))
