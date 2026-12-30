; Copyright (c) 2026 David Lucius Severus

; append.asm mode_flags. bit zero enables searching. x adds find and exec.
(defn append-allow ((mode i64) (drive i64) (path i64) (extended i64)) i64
  (and (& mode 1)
       (or (= drive 0) (& mode 0x1000))
       (or (= (or drive path) 0) (& mode 0x2000))
       (or (= extended 0) (/= (& mode 0x8000) 0))))
(defn append-mode ((mode i64) (bit i64) (on i64)) i64
  (? on (| mode bit) (& mode (! bit))))
; ordinary paths must fit with a terminating nul. the directory list has
; its own 128-byte bound and is writable through the b704h pointer.
(defn append-fits ((dir i64) (separator i64) (leaf i64)) i64
  (and (> dir 0) (> leaf 0) (< (+ (+ dir separator) leaf) 128)))
