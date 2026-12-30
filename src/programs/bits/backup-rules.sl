; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft's backup.h defines packed disk, directory and file
; records. keep control offsets independent of the data stream.
(defn bk-next ((start i64) (files i64)) i64 (+ start 70 (* 34 files)))
(defn bk-bound ((offset i64) (size i64) (limit i64)) i64
  (and (>= offset 0) (>= size 0) (<= offset limit) (<= size (- limit offset))))
(defn bk-link ((end i64) (next i64) (length i64)) i64
  (? (= end length) (= next 0xffffffff) (and (< end length) (= next end))))
(defn bk-part ((flags i64) (sequence i64) (whole i64) (size i64)) i64
  (and (= flags 3) (= sequence 1) (= whole size)))
(defn bk-stored ((attr i64)) i64 (& attr 223))
; /s is common. /m filters by the source archive bit on backup and by
; the target archive bit on restore. /n admits absent files.
(defn bk-option ((restore i64) (key i64)) i64
  (? (= key 83) 1 (? (= key 77) 2
    (? restore (? (= key 78) 4 (? (= key 80) 8 0)) (? (= key 65) 4 0)))))
(defn bk-selected ((flags i64) (attr i64)) i64
  (and (= (& attr 24) 0) (or (= (& flags 2) 0) (/= (& attr 32) 0))))
(defn bk-restore ((flags i64) (exists i64) (attr i64)) i64
  (? (= (& flags 6) 0) 1
    (? exists (and (/= (& flags 2) 0) (/= (& attr 32) 0))
      (/= (& flags 4) 0))))
