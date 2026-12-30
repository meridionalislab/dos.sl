; Copyright (c) 2026 David Lucius Severus

(include "../drivers/ansi/ansi-rules.sl")

; a console write can end between any two printable cells
(defn ansi-span ((prefix Nat) (suffix Nat)) Nat
  (match prefix ((O) suffix) ((S k) (S (ansi-span k suffix)))))
(defn ansi-run-step ((narrow i64) (wrap i64) (cell i64)) i64
  (let ((width (ansi-columns narrow))) (ansi-scroll width (ansi-advance width wrap cell))))
(defn ansi-write-run ((n Nat) (narrow i64) (wrap i64) (cell i64)) i64
  (match n
    ((O) cell)
    ((S k) (ansi-write-run k narrow wrap (ansi-run-step narrow wrap cell)))))

; splitting a run preserves the final cursor including any scrolls
(theorem ansi-resume ((before Nat) (after Nat) (narrow i64) (wrap i64) (cell i64))
  (== i64 (ansi-write-run (ansi-span before after) narrow wrap cell)
          (ansi-write-run after narrow wrap (ansi-write-run before narrow wrap cell)))
  (match before (as n)
    (return (== i64 (ansi-write-run (ansi-span n after) narrow wrap cell)
                    (ansi-write-run after narrow wrap (ansi-write-run n narrow wrap cell))))
    ((O) (refl))
    ((S k) (ansi-resume k after narrow wrap (ansi-run-step narrow wrap cell)))))

; without wrap the right edge is fixed for any remaining output
(theorem ansi-fixed-edge ((n Nat)) (== i64 (ansi-write-run n 0 0 1999) 1999)
  (match n (as k) (return (== i64 (ansi-write-run k 0 0 1999) 1999))
    ((O) (refl)) ((S k) (ansi-fixed-edge k))))
(theorem ansi-narrow-edge ((n Nat)) (== i64 (ansi-write-run n 1 0 999) 999)
  (match n (as k) (return (== i64 (ansi-write-run k 1 0 999) 999))
    ((O) (refl)) ((S k) (ansi-narrow-edge k))))
(theorem ansi-run-scroll () (== i64 (ansi-write-run 12 1 1 988) 960) (refl))
(ansi-advance 80 1 79)
