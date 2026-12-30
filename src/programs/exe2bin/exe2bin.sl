; Copyright (c) 2026 David Lucius Severus

(include "exe2bin-rules.sl")

(static key-exe2bin (Str 8) "EXE2BIN")
(static e2b-extension (Str 8) ".BIN")
(static e2b-invalid (Str 32) "File cannot be converted\r\n")
(static e2b-prompt (Str 40) "Fix-ups needed - base segment (hex):")
(static e2b-data (Str 24) "Invalid data - ")
(static e2b-missing (Str 40) "Required parameter missing -  ")

; distinguish end of input from a blank reply so a redirected prompt can stop
(fn e2b-line () -> i64
  (do ((n 0 (buffered-key 0x956400 5 n c))
       (c (let ((first (dos-get 0 1))) (? (= first 10) (dos-get 0 1) first)) (dos-get 0 1)))
      ((or (< c 0) (= c 3) (= c 13))
       (? (= c 13) (progn (cooked-byte 13) n) -1))))

(fn e2b-hex ((base i64) (n i64)) -> i64
  (block done
    (do ((i 0 (+ i 1)) (value base (& (+ (* value 16) digit) 65535)))
        ((= i n) value)
      (auto c (fold-case (rd (+ 0x956400 i))))
      (auto digit (cond ((and (>= c 48) (<= c 57)) (- c 48))
                        ((and (>= c 65) (<= c 70)) (- c 55)) (t -1)))
      (when (< digit 0) (return done (! value))))))

; the original retry retains the digits preceding an invalid character
(fn e2b-segment ((base i64)) -> i64
  (say e2b-prompt)
  (let ((n (e2b-line)))
    (cond ((< n 0) -1) ((= n 0) (musttail e2b-segment base))
          (t (let ((value (e2b-hex base n)))
               (? (< value 0) (musttail e2b-segment (! value)) value))))))

; check both the table and the target word before changing the load image
; BUG: the original relocation loop trusts a partial read and an unchecked word offset
(fn e2b-fixups ((bytes i64) (header i64) (image i64) (size i64) (count i64)) -> i64
  (block done
    (auto table (rd16 0xa00018))
    (when (or (< table 26) (> (+ table (* count 4)) (fat-lesser bytes header)))
      (return done 0))
    (handle-init)
    (auto segment (e2b-segment 0))
    (when (< segment 0) (return done 0))
    (dotimes (i count)
      (auto pair (+ 0xa00000 table (* i 4)))
      (auto target (e2b-target (rd16 (+ pair 2)) (rd16 pair) size))
      (when (< target 0) (return done 0))
      (auto word (+ image target))
      (wr16 word (e2b-relocate (rd16 word) segment)))
    1))

(fn e2b-save ((dest i64) (image i64) (size i64)) -> i64
  (let ((key (fat-resolve dest 0)))
    (? (< key 0) (filter-error (addr file-bad-dir) dest 0)
      (let ((old (fat-find dest key)))
        (cond ((and old (& (fat-attr old) 23)) (filter-error (addr file-denied) dest 0))
              ((fat-write dest image size 0) 0)
              (t (say disk-space)))))))

; the header and module each occupy at most 127 pages.
; zero fill a short read so it cannot disclose another command buffer
(fn e2b-convert ((entry i64) (dest i64)) -> i64
  (declare (noinline))
  (block done
    (auto bytes (fat-read entry 0 0xa00000 130048))
    (when (or (< bytes 2) (/= (rd16 0xa00000) 0x5a4d)) (return done (say e2b-invalid)))
    (when (< bytes 26) (zero-bytes (+ 0xa00000 bytes) (- 26 bytes)))
    (auto paras (rd16 0xa00008))
    (auto pages (e2b-pages paras (rd16 0xa00004)))
    (when (< pages 0) (return done (say no-memory)))
    (auto count (rd16 0xa00006))
    (auto ip (rd16 0xa00014))
    (when (or (rd32 0xa0000e) (rd16 0xa00016) (not (e2b-entry ip count)))
      (return done (say e2b-invalid)))
    (auto header (* 512 (e2b-header-pages paras)))
    (auto size (e2b-size pages (rd16 0xa00002) ip))
    (auto image (+ 0xa00000 header ip))
    (auto end (+ 0xa00000 bytes))
    (when (< end (+ image size)) (zero-bytes end (- (+ image size) end)))
    (when (and count (not (e2b-fixups bytes header image size count)))
      (return done (say e2b-invalid)))
    (e2b-save dest image size)))

; an omitted output uses the input stem in the current directory
; an explicit drive or directory keeps its own prefix
(fn e2b-names ((source i64) (dest i64)) -> i64
  (declare (noinline))
  (block done
    (auto name (do ((p source (+ p 1))
                    (last source (? (or (= (rd p) 92) (= (rd p) 58)) (+ p 1) last)))
                   ((= (rd p) 0) last)))
    (auto end (+ dest (length-of dest)))
    (auto prefix (or (= dest end) (= (rd (- end 1)) 92) (= (rd (- end 1)) 58)))
    (when (or prefix (>= (fat-resolve dest 1) 0))
      (let ((stem (? prefix end (+ end 1))) (n (- (find-char name 46) name)))
        (unless prefix (wr end 92))
        (copy-bytes stem name n)
        (wr (+ stem n) 0)))
    (unless (has-dot source) (join-ext source source (addr ext-exe)))
    (unless (has-dot dest) (join-ext dest dest (addr e2b-extension)))
    (auto key (fat-resolve source 0))
    (when (< key 0) (return done (filter-error (addr file-bad-dir) source 0)))
    (auto entry (fat-find source key))
    (cond ((= entry 0) (filter-error (addr file-missing) source 0))
          ((< (fat-file entry) 0) (filter-error (addr file-denied) source 0))
          (t (e2b-convert entry dest)))))

; keep the original argument span until the parser has accepted it
(fn e2b-args ((start i64) (count i64)) -> i64
  (let* ((p (skip-space start)) (c (rd p)))
    (cond ((= c 0) (? count (e2b-names 0x956200 0x956300)
                     (filter-error 0 (addr e2b-missing) 0)))
          ((or (= c 44) (= c 59))
           (case count
             (0 (filename-report (addr file-required) start (+ p 1)))
             (1 (musttail e2b-args (+ p 1) 2))
             (otherwise (filename-report (addr file-extra) start (+ p 1)))))
          (t (let ((end (filename-end p)) (out (? count 0x956300 0x956200)))
               (match (filename-parse p end count out)
                 ((<-> error) (filename-report error start end))
                 ((<+> next)
                   (? (wildcard out) (filter-error (addr e2b-data) out 0)
                     (musttail e2b-args (filename-next next 1) (+ count 1))))))))))

; dos exits with status zero after either a conversion or a diagnostic
(fn exe2bin-command ((args i64)) -> i64
  (declare (noinline))
  (wr 0x956300 0)
  (e2b-args args 0))
