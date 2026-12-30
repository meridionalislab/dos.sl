; Copyright (c) 2026 David Lucius Severus

; keyb, dos 4.00. ibm and microsoft.
(static kb-default (Str 16) "KEYBOARD.SYS")
(static kb-root (Str 16) "\\KEYBOARD.SYS")
(static kb-switch (Str 8) "/ID:")
(static kb-absent (Str 32) "KEYB has not been installed\r\n")
(static kb-code (Str 32) "Current keyboard code: ")
(static kb-id (Str 32) "Current keyboard ID: ")
(static kb-page (Str 16) "  code page: ")
(static kb-console (Str 56) "Active code page not available from CON device\r\n")
(static kb-bad-code (Str 40) "Invalid keyboard code specified")
(static kb-bad-id (Str 40) "Invalid keyboard ID specified")
(static kb-bad-page (Str 40) "Invalid code page specified")
(static kb-bad-file (Str 48) "Bad or missing Keyboard Definition File")
(static kb-overflow (Str 56) "Unable to create KEYB table in resident memory")
(static kb-mismatch (Str 80) "Keyboard ID specified is inconsistent with the selected keyboard layout")

(fn kb-status () -> i64
  (? kb-size
    (let ((lang (kb-field 22)) (id (kb-field 26)))
      (? lang (progn (say kb-code) (emit-char (& lang 255)) (emit-char (ash lang -8)))
        (progn (say kb-id) (decimal id 0 0)))
      (say kb-page) (decimal (kb-three (kb-field 24)) 0 0) (crlf)
      (when (and lang id) (say kb-id) (decimal id 0 0) (emit-char 10) (emit-char 13)))
    (say kb-absent))
  (say kb-console) 0)

; the language, id and code page directories all have six-byte entries.
; id selection uses the first match, including the duplicate id 120.
(type kb-find (-> (i64 i64 i64 i64) (<?> i64)))
(fn kb-find (p n key missing)
  (cond ((= n 0) (<-> missing))
        ((or (< key 0) (= (rd16 p) key)) (pure (+ 0x9a0000 (rd32 (+ p 2)))))
        (t (musttail kb-find (+ p 6) (- n 1) key missing))))
(type kb-directory (-> (i64 i64 i64) (<?> i64)))
(fn kb-directory (end lang id)
  (let ((names (rd16 0x9a001a)) (ids (rd16 0x9a0018)))
    (cond ((or (< end 0x9a001c) (/= (rd32 0x9a0000) 0x59454bff)
               (/= (rd32 0x9a0004) 0x20202042)
               (not (kb-records 0x9a001c (+ names ids) end))) (<-> 9))
          ((< id 0) (kb-find 0x9a001c names lang 6))
          (t (kb-find (+ 0x9a001c (* names 6)) ids id 7)))))

; filter the states for an enhanced at keyboard while constructing
; shared_data_str. nothing is published until both sections fit.
(type kb-states (-> (i64 i64 i64) (<?> i64)))
(fn kb-states (p end dest)
  (? (or (> (+ p 2) end) (> (+ dest 2) 0x991800)) (<-> 9)
    (let ((n (rd16 p)))
      (cond ((= n 0) (wr16 dest 0) (<+> (+ dest 2)))
            ((or (< n 9) (> (+ p n) end)) (<-> 9))
            ((not (& (rd16 (+ p 3)) 0x1000)) (musttail kb-states (+ p n) end dest))
            ((> (+ dest n) 0x991800) (<-> 9))
            (t (copy-bytes dest p n) (musttail kb-states (+ p n) end (+ dest n)))))))
(type kb-copy-section (-> (i64 i64 i64 i64) (<?> i64)))
(fn kb-copy-section (end p dest link)
  (cond ((or (> (+ p 6) end) (> (+ dest 6) 0x991800)) (<-> 9))
        ((or (< (rd16 p) 6) (> (+ p (rd16 p)) end)) (<-> 9))
        (t (wr16 dest link) (wr16 (+ dest 2) (rd16 (+ p 2)))
           (kb-states (+ p 4) (+ p (rd16 p)) (+ dest 4)))))
(fn kb-pointer ((dest i64)) -> i64 (+ 0x10dc (- dest 0x991000)))
(type kb-specific (-> (i64 i64 i64) (<?> i64)))
(fn kb-specific (end p dest)
  (wr16 0x99101c (kb-pointer dest)) (wr16 0x99101e (kb-pointer dest))
  (kb-copy-section end p dest (rd16 0x991024)))
(type kb-prepare (-> (i64 i64 i64) (<?> i64)))
(fn kb-prepare (end logic page)
  (? (or (> (+ logic 7) end) (> (+ page 6) end)) (<-> 9)
    (let* ((size (rd16 logic)) (common (+ logic size)) (cursor (+ 0x99102f size)))
      (? (or (< size 7) (> common end) (> cursor 0x9917f4)) (<-> 9)
        (progn
          (zero-bytes 0x991000 47)
          (wr16 0x99100c 0x1000) (wr16 0x99100e 0xc000)
          (wr 0x991010 1) (wr 0x991012 1)
          (wr16 0x991018 (rd16 (+ page 2)))
          (wr16 0x991022 0x110b) (wr16 0x991024 (kb-pointer cursor))
          (wr16 0x991026 (rd16 (+ logic 2))) (wr16 0x991029 0x3c3b)
          (copy-bytes 0x99102f logic size)
          (>>= (kb-copy-section end common cursor 65535) (partial kb-specific end page)))))))
(type kb-build (-> (i64 i64 i64 i64 i64) (<?> i64)))
(fn kb-build (end lang id page entry)
  (cond ((> (+ entry 10) end) (<-> 9))
        ((and lang (>= id 0) (/= lang (rd16 entry))) (<-> 16))
        (t (let ((n (rd (+ entry 9))) (logic (+ 0x9a0000 (rd32 (+ entry 4)))))
             (? (kb-records (+ entry 10) n end)
               (>>= (kb-find (+ entry 10) n page 8) (partial kb-prepare end logic))
               (<-> 9))))))
(type kb-room (-> (i64) (<?> i64)))
(fn kb-room (limit)
  (let ((last (kb-end-offset (rd16 0x9a0014) (rd16 0x9a0010) (rd16 0x9a0012)
                             (? kb-size (kb-field 32) 65535))))
    (? last (progn (wr16 0x991020 last) (pure limit)) (<-> 17))))
(fn kb-publish ((lang i64) (id i64) (limit i64)) -> i64
  (wr16 0x991016 lang) (wr16 0x99101a (? (< id 0) 0 id))
  (set kb-size (- limit 0x991000))
  (copy-bytes (addr kb-table) 0x991000 kb-size)
  (set kb-dead 0) (set kb-extra 0) (set kb-national 1) 0)

; share the transient country.sys input buffer. the resident copy and
; country.sys tables are independent of this staging area.
(type kb-load (-> (i64 i64 i64 i64) (<?> i64)))
(fn kb-load (lang id page file)
  (? (or (< (fat-file file) 0) (> (fat-length file) 65535)) (<-> 9)
    (let ((end (+ 0x9a0000 (fat-read file 0 0x9a0000 65535))))
      (<$> (partial kb-publish lang id)
        (>>= (>>= (kb-directory end lang id) (partial kb-build end lang id page)) kb-room)))))

(fn kb-install ((lang i64) (id i64) (page i64) (path i64) (width i64)) -> i64
  (let* ((name (? path (progn (filename-copy path 0x991800 width) 0x991800) (addr kb-default)))
         (file (fat-lookup name))
         (entry (? (or path file) file (fat-lookup (addr kb-root)))))
    (match (kb-load lang id page entry)
      ((<+> rc) rc)
      ((<-> err) (case err
                   (6 (say kb-bad-code)) (7 (say kb-bad-id)) (8 (say kb-bad-page))
                   (16 (say kb-mismatch)) (17 (say kb-overflow))
                   (otherwise (say kb-bad-file)))
                 (crlf) (case err (9 2) (17 3) (otherwise 1))))))

; keep spelling, case and delimiters for sysparse substitution.
(fn kb-number ((p i64) (end i64) (n i64)) -> i64
  (? (= p end) n
    (let ((digit (- (rd p) 48)))
      (? (or (< digit 0) (> digit 9) (> n 99)) -1
        (musttail kb-number (+ p 1) end (+ (* n 10) digit))))))
(fn kb-token-end ((p i64)) -> i64
  (? (or (assign-stop (rd p)) (= (rd p) 44) (parser-blank p)) p
    (musttail kb-token-end (+ p 1))))
(fn kb-problem ((msg i64) (p i64) (end i64)) -> i64
  (write-str msg) (filter-write p (- end p)) (crlf) 1)
(fn kb-parse ((raw i64) (pos i64) (lang i64) (id i64) (page i64) (path i64) (width i64)) -> i64
  (let* ((p (parser-skip raw)) (c (rd p))
         (end (? (or (= c 0) (= c 44)) p (kb-token-end (+ p 1))))
         (after (parser-skip end)) (next (+ after (= (rd after) 44))) (n (- end p)))
    (cond
      ((= c 0) (cond (pos (kb-install lang id page path width))
                     ((>= id 0) (kb-problem (addr file-value) path p)) (t (kb-status))))
      ((= c 47)
       (let ((v (? (and (> n 4) (equal-name p (addr kb-switch) 4))
                  (kb-number (+ p 4) end 0) -1)))
         (? (< v 0) (kb-problem (addr file-switch) raw after)
           (musttail kb-parse next pos lang v page (? pos path raw) width))))
      ((= pos 0)
       (let ((num (? n (kb-number p end 0) -1)))
         (cond ((>= num 0) (musttail kb-parse next 1 0 num page 0 0))
               ((= n 2) (musttail kb-parse next 1
                          (+ (fold-case c) (* 256 (fold-case (rd (+ p 1))))) id page 0 0))
               (t (kb-problem (addr file-parameter) raw next)))))
      ((= pos 1)
       (let ((v (? n (kb-number p end 0) -1)))
         (? (and n (< v 0)) (kb-problem (addr file-switch) raw next)
           (musttail kb-parse next 2 lang id v path width))))
      ((= pos 2) (musttail kb-parse next 3 lang id page (? n p 0) n))
      (t (kb-problem (addr file-extra) raw next)))))
(fn keyb-command ((tail i64)) -> i64
  (declare (noinline))
  (kb-parse tail 0 0 -1 -1 0 0))
