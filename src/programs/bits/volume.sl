; Copyright (c) 2026 David Lucius Severus

(include "label-rules.sl")

; use the volume entry for the display label even after a directory change
(fn volume-entry () -> i64
  (block found
    (do ((p fat-root (+ p 32))) ((or (>= p fat-root-end) (= (rd p) 0)) 0)
      (when (and (/= (rd p) 229) (= (& (fat-attr p) 223) 8)) (return found p)))))
(static serial-title (Str 32) " Volume Serial Number is ")

(static label-none (Str 12) "NO NAME    ")
(static label-prompt (Str 56) "Volume label (11 characters, ENTER for none)? ")

(static label-bad (Str 48) "Invalid characters in volume label\r\n")

(static label-name (Array u8 11) (declare (mutable)))

; us filename conversion for the accented letters of code page 437
(static label-oem (Str 40) "\x80\x9aEA\x8eA\x8f\x80EEEIII\x8e\x8f\x90\x92\x92O\x99OUUY\x99\x9a\x9b\x9c\x9d\x9e\x9fAIOU\xa5")
(fn label-upper ((c i64)) -> i64
  (cond ((and nls-loaded (>= c 128)) (rd (+ 0x990102 (- c 128))))
        ((and (>= c 128) (< c 165)) (rd (+ (addr label-oem) (- c 128))))
        (t (fold-case c))))

; a bad character beyond the stored prefix still requires a new label
(fn label-parse ((p i64)) -> i64
  (block done
    (auto n (length-of p))
    ; <> gives label-invalid the byte and the result of fat-illegal on it.
    (auto invalid (<> label-invalid fat-illegal))
    (dotimes (i n)
      (when (|> (+ p i) rd invalid) (return done -1)))
    (auto width (label-width n))
    (dotimes (i 11)
      (wr (+ (addr label-name) i) (? (< i width) (|> (+ p i) rd label-upper) 32)))
    width))

; keep the directory and extended boot label in sync without changing the serial
