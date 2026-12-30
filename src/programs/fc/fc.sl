; Copyright (c) 2026 David Lucius Severus

; fc, ibm and microsoft ms-dos 4.00. keep the two original path spellings.
(static key-fc (Str 8) "FC")
(static fc-use (Str 80) "usage: fc [/a] [/b] [/c] [/l] [/lbNN] [/w] [/t] [/n] [/NNNN] file1 file2\r\n")
(static fc-incompatible (Str 32) "fc: Incompatible switches\r\n")
(static fc-missing (Str 40) " - No such file or directory\r\n")
(static fc-denied (Str 32) " - Permission denied\r\n")
(static fc-cannot (Str 24) "fc: cannot open ")
(static fc-memory (Str 32) "fc: out of memory\r\n\r\n")
(static fc-same (Str 40) "fc: no differences encountered\r\n")
(static fc-prefix (Str 8) "fc: ")
(static fc-longer (Str 16) " longer than ")
(static fc-extensions (Str 32) ".EXE.OBJ.LIB.COM.BIN.SYS")
(static fc-heading (Str 8) "***** ")
(static fc-end (Str 16) "*****\r\n\r\n")
(static fc-ellipsis (Str 8) "...\r\n")
; messages.asm has two literal bytes at the end of resyncmes.
(static fc-resync (Str 48) "Resync failed.  Files are too different\\n")

; the option byte is a b c l w t n, followed by two 16-bit counts.
(fn fc-limit ((flags i64)) -> i64 (& 65535 (ash flags -8)))
(fn fc-sync ((flags i64)) -> i64 (ash flags -24))
(fn fc-number ((p i64) (fallback i64)) -> i64
  (let ((n (do ((q p (+ q 1)) (v 0 (& 65535 (+ (* v 10) (- (rd q) 48)))))
               ((not (chcp-digit (rd q))) (? (= p q) 65535 v)))))
    (? (= n 65535) fallback n)))

(type fc-switch (-> (i64 i64) (<?> i64)))
(fn fc-switch (p flags)
  (let* ((c (|> p rd fold-case))
         (bit (case c (65 1) (66 2) (67 4) (76 8) (87 16) (84 32) (78 64) (otherwise 0))))
    (cond ((and (= c 76) (= (fold-case (rd (+ p 1))) 66))
           (<+> (| (& flags (! 0xffff00)) (ash (fc-number (+ p 2) 100) 8))))
          (bit (<+> (| flags bit)))
          ((/= (digits-end p) (word-end p)) (<-> (addr fc-use)))
          ((= (fc-number p -1) -1) (<+> flags))
          (t (<+> (| (| (& flags 0xffffff) 8) (ash (fc-number p 2) 24)))))))

; the c argument reader removes quotes before fc separates attached switches.
(fn fc-name ((p i64) (out i64) (quoted i64)) -> i64
  (let ((c (rd p)))
    (cond ((= c 34) (musttail fc-name (+ p 1) out (not quoted)))
          ((or (= c 0) (= c 47) (and (not quoted) (space-byte c))) (wr out 0) p)
          (t (wr out c) (musttail fc-name (+ p 1) (+ out 1) quoted)))))

(type fc-options (-> (i64 i64 i64) (<?> i64)))
(fn fc-options (args count flags)
  (let* ((p (skip-space args)) (c (rd p)))
    (cond ((= c 0) (? (= count 2) (<+> flags) (<-> (addr fc-use))))
          ((= c 47)
           (let ((q (+ p 1)))
             (match (fc-switch q flags)
               ((<-> msg) (<-> msg))
               ((<+> mode)
                (musttail fc-options (do ((k q (+ k 1))) ((assign-stop (rd k)) k)) count mode)))))
          ((>= count 2) (<-> (addr fc-use)))
          (t (musttail fc-options (fc-name p (? count 0xa00100 0xa00000) 0) (+ count 1) flags)))))

(fn fc-binary-name ((path i64)) -> i64
  (let ((n (length-of path)))
    (and (>= n 4)
      (do ((i 0 (+ i 4)))
          ((or (= i 24) (equal-name (+ path (- n 4)) (+ (addr fc-extensions) i) 4)) (< i 24))))))

(type fc-mode (-> (i64) (<?> i64)))
(fn fc-mode (flags)
  (? (and (& flags 2) (& flags 72)) (<-> (addr fc-incompatible)) (<+> flags)))
(fn fc-default ((flags i64)) -> i64
  (? (and (= (& flags 10) 0) (fc-binary-name 0xa00000)) (| flags 2) flags))

; one address per cluster fits in 32 kib even for the largest mounted volume.
; validate the whole fat chain before publishing any pointers.
(type fc-open (-> (i64) (<?> i64)))
(fn fc-open (path)
  (? (word-is path device-nul) (<+> 0)
    (let* ((entry (append-file path)) (units (fat-file entry)))
      (? (and (>= units 0) (<= units 8192)) (<+> entry)
        (<-> (? (>= (fat-resolve path 1) 0) (- 0 path) path))))))

(fn fc-index ((entry i64) (index i64)) -> i64
  (? (= entry 0) 0
    (let ((n (fat-length entry)))
      (do ((i 0 (+ i fat-unit)) (cluster (fat-head entry) (fat-link cluster))
           (p index (+ p 4)))
          ((>= i n) n) (wr32 p (fat-cluster cluster))))))

(fn fc-byte ((index i64) (i i64)) -> i64
  (rd (+ (rd32 (+ index (* 4 (/ i fat-unit)))) (% i fat-unit))))
(fn fc-hex ((c i64)) -> i64 (when (< c 16) (emit-char 48)) (hex-integer c))
(fn fc-diff ((n i64) (x i64) (y i64)) -> i64
  (declare (noinline))
  (hex-word (ash n -16)) (hex-word n) (emit-char 58) (emit-char 32)
  (fc-hex x) (emit-char 32) (fc-hex y) (crlf) 1)

(fn fc-binary ((a i64) (b i64)) -> i64
  (do ((i 0 (+ i 1)) (changed 0 (? (= x y) changed (fc-diff i x y))))
      ((= i (fat-lesser a b))
       (cond ((/= a b)
              (say fc-prefix) (write-str (? (> a b) 0xa00000 0xa00100))
              (say fc-longer) (write-str (? (> a b) 0xa00100 0xa00000)) (crlf) 1)
             (changed 1) (t (say fc-same))))
    (auto x (fc-byte 0x960000 i))
    (auto y (fc-byte 0x968000 i))))

; each window contains up to 227 records, a line number and 128 text bytes.
; /t uses fgets on a binary file and strips the last character unconditionally.
(fn fc-row ((index i64) (i i64)) -> i64 (+ index 0x10000 (* 132 i)))
(fn fc-space ((c i64)) -> i64 (or (= c 32) (and (>= c 9) (<= c 13))))
(fn fc-skip ((flags i64) (p i64)) -> i64
  (? (& flags 16) (do ((q p (+ q 1))) ((not (|> q rd fc-space)) q)) p))

(fn fc-terminate ((out i64) (n i64) (raw i64)) -> i64
  (wr (+ out n) 0)
  (when raw (let ((k (length-of out))) (when k (wr (+ out (- k 1)) 0)))) 0)

(fn fc-read ((index i64) (size i64) (pos i64) (out i64) (n i64) (raw i64)) -> i64
  (? (or (= pos size) (= n 127))
    (progn
      (fc-terminate out n raw)
      (? (= n 0) -1 pos))
    (let ((c (fc-byte index pos)))
      (cond ((= c 10)
             (? raw (progn (wr (+ out n) c) (fc-terminate out (+ n 1) 1)) (wr (+ out n) 0))
             (+ pos 1))
            ((and (not raw) (= c 13)) (musttail fc-read index size (+ pos 1) out n raw))
            ((and (not raw) (= c 9))
             (let ((stop (fat-lesser 127 (+ n (- 8 (% n 8))))))
               (dotimes (j (- stop n)) (wr (+ out n j) 32))
               (musttail fc-read index size (+ pos 1) out stop raw)))
            (t (wr (+ out n) c) (musttail fc-read index size (+ pos 1) out (+ n 1) raw))))))

; a cursor carries the total lines accepted, byte offset and buffered count.
; skipped blank records still consume one read attempt in xfill.
(fn fc-fill ((index i64) (size i64) (state i64) (flags i64) (room i64)) -> i64
  (let* ((pos (& (ash state -8) 0xffffff)) (n (& state 255)))
    (? (or (= room 0) (= pos size)) state
      (let* ((row (fc-row index n)) (p (+ row 4))
             (end (fc-read index size pos p 0 (& flags 32))))
        (? (< end 0) (+ state (ash (- size pos) 8))
          (let* ((accepted (or (not (& flags 16)) (/= (|> p (partial fc-skip flags) rd) 0)))
                 (next (+ state (ash (- end pos) 8) (? accepted 0x100000001 0))))
            (when accepted (wr32 row (ash next -32)))
            (musttail fc-fill index size next flags (- room 1))))))))

(fn fc-discard ((index i64) (state i64) (n i64)) -> i64
  (when n (copy-bytes (fc-row index 0) (fc-row index n) (* 132 (- (& state 255) n))))
  (- state n))
(fn fc-refill ((index i64) (size i64) (state i64) (flags i64)) -> i64
  (fc-fill index size state flags (- (fc-limit flags) (& state 255))))

(fn fc-letter ((flags i64) (p i64)) -> i64 (? (& flags 4) (label-upper (rd p)) (rd p)))
(fn fc-equal ((x i64) (y i64) (flags i64)) -> i64
  (let* ((a (fc-skip flags x)) (b (fc-skip flags y)) (c (fc-letter flags a)))
    (cond ((/= c (fc-letter flags b)) 0) ((= c 0) 1)
          (t (musttail fc-equal (+ a 1) (+ b 1) flags)))))
(fn fc-common ((x i64) (y i64) (flags i64) (n i64)) -> i64
  (do ((i 0 (+ i 1)))
      ((or (= i n) (not (fc-equal (+ 4 (fc-row 0x960000 (+ x i)))
                                  (+ 4 (fc-row 0x968000 (+ y i))) flags))) i)))
(fn fc-candidate ((a i64) (b i64) (x i64) (y i64) (flags i64)) -> i64
  (let ((n (fat-lesser (fc-sync flags) (fat-lesser (- a x) (- b y)))))
    (? (and (> n 0) (= (fc-common x y flags n) n)) (+ (ash x 8) y) 0)))

; search each new row against the prefix of the opposite window.
; prefer the first file on a tie. a short match at either end suffices.
(fn fc-align ((a i64) (b i64) (flags i64) (d i64) (i i64)) -> i64
  (cond ((and (>= d a) (>= d b)) 0)
        ((> i d) (musttail fc-align a b flags (+ d 1) 1))
        (t (let ((pair (or (fc-candidate a b d i flags) (fc-candidate a b i d flags))))
             (? pair pair (musttail fc-align a b flags d (+ i 1)))))))

(fn fc-print ((row i64) (flags i64)) -> i64
  (when (& flags 64)
    (let ((n (cpu-signed (rd16 row) 1)))
      (? (< n 0)
        (let ((v (- 0 n)))
          (fill-spaces (cond ((< v 10) 3) ((< v 100) 2) ((< v 1000) 1) (t 0)))
          (emit-char 45) (decimal v 0 0))
        (decimal n 5 32)))
    (emit-char 58) (fill-spaces 2))
  (write-str (+ row 4)) (crlf))
(fn fc-dump ((path i64) (index i64) (count i64) (flags i64)) -> i64
  (say fc-heading) (write-str path) (crlf)
  (? (and (& flags 1) (> count 3))
    (progn (fc-print (fc-row index 0) flags) (say fc-ellipsis)
           (fc-print (fc-row index (- count 1)) flags))
    (dotimes (i count) (fc-print (fc-row index i) flags))) 0)
(fn fc-block ((a i64) (b i64) (flags i64)) -> i64
  (fc-dump 0xa00000 0x960000 a flags)
  (fc-dump 0xa00100 0x968000 b flags)
  (say fc-end))

; keep one line of context before a mismatch. a matching suffix is
; compared again next time so adjacent reports share their context.
(fn fc-text ((a i64) (b i64) (flags i64) (left i64) (right i64) (changed i64)) -> i64
  (declare (noinline))
  (let* ((u (fc-refill 0x960000 a left flags)) (v (fc-refill 0x968000 b right flags))
         (n (& u 255)) (m (& v 255)) (shorter (fat-lesser n m))
         (prefix (fc-common 0 0 flags shorter))
         (trimmed (? (and prefix (< prefix shorter)) (- prefix 1) prefix)))
    (cond ((and (= n 0) (= m 0)) (unless changed (say fc-same)) 0)
          ((and (= trimmed n) (= trimmed m)) (musttail fc-text a b flags (- u n) (- v m) changed))
          (t (let* ((x (fc-refill 0x960000 a (fc-discard 0x960000 u trimmed) flags))
                    (y (fc-refill 0x968000 b (fc-discard 0x968000 v trimmed) flags))
                    (l (& x 255)) (r (& y 255)) (pair (fc-align l r flags 1 1)))
               (? pair
                 (let ((i (ash pair -8)) (j (& pair 255)))
                   (fc-block (+ i 1) (+ j 1) flags)
                   (musttail fc-text a b flags (fc-discard 0x960000 x i)
                             (fc-discard 0x968000 y j) 1))
                 (progn
                   (when (or (= l (fc-limit flags)) (= r (fc-limit flags))) (say fc-resync))
                   (fc-block l r flags) 1)))))))

(fn fc-compare ((flags i64) (first i64) (second i64)) -> i64
  (let ((a (fc-index first 0x960000)) (b (fc-index second 0x968000)))
    (cond ((& flags 2) (fc-binary a b))
          ; ms c's small model fits two 227-record arrays on the rebuilt floppy.
          ((> (fc-limit flags) 227) (say fc-memory) 52)
          (t (fc-text a b flags 0 0 0)))))

(fn fc-command ((args i64)) -> i64
  (declare (noinline))
  (match (>>= (<$> fc-default (fc-options args 0 (| (ash 100 8) (ash 2 24)))) fc-mode)
    ((<-> msg) (write-str msg) 1)
    ((<+> flags)
     ; validate both paths before indexing either. result keeps the first error.
     (match ((inst combine <?> i64 i64 i64) (lambda (a) (partial fc-compare flags a))
             (fc-open 0xa00000) (fc-open 0xa00100))
       ((<-> bad) (say fc-cannot) (write-str (? (< bad 0) (- 0 bad) bad))
                   (? (< bad 0) (say fc-denied) (say fc-missing)) 1)
       ((<+> level) level)))))
