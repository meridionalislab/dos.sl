; Copyright (c) 2026 David Lucius Severus

; Each LIM page spans 1024 paragraphs. The guest supplies pool indices
; only. A RAMDrive backing entry is a one-based index into 8 MiB.
(defn frame-window ((p i64)) i64
  (or (and (>= p 0x840000) (< p 0x8a0000))
      (and (>= p 0x8c0000) (< p 0x8f0000))))
(defn frame-valid ((segment i64) (page i64) (capacity i64)) i64
  (and (> capacity 0) (<= capacity 2048) (= (% segment 1024) 0)
       (or (and (>= segment 0x4000) (<= segment 0x9c00))
           (and (>= segment 0xc000) (<= segment 0xec00)))
       (or (= page 65535) (and (>= page 0) (< page (+ 24 capacity))))))
(defn frame-backing ((page i64) (disk i64) (end i64)) i64
  (cond ((= page 65535) 0)
        ((or (< page 0) (>= page 2072) (< disk 0) (> disk 512)) -1)
        ((< page 24) (+ 0x840000 (* page 16384)))
        ((> disk 0) (+ 0x3000000 (* (- disk 1) 16384)))
        (t (* 16384 (boot-ems-index (- page 24) end)))))
