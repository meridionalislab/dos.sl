; Copyright (c) 2026 David Lucius Severus

; leave a directory prefix in the argument and parse the leaf into an fcb
(fn mask-directory ((path i64) (fcb i64)) -> i64
  (declare (noinline))
  (let* ((dir (fat-resolve path 1))
         (end (+ path (length-of path)))
         (leaf (argument-leaf path)))
    (cond ((>= dir 0)
           (unless (or (= (rd (- end 1)) 92) (= (rd (- end 1)) 58)) (wr16 end 92))
           (fcb-parse-name (addr all-files) (+ (addr all-files) 4) fcb 0)
           dir)
          (t (fcb-parse-name leaf (+ end 1) fcb 0)
             (wr leaf 0)
             (? (= leaf path) (fat-cwd) (fat-resolve path 1))))))

(fn path-drive-ok ((p i64)) -> i64
  (or (/= (rd (+ p 1)) 58) (= (drive-letter (rd p)) 1)))

; defer directory creation until the first write except with /s /e.
(fn ensure-directories ((path i64) (i i64) (end i64)) -> i64
  (cond ((>= i end) 1)
        ((or (= i 0) (/= (rd (+ path i)) 92) (= (rd (+ path i -1)) 58))
         (musttail ensure-directories path (+ i 1) end))
        (t (wr (+ path i) 0)
           (let ((ok (or (>= (fat-resolve path 1) 0) (fat-mkdir path))))
             (wr (+ path i) 92)
             (? ok (musttail ensure-directories path (+ i 1) end) 0)))))
