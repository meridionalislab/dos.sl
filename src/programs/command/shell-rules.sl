; Copyright (c) 2026 David Lucius Severus

; commands share the low three switches with child programs
(defn shell-switches ((state i64) (checking i64) (verify i64)) i64
  (+ (% state 2) (+ (* 2 checking) (* 4 verify))))
(defn shell-update ((state i64) (bit i64) (value i64)) i64
  (cond ((= value 2) state) (value (| state bit)) (t (& state (! bit)))))
; command/tmisc2 positions an append handle on the last ctrl-z.
(defn shell-append ((n i64) (last i64)) i64
  (? (and (> n 0) (= last 26)) (- n 1) n))
; copypr2 setasc keeps the previous setting when both or neither
; switches occur. keep the default distinct from an explicit /b until
; builddest can tell whether a wildcard implies concatenation.
(defn copy-ascii ((mode i64) (prior i64)) i64
  (cond ((= (& mode 3) 2) 0) ((= (& mode 3) 1) 1) (t prior)))
(defn copy-initial ((before i64) (after i64)) i64
  (or (= before 1) (and (< before 0) (< after 0))))
(defn copy-join ((plus i64) (source i64) (target i64)) i64
  (or (/= plus 0) (and source (= target 0))))
(defn copy-room ((used i64) (width i64)) i64
  (and (>= width 0) (<= (+ used width) 0x400000)))
; tcmd1a counts five entries per wide row and 23 rows per page.
(defn listing-switch ((ch i64)) i64 (cond ((= ch 87) 1) ((= ch 80) 2) (t 0)))
(defn listing-tab ((count i64)) i64 (? (= (% count 5) 0) 0 1))
(defn listing-pause ((flags i64) (rows i64)) i64
  (and (& flags 2) (> rows 0) (= (% rows 23) 0)))
(defn listing-hour ((hour i64)) i64 (+ 1 (% (+ hour 11) 12)))
; a wildcard deletion succeeds when at least one writable file was
; removed. an affirmative /p answer targets only that one file.
(defn erase-progress ((prior i64) (readonly i64) (each i64)) i64
  (cond ((= readonly 0) 2) (each -1) ((= prior 2) 2) (t 1)))
(defn erase-decision ((c i64)) i64
  (cond ((= c 89) 1) ((= c 78) 0) ((< c 0) -1) (t 2)))
; crename rejects a path separator immediately after the parsed
; destination. a blank fcb stem instead fails during translation.
(defn rename-mask-error ((stop i64) (first i64)) i64
  (cond ((= stop 92) 2) ((= first 32) 3) (t 0)))
; a and b have current directory records even with a single floppy.
(defn shell-last-drive ((id i64) (n i64) (second i64)) i64
  (? (and (> id 0) (or (= n 1) (and (= n 2) (= second 58))))
    (? (< id 2) 2 id) -1))
(defn shell-delimiter ((c i64)) i64
  (? (= c 32) 1 (? (= c 9) 1
    (? (= c 44) 1 (? (= c 59) 1 (? (= c 61) 1 0))))))
(defn for-delimiter ((c i64)) i64 (or (= c 47) (shell-delimiter c)))
(defn for-close ((following i64)) i64 (or (= following 0) (for-delimiter following)))
(defn shell-label ((length i64)) i64 (? (> length 8) 8 length))
(defn shell-take ((room i64) (length i64)) i64
  (? (< room length) room length))
