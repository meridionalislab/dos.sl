; Copyright (c) 2026 David Lucius Severus

; a conventional ram drive reserves paragraphs above the application
; arena. keep its ceiling consistent across all top-level guest loads.
; only the bios-reported span below the ebda belongs to dos.
(fn conventional-kib () -> i64
  (let ((kb (rd16 0x413))) (? (and (>= kb 512) (<= kb 640)) kb 640)))
(static conventional-top i64 (declare (mutable)) 0xa000)
(static psp i64 (declare (mutable)) 0x1000)
(static return-code i64 (declare (mutable)) 0)
(static allocation-policy i64 (declare (mutable)) 0)
; each guest block starts one paragraph after its arena header
; validate the next address before following a guest supplied length
(fn mcb-address ((s i64)) -> i64 (cpu-address s 0))
(fn mcb-size ((s i64)) -> i64 (rd16 (+ (mcb-address s) 3)))
(fn mcb-owner ((s i64)) -> i64 (rd16 (+ (mcb-address s) 1)))
(fn mcb-write ((s i64) (owner i64) (size i64)) -> i64
  (let ((p (mcb-address s)))
    (wr p (? (= (mcb-next s size) conventional-top) 90 77))
    (wr16 (+ p 1) owner) (wr16 (+ p 3) size)))
(fn mcb-follow ((s i64)) -> i64
  (let ((next (mcb-next s (mcb-size s))))
    (? (or (> next conventional-top) (/= (rd (mcb-address s)) (? (= next conventional-top) 90 77))) 0 next)))
(fn mcb-span ((s i64)) -> i64
  (do ((end (mcb-follow s) (mcb-follow end)))
      ((or (= end 0) (= end conventional-top) (mcb-owner end))
       (? (= end 0) -1 (- end (+ s 1))))))
(fn mcb-take ((s i64) (span i64) (need i64)) -> i64
  (when (> span need)
    (mcb-write (mcb-next s need) 0 (mcb-remainder span need)))
  (mcb-write s psp need)
  (+ s 1))
(fn arena-request ((op i64) (need i64) (es i64)) -> i64
  (block found
    (do ((s 0x0fff (mcb-follow s))
         (best 0 (? (mcb-owner s) best (let ((span (mcb-span s))) (? (> span best) span best)))))
        ((or (= s 0) (= s conventional-top))
         (cond ((= s 0) -7) ((/= op 0x48) -9) (t (cpu-set 3 best) -8)))
      (when (= (mcb-follow s) 0) (return found -7))
      (when (? (= op 0x48) (= (mcb-owner s) 0) (= es (+ s 1)))
        (when (= op 0x49)
          (unless (mcb-owner s) (return found -9))
          (wr (+ 0x5f1000 es) 0)
          (mcb-write s 0 (mcb-size s)) (return found 0))
        (let ((span (mcb-span s)))
          (when (< span 0) (return found -7))
          (when (>= span need) (return found (mcb-take s span need)))
          (? (= op 0x48) (mcb-write s 0 span)
            (progn (cpu-set 3 span) (return found -8))))))))

; scan complete extents so the second header never becomes a candidate
(fn mcb-fit ((need i64) (strategy i64)) -> i64
  (block found
    (do ((s 0x0fff (mcb-follow s))
         (candidate 0 (? (and (= (mcb-owner s) 0) (>= (mcb-size s) need)
                             (or (= candidate 0) (= strategy 2)
                                 (< (mcb-size s) (mcb-size candidate)))) s candidate)))
        ((or (= s 0) (= s conventional-top)) (? (= s 0) 0 candidate))
      (when (= (mcb-follow s) 0) (return found 0))
      (unless (mcb-owner s)
        (let ((span (mcb-span s)))
          (when (< span 0) (return found 0))
          (mcb-write s 0 span)
          (when (and (= strategy 0) (>= span need)) (return found s)))))))
(fn allocate-block ((need i64)) -> i64
  (let ((s (mcb-fit need allocation-policy)))
    (? (= s 0) (arena-request 0x48 need 0)
      (let ((span (mcb-size s)))
        (? (and (= allocation-policy 2) (> span need))
          (let ((start (- (+ s span) need)))
            (mcb-write s 0 (- start s 1))
            (mcb-take start need need))
          (mcb-take s span need))))))
(fn release-process ((owner i64)) -> i64
  (do ((s 0x0fff (mcb-follow s))) ((or (= s 0) (= s conventional-top)) 0)
    (when (= (mcb-owner s) owner) (mcb-write s 0 (mcb-size s)))))
