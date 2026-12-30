; Copyright (c) 2026 David Lucius Severus

; dos/macro2.asm, canonicalize and $nametrans. the shell and ah=60h
; work in separate buffers so a guest call cannot rewrite a shell tail.
(include "qualify-rules.sl")
(fn subst-parent ((base i64) (n i64)) -> i64
  (? (= n 0) -1
    (? (= (rd (+ base n -1)) 92) (- n 1) (musttail subst-parent base (- n 1)))))

; expand stars and clip each field to the dos 8.3 width. return the new
; output position or a dos error, leaving room for the final zero byte.
(fn dir-field ((p i64) (end i64) (out i64) (room i64)) -> i64
  (? (= p end) out
    (let ((c (rd p)))
      (cond ((= c 42) (dotimes (i room) (wr (+ out i) 63))
             (musttail dir-field (+ p 1) end (+ out room) 0))
            ((and (/= c 63) (/= c 32) (fat-illegal c)) -2)
            ((= room 0) (musttail dir-field (+ p 1) end out 0))
            (t (wr out c) (musttail dir-field (+ p 1) end (+ out 1) (- room 1)))))))
(fn dir-trim ((base i64) (end i64)) -> i64
  (? (and (> end base) (= (rd (- end 1)) 32)) (musttail dir-trim base (- end 1)) end))
(fn dir-piece ((p i64) (end i64) (out i64)) -> i64
  (let* ((dot (find-char p 46)) (stem (? (< dot end) dot end))
         (next (dir-trim out (dir-field p stem out 8))))
    (cond ((or (= (rd p) 32) (<= next out)) -2)
          ((>= (+ stem 1) end) next)
          ((< (find-char (+ stem 1) 46) end) -2)
          (t (let ((tail (dir-trim (+ next 1) (dir-field (+ stem 1) end (+ next 1) 3))))
               (cond ((< tail 0) -2) ((= tail (+ next 1)) next)
                     (t (wr next 46) tail)))))))

; remove dot components before consulting the fat. the parent of a
; logical root is invalid, including the root of a substituted drive.
(fn dir-parts ((p i64) (base i64) (n i64) (translate i64)) -> i64
  (cond ((< n 0) -3) ((> n 125) -2)
        ((= (rd p) 0)
          (cond ((= n 0) (wr16 base 92) 1)
                ((/= (rd (- p 1)) 92) (wr (+ base n) 0) n)
                ((and translate (< n 125)) (wr16 (+ base n) 92) (+ n 1))
                (t -3)))
        ((= (rd p) 92) (musttail dir-parts (+ p 1) base n translate))
        (t (let* ((end (find-char p 92)) (width (- end p)))
             (cond ((and (= width 1) (= (rd p) 46)) (musttail dir-parts end base n translate))
                   ((and (= width 2) (= (rd16 p) 0x2e2e))
                    (musttail dir-parts end base (subst-parent base n) translate))
                   (t (wr (+ base n) 92)
                      (let ((next (dir-piece p end (+ base n 1))))
                        (? (< next 0) (name-error (rd end))
                          (musttail dir-parts end base (- next base) translate)))))))))

(type dir-qualify (-> (i64 i64 i64) (<?> i64)))
(fn dir-qualify (op path out)
  (let* ((id (? (drive-of path) (drive-of path) (+ default-drive 1)))
         (part (? (drive-of path) (+ path 2) path)) (base (+ out 2))
         (n (? (= (rd part) 92) 0 (fat-drive-cwd id base))))
    (wr16 out (+ 0x3a40 id))
    (let ((size (dir-parts part base (? (= n 1) 0 n) (= op 4))))
      (? (< size 0) (<-> (- 0 size)) (<+> out)))))

; a device without a path component is independent of the current directory.
(static dos-clock-name (Str 8) "CLOCK$")
(static dos-com-name (Str 4) "COM")
(static dos-lpt-name (Str 4) "LPT")
(fn dir-device ((arg i64)) -> i64
  (and (not (rd (find-char arg 92)))
    (case (- (find-char arg 46) arg)
      (3 (or (equal-name arg (addr device-con) 3) (equal-name arg (addr device-nul) 3)
             (equal-name arg (addr device-aux) 3) (equal-name arg (addr device-prn) 3)))
      (4 (let ((c (rd (+ arg 3))))
           (or (and (equal-name arg (addr dos-com-name) 3) (name-indexed c 4))
               (and (equal-name arg (addr dos-lpt-name) 3) (name-indexed c 3)))))
      (6 (equal-name arg (addr dos-clock-name) 6))
      (8 (or (and (smart-active) (equal-name arg (addr device-smart) 8))
             (and (ems-active) (equal-name arg (addr device-ems) 8))))
      (otherwise 0))))
(fn dir-physical ((raw i64) (path i64) (out i64)) -> i64
  (let* ((id (drive-id (drive-of path))) (row (subst-row id))
         (alias (rd row)) (root (? alias (+ row 8) path))
         (prefix (? alias (length-of root) 2))
         (tail (+ path 2)) (arg (? (drive-of raw) (+ raw 2) raw)))
    (copy-bytes out root prefix)
    (unless alias (wr out (+ id 64)))
    (? (dir-device arg)
      (progn (wr (+ out 2) 47) (copy-bytes (+ out 3) arg (+ 1 (length-of arg))))
      (let ((keep (? (and (> prefix 2) (= (rd (- (+ out prefix) 1)) 92)) (- prefix 1) prefix)))
        (? (and (> keep 2) (= (rd16 tail) 92)) (wr (+ out keep) 0)
          (copy-bytes (+ out keep) tail (+ 1 (length-of tail))))))
    (let ((suffix (+ out 2 join-length)))
      (? (and joined (equal-name out (join-name) (+ 2 join-length)) (name-boundary (rd suffix)))
        (progn (wr16 (- suffix 2) (+ 0x3a40 joined))
               (unless (rd suffix) (wr16 suffix 92)) (- suffix 2))
        out))))

; validate a complete, bounded asciiz input before using any guest result
; memory. folding and slash conversion take place before the first write.
(fn dir-input ((p i64) (out i64) (i i64)) -> i64
  (? (= i 128) 0
    (let ((c (rd (+ p i))))
      (wr (+ out i) (? (= c 47) 92 (fold-case c)))
      (? c (musttail dir-input p out (+ i 1)) i))))
(fn dir-wild-parent ((p i64) (wild i64)) -> i64
  (case (rd p)
    (0 0) ((42 63) (musttail dir-wild-parent (+ p 1) 1))
    (92 (? (and wild (rd (+ p 1))) 1 (musttail dir-wild-parent (+ p 1) 0)))
    (otherwise (musttail dir-wild-parent (+ p 1) wild))))

; $nametrans returns the last matched cds character in al. a device
; translation leaves the colon and slash in ax.
(fn dir-ax ((id i64) (name i64)) -> i64
  (? (= (rd (+ name 2)) 47) 0x3a2f
    (let* ((cwd 0x931600) (n (fat-drive-cwd id cwd)) (rest (+ name 2 n)))
      (? (and n (equal-name cwd (+ name 2) n)
               (or (= n 1) (name-boundary (rd rest)))) (rd (- rest 1)) 0))))
(fn dir-publish ((name i64) (dest i64) (ax i64)) -> i64
  (let ((n (length-of name)))
    (cond ((not (name-fits n)) -2) ((dir-wild-parent name 0) -3)
          (t (copy-bytes dest name (+ n 1)) ax))))

; the server part of a unc name is not an 8.3 field.
(fn dir-unc ((path i64) (dest i64) (ax i64)) -> i64
  (let* ((end (find-char (+ path 2) 92)) (n (- end path)) (out 0x931300))
    (copy-bytes out path n)
    (? (= (rd end) 0)
      (progn (wr (+ out n) 0) (dir-publish out dest ax))
      (let ((size (dir-parts end (+ out n) 0 1)))
        (? (< size 0) size (dir-publish out dest ax))))))
(fn full-name ((path i64) (dest i64)) -> i64
  (declare (noinline))
  (let* ((raw 0x931000) (length (dir-input path raw 0))
         (letter (and length (= (rd (+ raw 1)) 58))) (part (? letter (+ raw 2) raw)))
    (cond ((or (= length 0) (drive-only raw)) -2)
          ((= (rd16 part) 0x5c5c) (dir-unc part dest (? letter 0x3a00 0)))
          ((and letter (not (drive-letter (rd raw)))) -3)
          (t (match (<$> (lambda (name) (dir-physical raw name 0x931300)) (dir-qualify 4 raw 0x931100))
               ((<-> code) (- 0 code))
               ((<+> name) (dir-publish name dest (dir-ax (drive-of raw) name))))))))
