; Copyright (c) 2026 David Lucius Severus

(include "../../programs/bits/drive-rules.sl")
(include "../../programs/assign/assign-rules.sl")
(include "../../programs/subst/subst-rules.sl")
(include "../../programs/join/join-rules.sl")
(include "../../programs/ifsfunc/ifs-rules.sl")
(static ifs-hidden (Array u8 27) (declare (mutable)))
(fn ifs-visible ((id i64)) -> i64
  (and (> id 0) (<= id 26) (= (rd (+ (addr ifs-hidden) id)) 0)))
(static physical-count i64 (declare (mutable)) 1)
(static volume-id i64 (declare (mutable)) 1)
(static joined i64 (declare (mutable)) 0)
(static join-host i64 (declare (mutable)) 0)
(static join-point i64 (declare (mutable)) 0)
(static join-parent i64 (declare (mutable)) 0)
(static join-length i64 (declare (mutable)) 0)
(fn join-name () -> i64 0x9e5000)
; dos reserves both floppy letters even when b lacks media. the block
; drivers start at c, in config.sys order.
; each logical block device has an independent current directory and dpb.
; storage slots 1 and 2 are ata, 3 and 4 are the two volatile ram disks.
(fn next-block () -> i64 (? (< physical-count 3) 3 (+ physical-count 1)))
(fn drv-record ((id i64)) -> i64 (+ 0x9e5400 (* 32 id)))
(fn volume-slot ((id i64)) -> i64
  (? (<= id 2) id (? (<= id 26) (rd (+ 0x9e53c0 id)) 0)))
(fn external-disk ((id i64)) -> i64
  (and (> id 2) (<= id physical-count) (= (rd16 (+ (drv-record id) 7)) 512)))
(fn fat-origin () -> i64
  (let ((slot (volume-slot volume-id)))
    (? (= slot 4) 0x3400000 (* slot (fat-base)))))
; WARNING: physical-count is the highest drive number. b can be empty
; even when c is mounted, so check the cached base for slot 2.
(fn mounted-volume ((id i64)) -> i64
  (and (> id 0) (<= id physical-count)
    (let ((slot (volume-slot id)))
      (and (> slot 0) (<= slot 4) (or (/= slot 2) (rd32 0x9e5180))))))
(static assign-resident i64 (declare (mutable)) 0)
(static default-drive i64 (declare (mutable)) 0)
(static last-drive i64 (declare (mutable)) 5)
(static fat-directory i64 (declare (mutable)) 0)

; assign translates a letter once. subst then selects an independent root
; and working directory on that volume. the rows never contain guest pointers.
(fn mapped-drive ((id i64)) -> i64
  (? (and assign-resident (>= id 1) (<= id 26)) (rd (+ 0x803102 id)) id))
(fn subst-row ((id i64)) -> i64 (+ 0x9e0000 (* 128 (? (and (> id 0) (<= id 26)) id 0))))
(fn drive-id ((id i64)) -> i64 (mapped-drive (? id id (+ default-drive 1))))
(fn drive-row ((id i64)) -> i64 (|> id drive-id subst-row))
(fn drive-current ((id i64)) -> i64 (rd16 (+ (drive-row id) 4)))
; each row records a physical root volume and a working volume. a drive
; entered through a join keeps its own logical letter in ah=19h.
(fn row-volume ((row i64) (root i64)) -> i64
  (let ((id (rd (+ row (? root 1 6)))))
    (? id id (/ (- row 0x9e0000) 128))))
(fn physical-drive ((id i64)) -> i64
  (and (mounted-volume id) (/= id joined)))
(fn drive-present ((id i64)) -> i64
  (let ((mapped (drive-id id)))
    (and (ifs-visible mapped) (or (= id 0) (/= id joined))
         (or (physical-drive mapped) (rd (subst-row mapped))))))
(fn drive-letter ((c i64)) -> i64
  (let ((id (assign-letter (fold-case c)))) (and id (drive-present id))))
(fn drive-of ((p i64)) -> i64
  (? (= (rd (+ p 1)) 58) (|> p rd fold-case assign-letter) 0))
(fn drive-only ((p i64)) -> i64
  (and (rd p) (= (rd (+ p 1)) 58) (= (rd (+ p 2)) 0)))

; ah=19h uses a zero based logical drive even when two letters share one disk.
(fn refresh-cwd () -> i64 (set fat-directory (drive-current 0)))
(fn select-drive ((id i64)) -> i64
  (? (and (>= id 0) (drive-present (+ id 1)))
    (progn (set default-drive id) (refresh-cwd) 1) 0))
(fn drive-busy ((head i64) (id i64)) -> i64
  (? (> id last-drive) (join-cross join-point (volume-slot join-host) (volume-slot volume-id) head)
    (let ((row (subst-row id)))
      (? (or (and (= (volume-slot volume-id) (volume-slot (row-volume row 1))) (= head (rd16 (+ row 2))))
              (and (= (volume-slot volume-id) (volume-slot (row-volume row 0))) (= head (rd16 (+ row 4))))) 1
        (musttail drive-busy head (+ id 1))))))
