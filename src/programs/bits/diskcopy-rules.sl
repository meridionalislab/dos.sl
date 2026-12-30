; Copyright (c) 2026 David Lucius Severus

; diskcomp and diskcopy use physical tracks, not allocation units.
; select a prefix on each head without shortening the physical stride.
(defn dc-tracks ((count i64) (sectors i64) (heads i64)) i64
  (? (or (< sectors 8) (> sectors 36) (< heads 1) (> heads 2)) 0
    (let ((width (* sectors heads)))
      (? (or (< count width) (> count (* width 80)) (/= (% count width) 0))
        0 (/ count width)))))
(defn dc-heads ((flags i64) (physical i64)) i64
  (? (& flags 1) 1 physical))
(defn dc-sectors ((flags i64) (physical i64)) i64
  (? (& flags 2) 8 physical))
(defn dc-offset ((track i64) (head i64) (heads i64) (sectors i64)) i64
  (* 512 (* sectors (+ head (* heads track)))))
; account for the transfer buffer in the reference guest. diskcomp
; exchanges the source and target after each pass. diskcopy reads anew.
(defn dc-swaps ((copy i64) (tracks i64) (width i64)) i64
  (let* ((space (/ 1080 width)) (batch (? copy space (- space 1)))
         (rounds (/ (+ tracks (- batch 1)) batch)))
    (? copy (- (* 2 rounds) 1) rounds)))
(defn dc-extended ((media i64) (sig i64)) i64
  (and (>= media 240) (or (= sig 40) (= sig 41))))
; low word is month/day plus second/hundredth. high word is year plus
; hour/minute. each addition wraps independently, as in diskcopy.asm.
(defn dc-serial ((date i64) (time i64)) i64
  (+ (* 65536 (% (+ (/ date 65536) (* 256 (/ time 360000)) (% (/ time 6000) 60)) 65536))
     (% (+ (% date 65536) (* 256 (% (/ time 100) 60)) (% time 100)) 65536)))
