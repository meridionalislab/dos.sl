; Copyright (c) 2026 David Lucius Severus


(static key-label (Str 8) "LABEL")
(static label-wild (Str 12) "???????????")
(static label-erase (Str 48) "\r\nDelete current volume label (Y/N)? ")
(static label-full (Str 40) "Cannot make directory entry\r\n")
(static label-input (Array u8 128) (declare (mutable)))
(fn label-show ((entry i64)) -> i64
  (? entry
    (progn
      (write-str (+ (addr vol-title) 1))
      (dotimes (i 11) (emit-char (label-display i (rd (+ entry i))))) (crlf))
    (write-str (+ (addr no-label) 1)))
  (when (= (rd (+ (fat-origin) 38)) 41)
    (write-str (+ (addr serial-title) 1))
    (hex-word (rd16 (+ (fat-origin) 41))) (emit-char 45)
    (hex-word (rd16 (+ (fat-origin) 39))) (crlf))
  0)

(fn label-save ((old i64) (width i64)) -> i64
  (cond ((= width 0)
          (when old
            (wr old 229)
            (when (= (rd (+ (fat-origin) 38)) 41)
              (copy-bytes (+ (fat-origin) 43) (addr label-none) 11)))
          0)
        (t
          (let ((entry (? old old (fat-slot 0 0))))
            (? (= entry 0) (filter-error 0 (addr label-full) 1)
              (progn
                (zero-bytes entry 32)
                (fcb-store-name entry (addr label-name))
                (wr (+ entry 11) 8)
                (fat-stamp entry 0 0)
                (fcb-label entry) 0))))))

; preserve unread lines for a retry or the deletion prompt
(fn label-read () -> i64
  (block done
    (auto dst (addr label-input))
    (auto n (filter-read 0 dst 127))
    (when (<= n 0) (return done -1))
    (auto used
      (do ((i 0 (+ i 1)))
          ((or (>= i n) (= (rd (+ dst i)) 13) (= (rd (+ dst i)) 10)) i)))
    (auto after (? (and (< (+ used 1) n) (= (rd16 (+ dst used)) 0x0a0d))
                  (+ used 2) (+ used 1)))
    (when (and (< after n) (not (filter-interactive 0)))
      (handle-move 0 (- (handle-pos 0) (- n after))))
    (wr (+ dst used) 0)
    (do ((p dst (+ p 1))) ((/= (rd p) 32) p))))

(fn label-request ((bad i64)) -> i64
  (when bad (filter-error 0 (addr label-bad) 1))
  (say label-prompt)
  (let ((p (label-read)))
    (? (< p 0) -1
      (let ((width (label-parse p)))
        (? (< width 0) (musttail label-request 1) width)))))

(fn label-delete () -> i64
  (say label-erase)
  (let* ((key (? (filter-interactive 0) (read-key)
                (? (= (handle-read 0 (addr label-input) 1) 1) (rd (addr label-input)) -1)))
         (answer (label-answer (fold-case key))))
    (cond ((or (= key 3) (< key 0)) -1)
          ((< answer 0) (musttail label-delete))
          (t answer))))

(fn label-command ((args i64)) -> i64
  (declare (noinline))
  (block done
    (auto drive-given (and (rd args) (= (rd (+ args 1)) 58)))
    (when (and drive-given (/= (drive-letter (rd args)) 1))
      (return done (filter-error 0 (addr invalid-drive) 1)))
    (auto disk (fat-select (? drive-given (drive-of args) 0) 1))
    (auto old (fcb-find (addr label-wild) 8 0 0 0))
    (auto p (? drive-given (+ args 2) args))
    ; a space immediately after the drive requests a new label from standard input
    (auto parsed (? (= (rd p) 32) 0 (label-parse p)))
    (auto width (? (> parsed 0) parsed
                  (progn (handle-init) (label-show old) (label-request (< parsed 0)))))
    (when (< width 0) (crlf) (return done 1))
    (auto change (? (label-confirm old width) (label-delete) 1))
    (crlf)
    (fat-choose disk)
    (? (= change 1) (label-save old width) (< change 0))))
