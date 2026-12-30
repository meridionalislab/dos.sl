; Copyright (c) 2026 David Lucius Severus

; a dos access value plus one is a read/write bit mask. sharing modes
; one through four deny both, write, read or neither, respectively.
(defn share-mask ((mode i64)) i64 (- 4 (ash (& mode 112) -4)))
(defn share-denied ((old i64) (request i64)) i64
  (& (share-mask old) (+ 1 (& request 3))))
(defn share-conflict ((old i64) (request i64)) i64
  (cond ((= (& request 112) 0) (? (= (& old 112) 0) 0 83))
        ((= (& old 112) 0) 32)
        ((or (share-denied old request) (share-denied request old)) 32)
        (t 0)))

; the release reserves the first a74h bytes before the master file table.
; each rlr_entry takes eighteen bytes in the original resident segment.
(defn share-fits ((bytes i64) (locks i64)) i64
  (<= (+ bytes (* locks 18)) 62860))
(defn share-overlap ((a i64) (n i64) (b i64) (m i64)) i64
  (and (< a (+ b m)) (< b (+ a n))))
(defn share-lock-row ((i i64)) i64 (+ 0x9b0000 (* 16 i)))
(defn share-compact-error ((e i64)) i64
  (? (= e 32) 5 (? (= e 83) 5 e)))

; share reserves three bytes after the file names. records include
; twelve header bytes and the canonical drive, separator and asciiz name.
(defn share-base ((bytes i64)) i64 (- 0x9c0000 bytes))
(defn share-name-size ((parent i64) (base i64) (ext i64)) i64
  (+ 16 parent base (? ext (+ 1 ext) 0)))
(defn share-take ((room i64) (needed i64)) i64
  (? (< room needed) 0 (? (< (- room needed) 18) room needed)))
(defn share-pool-error ((flags i64) (create i64)) i64
  (? (or create (= (& flags 112) 0)) -83 -32))

; link pointers are private even when dos publishes the name.
(defn share-link ((row i64)) i64 (+ 0x921400 (/ (- row 0x920000) 4)))
(defn share-file-flags ((letter i64)) i64 (+ 64 (- letter 65)))

; dos_close returns the previous reference count. handle.asm then
; restores ah for compatibility, leaving just the low byte of the count.
(defn share-close-ax ((count i64)) i64 (| 0x3e00 (& count 255)))
(defn share-owner-matches ((op i64) (uid i64) (pid i64) (owner i64)) i64
  (and (= uid 0) (or (= op 3) (= pid owner))))
