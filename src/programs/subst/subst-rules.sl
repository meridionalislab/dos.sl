; Copyright (c) 2026 David Lucius Severus

; one-based logical drive numbers. lastdrive bounds the current directory table.
(defn subst-allowed ((id i64) (limit i64) (current i64) (active i64) (remove i64)) i64
  (and (> id 1) (<= id limit) (/= id current) (= active remove)))

; the dos cds stores the drive and colon, a final slash and a terminator.
(defn subst-fits ((count i64)) i64 (< (+ count 3) 67))

; parent references may never cross the root of a substituted drive.
(defn subst-above ((active i64) (root i64) (dir i64) (parent i64)) i64
  (and active (= dir root) parent))
