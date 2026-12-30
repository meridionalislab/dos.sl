; Copyright (c) 2026 David Lucius Severus

; dos accepts years from nineteen eighty through twenty ninety nine
(defn year-days ((year i64)) i64 (? (= (% year 4) 0) 366 365))
(defn month-days ((year i64) (month i64)) i64
  (? (= month 2) (- (year-days year) 337)
    (? (< month 8) (+ 30 (% month 2)) (- 31 (% month 2)))))
(defn valid-date ((y i64) (m i64) (d i64)) i64
  (? (< y 1980) 0 (? (> y 2099) 0
    (? (< m 1) 0 (? (> m 12) 0
      (? (< d 1) 0 (? (> d (month-days y m)) 0 1)))))))
(defn valid-time ((h i64) (m i64) (s i64) (c i64)) i64
  (? (> h 23) 0 (? (> m 59) 0 (? (> s 59) 0 (? (> c 99) 0 1)))))
(defn year-base ((y i64)) i64 (+ (* 365 (- y 1980)) (/ (- y 1977) 4)))
(defn weekday ((days i64)) i64 (% (+ days 2) 7))
(defn clock-value ((h i64) (m i64) (s i64) (c i64)) i64
  (+ (* h 360000) (+ (* m 6000) (+ (* s 100) c))))

; readtime returns hours and minutes in cx, seconds and hundredths in dx.
(defn clock-cx ((n i64)) i64 (+ (* 256 (/ n 360000)) (% (/ n 6000) 60)))
(defn clock-dx ((n i64)) i64 (+ (* 256 (% (/ n 100) 60)) (% n 100)))
(defn temp-stamp ((n i64)) i64 (+ (* 65536 (clock-cx n)) (clock-dx n)))
(defn temp-next ((n i64)) i64 (% (+ n 1) 8640000))
(defn temp-digit ((digit i64)) i64 (+ digit (? (< digit 10) 48 55)))
