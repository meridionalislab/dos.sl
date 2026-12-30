; Copyright (c) 2026 David Lucius Severus

(include "sort-rules.sl")
(static key-sort (Str 8) "SORT")
(static sort-prefix (Str 8) "SORT: ")

; us collating weights for the accented characters and symbols in code page 437
(static sort-us (Str 64) "CUEAAAACEEEIIIAAEAAOOOUUYOU$$$$$AIOUNN\xa6\xa7?\xa9\xaa\xab\xac!\"\"")
(fn sort-weight ((c i64)) -> i64
  (cond (nls-loaded (rd (+ 0x990236 c)))
        ((< c 128) (fold-case c)) ((< c 176) (rd (+ (addr sort-us) (- c 128))))
        ((= c 225) 83) (t c)))

; substitute a record of spaces when the column lies beyond a line
(fn sort-less ((a i64) (b i64) (col i64)) -> i64
  (declare (noinline))
  (let* ((na (rd16 a)) (nb (rd16 b))
         (x (sort-width na col)) (y (sort-width nb col)))
    (block result
      (when (and (<= na col) (<= nb col)) (return result 0))
      (dotimes (i (fat-lesser x y))
        (let ((ca (? (<= na col) 32 (sort-weight (rd (+ a col i)))))
              (cb (? (<= nb col) 32 (sort-weight (rd (+ b col i))))))
          (when (/= ca cb) (return result (< ca cb)))))
      (< x y))))

; each merge preserves the order of ties from the left run
(fn sort-merge ((a i64) (mid i64) (b i64) (end i64) (out i64) (col i64)) -> i64
  (cond ((= a mid) (copy-bytes out b (- end b)))
        ((= b end) (copy-bytes out a (- mid a)))
        ((sort-less (rd32 b) (rd32 a) col)
          (wr32 out (rd32 b)) (musttail sort-merge a mid (+ b 4) end (+ out 4) col))
        (t (wr32 out (rd32 a)) (musttail sort-merge (+ a 4) mid b end (+ out 4) col))))

(fn sort-passes ((src i64) (dst i64) (n i64) (width i64) (col i64)) -> i64
  (? (>= width n) src
    (progn
      (do ((i 0 (+ i (* 2 width)))) ((>= i n) 0)
        (let ((mid (+ src (fat-lesser n (+ i width))))
              (end (+ src (fat-lesser n (+ i (* 2 width))))))
          (sort-merge (+ src i) mid mid end (+ dst i) col)))
      (musttail sort-passes dst src n (* 2 width) col))))

; store each length in the two bytes before its line. after the first
; line these bytes replace cr and lf. each table holds 32768 addresses.
(fn sort-index ((p i64) (end i64) (count i64)) -> i64
  (let ((next (do ((q (+ p 2) (+ q 1)))
                  ((or (>= q end) (= (rd16 q) 0x0a0d)) q))))
    (wr16 p (- next p))
    (wr32 (+ 0xa10000 (* 4 count)) p)
    (? (>= next end) (+ count 1)
      (musttail sort-index next end (+ count 1)))))

; BUG: dos sort reads one extra byte if the last line lacks a terminator.
; write zero there to avoid exposing data from the previous command.
(fn sort-output ((n i64) (col i64) (reverse i64)) -> i64
  (let* ((base 0xa00002) (limit (+ base n)) (mark (filter-end base limit))
         (end (cond ((and (>= (- mark base) 2) (= (rd16 (- mark 2)) 0x0a0d)) (- mark 2))
                    ((or (= mark base) (< mark limit)) mark)
                    (t (wr mark 0) (+ mark 1))))
         (count (sort-index (- base 2) end 0))
         (order (sort-passes 0xa10000 0xa30000 (* count 4) 4 col)))
    (dotimes (i count)
      (let ((p (rd32 (+ order (* 4 (sort-position i count reverse))))))
        (filter-write (+ p 2) (- (rd16 p) 2)) (crlf)))
    0))

(fn sort-input ((used i64) (col i64) (reverse i64)) -> i64
  (let* ((room (sort-room used)) (p (+ 0xa00002 used))
         (n (filter-read 0 p room)))
    (cond ((or (= n room) (< n 0)) (filter-error (addr sort-prefix) (addr no-memory) 1))
          ((or (= n 0) (and (filter-interactive 0) (= (rd (+ p n -1)) 26)))
            (sort-output (+ used n) col reverse))
          (t (musttail sort-input (+ used n) col reverse)))))

(fn sort-options ((args i64) (col i64) (reverse i64)) -> i64
  (let* ((p (skip-space args)) (c (rd p)) (key (|> (+ p 1) rd fold-case)) (value (+ p 2)))
    (cond ((= c 0) (sort-input 0 (sort-column col) reverse))
          ((/= c 47) (filter-error (addr sort-prefix) (addr filter-extra) 1))
          ((and (= key 82) (filter-break (rd value))) (musttail sort-options value col 1))
          ((and (= key 82) (= (rd value) 58)) (filter-error (addr sort-prefix) (addr filter-format) 1))
          ((/= key 43) (filter-error (addr sort-prefix) (addr filter-switch) 1))
          ((filter-break (rd value)) (filter-error (addr sort-prefix) (addr no-arg) 1))
          (t (let* ((start (? (= (rd value) 58) (+ value 1) value))
                    (end (do ((s start (+ s 1))) ((or (< (rd s) 48) (> (rd s) 57)) s)))
                    (n (parse-number start)))
               (cond ((or (= start end) (not (filter-break (rd end))))
                       (filter-error (addr sort-prefix) (addr filter-format) 1))
                     ((or (< n 1) (> n 65535))
                       (filter-error (addr sort-prefix) (addr filter-overflow) 1))
                     (t (musttail sort-options end n reverse))))))))
