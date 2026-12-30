; Copyright (c) 2026 David Lucius Severus

; us dos 4.00 fdisk. qemu's small ide disks have 16 heads and
; 63 sectors per track. the bios withholds the final cylinder.
(defn fd-cylinders ((sectors i64)) i64
  (? (or (< sectors 4096) (> sectors 1032192)) 0 (- (/ sectors 1008) 1)))
(defn fd-mbytes ((cylinders i64)) i64 (/ (+ (* cylinders 1008) 1024) 2048))
; CONVERT.C uses the full product for the quotient, but unsigned
; 16-bit arithmetic for the remainder and a truncated half-cylinder.
(defn fd-percent ((used i64) (total i64)) i64
  (cond ((<= total 0) 0) ((>= used total) 100)
        (t (let ((scaled (* used 100)))
             (+ (/ scaled total) (? (>= (% (% scaled 65536) total) (/ total 2)) 1 0))))))
; A request that fills the remaining space takes precedence over
; the special 32 MiB conversion to 64 cylinders.
(defn fd-size ((request i64) (space i64)) i64
  (cond ((or (< request 1) (> request 4000) (<= space 0)) 0)
        ((>= request (fd-mbytes space)) space)
        ((= request 32) 64)
        (t (/ (+ (* request 2048) 1007) 1008))))
(defn fd-sector ((cylinder i64) (sector i64)) i64
  (+ sector (* 64 (/ cylinder 256))))
(defn fd-position ((low i64) (packed i64)) i64
  (+ low (* 256 (/ packed 64))))
(defn fd-lba ((cylinder i64) (head i64)) i64 (+ (* cylinder 1008) (* head 63)))
(defn fd-extent ((start i64) (stop i64) (limit i64)) i64
  (and (>= start 0) (> stop start) (<= stop limit)))
(defn fd-kind ((id i64)) i64 (or (= id 1) (= id 4) (= id 6)))
(defn fd-level ((quiet i64) (primary i64) (command i64)) i64
  (? quiet (? primary (? command 0 2) 1) 0))
