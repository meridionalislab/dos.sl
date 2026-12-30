; Copyright (c) 2026 David Lucius Severus

; command/tcmd1b and dos/fcbio. the fcb source and destination are
; sixteen bytes apart. each '?' retains the corresponding source byte.
(static rename-masks (Array u8 32) (declare (mutable)))
(static rename-invalid (Str 32) "Invalid path or file name\r\n")
(static rename-duplicate (Str 48) "Duplicate file name or file not found\r\n")

(type rename-in (-> (i64 i64 i64) (<?> i64)))
(fn rename-in (leaf stop dir)
  (let* ((pair (addr rename-masks)) (name (+ pair 1))
         (error (rename-mask-error stop (rd (+ name 16)))))
    (cond ((< dir 0) (<-> (- 0 dir)))
          (error (<-> error))
          ((dir-device leaf) (<-> 1))
          ((not (fat-consistent)) (<-> 5))
          (t (fcb-parse-name leaf (+ leaf 128) pair 0)
             (match (fcb-alter-in name 0 1 dir)
               ((<-> code) (<-> (? (= code 3) 3 1)))
               ((<+> count) (pure count)))))))

(type rename-source (-> (i64 i64) (<?> i64)))
(fn rename-source (stop path)
  (let ((leaf (path-leaf path)))
    (? (or (= (rd leaf) 0) (>= (fat-resolve path 1) 0)) (<-> 4)
      (rename-in leaf stop (listing-parent path leaf)))))

(fn rename-command ((raw i64)) -> i64
  (declare (noinline))
  (let ((src 0x900200) (dst 0x900300))
    (match (listing-args src raw 64)
      ((<-> error) 0)
      ((<+> flags)
       (? (drive-only src) (dir-error (addr path-not-found))
         (let* ((n (fcb-parse-name dst (+ dst 256) (+ (addr rename-masks) 16) 1))
                (stop (rd (+ dst (ash n -8)))))
           (match (>>= (dir-qualify 4 src 0x900c00) (partial rename-source stop))
             ((<+> count) 0)
             ((<-> code)
              (dir-error (case code
                (2 (addr invalid-name)) (3 (addr path-not-found)) (4 (addr rename-invalid))
                (5 (addr denied)) (otherwise (addr rename-duplicate))))))))))))
