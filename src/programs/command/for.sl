; Copyright (c) 2026 David Lucius Severus

; use a fixed expansion buffer so the loop variables never alias the command
(fn replace-variable ((p i64) (var i64) (value i64) (out i64)) -> i64
  (cond ((or (>= out 0x95107f) (= (rd p) 0)) (wr out 0))
        ((and (= (rd p) 37) (= (rd (+ p 1)) var))
          (let ((n (fat-lesser (- 0x95107f out) (length-of value))))
            (copy-bytes out value n)
            (musttail replace-variable (+ p 2) var value (+ out n))))
        (t (wr out (rd p)) (musttail replace-variable (+ p 1) var value (+ out 1)))))
; tfor substitutes a value before testing for nesting. an empty set
; never enters the body. a true if consumes the current redirection
; but the following values still execute with the standard streams.
(fn loop-command ((state i64) (cmd i64)) -> i64
  (cond ((word-is cmd key-for) (dir-error (addr for-nested)) (| 32 state))
        ((or (= (rd cmd) 58) (= (rd cmd) 64)) (dir-error (addr bad-command)) state)
        (t (interpret-one state cmd))))
(fn loop-action ((state i64) (line i64)) -> i64
  (? (word-is line key-if)
    (let* ((condition (next-word line)) (neg (word-is condition key-not))
           (cmd (if-clause (? neg (next-word condition) condition) neg)))
      (? (and cmd (rd cmd)) (| 16 (loop-command state cmd)) state))
    (loop-command state line)))

(fn for-item ((action (-> (i64 i64) i64)) (state i64) (body i64) (var i64) (value i64)) -> i64
  (replace-variable body var value 0x951000)
  (? (& state 16) (| 16 (loop-action (& state 7) 0x951000)) (action state 0x951000)))
(fn for-match ((action (-> (i64 i64) i64)) (result i64) (body i64) (var i64) (tail i64) (offset i64) (entry i64)) -> i64
  (? (and (= (& (fat-attr entry) 22) 0) (pattern-match tail entry))
    (progn (fat-name entry (+ 0x951200 offset)) (for-item action result body var 0x951200))
    result))
(fn for-pattern ((action (-> (i64 i64) i64)) (state i64) (body i64) (var i64) (value i64)) -> i64
  (? (not (wildcard value)) (for-item action state body var value)
    (let* ((tail (path-leaf value)) (n (- tail value)))
      (copy-bytes 0x951200 value n)
      (wr (+ 0x951200 n) 0)
      (let ((dir (? n (fat-resolve 0x951200 1) (fat-cwd))))
        (? (< dir 0) state
          (do ((entry (|> dir fat-begin fat-visible) (fat-next entry))
               (result state (for-match action result body var tail n entry)))
              ((or (= entry 0) (< result 0) (& result 32)) result)))))))
; tfor walks command's argument table. quotation marks are literal
; list bytes. a switch supplies one literal, even if it is ? or *.
(fn for-end ((p i64)) -> i64
  (let ((c (rd p)))
    (? (or (= c 0) (for-delimiter c)) p (musttail for-end (+ p 1)))))
(fn for-values ((action (-> (i64 i64) i64)) (state i64) (body i64)
                (var i64) (p i64) (right i64)) -> i64
  (let* ((switch (= (rd p) 47)) (start (? switch (skip-list (+ p 1)) p)))
    (cond ((< state 0) state)
          ((or (>= start right) (& state 32)) (& state 7))
          (t (let* ((end (? switch (+ start 1) (for-end start)))
                    (n (- (fat-lesser end right) start)))
               (copy-bytes 0x951100 start n) (wr (+ 0x951100 n) 0)
               (let ((next (? switch (for-item action state body var 0x951100)
                                     (for-pattern action state body var 0x951100))))
                 (musttail for-values action next body var (skip-list (+ start n)) right)))))))

; in can touch the left parenthesis. the right parenthesis must end
; an argument. embedded parentheses belong to their list element.
(fn for-right ((p i64)) -> i64
  (let ((c (rd p)))
    (cond ((= c 0) 0)
          ((and (= c 41) (for-close (rd (+ p 1)))) p)
          (t (musttail for-right (+ p 1))))))
(type for-open (-> (i64) (<?> i64)))
(fn for-open (args)
  (cond ((or (/= (rd args) 37) (= (rd (+ args 1)) 0) (for-delimiter (rd (+ args 1)))
             (not (shell-delimiter (rd (+ args 2))))) (<-> (addr syntax-error)))
        (t (let ((in (skip-list (+ args 2))))
             (? (equal-name in (addr key-in) 2)
               (let ((left (skip-list (+ in 2))))
                 (? (= (rd left) 40) (<+> (+ left 1)) (<-> (addr syntax-error))))
               (<-> (addr syntax-error)))))))
(type for-body (-> (i64) (<?> i64)))
(fn for-body (right)
  (? (= right 0) (<-> (addr syntax-error))
    (let ((verb (skip-list (+ right 1))))
      (? (and (equal-name verb (addr key-do) 2) (shell-delimiter (rd (+ verb 2))))
        (let ((body (skip-list (+ verb 2))))
          (? (rd body) (<+> body) (<-> (addr syntax-error))))
        (<-> (addr syntax-error))))))

(fn for-loop ((action (-> (i64 i64) i64)) (state i64) (args i64)) -> i64
  (let ((start (skip-list args)))
    (match (for-open start)
      ((<-> msg) (dir-error msg) state)
      ((<+> list)
       (let* ((first (skip-list list)) (right (for-right first)))
         (? (or (= (rd list) 41) (= first right)) state
           (match (for-body right)
             ((<-> msg) (dir-error msg) state)
             ((<+> body) (for-values action state body (rd (+ start 1)) first right)))))))))

; a non-piped for opens its streams even for an empty list. each
; expansion then reopens the literal names with a fresh file position.
(fn for-ready ((state i64) (line i64)) -> i64 1)

; the command processor resumes the loop after the pipeline has ended
; the deferred body inherits the final destination before variable expansion
(fn loop-target ((p i64)) -> i64
  (let* ((stage (stage-args p 0x900a00 0)) (op (& stage 0xffffff)))
    (cond ((< stage 0) -1)
          ((= (rd (skip-space 0x900a00)) 0) -1)
          ((= (rd op) 124) (musttail loop-target (+ op 1)))
          (t (& (ash stage -24) 6)))))
(fn deferred-action ((flags i64) (state i64) (line i64)) -> i64
  (stage-io loop-action state line flags 0))

; a cancelled pipeline only opens the final target for real items.
(fn run-line ((state i64) (line i64)) -> i64
  (let* ((stage (stage-args line 0x900900 0))
         (flags (ash stage -24)) (op (& stage 0xffffff)))
    (? (< stage 0) (progn (say syntax-error) (set pipe-size -1) state)
      (let* ((pipe (= (rd op) 124)) (cmd (skip-space 0x900900)))
        (cond
          ((or (and pipe (= (rd cmd) 0))
               (and (>= pipe-size 0) (or (= (rd cmd) 0) (& flags 1))))
            (say syntax-error) (set pipe-size -1) state)
          ((and (rd cmd) (= (rd (+ cmd 1)) 58) (not (drive-letter (rd cmd))))
           (set pipe-size -1) (say invalid-drive) state)
          ; pipe io has already been selected by command/tpipe.
          ; if and call are internal and open their streams first.
          ((and flags (not pipe) (< pipe-size 0) (not (word-is cmd key-for))
                (< (dispatch-one state cmd 1) 0))
           (say bad-command) state)
          ((and pipe (word-is cmd key-for))
            (set pipe-size -1)
            (let ((target (loop-target (+ op 1))))
              (? (or (< target 0) (& flags 1)) (progn (say syntax-error) state)
                (for-loop (partial deferred-action target) state (next-word cmd)))))
          ((word-is cmd key-for)
           (? (stage-io for-ready 0 cmd flags 0)
             (for-loop (partial deferred-action flags) state (next-word cmd)) state))
          (t (let ((result (stage-io interpret-one state cmd (? pipe (& flags 1) flags) pipe)))
               (? (and pipe (>= result 0) (>= pipe-size 0))
                 (musttail run-line result (+ op 1)) result))))))))
