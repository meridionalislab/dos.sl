; Copyright (c) 2026 David Lucius Severus

; each transition takes a cell number and returns the next position
(fn next-cell ((p i64) (c i64)) -> i64
  (cond ((= c 13) (row-home p))
        ((= c 10) (+ p 80))
        ((= c 8) (? (= p 0) 0 (- p 1)))
        ((= c 9) (+ p (- 8 (% p 8))))
        ((= c 7) p)
        (t (+ p 1))))

; the adapter owns the vga cursor and mirrors output to the uart
(static cursor i64 (declare (mutable)) 0)
(fn move-cursor ((p i64)) -> i64
  (set cursor p)
  (progn
    (x86::out8 0x3d4 14) (x86::out8 0x3d5 (->u8 (/ p 256)))
    (x86::out8 0x3d4 15) (x86::out8 0x3d5 (->u8 (% p 256))))
  0)
(include "../ansi/ansi.sl")
(fn clear-screen () -> i64 (ansi-clear))
(fn plain-char ((c i64)) -> i64
  (let ((p (next-cell cursor c)))
    (unless (or (= c 13) (= c 10) (= c 7) (= c 8) (= c 9))
      (wr16 (+ 0xb8000 (* 2 cursor)) (+ 0x700 c)))
    (when (>= p 2000)
      (copy-bytes 0xb8000 0xb80a0 3840)
      (dotimes (i 80) (wr16 (+ 0xb8f00 (* 2 i)) 0x720)))
    (move-cursor (after-scroll p))))
; the column belongs to dos and survives a program exit inside a batch
(static dos-column i64 (declare (mutable)) 0)
(fn console-char ((c i64)) -> i64
  (declare (noinline))
  (when (= c 13) (set dos-column 0))
  (serial-send c)
  (? ansi-enabled (ansi-output c) (plain-char c)))
; a command releases its output buffer before the next prompt
(static redirect i64 (declare (mutable)) -1)
(fn emit-char ((c i64)) -> i64
  (? (< redirect 0) (console-char c)
    (progn
      (when (< redirect 0x100000) (wr (+ 0x1700000 redirect) c))
      (set redirect (+ redirect 1)) 0)))
(fn crlf () -> i64 (emit-char 13) (emit-char 10))
; Only publish complete strings. A missing terminator yields no output.
(fn terminated-length ((p i64)) -> i64
  (declare (noinline))
  (let ((room (string-room p)))
    (do ((i 0 (+ i 1)))
        ((or (>= i room) (= (rd (+ p i)) 0)) (? (< i room) i -1)))))
(fn write-str ((p i64)) -> i64
  (declare (noinline))
  (auto n (terminated-length p))
  (when (> n 0) (dotimes (i n) (emit-char (rd (+ p i))))) 0)
(macro say (syntax-rules () ((_ s)
  (block done
    (dotimes (i (len s))
      (auto c (at s i))
      (when (= c 0) (return done 0))
      (emit-char c))
    0))))
(fn fill-spaces ((n i64)) -> i64 (when (> n 0) (dotimes (i n) (emit-char 32))) 0)
(fn decimal ((n i64) (width i64) (pad i64)) -> i64
  (let* ((digits (do ((v n (/ v 10)) (k 1 (+ k 1))) ((< v 10) k)))
         (scale (do ((k 1 (* k 10))) ((> k (/ n 10)) k))))
    (when (> width digits) (dotimes (i (- width digits)) (emit-char pad)))
    (do ((k scale (/ k 10))) ((= k 0) 0) (emit-char (+ 48 (% (/ n k) 10))))))

; translate set one make codes using the us keyboard layout
(static scan-us (Str 64) "\0\e1234567890-=\b\tqwertyuiop[]\r\0asdfghjkl;'\x60\0\\zxcvbnm,./\0*\0 ")
(static scan-shift (Str 64) "\0\e!@#$%^&*()_+\b\tQWERTYUIOP{}\r\0ASDFGHJKL:\"~\0|ZXCVBNM<>?\0*\0 ")
(static modifiers i64 (declare (mutable)) 0)
(fn key-state ((s i64) (scan i64)) -> i64
  (cond ((or (= scan 42) (= scan 54)) (| s 1))
        ((or (= scan 170) (= scan 182)) (& s 6))
        ((= scan 58) (^ s 2))
        ((= scan 29) (| s 4))
        ((= scan 157) (& s 3))
        (t s)))
(fn decode-key ((scan i64) (s i64)) -> i64
  (? (or (< scan 0) (> scan 57)) 0
    (let* ((lo (at scan-us scan))
           (alpha (and (>= lo 97) (<= lo 122)))
           (upper (^ (& s 1) (? alpha (& (ash s -1) 1) 0))))
      (cond ((and (& s 4) alpha) (- lo 96))
            (upper (at scan-shift scan))
            (t lo)))))
; an absent uart returns all ones and must not starve the keyboard
(fn serial-ready () -> i64
  (let ((line (->i64 (x86::in8 0x3fd)))) (and (/= line 255) (& line 1))))
(fn keyboard-ready () -> i64 (or kb-extra ansi-left (& 1 (->i64 (x86::in8 0x64)))))
(static scan-prefix i64 (declare (mutable)) 0)
(fn keyboard-key ((scan i64)) -> i64
  (auto prefix scan-prefix)
  (set scan-prefix (= scan 224))
  (unless (and ansi-enabled prefix (or (= scan 42) (= scan 170)))
    (set modifiers (key-state modifiers scan)))
  (auto plain (decode-key scan modifiers))
  (auto c (? kb-size (kb-key scan prefix modifiers plain) plain))
  (cond ((not ansi-enabled) c)
        ((and prefix (= scan 55)) (? (& modifiers 4) (ansi-key 0x7200) 0))
        (c (ansi-key c))
        ((and (>= scan 59) (<= scan 68))
          (let ((delta (cond ((& modifiers 4) 35) ((& modifiers 1) 25) (t 0))))
            (ansi-key (* 256 (+ scan delta)))))
        ((and (or (= scan 87) (= scan 88)) (not ansi-legacy))
          (ansi-key (* 256 (+ scan 46))))
        ((and (>= scan 71) (<= scan 83))
          (ansi-key (+ (* 256 scan) (? (and prefix ansi-extended (not ansi-legacy)) 224 0))))
        (t 0)))
(fn poll-input ((f6 i64)) -> i64
  (set kb-last 0)
  (cond (kb-extra (kb-pop))
        (ansi-left (ansi-pop))
        ((serial-ready) (ansi-key (->i64 (x86::in8 0x3f8))))
        ((keyboard-ready)
         (let ((scan (->i64 (x86::in8 0x60))))
           (? (and f6 (= scan 64)) 26 (keyboard-key scan))))
        (t 0)))
(fn poll-key () -> i64 (poll-input 0))
(fn read-input ((f6 i64)) -> i64
  (declare (noinline))
  (do ((c (poll-input f6) (poll-input f6))) (c (& c 255)) (x86::pause)))
(fn read-key () -> i64 (read-input 0))
(fn edit-byte ((p i64) (limit i64) (n i64) (c i64)) -> i64
  (cond ((= c 0) (when ansi-left (ansi-pop)) n)
        ((= c 27) (crlf) 0)
        ((or (= c 8) (= c 127))
          (? n (progn (emit-char 8) (emit-char 32) (emit-char 8) (- n 1)) n))
        ((< c 32) n)
        ((>= n limit) (emit-char 7) n)
        (t (wr (+ p n) c) (emit-char c) (+ n 1))))
(fn input-line ((p i64) (limit i64)) -> i64
  (declare (noinline))
  (do ((n 0 (edit-byte p limit n c)) (c (read-key) (read-key)))
      ((or (= c 13) (= c 10) (= c 3))
       (let ((length (? (= c 3) 0 n))) (wr (+ p length) 0) (crlf) length))))
