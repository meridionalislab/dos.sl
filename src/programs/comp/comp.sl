; Copyright (c) 2026 David Lucius Severus

(include "comp-rules.sl")

(static key-comp (Str 8) "COMP")
(static comp-first (Str 40) "\r\n\r\nEnter primary filename\r\n")
(static comp-second (Str 48) "\r\n\r\nEnter 2nd filename or drive id\r\n")
(static comp-more (Str 32) "Compare more files (Y/N) ?")
(static comp-and (Str 8) " and ")
(static comp-sizes (Str 32) "Files are different sizes\r\n")
(static comp-ok (Str 24) "Files compare OK\r\n")
(static comp-eof (Str 24) "EOF mark not found\r\n")
(static comp-offset (Str 32) "Compare error at OFFSET ")
(static comp-left (Str 16) "File 1 = ")
(static comp-right (Str 16) "File 2 = ")
(static comp-ten (Str 40) "10 Mismatches - ending compare\r\n")

(fn comp-difference ((offset i64) (left i64) (right i64)) -> i64
  (declare (noinline))
  (say comp-offset) (hex-integer offset) (crlf)
  (say comp-left) (hex-integer left) (crlf)
  (say comp-right) (hex-integer right) (crlf)
  1)

(fn comp-scan ((start i64) (size i64) (prior i64)) -> i64
  (do ((i 0 (+ i 1))
       (count prior (? (= a b) count (+ count (comp-difference (+ start i) a b)))))
      ((or (= i size) (comp-stop count)) count)
    (auto a (rd (+ 0xa00000 i)))
    (auto b (rd (+ 0xa10000 i)))))

; compare binary data including bytes after an embedded end marker
(fn comp-blocks ((a i64) (b i64) (size i64) (start i64) (errors i64)) -> i64
  (let ((n (comp-window (- size start))))
    (? (or (/= (fat-read a start 0xa00000 n) n) (/= (fat-read b start 0xa10000 n) n))
      (filter-error 0 (addr read-error) 1)
      (let ((count (comp-scan start n errors)))
        (cond ((comp-stop count) (say comp-ten))
              ((< (+ start n) size) (musttail comp-blocks a b size (+ start n) count))
              (t (let ((last (- n 1)))
                   (when (or (= n 0)
                             (/= (comp-marker size (rd (+ 0xa00000 last)) (rd (+ 0xa10000 last))) 26))
                     (say comp-eof)))
                 (when (= count 0) (say comp-ok)) 0))))))

(fn comp-name ((path i64) (name i64)) -> i64
  (say drive)
  (write-str (? (and (rd path) (= (rd (+ path 1)) 58)) (+ path 2) path))
  (fat-name name 0x957300)
  (write-str 0x957300))

(fn comp-error ((blank i64) (msg i64) (path i64) (name i64)) -> i64
  (let ((saved redirect))
    (set redirect -1)
    (dotimes (i blank) (crlf))
    (write-str msg) (comp-name path name) (crlf)
    (set redirect saved) 0))

; each question mark copies the corresponding byte of the primary short name
(fn comp-pair ((first i64) (dir i64)) -> i64
  (declare (noinline))
  (let ((name 0x957240))
    (copy-bytes name first 11)
    (fcb-store-name name 0x957221)
    (crlf) (crlf)
    (comp-name 0x957000 first) (say comp-and) (comp-name 0x957100 name)
    (crlf) (crlf)
    (? (< dir 0) (comp-error 0 (addr file-bad-path) 0x957100 name)
      (let ((second (fcb-find name 0 dir 0 0)))
        (cond ((= second 0) (comp-error 1 (addr file-missing) 0x957100 name))
              ((/= (fat-length first) (fat-length second)) (say comp-sizes))
              (t (comp-blocks first second (fat-length first) 0 0)))))))

(fn comp-files () -> i64
  (declare (noinline))
  (block done
    (auto left (mask-directory 0x957000 0x957200))
    (when (< left 0) (return done (comp-error 2 (addr file-bad-path) 0x957000 0x957201)))
    (auto right (mask-directory 0x957100 0x957220))
    (do ((entry (|> left fat-begin fat-visible) (fat-next entry))
         (seen 0 (or seen match-file)))
        ((= entry 0) (unless seen (comp-error 2 (addr file-missing) 0x957000 0x957201)) 0)
      (auto match-file (and (fcb-visible entry 0) (fcb-match 0x957201 entry)))
      (when match-file
        (comp-pair entry right)
        (when (< right 0) (return done 0))))))

; dos 4.00 accepts two optional filenames and no switches
; a missing position consumes an ordinal without filling a filename
(fn comp-parse ((start i64) (count i64) (ordinal i64)) -> i64
  (let* ((p (skip-space start)) (c (rd p)))
    (cond ((= c 0) count)
          ((= c 44)
           (? (= (filename-room ordinal) 0) (progn (filename-report (addr file-extra) p (+ p 1)) -1)
             (musttail comp-parse (+ p 1) count (+ ordinal 1))))
          (t (let ((end (filename-end p)) (out (? count 0x957100 0x957000)))
               (match (filename-parse p end ordinal out)
                 ((<-> error) (filename-report error p end) -1)
                 ((<+> next) (musttail comp-parse (filename-next next 0) (+ count 1) (+ ordinal 1)))))))))

; input echo follows standard output even though prompts use standard error
(fn comp-input () -> i64
  (do ((n 0 (buffered-key 0x957400 127 n c))
       (c (let ((first (dos-get 0 1))) (? (= first 10) (dos-get 0 1) first)) (dos-get 0 1)))
      ((or (< c 0) (= c 3) (= c 13))
       (cond ((< c 0) -2) ((= c 3) -1)
             (t (cooked-byte 13) (wr (+ 0x957400 n) 0) n)))))

(fn comp-names ((count i64) (retry i64)) -> i64
  (? (= count 2) 2
    (progn
      (filter-error 0 (? count (addr comp-second) (addr comp-first)) 1)
      (let* ((n (comp-input)) (next (? (< n 0) n (comp-parse 0x957400 count count))))
        (cond ((< next 0) next)
              ((= next count) (musttail comp-names count retry))
              ((not (path-drive-ok (? count 0x957100 0x957000)))
               (filter-error 0 (addr invalid-drive) 1)
               (musttail comp-names count retry))
              ; an initial double reply reuses the first fcb while a retry clears the second
              ((and (= count 0) (= next 2))
               (when (= retry 0) (copy-bytes 0x957100 0x957000 128))
               (musttail comp-names (? retry 1 2) retry))
              (t (musttail comp-names next retry)))))))

(fn comp-again () -> i64
  (filter-error 0 (addr comp-more) 1)
  (let ((c (dos-get 0 1)))
    (cond ((< c 0) 0) ((= c 3) -1)
          (t (cooked-byte c)
             ; separate line endings go to the prompt and echo handles
             (let ((saved redirect))
               (set redirect -1) (crlf) (set redirect saved))
             (crlf)
             (let ((answer (|> c fold-case comp-answer)))
               (? (< answer 0) (musttail comp-again) answer))))))

(fn comp-session ((count i64) (retry i64)) -> i64
  (let ((n (comp-names count retry)))
    (? (< n 0) (= n -1)
      (progn (comp-files)
        (case (comp-again)
          (1 (musttail comp-session 0 1))
          (-1 1)
          (otherwise 0))))))

(fn comp-command ((args i64)) -> i64
  (declare (noinline))
  (handle-init)
  (set dos-column 0)
  (let ((n (comp-parse args 0 0)))
    (cond ((< n 0) 1)
          ((or (and (> n 0) (not (path-drive-ok 0x957000)))
               (and (> n 1) (not (path-drive-ok 0x957100))))
           (filter-error 0 (addr invalid-drive) 1) 0)
          ; an omitted primary still requires both prompts after drive validation
          (t (comp-session (? (= (|> args skip-space rd) 44) 0 n) 0)))))
