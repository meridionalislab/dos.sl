; Copyright (c) 2026 David Lucius Severus

; msfor.asm custombpbs and the two high density diskette layouts.
; keep geometry independent of the old contents, including on a blank b.
(defn fmt-size ((kb i64)) i64
  (? (or (= kb 160) (= kb 180) (= kb 320) (= kb 360)
          (= kb 720) (= kb 1200) (= kb 1440)) kb 0))
(defn fmt-span ((kb i64)) i64 (? (and (>= kb 320) (<= kb 720)) 2 1))
(defn fmt-entries ((kb i64)) i64 (? (< kb 320) 64 (? (> kb 720) 224 112)))
(defn fmt-sides ((kb i64)) i64 (? (< kb 320) 1 2))
(defn fmt-tracks ((kb i64)) i64 (? (< kb 720) 40 80))
(defn fmt-width ((kb i64)) i64 (/ (* kb 2) (* (fmt-tracks kb) (fmt-sides kb))))
(defn fmt-stride ((kb i64)) i64
  (? (= kb 1440) 9 (? (= kb 1200) 7 (? (= kb 720) 3 (? (= (fmt-width kb) 8) 1 2)))))
(defn fmt-media ((kb i64)) i64
  (? (= kb 1440) 240 (? (>= kb 720) 249
    (+ (? (= (fmt-width kb) 9) 251 253) (fmt-sides kb)))))
(defn fmt-root ((kb i64)) i64 (+ 1 (* 2 (fmt-stride kb))))
(defn fmt-data ((kb i64)) i64 (+ (fmt-root kb) (/ (fmt-entries kb) 16)))
(defn fmt-units ((kb i64)) i64 (/ (- (* 2 kb) (fmt-data kb)) (fmt-span kb)))
(defn fmt-agree ((actual i64) (requested i64)) i64 (or (= requested 0) (= actual requested)))
(defn fmt-options ((flags i64) (size i64) (tracks i64) (sectors i64)) i64
  (? (or (= (& flags 3) 3) (and size (or tracks sectors (& flags 28)))) 1
    (? (/= (= tracks 0) (= sectors 0)) 2 0)))
; create_serial_id in format adds the same pairs as diskcopy
; but stores the year and hour sum in the low word.
(defn fmt-serial ((date i64) (cx i64) (dx i64)) i64
  (+ (* 65536 (% (+ (% date 65536) dx) 65536)) (% (+ (/ date 65536) cx) 65536)))
