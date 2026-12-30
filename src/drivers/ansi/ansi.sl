; Copyright (c) 2026 David Lucius Severus

(include "ansi-rules.sl")

; the console keeps its parser and key definitions across dos writes
(static ansi-enabled i64 (declare (mutable)) 0)
(static ansi-width i64 (declare (mutable)) 80)
(static ansi-attr i64 (declare (mutable)) 7)
(static ansi-wrap i64 (declare (mutable)) 1)
(static ansi-saved-row i64 (declare (mutable)) 0)
(static ansi-saved-col i64 (declare (mutable)) 0)
(static ansi-extended i64 (declare (mutable)) 0)
(static ansi-legacy i64 (declare (mutable)) 0)
(static ansi-state i64 (declare (mutable)) 0)
(static ansi-value i64 (declare (mutable)) 0)
(static ansi-size i64 (declare (mutable)) 0)
(static ansi-params (Array u8 254) (declare (mutable)))

; key definitions contain a length byte then a key and its replacement
; extended keys have a prefix and a scan code
(static ansi-keys (Array u8 400) (declare (mutable)))
(static ansi-used i64 (declare (mutable)) 0)
(static ansi-reply (Array u8 9) (declare (mutable)))
(static ansi-head i64 (declare (mutable)) 0)
(static ansi-left i64 (declare (mutable)) 0)

(fn ansi-install ((options i64)) -> i64
  (set ansi-enabled 1)
  (set ansi-extended (& options 1))
  (set ansi-legacy (& options 2))
  ; control print screen inserts control p
  (wr32 (addr ansi-keys) 0x10720004)
  (set ansi-used 4) 0)

(fn ansi-report-number ((dst i64) (n i64)) -> i64
  (wr dst (+ 48 (/ n 10))) (wr (+ dst 1) (+ 48 (% n 10))))
(fn ansi-report () -> i64
  (auto p (addr ansi-reply))
  (wr16 p 0x5b1b)
  (ansi-report-number (+ p 2) (+ 1 (/ cursor ansi-width)))
  (wr (+ p 4) 59)
  (ansi-report-number (+ p 5) (+ 1 (% cursor ansi-width)))
  (wr16 (+ p 7) 0x0d52)
  (set ansi-head p) (set ansi-left 9) 0)

; a zero prefix must remain distinct from an empty poll
(fn ansi-pop () -> i64
  (auto c (rd ansi-head))
  (set ansi-head (+ ansi-head 1))
  (set ansi-left (- ansi-left 1))
  (? (= c 0) 256 c))
(fn ansi-key-size ((first i64)) -> i64
  (? (or (= first 0) (= first 224)) 2 1))
(fn ansi-find-key ((key i64)) -> i64
  (auto first (& key 255))
  (auto start (addr ansi-keys))
  (block found
    (do ((p start (+ p (rd p)))) ((>= p (+ start ansi-used)) 0)
      (when (and (= first (rd (+ p 1)))
                 (or (= (ansi-key-size first) 1) (= key (rd16 (+ p 1)))))
        (return found p)))))

(fn ansi-assign () -> i64
  (declare (noinline))
  (auto src (addr ansi-params))
  (auto bytes (ansi-key-size (rd src)))
  (when (>= ansi-size bytes)
    (auto key (? (= bytes 2) (rd16 src) (rd src)))
    (auto old (ansi-find-key key))
    (auto table (addr ansi-keys))
    (when old
      ; deleting a record invalidates pending expansions
      (set ansi-left 0)
      (let ((next (+ old (rd old))))
        (set ansi-used (- ansi-used (rd old)))
        (copy-bytes old next (- (+ table ansi-used) old))))
    (let ((end (ansi-record-end ansi-used ansi-size bytes)))
      (when (> end ansi-used)
        (wr (+ table ansi-used) (+ 1 ansi-size))
        (copy-bytes (+ table ansi-used 1) src ansi-size)
        (set ansi-used end))))
  0)

(fn ansi-key ((key i64)) -> i64
  (declare (noinline))
  (? (or (= ansi-enabled 0) (= key 0)) key
    (let* ((prefix (& key 255))
           (record (ansi-find-key key))
           (skip (+ 1 (ansi-key-size prefix))))
      (cond (record
              (set ansi-head (+ record skip))
              (set ansi-left (- (rd record) skip))
              (ansi-pop))
            ((> key 255)
              (wr (addr ansi-reply) (ash key -8))
              (set ansi-head (addr ansi-reply)) (set ansi-left 1) 256)
            (t key)))))

(fn ansi-erase ((start i64) (end i64) (attr i64)) -> i64
  (auto space (+ (* 256 attr) 32))
  (dotimes (i (- end start)) (wr16 (+ 0xb8000 (* 2 (+ start i))) space))
  0)
(fn ansi-clear () -> i64
  (ansi-erase 0 (* 25 ansi-width) ansi-attr) (move-cursor 0))
(fn ansi-print ((c i64)) -> i64
  (declare (noinline))
  (auto col (% cursor ansi-width))
  (auto next
    (case c
      (13 (- cursor col))
      (10 (+ cursor ansi-width))
      (8 (? col (- cursor 1) cursor))
      (9 (+ cursor (- 8 (% col 8))))
      (7 cursor)
      (otherwise
        (wr16 (+ 0xb8000 (* 2 cursor)) (+ (* 256 ansi-attr) c))
        (ansi-advance ansi-width ansi-wrap cursor))))
  (auto dest (ansi-scroll ansi-width next))
  (when (/= dest next)
    (copy-bytes 0xb8000 (+ 0xb8000 (* 2 ansi-width)) (* 48 ansi-width))
    (ansi-erase (* 24 ansi-width) (* 25 ansi-width) (? (= ansi-width 40) 7 ansi-attr)))
  (move-cursor dest))

; switch between forty and eighty columns on the colour vga adapter
; the vertical timing and font stay at twenty five rows
(fn ansi-crtc ((index i64) (value i64)) -> i64
  (x86::out8 0x3d4 (->u8 index)) (x86::out8 0x3d5 (->u8 value)) 0)
(fn ansi-text-mode ((narrow i64)) -> i64
  (declare (noinline))
  (set ansi-width (ansi-columns narrow))
  (progn
    (x86::out8 0x3c4 1)
    (x86::out8 0x3c5 (->u8 (? narrow 8 0)))
    (x86::out8 0x3d4 17)
    (let ((protect (->i64 (x86::in8 0x3d5))))
      (ansi-crtc 17 (& protect 127))
      (ansi-crtc 0 (? narrow 45 95))
      (ansi-crtc 1 (- ansi-width 1))
      (ansi-crtc 2 ansi-width)
      (ansi-crtc 3 (? narrow 0x90 0x82))
      (ansi-crtc 4 (? narrow 43 85))
      (ansi-crtc 5 (? narrow 0xa0 0x81))
      (ansi-crtc 19 (/ ansi-width 2))
      (ansi-crtc 17 protect)))
  (ansi-erase 0 (* 25 ansi-width) 7)
  (move-cursor 0))

(fn ansi-command ((op i64)) -> i64
  (declare (noinline))
  (auto params (addr ansi-params))
  (auto first (? ansi-size (rd params) 0))
  (auto count (ansi-count first))
  (auto row (/ cursor ansi-width))
  (auto col (% cursor ansi-width))
  ; each command letter follows the dos console dispatch table
  (case op
    (#\A (move-cursor (ansi-cell ansi-width (- row count) col)))
    (#\B (move-cursor (ansi-cell ansi-width (+ row count) col)))
    (#\C (move-cursor (ansi-cell ansi-width row (+ col count))))
    (#\D (move-cursor (ansi-cell ansi-width row (- col count))))
    ((#\H #\f)
      (move-cursor (ansi-position ansi-width cursor first (? (> ansi-size 1) (rd (+ params 1)) 0))))
    (#\J (ansi-clear))
    (#\K (ansi-erase cursor (* (+ row 1) ansi-width) ansi-attr))
    (#\R 0)
    ((#\h #\l)
     (cond ((= first 7) (set ansi-wrap (= op #\h)) 0)
           ((< first 4) (ansi-text-mode (< first 2)))
           (t 0)))
    (#\m (dotimes (i ansi-size) (set ansi-attr (ansi-attribute ansi-attr (rd (+ params i))))) 0)
    (#\n (ansi-report))
    (#\p (ansi-assign))
    (#\q (when (< first 2) (set ansi-extended first)) 0)
    (#\s (set ansi-saved-row row) (set ansi-saved-col col) 0)
    (#\u (move-cursor (ansi-cell ansi-width ansi-saved-row ansi-saved-col)))
    (otherwise (ansi-print op))))

; discard an oversized command through its final byte
; a quoted field contributes one parameter for each byte
(fn ansi-append ((c i64)) -> i64
  (when (< ansi-size 254) (wr (+ (addr ansi-params) ansi-size) c))
  (when (< ansi-size 255) (set ansi-size (+ ansi-size 1))) 0)
; state one waits for the opening bracket and state two reads parameters
; inside a string the delimiter is also the state
(fn ansi-output ((c i64)) -> i64
  (declare (noinline))
  (cond ((= ansi-state 2)
          (cond ((and (>= c 48) (<= c 57))
                 (when (>= ansi-value 0) (set ansi-value (ansi-digit ansi-value (- c 48)))) 0)
                ((or (= c #\=) (= c #\?)) 0)
                ((or (= c #\") (= c #\')) (set ansi-state c) (set ansi-value -1) 0)
                (t (when (>= ansi-value 0) (ansi-append ansi-value))
                   (set ansi-value 0)
                   (unless (= c #\;)
                     (set ansi-state 0)
                     (when (< ansi-size 255) (ansi-command c))) 0)))
        ((> ansi-state 2)
          (? (= ansi-state c) (progn (set ansi-state 2) 0) (ansi-append c)))
        ((and (= ansi-state 1) (= c #\[))
          (set ansi-state 2) (set ansi-size 0) (set ansi-value 0) 0)
        ((= c 27) (set ansi-state 1) 0)
        (t (set ansi-state 0) (ansi-print c))))
