; Copyright (c) 2026 David Lucius Severus

; us edlin, after ibm and microsoft's edlin, edlcmd1 and edlcmd2.
; a command owns a bounded text area, a transfer buffer and two input lines.
(static key-edlin (Str 8) "EDLIN")
(static ed-ask (Str 8) "O.K.? ")
(static ed-create (Str 32) "File Creation Error\r\n")
(static ed-new (Str 16) "New file\r\n")
(static ed-eof (Str 24) "End of input file\r\n")
(static ed-bad (Str 16) "Entry error\r\n")
(static ed-name (Str 32) "File name must be specified\r\n")
(static ed-path (Str 32) "Invalid drive or file name\r\n")
(static ed-bak (Str 48) "Cannot edit .BAK file--rename file\r\n")
(static ed-readonly (Str 24) "File is READ-ONLY\r\n")
(static ed-full (Str 32) "Disk full. Edits lost.\r\n")
(static ed-no-dest (Str 48) "Must specify destination line number\r\n")
(static ed-long (Str 24) "Line too long\r\n")
(static ed-miss (Str 16) "Not found\r\n")
(static ed-abort (Str 24) "Abort edit (Y/N)? ")

(include "edlin-rules.sl")
(fn ed-next ((p i64) (end i64)) -> i64
  (? (>= p end) end
    (? (= (rd p) 10) (+ p 1) (musttail ed-next (+ p 1) end))))
(fn ed-address ((s i64) (n i64)) -> i64
  (do ((i 1 (+ i 1)) (p (ed-begin s) (ed-next p (ed-end s))))
      ((or (>= p (ed-end s)) (>= i n)) p)))
(fn ed-limit ((s i64)) -> i64
  (do ((n 1 (+ n 1)) (p (ed-begin s) (ed-next p (ed-end s))))
      ((>= p (ed-end s)) n)))

; keep the token and its endpoint together until all four positions pass.
(deftype EdCommand () (sum (EdError) (EdFields i64 i64 i64 i64 i64 i64)))
(fn ed-digit ((c i64)) -> i64 (and (>= c 48) (<= c 57)))
(fn ed-digits ((p i64) (n i64)) -> i64
  (cond ((not (ed-digit (rd p))) (? n (+ (ash p 16) n) -1))
        ((>= n 6553) -1)
        (t (musttail ed-digits (+ p 1) (+ (* n 10) (- (rd p) 48))))))
(fn ed-number ((s i64) (p i64) (i i64)) -> i64
  (let* ((c (rd p)) (base (ash (+ p 1) 16)) (line (ed-current s)))
    (cond ((ed-digit c) (ed-digits p 0))
          ((and (= i 3) (case c ((35 43 45 46) 1) (otherwise 0))) -1)
          ((= c 46) (+ base line)) ((= c 35) (+ base (ed-limit s)))
          ((or (= c 43) (= c 45))
           (let* ((q (skip-space (+ p 1))) (field (? (ed-digit (rd q)) (ed-digits q 0) (ash q 16)))
                  (n (& field 65535)))
             (? (< field 0) -1
               (+ (& field -65536) (? (= c 43) (& (+ line n) 65535) (ed-relative line n))))))
          (t (ash p 16)))))
(fn ed-parse ((s i64) (p i64) (i i64) (a i64) (b i64) (c i64)) -> EdCommand
  (let* ((field (ed-number s (skip-space p) i)) (n (& field 65535))
         (q (? (< field 0) p (skip-space (ash field -16))))
         (x (? (= i 0) n a)) (y (? (= i 1) n b)) (z (? (= i 2) n c)))
    (cond ((or (< field 0) (and y (> x y))) (variant EdError))
          ((/= (rd q) 44) (variant EdFields x y z (? (= i 3) n 0) (+ i 1) q))
          ((= i 3) (variant EdError))
          (t (musttail ed-parse s (+ q 1) (+ i 1) x y z)))))

; edits use a half-open interval. no move starts until both endpoints
; and the total size have been checked.
(type ed-bound (-> (i64 i64) (<?> i64)))
(fn ed-bound (s p)
  (? (and (>= p (ed-begin s)) (<= p (ed-end s))) (<+> p) (<-> 1)))
(fn ed-span (a) (lambda (b) (- b a)))
(type ed-growth (-> (i64 i64 i64) (<?> i64)))
(fn ed-growth (s size removed)
  (cond ((< removed 0) (<-> 1))
        ((> (+ (ed-end s) (- size removed)) 0xa0fffe) (<-> 8))
        (t (<+> (- size removed)))))
(fn ed-splice ((s i64) (a i64) (b i64) (src i64) (size i64)) -> i64
  (declare (noinline))
  (match (>>= (<*> (<$> ed-span (ed-bound s a)) (ed-bound s b)) (partial ed-growth s size))
    ((<-> e) (? (= e 8) (filter-error 0 (addr no-memory) 1) (say ed-bad)) -1)
    ((<+> shift)
      (let ((end (ed-end s)))
        (cond ((< shift 0) (copy-bytes (+ a size) b (- end b)))
              ((> shift 0)
               (do ((p (- end 1) (- p 1))) ((< p b) 0) (wr (+ p shift) (rd p)))))
        (copy-bytes a src size)
        (ed-state (ed-begin s) (+ end shift) (ed-current s))))))

(fn ed-char ((c i64)) -> i64
  (? (or (>= c 32) (= c 9) (= c 10) (= c 13)) (emit-char c)
    (progn (emit-char 94) (emit-char (+ c 64)))))
(fn ed-label ((n i64) (line i64)) -> i64
  (decimal n 8 32) (emit-char 58) (emit-char (? (= n line) 42 32)))
(fn ed-display ((p i64) (q i64) (n i64) (line i64)) -> i64
  (ed-label n line)
  (do ((i p (+ i 1))) ((>= i q) 0) (ed-char (rd i))))
(fn ed-read ((p i64) (width i64) (n i64)) -> i64
  (let ((c (input-byte)))
    (cond ((< c 0) -1)
          ((and (= c 10) (not (filter-interactive 0))) (musttail ed-read p width n))
          ((or (= c 10) (= c 13)) (wr (+ p n) 0) (crlf) n)
          ((= c 3) (ed-char c) (crlf) -1)
          ((or (= c 8) (= c 127)) (musttail ed-read p width (edit-byte p width n c)))
          ((>= n width) (emit-char 7) (musttail ed-read p width n))
          (t (wr (+ p n) c) (ed-char c) (musttail ed-read p width (+ n 1))))))
(fn ed-quit () -> i64
  (say ed-abort)
  (let ((c (input-byte)))
    (when (>= c 0) (emit-char c))
    (cond ((or (< c 0) (= (fold-case c) 89)) 1)
          ((= (fold-case c) 78) (crlf) 0)
          (t (crlf) (musttail ed-quit)))))

; a ctrl-v quotes a control code only for @ through underscore. a quoted
; ctrl-z can therefore become file content without ending insert mode.
(fn ed-unquote ((p i64) (end i64) (dest i64)) -> i64
  (cond ((>= p end) dest)
        ((= (rd p) 22)
         (? (= (+ p 1) end) dest
           (let ((c (rd (+ p 1))))
             (wr dest (? (= (& c 224) 64) (& c 31) c))
             (musttail ed-unquote (+ p 2) end (+ dest 1)))))
        (t (wr dest (rd p)) (musttail ed-unquote (+ p 1) end (+ dest 1)))))
(fn ed-insert ((s i64) (at i64) (edit i64)) -> i64
  (declare (noinline))
  (let* ((line (ed-current s)) (end (? edit (ed-next at (ed-end s)) at)))
    (when edit (ed-display at end line line))
    (ed-label line line)
    (let ((n (ed-read 0xa20100 254 0)))
      (cond ((< n 0) -1) ((? edit (= n 0) (= (rd 0xa20100) 26)) s)
            (t (let* ((stop (ed-unquote 0xa20100 (+ 0xa20100 n) 0xa20100))
                      (size (+ 2 (- stop 0xa20100))))
                 (wr16 stop 0x0a0d)
                 (let ((next (ed-splice s at end 0xa20100 size)))
                   (cond ((< next 0) s) (edit next)
                         (t (musttail ed-insert (ed-at next (+ line 1)) (+ at size) 0))))))))))
(fn ed-list ((s i64) (first i64) (last i64) (page i64)) -> i64
  (let* ((here (ed-current s))
         (a (ed-default first (? page (? (= here 1) 1 (+ here 1)) (ed-relative here 11))))
         (b (fat-lesser (- (ed-limit s) 1) (ed-default last (+ a 22))))
         (line (? (and page (>= b a)) b here)))
    (do ((i a (+ i 1)) (p (ed-address s a) (ed-next p (ed-end s))))
        ((> i b) (ed-at s line)) (ed-display p (ed-next p (ed-end s)) i line))))
(fn ed-copy ((s i64) (a i64) (b i64) (dest i64) (times i64) (move i64)) -> i64
  (declare (noinline))
  (let* ((p (ed-address s a)) (q (ed-address s (+ b 1)))
         (width (- q p)) (size (* width times)) (after (and move (> dest b)))
         (line (? after (- dest (+ 1 (- b a))) dest)))
    (cond ((not dest) (say ed-no-dest) s)
          ((or (> a b) (>= b (ed-limit s)) (and (> dest a) (<= dest b))) (say ed-bad) s)
          ((> (+ size (ed-end s)) 0xa0fffe) (filter-error 0 (addr no-memory) 1) s)
          (t (dotimes (i times) (copy-bytes (+ 0xa10000 (* i width)) p width))
             (let* ((base (? move (ed-splice s p q 0 0) s)) (at (ed-address base line)))
               (ed-splice (ed-at base line) at at 0xa10000 size))))))

; searches are case sensitive. resume after the replacement so that text
; which contains its own search string cannot be matched again.
(fn ed-hit ((p i64) (end i64) (text i64) (width i64)) -> i64
  (cond ((or (= width 0) (> (+ p width) end)) 0)
        ((do ((i 0 (+ i 1)))
             ((or (= i width) (/= (rd (+ p i)) (rd (+ text i)))) (= i width))) p)
        (t (musttail ed-hit (+ p 1) end text width))))
(fn ed-confirm ((query i64)) -> i64
  (? (= query 0) 1
    (progn
      (say ed-ask)
      (let ((c (input-byte)))
        (when (>= c 0) (emit-char c)) (crlf)
        (cond ((or (= c 13) (= (fold-case c) 89)) 1)
              ((or (< c 0) (= (fold-case c) 78)) 0)
              (t (musttail ed-confirm query)))))))
(fn ed-search ((s i64) (line i64) (last i64) (p i64) (from i64)
               (query i64) (changing i64) (found i64)) -> i64
  (declare (noinline))
  (cond ((or (>= p (ed-end s)) (> line last))
         (unless found (say ed-miss)) s)
        (t (let* ((q (ed-next p (ed-end s))) (width (rd 0xa20401))
                  (size (rd 0xa20402)) (hit (ed-hit from q 0xa20500 width)))
             (cond ((= hit 0)
                    (musttail ed-search s (+ line 1) last q q query changing found))
                   ((not changing)
                    (ed-display p q line (ed-current s))
                    (? (ed-confirm query) (ed-at s line)
                      (musttail ed-search s (+ line 1) last q q query changing found)))
                   ((> (+ (- q p) (- size width)) 256) (say ed-long) s)
                   (t (ed-label line (ed-current s))
                      (filter-write p (- hit p)) (filter-write 0xa20600 size)
                      (filter-write (+ hit width) (- q (+ hit width)))
                      (? (ed-confirm query)
                        (let ((next (ed-splice s hit (+ hit width) 0xa20600 size)))
                          (? (< next 0) s
                            (musttail ed-search (ed-at next line) line last p (+ hit size)
                                                query changing 1)))
                        (musttail ed-search s line last p (+ hit 1) query changing 1))))))))
; missing search text reuses the previous pattern. an explicit separator
; followed by an empty replacement requests deletion.
(fn ed-break ((op i64) (arg i64)) -> i64
  (let ((sep (find-char arg 26)))
    (? (and (= op 82) (rd sep)) (find-char (+ sep 1) 26) sep)))
(fn ed-find ((s i64) (start i64) (last i64) (op i64) (arg i64) (query i64)) -> i64
  (let* ((p (ed-address s start)) (sep (find-char arg 26)) (end (ed-break op arg)))
    (when (> sep arg)
      (wr 0xa20401 (- (ed-unquote arg sep 0xa20500) 0xa20500)))
    (when (> end sep)
      (wr 0xa20402 (- (ed-unquote (+ sep 1) end 0xa20600) 0xa20600)))
    (? (< last start) (progn (say ed-bad) s)
      (ed-search s start last p p query (= op 82) 0))))
(fn ed-transfer-end ((arg i64)) -> i64
  (let ((p (skip-space arg))) (fat-lesser (word-end p) (find-char p 59))))
(fn ed-transfer ((s i64) (line i64) (arg i64)) -> i64
  (let ((p (skip-space arg))) (filename-copy p 0xa20700 (- (ed-transfer-end arg) p)))
  (let* ((entry (fat-lookup 0xa20700)) (p (ed-address s line)))
    (cond ((< (fat-file entry) 0) (filter-error 0 (addr no-file) 1) s)
          ((> (fat-length entry) 65534) (filter-error 0 (addr no-memory) 1) s)
          (t (let* ((n (fat-read entry 0 0xa10000 65534))
                    (size (? (and (> n 0) (= (rd (+ 0xa0ffff n)) 26)) (- n 1) n))
                    (next (ed-splice (ed-at s (fat-lesser line (ed-limit s))) p p 0xa10000 size)))
               (? (< next 0) s next))))))

; return zero to save the edits or a negative value to discard them.
(fn ed-action ((s i64) (x i64) (y i64) (z i64) (count i64) (n i64) (op i64) (arg i64) (query i64)) -> i64
  (declare (noinline))
  (let* ((here (ed-current s)) (a (ed-default x here)) (b (ed-default y a)))
    (cond ((or (and (> n 1) (case op ((0 59 65 69 73 81 84 87) 1) (otherwise 0)))
               (and (> n 2) (/= op 67) (/= op 77))
               (and x (or (= op 69) (= op 81)))) (say ed-bad) s)
          ((= op 69) 0)
          ((= op 81) (? (ed-quit) -1 s))
          ((= op 65) (say ed-eof) s)
          ((= op 87) (? x (ed-state (ed-address s (+ x 1)) (ed-end s) 1) s))
          ((or (= op 76) (= op 80)) (ed-list s x y (= op 80)))
          ((= op 68)
           (cond ((< b a) (say ed-bad) s)
                 ((>= a (ed-limit s)) s)
                 (t (ed-splice (ed-at s a) (ed-address s a) (ed-address s (+ b 1)) 0 0))))
          ((or (= op 73) (= op 0) (= op 59))
           (let* ((edit (/= op 73))
                  (line (fat-lesser (ed-limit s) (ed-default x (+ here edit))))
                  (next (ed-at s line)) (p (ed-address s line)))
             (? (and edit (= p (ed-end s))) next (ed-insert next p edit))))
          ((and (>= n 3) (or (= op 67) (and (= op 77) (= n 3))))
           (ed-copy s a (ed-default y here) z (ed-default count 1) (= op 77)))
          ((or (= op 83) (= op 82))
           (ed-find s (ed-default x (+ here 1)) (ed-default y 65535) op arg query))
          ((= op 84) (ed-transfer s a arg))
          (t (say ed-bad) s))))
(fn ed-loop ((s i64) (pending i64)) -> i64
  (declare (noinline))
  (let ((p (? pending pending
             (progn (emit-char 42) (? (< (ed-read 0xa20000 127 0) 0) 0 0xa20000)))))
    (? (= p 0) -1
      (match (ed-parse s p 0 0 0 0)
        ((EdError) (say ed-bad) (musttail ed-loop s 0))
        ((EdFields x y z count n raw)
         (let* ((query (= (rd raw) 63)) (q (? query (skip-space (+ raw 1)) raw))
                (op (fold-case (rd q))) (arg (+ q 1))
                (state (ed-action s x y z count n op arg query))
                (rest (cond ((= op 84) (skip-space (ed-transfer-end arg)))
                            ((or (= op 83) (= op 82)) (ed-break op arg))
                            ((case op ((59 65 73 87) (= n 1)) ((68 76 80) (<= n 2))
                                      (67 (>= n 3)) (77 (= n 3)) (otherwise 0))
                             (skip-space arg))
                            (t q)))
                (tail (? (or (= (rd rest) 59) (= (rd rest) 26)) (+ rest 1) rest)))
           (cond ((< state 0) -1) ((= state 0) (ed-end s))
                 (t (musttail ed-loop state (? (and (/= rest q) (rd tail)) tail 0))))))))))

; write the new text under the backup key, then exchange the two directory
; names. the old chain and write time survive intact, even on a failed save.
(fn ed-save ((name i64) (key i64) (entry i64) (end i64)) -> i64
  (declare (noinline))
  (wr end 26)
  (let* ((stem (+ (fat-start key) (fat-stem key))) (dest 0xa20300))
    (copy-bytes dest name stem)
    (wr32 (+ dest stem) 0x4b41422e) (wr (+ dest stem 4) 0)
    (let ((backup (fat-lookup dest)))
      (cond ((and backup (or (= backup stdout-file) (& (fat-attr backup) 23)))
             (filename-report (addr file-denied) dest (+ dest stem 4)) 255)
            (t (let ((out (fat-write-entry dest 0xa00000 (+ 1 (- end 0xa00000)) 0)))
                 (? (= out 0) (progn (say ed-full) 255)
                   (progn (fat-save-key out name key)
                          (when entry (wr16 (+ entry 8) 0x4142) (wr (+ entry 10) 75))
                          0))))))))
; TODO: stream larger files through edlin's w and a commands. write
; complete lines to the temporary file and refill the free buffer space.
(fn ed-open ((name i64) (key i64)) -> i64
  (declare (noinline))
  (let* ((entry (fat-find name key)) (ext (+ name (fat-start key) (fat-stem key) 1)))
    (cond ((or (= (rd16 name) 46) (and entry (& (fat-attr entry) 16))) (say ed-create) 255)
          ((< key 0) (say ed-path) 255)
          ((and (= (fat-suffix key) 3) (= (rd16 ext) 0x4142) (= (rd (+ ext 2)) 75))
           (say ed-bak) 255)
          ((and entry (or (= entry stdout-file) (< (fat-file entry) 0)
                          (& (fat-attr entry) 23))) (say ed-readonly) 255)
          ((and entry (> (fat-length entry) 65532)) (filter-error 0 (addr no-memory) 1) 255)
          (t (handle-init) (wr16 0xa20401 0)
             (let* ((size (? entry (fat-read entry 0 0xa00000 65532) 0))
                    (q (filter-end 0xa00000 (+ 0xa00000 size)))
                    (end (? (and entry (or (= q 0xa00000) (/= (rd (- q 1)) 10)))
                           (progn (wr16 q 0x0a0d) (+ q 2)) q)))
               (? entry (say ed-eof) (say ed-new))
               (let ((result (ed-loop (ed-state 0xa00000 end 1) 0)))
                 (? (< result 0) 0 (ed-save name key entry result))))))))
; the rebuilt us command accepts /b before or after a file, including
; repeated switches. in the observed runs the first ctrl-z still ends input.
(fn ed-filespec ((p i64) (start i64) (width i64)) -> i64
  (let ((c (rd p)))
    (cond ((= c 0)
           (? start (progn (filename-copy start 0xa20200 width)
                            (ed-open 0xa20200 (fat-resolve 0xa20200 0)))
             (progn (say ed-name) 255)))
          ((argument-delimiter c) (musttail ed-filespec (+ p 1) start width))
          ((= c 47)
           (? (and (= (|> (+ p 1) rd fold-case) 66)
                    (|> (+ p 2) rd (<|> filter-break argument-delimiter)))
             (musttail ed-filespec (+ p 2) start width)
             (filter-error 0 (addr invalid-parameter) 255)))
          (start (filter-error 0 (addr invalid-parameter) 255))
          (t (let ((end (filename-end p)))
               (musttail ed-filespec end p (- end p)))))))
(fn edlin-command ((args i64)) -> i64
  (declare (noinline))
  (ed-filespec args 0 0))
