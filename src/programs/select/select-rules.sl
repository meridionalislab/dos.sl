; Copyright (c) 2026 David Lucius Severus

; the panel file uses ff introducers for repeats and escaped controls.
(defn sl-escape ((n i64)) i64
  (cond ((= n 1) 13) ((= n 2) 26) ((= n 255) 255) (t -1)))
(defn sl-bounds ((p i64) (n i64) (limit i64)) i64
  (and (>= p 0) (> n 0) (<= p limit) (<= n (- limit p))))
(defn sl-panel-valid ((w i64) (bytes i64) (p i64) (limit i64)) i64
  (and (> w 0) (<= w 80) (<= bytes (* 25 w))
       (sl-bounds p bytes limit) (= (% bytes w) 0)))
(defn sl-geometry ((sectors i64)) i64
  (cond ((= sectors 720) 360) ((= sectors 1440) 720) ((= sectors 2400) 1200) ((= sectors 2880) 1440) (t 0)))
(defn sl-required ((slot i64) (country i64)) i64
  (or (< slot 3) (and (< slot 6) (/= country 1))))
(defn sl-topic ((step i64) (work i64)) i64
  (cond ((= step 3) (+ work 2)) ((= step 4) 8) ((= step 5) 11) (t 1)))
(defn sl-adjust ((code i64) (current i64) (limit i64)) i64
  (cond ((and (> code 48) (<= code (+ 48 limit))) (- code 48))
        ((and (= code 24) (> current 1)) (- current 1))
        ((and (= code 25) (< current limit)) (+ current 1))
        (t current)))
(defn sl-key-code ((scan i64)) i64
  (cond ((= scan 59) 63) ((= scan 61) 88) ((= scan 67) 75) ((= scan 72) 24) ((= scan 80) 25) (t 0)))
