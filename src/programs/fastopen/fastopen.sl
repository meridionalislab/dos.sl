; Copyright (c) 2026 David Lucius Severus

; ms-dos 4.00 fastopen, ibm and microsoft. all messages, including
; parser diagnostics, use handle 1. preserve the argument spans on error.
(static key-fastopen (Str 12) "FASTOPEN")
(static fast-installed (Str 24) "\r\nFASTOPEN installed")
(static fast-again (Str 32) "\r\nFASTOPEN already installed")
(static fast-duplicate (Str 40) "\r\nSame drive specified more than once")
(static fast-bad-name (Str 40) "\r\nInvalid file/directory entry")
(static fast-bad-run (Str 32) "\r\nInvalid extent entry")
(static fast-many (Str 32) "\r\nToo many extent entries")
(static fast-page-full (Str 64) "\r\nFASTOPEN EMS entry count exceeded.  Use fewer entries")
(static fast-ems (Str 40) "\r\nExpanded memory not available")
(static fast-bad-drive (Str 40) "\r\nInvalid drive specification ")
(static fast-removable (Str 40) "\r\nCannot use FASTOPEN for drive ")

(deftype FastRequest () (sum (FastPlan i64 i64) (FastProblem i64 i64 i64)))
(fn fast-end ((p i64) (limit i64)) -> i64
  (? (or (= p limit) (parser-blank p) (|> p rd (<|> assign-stop assign-separator))) p
    (musttail fast-end (+ p 1) limit)))
(fn fast-after ((end i64) (group i64)) -> i64
  (let* ((q (parser-skip end)) (c (rd q)))
    (? (or (= c 44) (= c 61) (and (not group) (= q end) (or (= c 43) (= c 59)))) (+ q 1) q)))
; sysparse accepts unsigned double words. fastinit uses the low word.
; a negative failure holds the start of the invalid parameter span.
; positive failures are dos message numbers.
(type fast-number (-> (i64 i64 i64 i64) (<?> i64)))
(fn fast-number (p end err value)
  (? (= p end) (pure value)
    (let ((digit (- (rd p) 48)))
      (? (or (< digit 0) (> digit 9) (> (+ (* value 10) digit) 4294967295)) (<-> (- 0 err))
        (musttail fast-number (+ p 1) end err (+ (* value 10) digit))))))
(type fast-check (-> (i64 i64) (<?> i64)))
(fn fast-check (extent value)
  (let ((count (fast-count value extent)))
    (? count (<+> count) (<-> (? extent 11 12)))))
(type fast-value (-> (i64 i64 i64 i64) (<?> i64)))
(fn fast-value (p end err extent)
  (>>= (fast-number p end err 0) (partial fast-check extent)))

(type fast-merge (-> (i64 i64) (<?> i64)))
(fn fast-merge (previous plan)
  (? (and (fast-names previous) (fast-names plan)) (<-> 8)
    (<+> (+ previous plan))))

; a complex list may omit either cache. the release parser stops once
; the second number has been supplied. it substitutes the unparsed suffix
; inside the parentheses if a number is malformed.
(fn fast-compose (plan) (lambda (extents) (+ plan (fast-pair 0 extents))))
(type fast-group (-> (i64 i64 i64) (<?> i64)))
(fn fast-group (raw limit previous)
  (let* ((p (parser-skip raw)) (end (fast-end p limit)) (after (fast-after end 0))
         (q (parser-skip after)) (stop (fast-end q limit)))
    (? (= p limit) (<-> (- 0 raw))
      ((inst combine <?> i64 i64 i64) fast-compose
        (? (= p end) (<+> previous) (>>= (fast-value p end raw 0) (partial fast-merge previous)))
        (? (= q stop) (<+> 0) (fast-value q stop after 1))))))
(type fast-close (-> (i64 i64) (<?> i64)))
(fn fast-close (state previous)
  (? (= state 1) (fast-merge previous (fast-default)) (pure previous)))

; state 0 expects the first drive, 1 has a pending drive and 2 has a
; completed specification. only a can be a fixed local volume. assign
; cannot turn a translated pathname into a second fixed disk.
(fn fast-parse ((raw i64) (state i64) (previous i64) (ems i64) (drives i64)) -> FastRequest
  (let* ((p (parser-skip raw)) (c (rd p)) (group (= c 40))
         (stop (cond ((= c 0) p) (group (find-char p 41)) (t (fast-end (+ p 1) 0))))
         (closed (and group (= (rd stop) 41)))
         (end (+ stop closed)) (next (fast-after end group)) (width (- end p))
         (id (? (and (= width 2) (= (rd (+ p 1)) 58)) (assign-letter (fold-case c)) 0)))
    (cond
      ((or (= c 0) (= c 44) (= c 61))
       (? (= state 0) (variant FastProblem 2 0 0)
         (match (fast-close state previous)
           ((<-> err) (variant FastProblem err 0 0))
           ((<+> plan) (? (> (fast-extents plan) 999) (variant FastProblem 18 0 0)
                          (variant FastPlan plan (? ems (fast-ems-error plan drives) 0)))))))
      ((= c 47)
       (let ((after (parser-skip end)))
         (cond ((or (/= (fold-case (rd (+ p 1))) 88) (/= (parameter-colon p end) (+ p 2)))
                (variant FastProblem 3 raw after))
               ((or (/= width 2) (= state 0) ems) (variant FastProblem 6 raw after))
               (t (match (fast-close state previous)
                    ((<-> err) (variant FastProblem err 0 0))
                    ((<+> plan) (musttail fast-parse after 2 plan 1 drives)))))))
      (id (match (fast-close state previous)
            ((<-> err) (variant FastProblem err 0 0))
            ((<+> plan)
             (cond ((> id 2) (variant FastProblem 15 id 0))
                   ((or (/= id 1) (/= (mapped-drive id) id) (not (fixed-media)))
                    (variant FastProblem 17 id 0))
                   (t (musttail fast-parse next 1 plan ems (+ drives 1)))))))
      ((or (/= state 1) (and group (not closed))) (variant FastProblem 6 raw next))
      (t (let ((count (? group (fast-group (+ p 1) stop previous)
                        (>>= (fast-value p end raw 0) (partial fast-merge previous)))))
           (match count
             ((<-> err)
              (? (< err 0) (variant FastProblem 6 (- 0 err) (? group stop next))
                (variant FastProblem err 0 0)))
             ((<+> plan) (musttail fast-parse next 2 plan ems drives))))))))

(fn fastopen-command ((tail i64)) -> i64
  (declare (noinline))
  (match (fast-parse tail 0 0 0 0)
    ((FastPlan plan ems)
     (cond (fast-plan (say fast-again) (crlf) 1)
           ((= ems 16) (say fast-page-full) (crlf) 1)
           (ems (say fast-ems) (crlf) 1)
           (t (set fast-plan plan) (say fast-installed) (crlf) 0)))
    ((FastProblem err start stop)
     (case err
       (2 (say missing-parameter))
       (3 (say file-switch) (filter-write start (- stop start)))
       (6 (say file-parameter) (filter-write start (- stop start)))
       (8 (say fast-duplicate))
       (11 (say fast-bad-run))
       (12 (say fast-bad-name))
       (18 (say fast-many))
       (otherwise (? (= err 15) (say fast-bad-drive) (say fast-removable))
                  (emit-char (+ 64 start)) (emit-char 58)))
     (crlf) 1)))
