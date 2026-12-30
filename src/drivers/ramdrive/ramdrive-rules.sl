; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft dos 4.00 ramdrive. parameters are unsigned words.
(defn ram-space ((c i64)) i64 (or (= c 32) (= c 9) (= c 44)))
(defn ram-size-ok ((kb i64)) i64 (and (>= kb 16) (<= kb 4096)))
(defn ram-width-ok ((width i64)) i64
  (or (= width 128) (= width 256) (= width 512) (= width 1024)))
(defn ram-entries-ok ((count i64)) i64 (and (>= count 2) (<= count 1024)))
(defn ram-round ((n i64) (unit i64)) i64 (/ (+ n (- unit 1)) unit))
; above board allocations are whole 16 kib pages, capped by free memory.
(defn ram-expanded ((kb i64) (pages i64)) i64
  (let ((wanted (ram-round kb 16))) (* 16 (? (> wanted pages) pages wanted))))
; round the directory up to whole sectors. leave space for the boot
; sector, at least one fat sector and at least one allocation unit.
(defn ram-entries ((total i64) (width i64) (entries i64)) i64
  (let ((root (ram-round (* entries 32) width)))
    (? (>= (+ root 2) total) 16 (* root (/ width 32)))))
(defn ram-span ((data i64)) i64
  (? (< data 4086) 1
    (? (< data 8172) 2 (? (< data 16344) 4 (? (< data 32688) 8 16)))))
(defn ram-stride ((clusters i64) (width i64)) i64
  (ram-round (+ clusters (/ (+ clusters 1) 2) 3) width))
