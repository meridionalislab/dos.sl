; Copyright (c) 2026 David Lucius Severus

(static key-assign (Str 8) "ASSIGN")
(static assign-original (Str 16) "Original ")
(static assign-target (Str 16) ": set to ")

; keep the unmodified command spans until the entire request is known.
(deftype Assignment () (sum (Install i64) (Status) (Rejected i64 i64 i64)))

(fn assign-end ((p i64)) -> i64
  (? (or (|> p rd (<|> assign-stop assign-separator)) (parser-blank p)) p
    (musttail assign-end (+ p 1))))
(fn assign-after ((end i64)) -> i64
  (let ((q (parser-skip end))) (? (assign-separator (rd q)) (+ q 1) q)))
; resolve the alphabetic token before checking the configured drive count.
(type assign-check (-> (i64) (<?> i64)))
(fn assign-check (letter)
  (cond ((= letter 0) (<-> 8)) ((and (> letter 2) (> letter physical-count)) (<-> 10)) (t (pure letter))))
(type assign-token (-> (i64 i64 i64) (<?> i64)))
(fn assign-token (p end status)
  (let ((width (- (parameter-colon p end) p)))
    (? (= (rd p) 47)
      (cond ((or status (not (or (= width 4) (= width 7)))
                 (not (equal-name p (addr status-switch) width))) (<-> 3))
            ((/= (+ p width) end) (<-> 9))
            (t (pure 0)))
      (? (= width 1) (|> p rd fold-case assign-letter assign-check) (<-> 8)))))

; start each invocation from the identity table. a later pair can replace
; an earlier assignment, but no error can publish a partial map.
(fn assign-parse ((base i64) (raw i64) (pair i64) (source i64) (table i64) (status i64) (pairs i64)) -> Assignment
  (let* ((p (parser-skip raw)) (c (rd p)))
    (cond ((= c 0)
           (cond (source (variant Rejected 10 pair p))
                 ((and status (= pairs 0)) (variant Status))
                 (t (variant Install table))))
          ((assign-separator c) (variant Rejected 2 raw (+ p 1)))
          (t (let* ((end (assign-end (+ p 1))) (next (assign-after end)))
               (match (assign-token p end status)
                 ((<-> e) (variant Rejected e (? (= e 10) pair raw)
                               (? (assign-separator (rd (- next 1))) next end)))
                 ((<+> id)
                   (cond ((= id 0) (musttail assign-parse base next next source table 1 pairs))
                         (source (musttail assign-parse base next next 0 (? (and (> source base) (<= source (+ base 4)))
                                                         (assign-update table (- source base) id) table)
                                                       status (+ pairs 1)))
                         (t (musttail assign-parse base next pair id table status pairs))))))))))

(fn assign-show ((id i64) (changed i64)) -> i64
  (? (> id 26) (assign-level assign-resident changed)
    (let ((target (mapped-drive id)))
      (? (= target id) (musttail assign-show (+ id 1) changed)
        (progn (say assign-original) (emit-char (+ 64 id)) (say assign-target)
               (emit-char (+ 64 target)) (emit-char 58) (crlf)
               (musttail assign-show (+ id 1) 1))))))

; every pass checks the entire immutable command. once it succeeds the
; remaining groups of four have the same valid tokens and no side effects.
(fn assign-groups ((args i64) (base i64)) -> i64
  (when (< base 26)
    (let ((identity (+ 0x04030201 (* base 0x01010101))))
      (match (assign-parse base args args 0 identity 0 0)
        ((Install table)
         (? (= base 24) (wr16 0x80311b table) (wr32 (+ 0x803103 base) table)))
        ((Status) 0) ((Rejected code start end) 0)))
    (assign-groups args (+ base 4))) 0)

(fn assign-command ((args i64)) -> i64
  (declare (noinline))
  (match (assign-parse 0 args args 0 0x04030201 0 0)
    ((Status) (assign-show 1 0))
    ((Install table)
     (let ((code (? assign-resident 5 7)))
       (wr32 0x803103 table)
       (? (> physical-count 4) (assign-groups args 4)
         (dotimes (i 22) (wr (+ 0x803107 i) (+ i 5))))
       (set assign-resident 1)
       (unless (drive-present (+ default-drive 1)) (set default-drive 0))
       (refresh-cwd) code))
    ((Rejected code start end)
     (filename-report (case code
       (2 (addr file-required)) (3 (addr file-switch)) (8 (addr file-value))
       (9 (addr file-format)) (otherwise (addr file-parameter))) start end) code)))
