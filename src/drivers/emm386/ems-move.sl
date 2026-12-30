; Copyright (c) 2026 David Lucius Severus

; emm386.sys, int 67h/57h. capture all fields before remapping either
; window. an expanded range is relative to the handle's page vector.
(type ems-range (-> (i64 i64 i64 i64 i64) (<?> i64)))
(fn ems-range (kind id part offset n)
  (let* ((pos (ems-origin kind part offset))
         (error (case kind
                  (0 (ems-conventional (+ pos n) (ems-frame-base)))
                  (1 (ems-expanded (? (ems-valid id) (rd16 (+ (ems-row id) 2)) -1)
                                   part offset n))
                  (otherwise 0x98))))
    (? error (<-> error) (pure pos))))

; use the first two frame slots as temporary views. the saved map
; stays intact and is rebound before returning control to the caller.
(fn ems-view ((row i64) (pos i64) (slot i64)) -> i64
  (? (= row 0) (+ (ems-bus) pos)
    (let ((page (rd16 (ems-vector row (/ pos 16384)))) (seg (ems-segment slot)))
      (? (frame-bind seg page) (+ (ems-bus) (* seg 16) (% pos 16384)) 0))))

(fn ems-copy-run ((from i64) (to i64) (n i64) (mode i64)) -> i64
  (cond ((< mode 0) (dotimes (i n) (wr (- to i) (rd (- from i)))))
        ((= mode 0) (copy-bytes to from n))
        (t (dotimes (i n)
             (let ((x (rd (+ from i))) (y (rd (+ to i))))
               (wr (+ to i) x) (wr (+ from i) y))))) 0)

(fn ems-transfer ((left i64) (right i64) (from i64) (to i64) (n i64) (mode i64)) -> i64
  (? (= n 0) 0
    (let* ((size (ems-chunk from to n mode)) (step (? (< mode 0) (- 0 size) size))
           (dst (ems-view right to 1)) (src (ems-view left from 0)))
      (? (and src dst)
        (progn (ems-copy-run src dst size mode)
               (musttail ems-transfer left right (+ from step) (+ to step) (- n size) mode))
        0xa3))))

(fn ems-perform ((op i64) (n i64) (left i64) (right i64) (from i64) (to i64)) -> i64
  (declare (noinline))
  (let* ((same (= left right)) (overlap (and same (ems-intersects from to n)))
         (back (and overlap (< from to))))
    ; the original compares the remaining dx with zero after validation.
    ; for different address spaces it still contains the caller's dx.
    (cond ((and overlap op) 0x97)
          ((and same (= from to)) 0x92)
          ((and (not same) (= (cpu-get 2) 0)) 0x92)
          (t (let* ((start (? back (- n 1) 0))
                    (rc (ems-transfer left right (+ from start) (+ to start) n (? back -1 op))))
               (when left (frame-bind (ems-segment 0) (ems-bound 0)))
               (when right (frame-bind (ems-segment 1) (ems-bound 1)))
               ; forward conventional moves clear the overlap warning.
               (? (and (= rc 0) overlap (or back left)) 0x92 rc))))))

(fn ems-move ((op i64)) -> i64
  (declare (noinline))
  (let* ((n (+ (ems-in 0) (* 65536 (ems-in 2))))
         (a (& (ems-in 4) 255)) (b (& (ems-in 11) 255))
         (x (ems-in 5)) (y (ems-in 12))
         (p (ems-in 9)) (q (ems-in 16)) (u (ems-in 7)) (v (ems-in 14)))
    (cond ((> op 1) 0x8f) ((= n 0) 0) ((> n 0x100000) 0x96)
          ; expanded exchanges reject overlap even before handle validation.
          ((and op (& a b) (= x y)
                (ems-intersects (ems-origin 1 p u) (ems-origin 1 q v) n)) 0x97)
          (t (let ((left (? a (ems-row x) 0)) (right (? b (ems-row y) 0)))
               (match ((inst combine <?> i64 i64 i64)
                        (lambda (src) (partial ems-perform op n left right src))
                        (ems-range a x p u n) (ems-range b y q v n))
                 ((<-> error) error) ((<+> status) status)))))))
