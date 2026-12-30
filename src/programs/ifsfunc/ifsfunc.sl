; Copyright (c) 2026 David Lucius Severus

; cmd/ifsfunc/ifsinit.asm and cmd/filesys/filesys.c. the shipped
; us disk lacks an ifs driver. an empty chain warns but still hooks 2fh.
(static key-ifsfunc (Str 8) "IFSFUNC")
(static ifs-key (Str 8) "NAMES")
(static ifs-config (Str 32) "Invalid configuration\r\n")
(static ifs-again (Str 32) "IFSFUNC already installed\r\n")

(type ifs-parse (-> (i64) (<?> i64)))
(fn ifs-parse (p)
  (? (= (rd p) 0) (pure 4)
    (let ((eq (find-char p 61)))
      (cond ((= (rd p) 47) (<-> (addr filter-switch)))
            ((/= (rd eq) 61) (<-> (addr filter-extra)))
            ((or (< (- eq p) 5) (not (equal-name p (addr ifs-key) 5))
                 (/= (skip-space (+ p 5)) eq)) (<-> (addr filter-keyword)))
            (t (let* ((value (skip-space (+ eq 1))) (limit (? (rd value) (filename-end value) value))
                      (n (? (rd value) (chcp-number value limit 0) -1)))
                 (cond ((< n 0) (<-> (addr filter-format)))
                       ((not (ifs-names n)) (<-> (addr filter-overflow)))
                       ((rd (filename-next limit 0)) (<-> (addr filter-extra)))
                       (t (<+> n)))))))))

(fn ifs-install ((count i64)) -> i64
  (set ifs-installed (+ count 1)) (filter-error 0 (addr ifs-config) 1) 0)
(fn ifs-command ((tail i64)) -> i64
  (declare (noinline))
  (? ifs-installed (filter-error 0 (addr ifs-again) 255)
    (match (<$> ifs-install (ifs-parse (parser-skip tail)))
      ((<-> msg) (filter-error 0 msg 255)) ((<+> rc) rc))))
