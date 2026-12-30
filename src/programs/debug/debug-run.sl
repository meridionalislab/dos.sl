; Copyright (c) 2026 David Lucius Severus

; debug register order differs from the modr/m numbering.
(fn dbg-flag-mask ((i i64)) -> i64 (ash 1 (rd (+ (addr dbg-mask) i))))
(fn dbg-show-flags () -> i64
  (dotimes (i 8)
    (let ((on (? (& (cpu-get 13) (dbg-flag-mask i)) 1 0)))
      (dbg-name (addr dbg-flags) (+ (* 2 i) on)) (emit-char 32))) 0)
(fn dbg-flags-edit ((p i64) (seen i64)) -> i64
  (? (= (rd p) 0) 0
    (let ((index (dbg-index (addr dbg-flags) p 0 16)))
      (? (< index 0) (progn (say dbg-bad-flag) 0)
        (let ((mask (dbg-flag-mask (ash index -1))))
          (? (& seen mask) (progn (say dbg-dup-flag) 0)
            (progn (cpu-flags mask (? (& index 1) mask 0))
                   (musttail dbg-flags-edit (dbg-skip (+ p 2)) (| seen mask)))))))))
(fn dbg-pc () -> i64 (dbg-addr (cpu-get 9) (cpu-get 12)))
(fn dbg-show () -> i64
  (dotimes (i 13)
    (let ((index (rd (+ (addr dbg-reg-order) i))))
      (dbg-name (addr dbg-reg) index) (emit-char 61) (hex-word (cpu-get index)) (fill-spaces 2)
      (when (= i 7) (crlf))))
  (emit-char 32) (dbg-show-flags) (crlf)
  (dbg-unassemble (dbg-pc) 1 1))
(fn dbg-regs ((p i64)) -> i64
  (let* ((c (fold-case (rd p))) (index (dbg-register p))
         (q (skip-space (+ p (? (rd (+ p 1)) 2 1)))))
    (cond ((= c 0) (dbg-show))
          ((rd q) (dbg-bad q))
          ((and (< index 0) (or (/= c 70) (> (rd (+ p 1)) 32))) (say dbg-bad-reg) 0)
          ((= c 70) (dbg-show-flags) (emit-char 32) (emit-char 45)
           (let ((line (dbg-line 0))) (when line (dbg-flags-edit (skip-space line) 0))) 0)
          (t (dbg-name (addr dbg-reg) index) (emit-char 32) (hex-word (cpu-get index))
             (crlf) (emit-char 58)
             (let* ((line (dbg-line 0)) (r (? line (skip-space line) 0)))
               (when (and line (rd r))
                 (match (>>= (dbg-hex r) dbg-done)
                   ((<-> err) (dbg-bad err)) ((<+> v) (cpu-set index v))))) 0))))
(fn dbg-break-at ((pc i64) (n i64)) -> i64
  (cond ((= n 0) 0) ((= pc (rd32 (+ 0x9e833c (* n 4)))) 1)
        (t (musttail dbg-break-at pc (- n 1)))))
(fn dbg-string ((a i64) (n i64)) -> i64
  (let ((c (dbg-read a)))
    (? (or (= n 0) (= c 36)) 0 (progn
      (emit-char c) (musttail dbg-string (dbg-next a 1) (- n 1))))))
; let the normal 8086 interpreter execute one guest instruction. int 20h
; and dos termination return to the debugger. console output stays on
; debug's stream. bound both the run and unterminated strings.
(fn dbg-step () -> i64
  (let ((status (cpu-step)) (ah (ash (cpu-get 0) -8)))
    (cond ((= status (cpu-continue)) 0)
          ((= status 32) 1)
          ((= status 3) 2)
          ((/= status 33) 3)
          ((or (= ah 0) (= ah 76)) (? dbg-com 1 -1))
          ((= ah 2) (let ((c (& (cpu-get 2) 255))) (emit-char c) (set-al c)) 0)
          ((= ah 9) (dbg-string (dbg-addr (cpu-get 11) (cpu-get 2)) 65536) (set-al 36) 0)
          (t 3))))
(fn dbg-continue ((op i64) (count i64) (stops i64) (until i64) (i i64)) -> i64
  (declare (noinline))
  (let ((pc (dbg-pc)))
    (cond ((>= i 65536) (say dbg-error) 0)
          ((and i (dbg-break-at pc stops)) (crlf) (dbg-show))
          (t (let* ((target (? (and (= op 80) (= until 0) (= (dbg-read pc) 232))
                              (dbg-next pc 3) until))
                    (status (dbg-step)))
               (cond ((< status 0) -1)
                     ((= status 1) (copy-bytes 0x910000 0x9e8300 32) (say dbg-normal) 0)
                     ((= status 3) (say dbg-error) 0)
                     ((= status 2) (cpu-set 12 (- (cpu-get 12) 1)) (crlf) (dbg-show))
                     ((and (/= op 71) (or (= target 0) (= target (dbg-pc))))
                      (crlf) (dbg-show)
                      (? (= count 1) 0 (musttail dbg-continue op (- count 1) stops 0 (+ i 1))))
                     (t (musttail dbg-continue op count stops target (+ i 1)))))))))
(fn dbg-execute ((op i64) (count i64) (stops i64)) -> i64
  (copy-bytes 0x9e8300 0x910000 32)
  (dbg-continue op count stops 0 0))
(fn dbg-go ((p i64) (n i64)) -> i64
  (cond ((= (rd p) 0) (dbg-execute 71 0 n))
        ((>= n 10) (dbg-bad p))
        (t (match (dbg-address p (cpu-get 9))
             ((<-> e) (dbg-bad e))
             ((<+> address) (wr32 (+ 0x9e8340 (* n 4)) address)
              (musttail dbg-go (skip-space (dbg-rest address)) (+ n 1)))))))
(fn dbg-run ((op i64) (p i64)) -> i64
  (cond ((= (rd p) 61)
         (match (dbg-address (+ p 1) (cpu-get 9))
           ((<-> e) (dbg-bad e))
           ((<+> field) (cpu-set 9 (dbg-segment field)) (cpu-set 12 (dbg-offset field))
            (musttail dbg-run op (skip-space (dbg-rest field))))))
        ((= op 71) (dbg-go p 0))
        ((= (rd p) 0) (dbg-execute op 1 0))
        (t (match (>>= (dbg-hex p) dbg-done)
             ((<-> e) (dbg-bad e))
             ((<+> n) (? n (dbg-execute op n 0) (dbg-bad p)))))))
