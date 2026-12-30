; Copyright (c) 2026 David Lucius Severus

; read the pc clock in its configured binary or packed decimal format
(fn cmos ((index i64)) -> i64
  (x86::out8 0x70 (->u8 index)) (->i64 (x86::in8 0x71)))
(fn unpack-time ((x i64)) -> i64 (+ (* 10 (ash x -4)) (& x 15)))
(fn rtc ((index i64)) -> i64
  (let ((v (cmos index))) (? (& (cmos 11) 4) v (unpack-time v))))
(fn rtc-year () -> i64 (let ((y (rtc 9))) (+ y (? (< y 80) 2000 1900))))
(include "calendar.sl")
; keep guest clock changes local to the current session
; read the hardware only at the boundary and derive both date and time together
(static time-offset i64 (declare (mutable)) 0)
(static today i64 (declare (mutable)) 0)
(static ticks i64 (declare (mutable)) 0)
(fn day-index ((year i64) (month i64) (day i64)) -> i64
  (do ((i 1 (+ i 1)) (n (+ (year-base year) (- day 1)) (+ n (month-days year i))))
      ((>= i month) n)))
(fn date-parts ((index i64)) -> i64
  (let* ((y (do ((year 1980 (+ year 1))) ((> (year-base (+ year 1)) index) year)))
         (within (- index (year-base y))))
    (do ((m 1 (+ m 1)) (n within (- n (month-days y m))))
        ((< n (month-days y m)) (+ (* y 65536) (* m 256) n 1)))))
(fn sample-clock () -> i64
  (do () ((= (& (cmos 10) 128) 0) 0) (x86::pause))
  (let* ((s (rtc 0)) (m (rtc 2)) (h (rtc 4))
         (index (day-index (rtc-year) (rtc 8) (rtc 7))))
    (? (/= s (rtc 0)) (musttail sample-clock)
      (+ (* index 8640000) (clock-value h m s 0)))))
(fn refresh-clock () -> i64
  (let* ((now (+ (sample-clock) time-offset)) (index (/ now 8640000))
         (parts (date-parts index)) (time (% now 8640000)))
    (set today index) (set ticks time)
    (fat-clock (+ (* 512 (- (ash parts -16) 1980)) (* 32 (& (ash parts -8) 255)) (& parts 255))
               (+ (* 2048 (/ time 360000)) (* 32 (% (/ time 6000) 60)) (% (/ time 200) 30)))))
(fn set-date ((y i64) (m i64) (d i64)) -> i64
  (? (valid-date y m d)
    (progn (set time-offset (+ time-offset (* 8640000 (- (day-index y m d) today))))
           (refresh-clock) 0) 255))
(fn set-time ((h i64) (m i64) (s i64) (c i64)) -> i64
  (? (valid-time h m s c)
    (progn (set time-offset (+ time-offset (- (clock-value h m s c) ticks)))
           (refresh-clock) 0) 255))
(fn dos-clock ((op i64)) -> i64
  (refresh-clock)
  (let ((cx (cpu-get 1)) (dx (cpu-get 2)) (d (date-parts today)))
    (case op
      (0x2a (cpu-set 1 (ash d -16)) (cpu-set 2 d) (set-al (weekday today)))
      (0x2b (set-al (set-date cx (ash dx -8) (& dx 255))))
      (0x2c (cpu-set 1 (clock-cx ticks))
            (cpu-set 2 (clock-dx ticks)) 0)
      (otherwise (set-al (set-time (ash cx -8) (& cx 255) (ash dx -8) (& dx 255)))))))
