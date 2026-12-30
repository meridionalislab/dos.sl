; Copyright (c) 2026 David Lucius Severus

(include "filename-rules.sl")
(static status-switch (Str 8) "/STATUS")
(static file-value (Str 40) "Parameter value not allowed - ")
; the dos parser treats the double byte space as a delimiter even on us systems
(fn parser-blank ((p i64)) -> i64 (and (= (rd p) 129) (= (rd (+ p 1)) 64)))
(fn parser-skip ((p i64)) -> i64
  (let ((q (skip-space p)))
    (? (parser-blank q) (musttail parser-skip (+ q 2)) q)))

; |> passes q to rd, then passes the byte to the combined predicate.
; <|> tries filter-break only if argument-delimiter returns zero.
(fn filename-end ((p i64)) -> i64
  (do ((q (+ p 1) (+ q 1))) ((|> q rd (<|> argument-delimiter filter-break)) q)))

; preserve the first diagnostic and keep the original spelling on error
(type filename-check (-> (i64 i64 i64) (<?> i64)))
(fn filename-check (p end count)
  (case (filename-error (rd p) (< (find-char p 61) end) count)
    (1 (<-> (addr file-switch))) (2 (<-> (addr file-keyword)))
    (3 (<-> (addr file-extra))) (4 (<-> (addr file-format)))
    (otherwise (<+> (- end p)))))

(fn filename-copy ((p i64) (out i64) (width i64)) -> i64
  (dotimes (i width) (wr (+ out i) (|> (+ p i) rd fold-case)))
  (wr (+ out width) 0)
  (+ p width))

; map the copy over success so a failed scan leaves both names intact
(type filename-parse (-> (i64 i64 i64 i64) (<?> i64)))
(fn filename-parse (p end count out)
  (<$> (partial filename-copy p out) (filename-check p end count)))

; parser and file errors go to standard error while conversion messages use output
(fn filename-report ((message i64) (start i64) (end i64)) -> i64
  (let ((saved redirect))
    (set redirect -1)
    (write-str message)
    (filter-write start (- end start)) (crlf)
    (set redirect saved) 0))

; an adjacent plus ends the name but a plus after whitespace starts a new token
; the converter declares semicolon as an extra positional separator
(fn filename-next ((p i64) (semi i64)) -> i64
  (let ((q (skip-space p)))
    (+ q (filename-separator (rd q) (= p q) semi))))

(fn parameter-colon ((p i64) (end i64)) -> i64
  (? (or (= p end) (= (rd p) 58)) p (musttail parameter-colon (+ p 1) end)))

; a slash always starts a new token even between digits
(fn parameter-break ((c i64)) -> i64 (or (= c 0) (= c 44) (= c 47)))
(fn parameter-end ((p i64)) -> i64
  (? (= (rd p) 44) (+ p 1)
    (do ((q (+ p 1) (+ q 1))) ((or (|> q rd (<|> parameter-break space-byte)) (parser-blank q)) q))))

; include a terminating double byte blank in the original diagnostic slice
(fn diagnostic-end ((p i64)) -> i64
  (let ((q (skip-space p)))
    (? (parser-blank q) (musttail diagnostic-end (+ q 2)) p)))
(fn keyword-end ((p i64)) -> i64
  (let ((q (parser-skip p)))
    (? (= (rd q) 44) (musttail keyword-end (+ q 1)) (diagnostic-end p))))

(fn parameter-last ((p i64) (end i64)) -> i64
  (let ((q (parser-skip end)))
    (cond ((= (rd p) 44) end)
          ((< (find-char p 61) end) (keyword-end end))
          ((or (= (rd p) 47) (/= (rd q) 44)) (diagnostic-end end))
          (t (+ q 1)))))
