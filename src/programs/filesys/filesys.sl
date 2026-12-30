; Copyright (c) 2026 David Lucius Severus

(include "filesys-rules.sl")
(static key-filesys (Str 8) "FILESYS")

(static fs-empty (Str 24) "No entries found\r\n")
(static fs-absent (Str 24) "Invalid function\r\n")
(static fs-network (Str 48) "NET809: Network request not supported\r\n")

(type fs-parse (-> (i64 i64 i64) (<?> i64)))
(fn fs-parse (p count detach)
  (? (= (rd p) 0) (pure (fs-status count detach))
    (let* ((end (filename-end p)) (next (parser-skip (filename-next end 0)))
           (switch (= (rd p) 47)))
      (cond ((and switch (or (/= (fold-case (rd (+ p 1))) 68)
                            (and (/= end (+ p 2)) (/= (rd (+ p 2)) 58))))
             (<-> (addr filter-switch)))
            ((and switch (or (/= count 1) (/= end (+ p 2)))) (<-> (addr filter-format)))
            ((< (find-char p 61) end) (<-> (addr filter-keyword)))
            ((>= count 4) (<-> (addr filter-extra)))
            (t (musttail fs-parse next (+ count 1) (or switch detach)))))))

(fn fs-report ((status i64)) -> i64
  (? (= status 202) (say fs-empty)
    (filter-error 0 (? ifs-installed (addr fs-network) (addr fs-absent)) 1))
  status)
(fn fs-command ((tail i64)) -> i64
  (declare (noinline))
  (match (<$> fs-report (fs-parse (parser-skip tail) 0 0))
    ((<-> msg) (write-str msg) 1) ((<+> rc) rc)))
