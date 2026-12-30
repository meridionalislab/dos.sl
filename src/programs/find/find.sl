; Copyright (c) 2026 David Lucius Severus

(include "find-rules.sl")
(static key-find (Str 8) "FIND")
(static find-prefix (Str 8) "FIND: ")
(static find-heading (Str 16) "\r\n---------- ")
(static find-denied (Str 24) "Access denied - ")
(static find-io-error (Str 24) "Read fault error - ")

; match only bytes before the line ending and retry overlapping prefixes
(fn find-contains ((p i64) (end i64) (width i64)) -> i64
  (block found
    (when (= width 0) (return found 0))
    (do ((s p (+ s 1))) ((> (+ s width) end) 0)
      (when (do ((i 0 (+ i 1)))
                ((or (= i width) (/= (rd (+ s i)) (rd (+ 0xa02000 i)))) (= i width)))
        (return found 1)))))

; switch bits select inverse matches then counts then line numbers
(fn find-lines ((p i64) (limit i64) (width i64) (flags i64) (state i64)) -> i64
  (? (= p limit) state
    (let* ((lf (do ((q p (+ q 1))) ((= (rd q) 10) q)))
           (end (? (and (> lf p) (= (rd (- lf 1)) 13)) (- lf 1) lf))
           (hit (^ (& flags 1) (find-contains p end width)))
           (next (find-next state hit)))
      (when (and hit (= (& flags 2) 0))
        (when (& flags 4)
          (emit-char 91) (decimal (find-line-number next) 0 0) (emit-char 93))
        (filter-write p (+ (- lf p) 1)))
      (musttail find-lines (+ lf 1) limit width flags next))))

; seek back to the last complete line in a full input block
; a line that fills the entire block gets its own terminator
(fn find-blocks ((h i64) (width i64) (flags i64) (state i64)) -> i64
  (let* ((base 0xa00000) (n (filter-read h base 4096))
         (bytes (- (filter-end base (+ base n)) base)))
    (cond ((< n 0) -1) ((= bytes 0) state)
          (t (let* ((last (do ((i bytes (- i 1)))
                             ((or (= i 0) (= (rd (+ base (- i 1))) 10)) i)))
                    (used (find-consumed bytes last)) (end (+ base used))
                    (limit (? (= last used) end (+ end 2))))
               (when (< used bytes) (handle-move h (- (handle-pos h) (- bytes used))))
               (when (> limit end) (wr16 end 0x0a0d))
               (let ((next (find-lines base limit width flags state)))
                 (? (and (< bytes n) (filter-interactive h)) next
                   (musttail find-blocks h width flags next))))))))

(fn find-input ((name i64) (width i64) (flags i64) (state i64)) -> i64
  (let ((h (? name (handle-open name 0 0) 0)))
    (? (< h 0)
      (progn (filter-error (? (= h -5) (addr find-denied) (addr file-missing)) name 0) state)
      (progn
        (when name
          (say find-heading) (write-str name)
          (unless (& flags 2) (crlf)))
        (let ((next (find-blocks h width flags state)))
          (when name (handle-close h))
          (cond ((< next 0) (when name (filter-error (addr find-io-error) name 0)) state)
                (t (when (& flags 2)
                     (when name (emit-char 58) (emit-char 32))
                     (decimal (find-hit-count next) 0 0) (crlf))
                   next)))))))

; a missing file and a search with no hits both complete with status zero
(fn find-files ((names i64) (width i64) (flags i64)) -> i64
  (? (= (rd names) 0) (find-input 0 width flags 0)
    (do ((p names (after-string p))
         (state 0 (find-new-file (find-input p width flags state))))
        ((= (rd p) 0) 0)))
  0)

; double a quote to include it in the search string
(fn find-pattern ((p i64) (out i64)) -> i64
  (let ((c (rd p)))
    (cond ((= c 0) 0)
          ((and (= c 34) (/= (rd (+ p 1)) 34)) (wr out 0) (+ p 1))
          (t (wr out c)
             (musttail find-pattern (+ p (? (= c 34) 2 1)) (+ out 1))))))

; collect the names before reading because trailing switches affect every file
(fn find-options ((p i64) (flags i64) (width i64) (out i64)) -> i64
  (let ((c (rd p)))
    (cond ((= c 0)
            (? (< width 0) (filter-error (addr find-prefix) (addr no-arg) 2)
              (progn (wr out 0) (find-files 0xa02100 width flags))))
          ((argument-delimiter c) (musttail find-options (+ p 1) flags width out))
          ((= c 47)
            (let* ((bit (case (|> (+ p 1) rd fold-case) (86 1) (67 2) (78 4) (otherwise 0)))
                   (end (rd (+ p 2))))
              (cond ((or (= bit 0) (not (or (filter-break end) (= end 58))))
                     (filter-error (addr find-prefix) (addr filter-switch) 2))
                    ((= end 58) (filter-error (addr find-prefix) (addr filter-format) 2))
                    (t (musttail find-options (+ p 2) (| flags bit) width out)))))
          ((and (< width 0) (= c 34))
            (let ((next (find-pattern (+ p 1) 0xa02000)))
              (? next (musttail find-options next flags (length-of 0xa02000) out)
                (filter-error (addr find-prefix) (addr filter-format) 2))))
          ((or (< width 0) (= c 34) (= c 61))
            (when (> out 0xa02100) (wr out 0) (find-files 0xa02100 width flags))
            (filter-error (? (= out 0xa02100) (addr find-prefix) 0)
                          (? (= c 61) (addr filter-keyword) (addr filter-format)) 2))
          (t (let ((n (do ((i 0 (+ i 1)))
                          ((or (filter-break (rd (+ p i))) (argument-delimiter (rd (+ p i)))) i)
                        (wr (+ out i) (|> (+ p i) rd fold-case)))))
               (wr (+ out n) 0)
               (musttail find-options (+ p n) flags width (+ out n 1)))))))
