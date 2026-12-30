; Copyright (c) 2026 David Lucius Severus

(include "bios-rules.sl")
; keep the active text page synchronized with the guest bios data area
(static active-page i64 (declare (mutable)) 0)
(static key-pending i64 (declare (mutable)) 0)
(fn bios-cursor ((page i64)) -> i64
  (? (= page active-page) cursor
    (let ((c (bios-cell (rd16 (+ 0x800450 (* page 2)))))) (? (< c 0) 0 c))))
(fn bios-place ((page i64) (pos i64)) -> i64
  (when (and (>= pos 0) (< pos 2000))
    (wr16 (+ 0x800450 (* page 2)) (bios-position pos))
    (when (= page active-page) (move-cursor pos))) 0)
(fn bios-select ((page i64)) -> i64
  (when (and (< page 8) (/= active-page page))
    (let ((pos (bios-cursor page)))
      (bios-place active-page cursor)
      (copy-bytes (bios-page active-page) 0xb8000 4000)
      (copy-bytes 0xb8000 (bios-page page) 4000)
      (set active-page page) (set text-page (bios-page page))
      (wr 0x800462 page) (wr16 0x80044e (* page 4096))
      (move-cursor pos))) 0)
(fn bios-init () -> i64
  (set active-page 0) (set text-page (bios-page 0))
  (wr16 0x800400 0x3f8) (wr16 0x800410 (rd16 0x410))
  (let ((kb (conventional-kib)))
    (wr16 0x800413 kb)
    (when (< kb 640)
      (wr16 0x80040e (* kb 64)) (wr (+ 0x800000 (* 1024 kb)) (- 640 kb))))
  (wr 0x800449 3) (wr16 0x80044a 80) (wr16 0x80044c 4096)
  (wr16 0x800460 0x607) (wr16 0x800463 0x3d4) (wr 0x800484 24) (wr16 0x800485 16)
  (dotimes (i 16384) (wr16 (+ 0x8b8000 (* 2 i)) 0x720))
  (copy-bytes 0x8b8000 0xb8000 4000)
  (bios-place 0 cursor))
(fn video-cell ((page i64) (pos i64)) -> i64
  (+ (? (= page active-page) 0xb8000 (bios-page page)) (* pos 2)))
; traverse from the far edge when scrolling down to preserve unread rows
(fn bios-scroll ((down i64) (amount i64) (attr i64) (start i64) (end i64)) -> i64
  (let* ((a (bios-cell start)) (b (bios-cell end))
         (height (+ 1 (- (/ b 80) (/ a 80)))) (width (+ 1 (- (% b 80) (% a 80)))))
    (when (and (>= a 0) (>= b a) (> width 0))
      (dotimes (step height)
        (let* ((row (bios-row step height down))
               (source (bios-line row height amount down))
               (dest (video-cell active-page (+ a (* 80 row)))))
          (? (< source 0)
            (dotimes (i width) (wr16 (+ dest (* i 2)) (+ (* attr 256) 32)))
            (copy-bytes dest (video-cell active-page (+ a (* 80 source))) (* width 2))))))
    0))
(fn bios-write ((page i64) (cell i64) (c i64) (attr i64) (count i64)) -> i64
  (dotimes (i (fat-lesser count (- 2000 cell)))
    (let ((p (video-cell page (+ cell i))))
      (wr p c) (when (>= attr 0) (wr (+ p 1) attr)))) 0)
(fn bios-video ((ax i64) (bx i64) (cx i64) (dx i64)) -> i64
  (let* ((op (ash ax -8)) (al (& ax 255)) (page (& (ash bx -8) 7))
         (pos (bios-cursor page)))
    (case op
      (0 (when (= (& al 127) 3)
           (bios-select 0) (unless (& al 128) (clear-screen)) (bios-place 0 0)))
      (1 (wr16 0x800460 cx))
      (2 (bios-place page (bios-cell dx)))
      (3 (cpu-set 1 (rd16 0x800460)) (cpu-set 2 (bios-position pos)))
      (5 (bios-select al))
      ((6 7) (bios-scroll (= op 7) al (ash bx -8) cx dx))
      (8 (cpu-set 0 (rd16 (video-cell page pos))))
      ((9 10) (bios-write page pos al (? (= op 9) (& bx 255) -1) cx))
      (14 (console-char al) (bios-place active-page cursor))
      (15 (cpu-set 0 0x5003) (cpu-set 3 (+ (* active-page 256) (& bx 255))))
      (19 (let ((cell (bios-cell dx)) (src (cpu-address (cpu-get 8) (cpu-get 5))))
            (when (>= cell 0)
              (let ((n (fat-lesser cx (- 2000 cell))) (stride (? (& al 2) 2 1)))
                (dotimes (i n)
                  (let ((p (+ src (* i stride))))
                    (bios-write page (+ cell i) (rd (cpu-bus p))
                      (? (= stride 2) (rd (cpu-bus (+ p 1))) (& bx 255)) 1)))
                (when (& al 1) (bios-place page (% (+ cell n) 2000)))))))
      (otherwise 0))
    0))
(fn key-word ((c i64)) -> i64
  (? kb-last kb-last
    (let ((scan (do ((i 1 (+ i 1)))
                   ((or (>= i 58) (= (decode-key i 0) c) (= (decode-key i 1) c))
                    (? (= i 58) 0 i)))))
      (+ c (* scan 256)))))
(fn bios-key ((op i64)) -> i64
  (case op
    ((0 16) (cpu-set 0 (? key-pending key-pending (key-word (read-key)))) (set key-pending 0))
    ((1 17) (unless key-pending
              (let ((c (poll-key))) (when c (set key-pending (key-word c)))))
            (when key-pending (cpu-set 0 key-pending))
            (cpu-flags 64 (? key-pending 0 64)))
    (2 (set-al (+ (? (& modifiers 1) 3 0) (& modifiers 4) (? (& modifiers 2) 64 0))))
    (5 (? key-pending (set-al 1) (progn (set key-pending (cpu-get 1)) (set-al 0))))
    (otherwise 0)))
(fn bios-bcd ((n i64)) -> i64 (+ (* 16 (/ n 10)) (% n 10)))
(fn bios-pair ((a i64) (b i64)) -> i64 (+ (* 256 (bios-bcd a)) (bios-bcd b)))
(fn bios-time ((op i64)) -> i64
  (refresh-clock)
  (cpu-flags 1 0)
  (case op
    (0 (let ((clock (/ (* ticks 1573040) 8640000)))
         (cpu-set 1 (ash clock -16)) (cpu-set 2 clock) (set-al 0)))
    (2 (cpu-set 1 (bios-pair (/ ticks 360000) (% (/ ticks 6000) 60)))
       (cpu-set 2 (bios-pair (% (/ ticks 100) 60) 0))
       (cpu-set 0 (ash (cpu-get 1) -8)))
    (4 (let* ((d (date-parts today)) (year (ash d -16)))
         (cpu-set 1 (bios-pair (/ year 100) (% year 100)))
         (cpu-set 2 (bios-pair (& (ash d -8) 255) (& d 255)))
         (cpu-set 0 (ash (cpu-get 1) -8))))
    (otherwise (cpu-flags 1 1))))

; the 96 mib machine exceeds the legacy ah=88h ceiling of 63 mib.
(fn bios-system ((ax i64)) -> i64
  (cond
    ((= (ash ax -8) 0x88) (cpu-flags 1 0) (cpu-set 0 0xfc00))
    ((and (= (ash ax -8) 0xc1) (rd16 0x80040e))
      (cpu-flags 1 0) (cpu-set 8 (rd16 0x80040e))
      (cpu-set 0 0) (cpu-set 1 0) (cpu-set 2 0))
    (otherwise (cpu-flags 1 1) (cpu-set 0 (| 0x8600 (& ax 255))))))
