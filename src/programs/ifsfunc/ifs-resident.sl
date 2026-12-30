; Copyright (c) 2026 David Lucius Severus

; a zero names count still installs ifsfunc. store one more than the
; requested count to distinguish that state from an absent resident.
(static ifs-installed i64 (declare (mutable)) 0)
(fn ifs-query () -> i64
  (when ifs-installed
    (let ((saved (cpu-read (cpu-address (cpu-get 10) (cpu-get 4)) 1)))
      (cpu-set 0 (ifs-reply saved)) (cpu-set 3 0) (cpu-flags 1 0))))

(fn ifs-assignment ((op i64) (id i64)) -> i64
  (cond ((not (ifs-local op)) (- 0 (ifs-error ifs-installed)))
        ((not (ifs-slot id last-drive (? (mounted-volume id) physical-count 0) (rd (subst-row id)))) -15)
        (t (wr (+ (addr ifs-hidden) id) (= op 8))
           (set last-detail (+ 65536 (& last-detail 65535)))
           (dos-cds id) (+ 0x5f00 op))))
