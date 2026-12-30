; Copyright (c) 2026 David Lucius Severus

(include "keyb-rules.sl")
(static key-keyb (Str 8) "KEYB")
; keep a private validated copy of the active translation tables.
; guest code sees the equivalent shared data area through int 2fh.
(static kb-table (Array u8 2048) (declare (mutable)))
(static kb-size i64 (declare (mutable)) 0)
(static kb-national i64 (declare (mutable)) 0)
(static kb-dead i64 (declare (mutable)) 0)
(static kb-extra i64 (declare (mutable)) 0)
(static kb-last i64 (declare (mutable)) 0)
(static kb-alt i64 (declare (mutable)) 0)
(static kb-num i64 (declare (mutable)) 0)
(fn kb-field ((offset i64)) -> i64 (rd16 (+ (addr kb-table) offset)))
(fn kb-section ((offset i64)) -> i64 (+ (addr kb-table) (- (kb-field offset) 0x10dc)))
(fn kb-mirror () -> i64
  (when kb-size (copy-bytes 0x8044dc (addr kb-table) kb-size)) 0)

; section and state lengths were checked while preparing the table.
; bound even a sparse table by its declared byte length. dos 4.00 sp
; includes a count of 16 for a table with only 15 complete records.
(fn kb-state ((p i64) (id i64)) -> i64
  (let ((n (rd16 p)))
    (cond ((= n 0) 0) ((= (rd (+ p 2)) id) p)
          (t (musttail kb-state (+ p n) id)))))
(fn kb-pair ((p i64) (end i64) (stride i64) (count i64) (scan i64)) -> i64
  (cond ((or (= count 0) (> (+ p stride) end)) 0)
        ((= (rd p) scan) (+ p 1))
        (t (musttail kb-pair (+ p stride) end stride (- count 1) scan))))
(fn kb-xlat ((tab i64) (end i64) (scan i64)) -> i64
  (let ((n (? (<= (+ tab 2) end) (rd16 tab) 0)))
    (? (or (< n 5) (> (+ tab n) end)) 0
      (let* ((opts (rd (+ tab 2))) (width (kb-entry-width opts))
             (low (rd (+ tab 3))) (limit (+ tab n))
             (p (cond ((& opts 64) (kb-pair (+ tab 4) limit (+ width 1) low scan))
                      ((and (>= scan low) (<= scan (rd (+ tab 4))))
                       (+ tab 5 (* (- scan low) width)))
                      (t 0))))
        (? (and p (<= (+ p width) limit))
          (kb-character opts scan (rd16 p))
          (musttail kb-xlat limit end scan))))))
(fn kb-lookup ((section i64) (id i64) (scan i64) (op i64)) -> i64
  (let ((p (kb-state (+ section 4) id)))
    (cond ((= p 0) 0)
          ((= op 7) (rd16 (+ p 5)))
          ((= op 6)
           (let ((q (kb-pair (+ p 9) (+ p (rd16 p)) 3 (rd16 (+ p 7)) scan)))
             (? (and q (= (rd q) 5)) (- 0 (rd (+ q 1))) 0)))
          (t (kb-xlat (+ p 7) (+ p (rd16 p)) scan)))))
(fn kb-translate ((id i64) (scan i64) (op i64)) -> i64
  (let ((specific (? (= op 6) 0 (kb-lookup (kb-section 28) id scan op))))
    (? specific specific (kb-lookup (kb-section 36) id scan op))))

; all release layouts set exit_if_found. goto displacements are forward
; offsets. a failed accent composition emits its error character first.
; a negative result encodes a dead key, zero selects the firmware map.
(fn kb-logic ((pc i64) (end i64) (skip i64) (flags i64) (scan i64) (error i64)) -> i64
  (? (>= pc end) error
    (let* ((code (rd pc)) (op (ash code -4)) (next (+ pc (kb-step op)))
           (arg (rd (+ pc 1))))
      (cond ((> next end) error)
            ((or (< op 4) (= op 8))
             (let ((mask (? (= op 8) (rd16 (+ pc 1)) arg)))
               (musttail kb-logic next end (kb-branch op skip (kb-test code mask flags)) flags scan error)))
            (skip (musttail kb-logic next end skip flags scan error))
            ((= code 144) (musttail kb-logic (+ next (rd16 (+ pc 1))) end 0 flags scan error))
            ((= code 145) -256)
            ((= code 146) error)
            ((= op 11) (musttail kb-logic next end 0 (& flags 0xffffffffff) scan error))
            ((= op 7) (musttail kb-logic next end 0 flags scan (* 65536 (kb-translate arg scan op))))
            ((or (= op 4) (= op 6))
             (let ((found (kb-translate arg scan op)))
               (cond ((< found 0) found)
                     (found (+ error found))
                     (t (musttail kb-logic next end 0 flags scan error)))))
            (t (musttail kb-logic next end 0 flags scan error))))))

(fn kb-deliver ((word i64)) -> i64
  (set kb-last word)
  (? (and word (= (& word 255) 0)) 256 (& word 255)))
(fn kb-pop () -> i64
  (let ((word kb-extra)) (set kb-extra 0) (kb-deliver word)))
(fn kb-key ((scan i64) (prefix i64) (bits i64) (fallback i64)) -> i64
  (cond ((= scan 56) (set kb-alt (+ 1 prefix)) 0)
        ((= scan 184) (set kb-alt 0) 0)
        ((= scan 69) (set kb-num (^ kb-num 1)) 0)
        ((or (>= scan 128) (= scan 29) (= scan 42) (= scan 54) (= scan 58)) 0)
        ((and kb-alt (& bits 4) (or (= scan 59) (= scan 60)))
         (set kb-national (= scan 60)) (set kb-dead 0) 0)
        (t (let* ((logic (+ (addr kb-table) 47))
                  (flags (kb-flags bits kb-alt prefix kb-num kb-dead))
                  (value (? kb-national (kb-logic (+ logic 4) (+ logic (rd16 logic)) 0 flags scan 0) 0))
                  (plain (? (and fallback (not kb-alt)) (+ (* 256 scan) fallback) 0))
                  (word (? (& value 65535) (& value 65535) plain)))
             (set kb-dead (? (< value -1) (& (- 0 value) 255) 0))
             (cond ((< value 0) 0)
                   ((> value 65535) (set kb-extra word) (kb-deliver (ash value -16)))
                   (t (kb-deliver word)))))))
