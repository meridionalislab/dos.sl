; Copyright (c) 2026 David Lucius Severus

; validate an explicit pathname before checking for another installation.
; the default is relative to the root. a supplied path retains its spelling
; relative to the current directory when a later call reopens the file.
(static key-nlsfunc (Str 8) "NLSFUNC")
(static country-installed (Str 32) "NLSFUNC already installed")

(fn country-install ((path i64)) -> i64
  (let* ((source (? (= path (addr country-default)) (country-startup-path) path))
         (n (length-of source)))
    (cond ((and (/= path (addr country-default)) (< (fat-file (fat-lookup path)) 0))
           (filename-report (addr file-missing) path (+ path n)) 2)
          (nls-resident (filename-report (addr country-installed) 0 0) 80)
          (t (copy-bytes 0x990800 source (+ 1 n)) (set nls-resident 1) 0))))

(fn nlsfunc-parse ((raw i64) (count i64)) -> i64
  (let ((p (parser-skip raw)))
    (? (= (rd p) 0)
      (country-install (? count 0x990c00 (addr country-default)))
      (let ((end (filename-end p)))
        (match (filename-parse p end (* count 2) 0x990c00)
          ((<-> msg) (filename-report msg raw end) 0)
          ((<+> next) (musttail nlsfunc-parse (filename-next next 0) 1)))))))

(fn nlsfunc-command ((tail i64)) -> i64 (nlsfunc-parse tail 0))
