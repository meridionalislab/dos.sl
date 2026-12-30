; Copyright (c) 2026 David Lucius Severus

; int 67h/55h and 56h. the target runs in the guest interpreter. a
; far return through the second resident stub reapplies the old list.
(fn ems-word ((seg i64) (off i64)) -> i64 (cpu-read (cpu-address seg off) 1))
(fn ems-stack-put ((off i64) (value i64)) -> i64
  (cpu-write (cpu-address (cpu-get 10) off) 1 value))

(fn ems-map-list ((row i64) (kind i64) (count i64) (seg i64) (off i64)) -> i64
  (? (= count 0) 0
    (let* ((target (ems-word seg (+ off 2))) (slot (? kind (ems-physical target) target))
           (err (ems-map row slot (ems-word seg off))))
      (? err err (musttail ems-map-list row kind (- count 1) seg (+ off 4))))))

; build the return frame below sp. a rejected map leaves sp and the
; caller's three interrupt words unchanged. frames may nest.
(fn ems-call-frame ((id i64) (kind i64) (n i64)) -> i64
  (let* ((bytes (ems-context-size)) (ss (cpu-get 10))
         (start (cpu-advance (cpu-get 4) (- 6 (ems-call-bytes bytes n))))
         (list (+ start 10 bytes)) (off (ems-in 10)) (seg (ems-in 12)))
    (ems-stack-put start 0xe4) (ems-stack-put (+ start 2) 0x500)
    (ems-stack-put (+ start 4) 0x500) (ems-stack-put (+ start 6) id)
    (ems-stack-put (+ start 8) kind)
    (dotimes (i (/ bytes 2))
      (ems-stack-put (+ start 10 (* 2 i)) (rd16 (+ 0x3810200 (* 2 i)))))
    (cpu-put-byte (cpu-address ss list) n)
    (dotimes (i (* 2 n))
      (ems-stack-put (+ list 1 (* 2 i)) (ems-word seg (+ off (* 2 i)))))
    start))

(fn ems-branch ((call i64) (kind i64) (id i64)) -> i64
  (declare (noinline))
  (let* ((n (& (ems-in 4) 255)) (old (? call (& (ems-in 9) 255) 0))
         (limit (? call (ems-call-limit (ems-windows) n old) 0)))
    (cond ((and call (= kind 2)) (ems-reg 3 (ems-call-bytes (ems-context-size) (ems-windows))))
          ((> kind 1) 0x8f) (limit limit) ((not (ems-valid id)) 0x83)
          (t (let* ((ip (ems-in 0)) (cs (ems-in 2)) (seg (ems-in 7)) (off (ems-in 5))
                    (sp (? call (ems-call-frame id kind old) (cpu-advance (cpu-get 4) 6)))
                    (error (ems-map-list (ems-row id) kind n seg off)))
               (? error error
                 (progn
                   ; the resident iret loads the new real-mode target.
                   (cpu-set 4 sp) (cpu-push (& (cpu-get 13) 0xfd4))
                   (cpu-push cs) (cpu-push ip) 0)))))))

(fn ems-call-return () -> i64
  (declare (noinline))
  (let* ((ss (cpu-get 10)) (sp (cpu-get 4)) (id (ems-word ss (+ sp 2)))
         (kind (ems-word ss (+ sp 4))) (list (+ sp 6 (ems-context-size)))
         (n (cpu-byte (cpu-address ss list))))
    (cpu-set 4 (+ list 1 (* 4 n)))
    (block bad
      (when (or (> kind 1) (>= n (ems-windows)) (not (ems-valid id))) (return bad 0xa3))
      ; the saved context restores the logical vector only. the caller's
      ; old list selects which physical windows actually change back.
      (dotimes (i (ems-windows))
        (let ((page (ems-word ss (+ sp 6 (* 2 i)))))
          (when (ems-check-raw i (ems-windows) page (ems-total)) (return bad 0xa3))
          (wr16 (+ 0x3810200 (* 2 i)) page)))
      (ems-map-list (ems-row id) kind n ss (+ list 1)) 0)))
