; Copyright (c) 2026 David Lucius Severus

(include "attrib-rules.sl")

(static key-attrib (Str 8) "ATTRIB")

(fn attrib-diagnostic ((message i64) (name i64)) -> i64
  (filename-report message name (? name (+ name (length-of name)) 0)) 1)

(fn attrib-file ((entry i64) (end i64) (plus i64) (minus i64)) -> i64
  (let ((attr (fat-attr entry)))
    (? (or plus minus)
      (wr (+ entry 11) (attrib-update attr plus minus))
      (progn
        (fat-name entry end)
        (fill-spaces 2) (emit-char (? (& attr 32) 65 32))
        (fill-spaces 4) (emit-char (? (& attr 1) 82 32))
        (fill-spaces 5) (write-str 0x956100) (crlf))))
  1)

; visit children before files and restore the path by reusing the parent offset
; the root has no parent and each child must link back to its caller
(fn attrib-walk ((dir i64) (used i64) (pat i64) (plus i64) (minus i64) (deep i64)) -> i64
  (declare (noinline))
  (block done
    (when (and deep (not (walk-mark dir))) (return done -3))
    (auto first (fat-visible (fat-begin dir)))
    (auto end (+ 0x956100 used))
    (auto nested
      (? deep
        (do ((entry first (fat-next entry))
             (seen 0
               (? (and (= (& (fat-attr entry) 22) 16) (/= (rd entry) 46))
                 (let* ((head (fat-head entry))
                        (next (attrib-child used (fat-name entry end))))
                   (when (or (= next 0) (< (fat-chain head) 1) (/= (fat-parent head) dir))
                     (return done -3))
                   (wr (+ 0x9560ff next) 92)
                   (let ((child (attrib-walk head next pat plus minus deep)))
                     (when (< child 0) (return done child))
                     (+ seen child)))
                 seen)))
            ((= entry 0) seen))
        0))
    (do ((entry first (fat-next entry))
         (count nested
           (? (and (= (& (fat-attr entry) 22) 0) (/= (rd entry) 46)
                    (fcb-match pat entry))
             (+ count (attrib-file entry end plus minus)) count)))
        ((= entry 0) count))))

; preserve explicit dot components in the printed path
(fn attrib-search ((name i64) (plus i64) (minus i64) (deep i64)) -> i64
  (declare (noinline))
  (block done
    (auto drive-name (= (rd (+ name 1)) 58))
    (when (and drive-name (/= (drive-letter (rd name)) 1)) (return done -15))
    (auto start (? drive-name (+ name 2) name))
    (auto pat (do ((s start (+ s 1)) (last start (? (= (rd s) 92) (+ s 1) last)))
                  ((= (rd s) 0) last)))
    ; an fcb parser also accepts a drive so reject any second prefix here
    (when (or (= (rd pat) 0) (rd (find-char start 47)) (rd (find-char start 58))) (return done -3))
    (auto path 0x956100)
    (wr16 path (+ 0x3a00 (? drive-name (fold-case (rd name)) (+ 65 default-drive))))
    (auto base
      (? (= (rd start) 92) 2
        (let ((n (fat-drive-cwd (drive-of name) (+ path 2))))
          (when (= n 0) (return done -3))
          (? (= n 1) 3 (progn (wr (+ path n 2) 92) (+ n 3))))))
    ; the release expands a final dot or parent before applying the search mask
    (auto parent (and (= (rd16 pat) 0x2e2e) (= (rd (+ pat 2)) 0)))
    (auto mask (? (or parent (= (rd16 pat) 46)) (addr all-files) pat))
    (auto used (+ base (- pat start) (? parent 3 0)))
    (when (> used 127) (return done -3))
    (copy-bytes (+ path base) start (- pat start))
    (when parent (wr32 (- (+ path used) 3) 0x5c2e2e))
    (wr (+ path used) 0)
    (auto dir (fat-resolve path 1))
    (when (< dir 0) (return done -3))
    ; parse once so every directory uses the same padded short name
    (auto width (length-of mask))
    (auto parsed (fcb-parse-name mask (+ mask width 1) 0x956200 0))
    (when deep (walk-begin))
    (? (/= (/ parsed 256) width) -3
      (attrib-walk dir used 0x956201 plus minus deep))))

(fn attrib-apply ((name i64) (plus i64) (minus i64) (deep i64)) -> i64
  (? (= name 0) (attrib-diagnostic (addr missing-parameter) 0)
    (case (attrib-search name plus minus deep)
      (-15 (attrib-diagnostic (addr file-drive) name))
      (-3 (attrib-diagnostic (addr file-bad-dir) name))
      (0 (attrib-diagnostic (addr file-missing) name))
      ; the release c runtime leaves al=7 on success and 1 on error.
      (otherwise 7))))

; option errors retain the original spelling, while filenames are folded.
(fn attrib-options ((p i64) (name i64) (plus i64) (minus i64) (deep i64)) -> i64
  (let* ((last (word-end p)) (next (skip-space last)) (n (- last p))
         (sign (rd p)) (key (fold-case (rd (+ p 1)))))
    (cond ((= sign 0) (attrib-apply name plus minus deep))
          ((= sign 47)
           (? (and (= n 2) (= key 83) (= deep 0))
             (musttail attrib-options next name plus minus 1)
             (progn (filename-report (? (and (= n 2) (= key 83))
                       (addr file-format) (addr file-switch)) p last) 1)))
          ((or (= sign 43) (= sign 45))
           (let ((bit (case key (82 1) (65 32) (otherwise 0))))
             (cond ((or (/= n 2) (= bit 0)) (filename-report (addr file-format) p last) 1)
                   ((& (| plus minus) bit) (attrib-diagnostic (addr file-format) 0))
                   ((= sign 43) (musttail attrib-options next name (| plus bit) minus deep))
                   (t (musttail attrib-options next name plus (| minus bit) deep)))))
          ((> n 127) (filename-report (addr file-format) p last) 1)
          (name (filename-copy p 0x956300 n) (attrib-diagnostic (addr file-parameter) 0x956300))
          (t (filename-copy p 0x956000 n)
             (musttail attrib-options next 0x956000 plus minus deep)))))

(fn attrib-command ((args i64)) -> i64
  (attrib-options (skip-space args) 0 0 0 0))
