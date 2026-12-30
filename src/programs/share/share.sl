; Copyright (c) 2026 David Lucius Severus

; share accepts /f and /l as minimum sizes. repeated switches can raise
; either limit. the installation check follows syntax validation.
(static key-share (Str 8) "SHARE")
(static share-duplicate (Str 32) "SHARE already installed")

(fn share-install ((bytes i64) (locks i64) (quiet i64)) -> i64
  (cond ((and share-limit (not (or share-quiet quiet)))
         (filename-report (addr share-duplicate) 0 0) 255)
        (share-limit (set share-quiet quiet) 0)
        ((not (share-fits bytes locks)) (filter-error 0 (addr no-memory) 255))
        (t (set share-space bytes) (set share-limit locks) (set share-quiet quiet) (share-reset) 0)))

(type share-number (-> (i64 i64) (<?> i64)))
(fn share-number (p end)
  (? (= p end) (pure 0)
    (? (/= (rd p) 58) (<-> (addr file-switch))
      (let ((n (chcp-number (+ p 1) end 0)))
        (cond ((or (= (+ p 1) end) (< n 0)) (<-> (addr file-format)))
              ((or (= n 0) (> n 65535)) (<-> (addr chcp-outside)))
              (t (pure n)))))))

(type share-option (-> (i64 i64) (<?> i64)))
(fn share-option (p end)
  (let ((key (fold-case (rd (+ p 1)))))
    (cond ((/= (rd p) 47) (<-> (addr file-format)))
          ((or (= key 70) (= key 76)) (share-number (+ p 2) end))
          ((and (= key 78) (> (- end p) 2) (= (fold-case (rd (+ p 2))) 67))
           (<$> (lambda (n) -1) (share-number (+ p 3) end)))
          (t (<-> (addr file-switch))))))

(fn share-options ((raw i64) (bytes i64) (locks i64) (quiet i64)) -> i64
  (let ((p (parser-skip raw)))
    (? (= (rd p) 0) (share-install bytes locks quiet)
      (let* ((end (chcp-end p)) (key (fold-case (rd (+ p 1))))
             (next (filename-next end 0)))
        (match (share-option p end)
          ((<-> msg) (filename-report msg raw end) 255)
          ((<+> n) (musttail share-options next
                     (? (and (= key 70) (> n bytes)) n bytes)
                     (? (and (= key 76) (> n locks)) n locks)
                     (or quiet (< n 0)))))))))

(fn share-command ((tail i64)) -> i64 (share-options tail 2048 20 0))
