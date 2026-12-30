; Copyright (c) 2026 David Lucius Severus

; open for append without changing the existing length, stamp or contents
; if the command never writes. a trailing ctrl-z is overwritten on first use.
(type open-output (-> (i64 i64) (<?> i64)))
(fn open-output (path append)
  (let ((old (fat-lookup path)))
    (cond ((and old (or (& (fat-attr old) 17) (< (fat-file old) 0)))
           (<-> (? append (addr denied) (addr output-create-error))))
          ((and old append) (<+> old))
          ((and old (& (fat-attr old) 6)) (<-> (addr output-create-error)))
          (t (let ((entry (fat-write-entry path 0 0 0)))
               (? entry (<+> entry) (<-> (addr output-create-error))))))))
(fn output-start ((entry i64)) -> i64
  (let ((n (? entry (fat-length entry) 0)))
    (shell-append n (? (and n (= (fat-read entry (- n 1) 0x900b00 1) 1)) (rd 0x900b00) 0))))
; each stage owns the output area until the next stage takes its input
; quotes protect operators in the search pattern of external filters
(fn operator-at ((p i64) (quoted i64)) -> i64
  (let ((c (rd p)))
    (cond ((= c 0) p)
          ((and (not quoted) (or (= c 60) (= c 62) (= c 124))) p)
          (t (musttail operator-at (+ p 1) (? (= c 34) (not quoted) quoted))))))
(fn stage-args ((p i64) (out i64) (flags i64)) -> i64
  (let* ((op (operator-at p 0)) (kind (rd op)) (next (+ out (- op p))))
    (copy-bytes out p (- op p))
    (wr next 0)
    (? (or (= kind 0) (= kind 124)) (+ (* flags 0x1000000) op)
      (let* ((input (= kind 60)) (append (and (not input) (= (rd (+ op 1)) 62)))
             (start (skip-space (+ op (? append 2 1))))
             (end (do ((q start (+ q 1))) ((or (space-byte (rd q)) (= (rd q) 0)
                     (= (rd q) 60) (= (rd q) 62) (= (rd q) 124)) q)))
             (name (? input 0x900800 0x900600)))
        (? (or (= start end) (and input (& flags 1)) (and (not input) (& flags 2))) -1
          (progn
            (copy-bytes name start (- end start))
            (wr (+ name (- end start)) 0)
            ; two adjacent redirects leave a single space in the command.
            (let ((adjacent (or (= (rd end) 60) (= (rd end) 62))))
              (when adjacent (wr next 32))
              (musttail stage-args end (+ next adjacent)
                        (| flags (? input 1 (? append 6 2)))))))))))
(fn stage-io ((dispatch (-> (i64 i64) i64)) (state i64) (line i64) (flags i64) (pipe i64)) -> i64
  (declare (noinline))
  (block done
    (when (& flags 1)
      (cond ((= (device-name 0x900800) 2) (set pipe-size 0))
            ((= (device-name 0x900800) 1) 0)
            (t (let* ((key (fat-resolve 0x900800 0)) (entry (fat-find 0x900800 key)))
                 (when (< key 0) (say path-not-found) (return done state))
                 (unless entry (say no-file) (return done state))
                 (when (< (fat-file entry) 0) (say denied) (return done state))
                 (set stdin-file entry)))))
    ; resolve the destination before a command can change directory
    ; a listing must see the empty file that receives its own output
    (auto file (and (& flags 2) (= (device-name 0x900600) 0)))
    ; snapshot aliased input before opening the same path for output
    (when (and file stdin-file (= stdin-file (fat-lookup 0x900600)))
      (let ((n (fat-length stdin-file)))
        (when (or (> n 0x100000) (/= (fat-read stdin-file 0 0x1c00000 n) n))
          (set stdin-file 0) (set pipe-size -1) (say denied) (return done state))
        (set pipe-size n) (set stdin-file 0)))
    (auto entry (? file
      (match (open-output 0x900600 (& flags 4))
        ((<-> error) (set stdin-file 0) (set pipe-size -1) (write-str error) (return done state))
        ((<+> target) target)) 0))
    (set stdout-file entry)
    (auto pos (output-start entry))
    (set stdout-start pos)
    (when (or pipe file (and (& flags 2) (= (device-name 0x900600) 2))) (set redirect 0))
    (let* ((result (dispatch state line)) (n redirect))
      (set stdout-file 0)
      (set redirect -1)
      (set stdin-file 0)
      (set pipe-size -1)
      (cond ((> n 0x100000) (say denied))
            (pipe (copy-bytes 0x1c00000 0x1700000 n) (set pipe-size n))
            ((and entry (> n 0))
             (unless (= (fat-update entry pos 0x1700000 n) n) (say denied))))
      result)))
