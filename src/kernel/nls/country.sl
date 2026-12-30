; Copyright (c) 2026 David Lucius Severus

; nlsfunc consults the file on each change. keep the system page fixed.
(static nls-resident i64 (declare (mutable)) 0)
(static nls-loaded i64 (declare (mutable)) 0)
(static nls-active-page i64 (declare (mutable)) 437)
(static country-default (Str 16) "\\COUNTRY.SYS")

(fn country-active () -> i64 (? nls-loaded (rd16 0x990040) 1))
(fn country-startup-path () -> i64 (? (rd 0x990900) 0x990900 (addr country-default)))

; the two directories differ only in entry width and key size. their
; final dword is an absolute offset from the country.sys header.
(type country-find (-> (i64 i64 i64 i64) (<?> i64)))
(fn country-find (width key cursor remaining)
  (? (= remaining 0) (<-> 2)
    (let ((id (? (= width 14) (rd32 (+ cursor 2)) (rd16 (+ cursor 2)))))
      (cond ((/= (rd16 cursor) (- width 2)) (<-> 1))
            ((country-match key id) (pure cursor))
            (t (musttail country-find width key (+ cursor width) (- remaining 1)))))))

(type country-directory (-> (i64 i64 i64 i64) (<?> i64)))
(fn country-directory (size width key offset)
  (? (not (country-span size offset 2)) (<-> 1)
    (let* ((cursor (+ 0x9a0000 offset)) (n (rd16 cursor)))
      (? (country-span size (+ offset 2) (* width n))
        (country-find width key (+ cursor 2)
          (? (and nls-resident (= width 14)) (country-scanned n) n)) (<-> 1)))))

(type country-header (-> (i64) (<?> i64)))
(fn country-header (size)
  (? (and (>= size 23) (= (rd32 0x9a0000) 0x554f43ff) (= (rd32 0x9a0004) 0x5952544e)
           (= (rd 0x9a0012) 1))
    (pure (rd32 0x9a0013)) (<-> 1)))

(type country-record (-> (i64 i64 i64) (<?> i64)))
(fn country-record (size id row)
  (let* ((offset (rd32 (+ row 4))) (p (+ 0x9a0000 offset)))
    (? (or (not (country-span size offset 10)) (not (or (= id 1) (nls-offset id)))) (<-> 1)
      (let ((n (rd16 (+ p 8))))
        (? (and (= (rd p) 255) (country-span size offset (+ 10 n))
                 (? (= id 7)
                   (and (country-lead-size n) (or (= n 0) (= (rd16 (+ p 8 n)) 0)))
                   (= n (country-width id))))
          (pure p) (<-> 1))))))

; no pointer into the temporary file escapes a successful load. publish
; the six records together, including the length and lead-byte ranges.
(fn country-stage ((size i64) (directory i64) (id i64)) -> i64
  (? (> id 7) 0
    (match (>>= (country-directory size 8 id directory) (partial country-record size id))
      ((<-> error) 1)
      ((<+> p)
       (? (= id 7)
         (progn (zero-bytes 0x990736 8)
                (copy-bytes 0x990736 (+ p 8) (+ 2 (rd16 (+ p 8)))))
         (copy-bytes (+ 0x990400 (country-slot id)) (+ p 10) (country-width id)))
       (musttail country-stage size directory (? (= id 2) 4 (+ id 1)))))))

(type country-access (-> (i64 i64 i64) (<?> (tuple i64 i64))))
(fn country-access (path code page)
  (let ((entry (fat-lookup path)))
    (cond ((< (fat-file entry) 0) (<-> 3))
          ((> (fat-length entry) 65535) (<-> 1))
          (t (let* ((size (fat-read entry 0 0x9a0000 65535))
                    (search (partial country-directory size 14 (country-key code page))))
               (<$> (lambda (row) (tuple size row)) (>>= (country-header size) search)))))))

(fn country-open ((path i64) (code i64) (page i64)) -> i64
  (match (country-access path code page)
    ((<-> error) error)
    ((<+> selected)
     (let* ((row (at selected 1))
            (error (country-stage (at selected 0) (rd32 (+ row 10)) 1)))
       (unless error
         (copy-bytes 0x990000 0x990400 0x340)
         ; a dos client can keep a previously returned table pointer.
         (copy-bytes 0x801102 0x990102 128)
         (copy-bytes 0x801184 0x990184 128)
         (copy-bytes 0x801206 0x990206 22)
         (copy-bytes 0x801236 0x990236 256)
         (copy-bytes 0x801336 0x990336 8)
         (set nls-active-page (rd16 (+ row 4))) (set nls-loaded 1))
       error))))

; a nonresident query reads one record and never publishes a page.
; table pointers share one transient buffer after the drive directory
; structures. supply the entire collation table even when it exceeds
; the size of the original driver's single 256-byte read.
(type country-query (-> (i64 i64 i64) (<?> i64)))
(fn country-query (code page id)
  (match (country-access 0x990800 code (nls-disk-page page))
    ((<-> error) (<-> error))
    ((<+> selected)
     (let* ((size (at selected 0)) (row (at selected 1))
            (item (country-directory size 8 id (rd32 (+ row 10)))))
       (match (>>= item (partial country-record size id))
         ((<-> error) (<-> 1))
         ((<+> p)
          (? (= id 1)
            (progn (copy-bytes 0x990440 (+ p 10) 38)
                   (wr16 0x990442 (rd16 (+ row 4)))
                   (wr32 0x990456 (nls-far 32))
                   (pure 0x990440))
            (progn (copy-bytes 0x801d00 (+ p 8) (+ 2 (rd16 (+ p 8))))
                   (pure (nls-query-far))))))))))

; keep a distinct file error for chcp. the dos interface maps both
; a missing file and a missing pair to ax=2, with different ah=59 data.
(fn country-change ((page i64)) -> i64
  (declare (noinline))
  (? nls-resident (country-open 0x990800 (country-active) (nls-disk-page page)) 1))

(fn country-failure ((error i64)) -> i64
  (record-error (nls-extended-error error) 2)
  (cpu-set 0 (? (= error 1) 1 2)) (cpu-flags 1 1) 0)
(fn country-reply ((error i64) (value i64)) -> i64
  (? error (country-failure error) (return-ax value)))
