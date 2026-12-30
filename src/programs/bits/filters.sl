; Copyright (c) 2026 David Lucius Severus

; stream and diagnostic routines for find, sort and the other utilities.
(static filter-switch (Str 24) "Invalid switch\r\n")
(static filter-format (Str 32) "Parameter format not correct\r\n")
(static filter-keyword (Str 24) "Invalid keyword\r\n")
(static filter-overflow (Str 48) "Parameter value not in allowed range\r\n")
(static filter-extra (Str 24) "Too many parameters\r\n")

; diagnostics and console echo bypass the redirected output handle
(fn filter-error ((prefix i64) (message i64) (result i64)) -> i64
  (let ((saved redirect))
    (set redirect -1)
    (when prefix (write-str prefix))
    (write-str message)
    (when (= result 0) (crlf))
    (set redirect saved) result))

(static filter-line (Array u8 128) (declare (mutable)))
(fn filter-edit ((p i64) (tabs i64) (n i64) (c i64)) -> i64
  (? (and tabs (= c 9) (< n 126))
    (progn (wr (+ p n) c) (emit-char c) (+ n 1))
    (edit-byte p 126 n c)))

; a private line avoids overwriting a partly filled file transfer.
; a named con handle reads the keyboard even when stdin is redirected.
(fn filter-input ((dst i64) (limit i64) (named i64)) -> i64
  (let ((saved redirect) (p (addr filter-line)))
    (set redirect -1)
    (do ((n 0 (filter-edit p named n c)) (c (read-input named) (read-input named)))
        ((or (= c 26) (= c 13) (= c 10) (= c 3))
         (when (= c 26)
           (emit-char 94) (emit-char 90)
           (do ((key (read-key) (read-key))) ((or (= key 13) (= key 10)) 0)))
         (crlf)
         (set redirect saved)
         (cond ((= c 3) 0)
               ((= c 26) (wr (+ p n) 26)
                (copy-bytes dst p (fat-lesser limit (+ n 1))))
               (t (wr16 (+ p n) 0x0a0d)
                  (copy-bytes dst p (fat-lesser limit (+ n 2)))))))))
(fn filter-console ((dst i64) (limit i64)) -> i64 (filter-input dst limit 0))

(fn filter-interactive ((h i64)) -> i64
  (case (device h) ((1 3 4) 1) (otherwise 0)))

(fn filter-read ((h i64) (dst i64) (n i64)) -> i64
  (? (filter-interactive h) (filter-console dst n) (handle-read h dst n)))

(fn filter-end ((start i64) (limit i64)) -> i64
  (do ((p start (+ p 1))) ((or (>= p limit) (= (rd p) 26)) p)))

(fn filter-write ((p i64) (n i64)) -> i64
  (dotimes (i n) (emit-char (rd (+ p i)))) 0)

(fn argument-delimiter ((c i64)) -> i64
  (or (space-byte c) (= c 44) (= c 59) (= c 43)))
(fn filter-break ((c i64)) -> i64
  (or (= c 0) (space-byte c) (= c 47)))

(fn report-argument ((message i64) (name i64) (end i64) (first i64)) -> i64
  (let ((saved redirect))
    (set redirect -1)
    (write-str message)
    (when first (emit-char 32))
    (filter-write name (- end name))
    (crlf)
    (set redirect saved) 1))

(fn input-byte () -> i64
  (? (filter-interactive 0) (read-key)
    (? (= (handle-read 0 0xa20400 1) 1) (rd 0xa20400) -1)))
