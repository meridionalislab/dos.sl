; Copyright (c) 2026 David Lucius Severus

(fn volume-letter ((path i64)) -> i64
  (? (and (rd path) (drive-of path)) (fold-case (rd path)) (+ default-drive 65)))
(fn volume-caption ((message i64) (letter i64)) -> i64
  (dotimes (i 17) (emit-char (rd (+ message i))))
  (emit-char letter) (write-str (+ message 18)))
(fn show-volume ((letter i64)) -> i64
  (crlf)
  (let ((p (volume-entry)))
    (? p
      (progn (volume-caption (addr vol-title) letter)
        (let ((n (? (or (>= redirect 0) (& (fat-attr p) 32)) 11
                   (do ((i 11 (- i 1))) ((or (= i 0) (/= (rd (+ p (- i 1))) 32)) i)))))
          (dotimes (i n) (emit-char (rd (+ p i)))))
        (crlf))
      (volume-caption (addr no-label) letter)))
  (when (= (rd (+ (fat-origin) 38)) 41)
    (say serial-title) (hex-word (rd16 (+ (fat-origin) 41))) (emit-char 45)
    (hex-word (rd16 (+ (fat-origin) 39))) (crlf)) 0)
(fn current-dir () -> i64 (fat-getcwd 0x900400) (write-str 0x900400))
(fn show-current ((letter i64)) -> i64 (emit-char letter) (emit-char 58)
  (fat-drive-cwd (assign-letter letter) 0x900400) (write-str 0x900400))
