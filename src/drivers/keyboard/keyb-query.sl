; Copyright (c) 2026 David Lucius Severus

; keybi2f saves bx across all requests, including the version query.
; ad81 walks from the first page to the common section. each link
; followed changes the caller's di, including the final ffffh on error.
(fn kb-invoke ((page i64)) -> i64
  (let* ((first (kb-field 30)) (shared (kb-field 36))
         (next (cond ((= page (rd16 (+ (kb-section 30) 2))) first)
                     ((= page (rd16 (+ (kb-section 36) 2))) shared)
                     (t 65535))))
    (unless (= next first) (cpu-set 7 next))
    (? (= next 65535) (progn (cpu-set 0 1) (cpu-flags 1 1))
      (progn (wr16 (+ (addr kb-table) 24) page) (wr16 (+ (addr kb-table) 28) next)
             (kb-mirror)))))
(fn keyb-query ((ax i64)) -> i64
  (when kb-size
    (let ((bx (cpu-get 3)))
      (cpu-flags 1 0)
      (case ax
        (0xad80 (kb-mirror) (cpu-set 8 0x340) (cpu-set 7 0x10dc) (cpu-set 0 65535))
        (0xad81 (kb-invoke bx))
        (0xad82 (case (& bx 255)
                  (0 (set kb-national 0)) (255 (set kb-national 1))
                  (otherwise (cpu-flags 1 1))))
        (otherwise 0))))
  0)
