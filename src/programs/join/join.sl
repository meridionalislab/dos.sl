; Copyright (c) 2026 David Lucius Severus

; join in ibm and microsoft dos 4.00 shares the subst parser and rootpath
; qualification. the mount point is a real directory on the host volume.
(static key-join (Str 8) "JOIN")
(static join-nonempty (Str 32) "Directory not empty - ")

(fn join-occupied ((entry i64)) -> i64
  (cond ((= entry 0) 0)
        ((join-file (fat-attr entry)) 1)
        (t (musttail join-occupied (fat-next entry)))))

(type join-open (-> (i64) (<?> i64)))
(fn join-open (name)
  (let* ((existing (fat-resolve name 1))
         (dir (? (and (< existing 0) (fat-mkdir name)) (fat-resolve name 1) existing)))
    (cond ((<= dir 0) (<-> 10))
          ((|> dir fat-begin fat-visible join-occupied) (<-> 2))
          (t (<+> dir)))))

(type join-target (-> (i64 i64) (<?> i64)))
(fn join-target (id name)
  (let ((host (drive-of name)))
    (? (and (join-target-ok id host physical-count (length-of name))
             (= (rd (subst-row host)) 0) (= (drive-id host) host))
      (<+> name) (<-> 10))))

; attach or detach any logical drives rooted exactly at the mount point.
; never reinterpret a cluster number from a detached disk on its host.
(fn join-rows ((attach i64)) -> i64
  (dotimes (i last-drive)
    (let* ((id (+ i 1)) (row (subst-row id)) (dir (rd16 (+ row 4))))
      (cond ((= id joined) (zero-bytes row 128))
            ((and attach (= (row-volume row 1) join-host)
                  (or (= (rd16 (+ row 2)) join-point) (= dir join-point)))
              (when (= (rd16 (+ row 2)) join-point)
                (wr (+ row 1) joined) (wr16 (+ row 2) 0))
              (wr (+ row 6) joined) (wr16 (+ row 4) 0))
            ((and (not attach) (= (row-volume row 0) joined)
                  (or (= (rd row) 0) (= (rd (+ row 8)) (+ 64 join-host))))
              (when (and (rd row) (= (row-volume row 1) joined))
                (wr (+ row 1) join-host) (wr16 (+ row 2) join-point))
              (wr (+ row 6) join-host) (wr16 (+ row 4) (? dir (rd16 (+ row 2)) join-point)))))) 0)

(fn join-mount ((id i64) (name i64) (dir i64)) -> i64
  (set join-parent (fat-parent dir))
  (set join-host volume-id) (set join-point dir)
  (set join-length (- (length-of name) 2))
  (copy-bytes (join-name) name (+ 3 join-length))
  (set joined id)
  (join-rows 1) (refresh-cwd) 0)

(fn join-add ((from i64) (path i64)) -> i64
  (let ((id (drive-of from)) (text 0x9e1100) (name 0x9e1200))
    (cond ((not (and (mounted-volume id)
                     (join-source-ok id physical-count (+ default-drive 1) (rd (subst-row id)) joined)))
           (subst-report (addr file-parameter) from))
          (t (filename-copy path text (- (subst-end path) path))
             (match (>>= (>>= (subst-qualify text name) (partial join-target id)) join-open)
               ((<-> code)
                 (subst-report (? (= code 2) (addr join-nonempty) (addr file-parameter)) path))
               ((<+> dir) (join-mount id name dir)))))))

(fn join-command ((args i64)) -> i64
  (declare (noinline))
  (subst-args args 0x9e1000)
  (match (subst-parse 0x9e1000 0 0 0)
    ((SubstList)
      (progn (when joined (emit-char (+ 64 joined)) (say subst-arrow) (write-str (join-name)) (crlf)) 0))
    ((SubstFault msg p)
      (subst-report (? (= msg (addr subst-extra)) (addr file-extra) msg) p))
    ((SubstDelete p option)
      (let ((id (drive-of p)))
        (cond ((> id last-drive) (subst-report (addr file-parameter) p))
              ((/= id joined) (subst-report (addr file-parameter) option))
              (t (join-rows 0) (set joined 0) (set join-point 0) (set join-host 0)
                 (refresh-cwd) 0))))
    ((SubstAdd from path) (join-add from path))))
