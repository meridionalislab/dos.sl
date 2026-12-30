; Copyright (c) 2026 David Lucius Severus

(include "tree-rules.sl")

(static key-tree (Str 8) "TREE")
(static tree-title (Str 32) "Directory PATH listing")
(static tree-label (Str 16) " for Volume ")
(static tree-empty (Str 32) "No sub-directories exist\r\n\n")

(fn tree-header ((path i64) (id i64)) -> i64
  (say tree-title)
  (let ((label (volume-entry)))
    (when label
      (say tree-label)
      (let ((n (do ((i 11 (- i 1))) ((or (= i 0) (/= (rd (+ label i -1)) 32)) i))))
        (filter-write label n))))
  (crlf)
  (when (= (rd (+ (fat-origin) 38)) 41)
    (write-str (+ (addr serial-title) 1))
    (hex-word (rd16 (+ (fat-origin) 41))) (emit-char 45)
    (hex-word (rd16 (+ (fat-origin) 39))) (crlf))
  ; the initial path includes its zero terminator on the output handle
  (emit-char (+ 64 id)) (emit-char 58) (write-str path) (emit-char 0) (crlf))

(fn tree-next ((entry i64)) -> i64
  (? (or (= entry 0) (tree-directory (fat-attr entry) (rd entry))) entry
    (musttail tree-next (fat-next entry))))

(fn tree-indent ((column i64) (start i64) (fill i64)) -> i64
  (wr column start)
  (dotimes (i 3) (wr (+ column i 1) fill)) 0)

; dos fills all thirteen name bytes with spaces for the separator line
; an earlier deeper listing can leave more spaces before the next zero
(fn tree-files ((first i64) (column i64)) -> i64
  (let ((name (+ column 4)))
    (do ((entry first (fat-next entry)) (printed 0 (? visible 1 printed)))
        ((= entry 0)
          (dotimes (i 13) (wr (+ name i) 32))
          (when printed (write-str 0x954100) (crlf)) 0)
      (auto visible (and (= (& (fat-attr entry) 22) 0) (/= (rd entry) 46)))
      (when visible
        (fat-name entry name) (write-str 0x954100) (crlf)))))

; keep one directory of lookahead to select the elbow on the final branch
(fn tree-walk ((dir i64) (depth i64) (ascii i64) (files i64)) -> i64
  (declare (noinline))
  (block result
    (when (or (< dir 0) (< (fat-chain dir) 0) (not (walk-mark dir))) (return result -1))
    (auto first (fat-visible (fat-begin dir)))
    (auto child (tree-next first))
    (auto column (+ 0x954100 (tree-column depth)))
    (when files
      (tree-indent column (tree-stem ascii child) 32)
      (tree-files first column))
    (when (= child 0) (return result 0))
    (unless (tree-room depth) (return result -1))
    (do ((entry child next)) ((= entry 0) 1)
      (auto next (tree-next (fat-next entry)))
      (tree-indent column (tree-branch ascii next) (tree-dash ascii))
      (fat-name entry (+ column 4))
      (write-str 0x954100) (crlf)
      (tree-indent column (tree-stem ascii next) 32)
      (auto head (fat-head entry))
      (when (or (= head 0) (< (tree-walk head (+ depth 1) ascii files) 0))
        (return result -1)))))

; changing to the parent of the root is an error
(fn tree-resolve ((path i64) (dir i64) (start i64) (root i64)) -> i64
  (let* ((end (do ((p start (+ p 1))) ((or (= (rd (+ path p)) 0) (= (rd (+ path p)) 92)) p)))
         (n (- end start)))
    (? (and (= dir root) (= n 2) (= (rd16 (+ path start)) 0x2e2e)) -1
      (let ((child (fat-descend dir path start n)))
        (? (or (< child 0) (= (rd (+ path end)) 0)) child
          (musttail tree-resolve path child (+ end 1) root))))))

(fn tree-list ((path i64) (flags i64) (id i64)) -> i64
  (tree-header path id)
  (zero-bytes 0x954100 256)
  (walk-begin)
  (let* ((n (length-of path))
         (invalid (or (= (rd16 path) 0x5c5c) (and (> n 1) (= (rd (+ path n -1)) 92))))
         (root (rd16 (+ (drive-row id) 2)))
         (dir (? invalid -1 (tree-resolve path (? (= (rd path) 92) root (drive-current id)) 0 root)))
         (result (tree-walk dir 0 (& flags 1) (& flags 2))))
    (when (< result 0) (report-argument (addr file-bad-path) path (+ path n) 0))
    (when (<= result 0) (say tree-empty))
    (< result 0)))

; a comma alone occupies the optional path position
; after a path the parser consumes one delimiter
(fn tree-after-path ((end i64)) -> i64
  (let ((p (skip-space end)))
    (? (or (= (rd p) 44) (and (= p end) (argument-delimiter (rd p)))) (+ p 1) p)))

(fn tree-options ((args i64) (flags i64) (seen i64)) -> i64
  (let* ((p (skip-space args)) (c (rd p)) (path 0x954000)
         ; the command suffix buffer starts at the slash with no leading space
         (first (and (= flags 0) (= seen 0) (/= args 0xa61000))))
    (cond ((= c 0)
            (? (< seen 0) (filter-error 0 (addr invalid-drive) 1)
              (tree-list path flags (? seen seen (+ default-drive 1)))))
          ((= c 44)
            (? seen (report-argument (addr file-extra) p (+ p 1) first)
              (musttail tree-options (+ p 1) flags (+ default-drive 1))))
          (t
            (let* ((end (do ((q (+ p 1) (+ q 1)))
                            ((or (filter-break (rd q)) (argument-delimiter (rd q))) q)))
                   (n (- end p)))
              (cond ((= c 47)
                      (let ((bit (case (fold-case (rd (+ p 1))) (65 1) (70 2) (otherwise 0))))
                        (cond ((and bit (> n 2) (= (rd (+ p 2)) 58))
                                (report-argument (addr file-format) p end first))
                              ((or (= bit 0) (/= n 2) (& flags bit))
                                (report-argument (addr file-switch) p end first))
                              (t (musttail tree-options end (| flags bit) seen)))))
                    ((< (find-char p 61) end) (report-argument (addr file-keyword) p end first))
                    (seen (report-argument (addr file-extra) p end first))
                    ((or (= c 34) (= c 43) (= c 59)) (report-argument (addr file-format) p end first))
                    (t
                      (let* ((drive-given (and (> n 1) (= (rd (+ p 1)) 58)))
                             (start (? drive-given (+ p 2) p))
                             (count (- end start))
                             (valid (? drive-given (? (drive-letter c) (drive-of p) -1)
                                      (+ default-drive 1))))
                        (dotimes (i (fat-lesser count 64))
                          (wr (+ path i) (fold-case (rd (+ start i)))))
                        (when count (wr (+ path (fat-lesser count 64)) 0))
                        (when (and (> count 1) (<= count 64) (= (rd (- end 1)) 92) (/= (rd (- end 2)) 92))
                          (wr (+ path count -1) 0))
                        (? (> count 64) (report-argument (addr file-bad-path) path (+ path 64) 0)
                          (musttail tree-options (tree-after-path end) flags valid))))))))))

(fn tree-command ((args i64)) -> i64
  (declare (noinline))
  (wr16 0x954000 46)
  (tree-options args 0 0))
