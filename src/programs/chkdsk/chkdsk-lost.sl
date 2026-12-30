; Copyright (c) 2026 David Lucius Severus

; use the recover workspace while chkdsk owns the console. the first
; byte per unit marks an orphan (1), a predecessor (2), and a tail
; needing eof (4). only a head has a nonzero length in the word table.
(static chk-question (Str 56) "\r\n\r\nConvert lost chains to files (Y/N)?")
(static chk-freed (Str 40) " bytes disk space freed\r\n")
(static chk-potential (Str 48) " bytes disk space would be freed\r\n")
(static chk-saved (Str 32) " recovered files\r\n")
(static chk-would (Str 32) " bytes would be in ")
(static chk-full (Str 104) "   Insufficient room in root directory\r\n   Move files from root directory and repeat CHKDSK")
(fn chk-tag ((id i64)) -> i64 (+ 0x9d0000 id))
(fn chk-span ((id i64)) -> i64 (+ 0x9d2000 (* id 2)))
(fn chk-used ((number i64)) -> i64 (+ 0x9d6000 number))
(fn chk-index ((n i64)) -> i64
  (cond ((>= n fat-limit) 1)
        ((= (rd (chk-tag n)) 0) (musttail chk-index (+ n 1)))
        (t (let* ((link (fat-link n))
                  (mark (? (chk-head link fat-limit) (rd (chk-tag link)) 0)))
             (cond ((& mark 2) 0)
                   (mark (wr (chk-tag link) (| mark 2)) (musttail chk-index (+ n 1)))
                   (t (unless (chk-eof fat-kind link) (wr (chk-tag n) (| 4 (rd (chk-tag n)))))
                      (musttail chk-index (+ n 1))))))))
(fn chk-distance ((n i64) (length i64)) -> i64
  (let ((link (fat-link n)))
    (cond ((>= length fat-limit) 0)
          ((or (not (chk-head link fat-limit)) (= (rd (chk-tag link)) 0)) (+ length 1))
          (t (musttail chk-distance link (+ length 1))))))
; a cycle has no head. count the reached units before offering a repair.
(fn chk-heads ((id i64) (left i64) (chains i64)) -> i64
  (cond ((>= id fat-limit) (? (= left 0) chains 0))
        ((/= (& (rd (chk-tag id)) 3) 1) (musttail chk-heads (+ id 1) left chains))
        (t (let ((n (chk-distance id 0)))
             (wr16 (chk-span id) n)
             (? (or (= n 0) (> n left)) 0
               (musttail chk-heads (+ id 1) (- left n) (+ chains 1)))))))

; reserve existing filennnn.chk names even when they are hidden.
(fn chk-number ((p i64) (left i64) (number i64)) -> i64
  (? (= left 0) number
    (let ((digit (- (rd p) 48)))
      (? (or (< digit 0) (> digit 9)) -1
        (musttail chk-number (+ p 1) (- left 1) (+ (* number 10) digit))))))
(fn chk-slots ((p i64) (count i64) (names i64)) -> i64
  (cond ((>= p fat-root-end) (fat-lesser count (- 10000 names)))
        ((or (= (rd p) 229) (= (rd p) 0)) (musttail chk-slots (+ p 32) (+ count 1) names))
        ((and (= (rd32 p) 0x454c4946) (= (& (rd32 (+ p 8)) 0xffffff) 0x4b4843))
         (let ((n (chk-number (+ p 4) 4 0)))
           (? (or (< n 0) (rd (chk-used n))) (musttail chk-slots (+ p 32) count names)
             (progn (wr (chk-used n) 1) (musttail chk-slots (+ p 32) count (+ names 1))))))
        (t (musttail chk-slots (+ p 32) count names))))
(fn chk-make ((p i64) (number i64) (head i64) (units i64)) -> i64
  (zero-bytes p 32) (wr32 p 0x454c4946) (wr32 (+ p 8) 0x4b4843)
  (dotimes (i 4) (wr (+ p 4 i) (chk-digit number i)))
  (wr16 (+ p 22) fat-time) (wr16 (+ p 24) fat-date)
  (wr16 (+ p 26) head) (wr32 (+ p 28) (* units fat-unit)))
(fn chk-create ((id i64) (p i64) (number i64)) -> i64
  (cond ((>= id fat-limit) 0)
        ((= (rd16 (chk-span id)) 0) (musttail chk-create (+ id 1) p number))
        ((and (rd p) (/= (rd p) 229)) (musttail chk-create id (+ p 32) number))
        ((rd (chk-used number)) (musttail chk-create id p (+ number 1)))
        (t (chk-make p number id (rd16 (chk-span id)))
           (musttail chk-create (+ id 1) (+ p 32) (+ number 1)))))
(fn chk-release ((id i64) (keep i64)) -> i64
  (when (< id fat-limit)
    (let ((tag (rd (chk-tag id))))
      (cond ((and tag (not keep)) (fat-mark id 0))
            ((& tag 4) (fat-mark id (? (= fat-kind 12) 4095 65535)))
            (t 0)))
    (musttail chk-release (+ id 1) keep)))

; dos requests a whole line, echoes it to stdout and examines the first
; character. a redirected input handle can live on a different volume.
(fn chk-answer ((first i64)) -> i64
  (let ((c (dos-get 0 1)))
    (cond ((or (< c 0) (= c 3) (= c 26)) -1)
          ((= c 10) (musttail chk-answer first))
          ((= c 13) (emit-char 13) (crlf) (fold-case first))
          (t (emit-char c) (musttail chk-answer (? first first c))))))
(type chk-ask (-> () (<?> i64)))
(fn chk-ask ()
  (say chk-question)
  (case (chk-answer 0)
    (-1 (<-> 0)) (89 (<+> 1)) (78 (<+> 0)) (otherwise (musttail chk-ask))))
(type chk-convert (-> (i64 i64 i64) (<?> i64)))
(fn chk-convert (flags chains keep)
  (cond ((and keep (< (chk-slots fat-root 0 0) chains)) (<-> (addr chk-full)))
        (t (when (& flags 2)
             ; any earlier file repairs were deferred until this choice.
             (walk-begin)
             (chk-walk fat-root 0 3 130 0 0 0)
             (chk-release 2 keep)
             (when keep (chk-create 2 fat-root 0))
             (fast-purge))
           (<+> keep))))
(fn chk-orphans ((flags i64) (lost i64) (tails i64)) -> i64
  (declare (noinline))
  (let* ((chains (? (chk-index 2) (chk-heads 2 lost 0) 0))
         (count (? chains chains (? tails tails 1))) (saved redirect) (drive volume-id))
    (set redirect -1) (fill-spaces 3) (decimal lost 0 0) (say chk-lost)
    (decimal count 0 0) (say chk-chains) (set redirect saved)
    (? (or (= chains 0) (& flags 16)) -1
      (let ((answer (progn (handle-init) (chk-ask))))
        (fat-choose drive)
        (match (>>= answer (partial chk-convert flags chains))
          ((<-> msg) (progn (when msg (filter-error 0 msg 0) (crlf)) -1))
          ((<+> keep) (? keep chains
            (progn
              (decimal-row (* lost fat-unit) (? (& flags 2) (addr chk-freed) (addr chk-potential)))
              0))))))))
