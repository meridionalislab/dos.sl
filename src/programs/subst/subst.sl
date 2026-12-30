; Copyright (c) 2026 David Lucius Severus

(static key-subst (Str 8) "SUBST")

(fn subst-display ((id i64)) -> i64
  (? (> id last-drive) 0
    (let ((row (subst-row id)))
      (when (rd row)
        (emit-char (+ 64 id)) (say subst-arrow) (write-str (+ row 8)) (crlf))
      (musttail subst-display (+ id 1)))))

; the path check precedes the destination letter check, as in insert.
(type subst-open (-> (i64) (<?> i64)))
(fn subst-open (name)
  (let ((dir (fat-resolve name 1)))
    (cond ((>= dir 0) (pure dir))
          ((or (device-name (path-leaf name)) (fat-lookup name)) (<-> 10))
          (t (<-> 3)))))

(fn subst-can-change ((id i64) (remove i64)) -> i64
  (and (/= id joined) (subst-allowed id last-drive (+ default-drive 1) (rd (subst-row id)) remove)))
(type subst-check (-> (i64 i64 i64) (<?> i64)))
(fn subst-check (id name dir)
  (cond ((or (= id (drive-of name)) (not (subst-can-change id 0))) (<-> 15))
        ((or (not (physical-drive (drive-of name))) (rd (subst-row (drive-of name))) (not (subst-fits (length-of (+ name 2))))) (<-> 10))
        (t (<+> dir))))

(fn subst-add ((from i64) (path i64)) -> i64
  (let* ((id (drive-of from)) (row (subst-row id)) (text 0x9e1100) (name 0x9e1200))
    (filename-copy path text (- (subst-end path) path))
    (match (>>= (>>= (subst-qualify text name) subst-open) (partial subst-check id name))
      ((<-> code)
        (subst-report (? (= code 3) (addr file-bad-dir) (addr file-parameter))
                      (? (= code 15) from path)))
      ((<+> dir)
        (copy-bytes (+ row 8) name (+ 1 (length-of name)))
        (wr (+ row 1) volume-id) (wr (+ row 6) volume-id)
        (wr16 (+ row 2) dir) (wr16 (+ row 4) dir) (wr row 1) 0))))

(fn subst-command ((args i64)) -> i64
  (declare (noinline))
  (subst-args args 0x9e1000)
  (match (subst-parse 0x9e1000 0 0 0)
    ((SubstList) (subst-display 2))
    ((SubstFault msg p) (subst-report msg p))
    ((SubstDelete p option)
      (let ((id (drive-of p)))
        (? (subst-can-change id 1) (progn (zero-bytes (subst-row id) 128) 0)
          (subst-report (addr file-parameter) p))))
    ((SubstAdd from path) (subst-add from path))))
