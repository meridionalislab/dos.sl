; Copyright (c) 2026 David Lucius Severus

; join connects a physical source to a directory on the other volume.
(defn join-source-ok ((id i64) (count i64) (current i64) (alias i64) (active i64)) i64
  (and (> id 0) (<= id count) (/= current id) (= alias 0) (= active 0)))
(defn join-target-ok ((src i64) (host i64) (count i64) (width i64)) i64
  (and (> host 0) (<= host count) (/= src host) (> width 3) (< width 67)))
(defn join-cross ((point i64) (host i64) (disk i64) (dir i64)) i64
  (and (> point 0) (= disk host) (= point dir)))
(defn join-file ((attr i64)) i64 (= (& attr 30) 0))
