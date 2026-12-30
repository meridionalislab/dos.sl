; Copyright (c) 2026 David Lucius Severus

; config.sys country=number[,page][,file]. the first matching directory
; entry supplies an omitted page. the us system page stays 437.
(static config-country (Str 8) "COUNTRY")
(static cfg-country-syntax (Str 32) "Error in COUNTRY command")
(static cfg-country-invalid (Str 40) "Invalid country code or code page")
(static cfg-country-missing (Str 24) "Bad or missing ")

(type cfg-value (-> (i64) (<?> (tuple i64 i64))))
(fn cfg-value (p)
  (let* ((end (do ((q p (+ q 1))) ((not (chcp-digit (rd q))) q)))
         (n (chcp-number p end 0)))
    (? (and (> end p) (>= n 0) (<= n 65535))
      (pure (tuple n (skip-space end))) (<-> (addr cfg-country-syntax)))))
(type cfg-choice (-> ((tuple i64 i64)) (<?> (tuple i64 i64 i64))))
(fn cfg-choice (fields)
  (let* ((code (at fields 0)) (tail (at fields 1))
         (next (? (= (rd tail) 44) (skip-space (+ tail 1)) tail)))
    (cond ((and (rd tail) (/= (rd tail) 44)) (<-> (addr cfg-country-syntax)))
          ((or (= (rd next) 0) (= (rd next) 44)) (pure (tuple code -1 next)))
          (t (<$> (lambda (page) (tuple code (at page 0) (at page 1))) (cfg-value next))))))

(type cfg-publish (-> ((tuple i64 i64 i64)) (<?> i64)))
(fn cfg-publish (selection)
  (let* ((p (at selection 2))
         (file (? (= (rd p) 44) (skip-space (+ p 1)) p))
         (n (- (word-end file) file)))
    (cond ((or (and (rd p) (/= (rd p) 44)) (> n 127)) (<-> (addr cfg-country-syntax)))
          (t
            (? n (filename-copy file 0x990a00 n)
              (copy-bytes 0x990a00 (addr country-default) 13))
            (let ((error (country-open 0x990a00 (at selection 0) (at selection 1))))
              (unless (= error 3) (copy-bytes 0x990900 0x990a00 (+ (length-of 0x990a00) 1)))
              (case error
                (0 (pure 0)) (2 (<-> (addr cfg-country-invalid)))
                (otherwise (<-> (addr cfg-country-missing)))))))))
(fn cfg-country ((eq i64) (line i64)) -> i64
  (when (= (rd eq) 61)
    (match (>>= (>>= (cfg-value (skip-space (+ eq 1))) cfg-choice) cfg-publish)
      ((<+> value) value)
      ((<-> message)
       (crlf) (write-str message)
       (when (= message (addr cfg-country-missing)) (write-str 0x990a00))
       (say drv-line) (decimal line 0 0) (crlf)))) 0)
