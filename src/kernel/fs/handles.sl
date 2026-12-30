; Copyright (c) 2026 David Lucius Severus

; separate job numbers from system slots so duplicates share a position
; the guest sees slot numbers but cannot supply a host memory address
(static pending-start i64 (declare (mutable)) 0)
(static pending-end i64 (declare (mutable)) 0)
(static system-limit i64 (declare (mutable)) 8)
(static job-limit i64 (declare (mutable)) 20)
(static job-table i64 (declare (mutable)) 0x810018)
(static stdin-file i64 (declare (mutable)) 0)
(static stdout-file i64 (declare (mutable)) 0)
(static stdout-start i64 (declare (mutable)) 0)
(static pipe-size i64 (declare (mutable)) -1)
(static device-ems (Str 12) "EMMXXXX0")
(fn ems-active () -> i64 (rd32 0x9e53b0))
(static device-smart (Str 12) "SMARTAAR")
(static device-con (Str 8) "CON")
(static device-nul (Str 8) "NUL")
(static device-aux (Str 8) "AUX")
(static device-prn (Str 8) "PRN")
(fn system-row ((s i64)) -> i64 (+ 0x920000 (* s 16)))
(fn slot ((h i64)) -> i64
  (? (< (table-index h job-limit) 0) 255
    (let ((s (rd (+ (job-shadow job-table) h))))
      (? (and (< s system-limit) (rd32 (share-cell s))) s 255))))
; <&> composes these functions. the handle selects a slot, then the
; slot selects the descriptor shared by all duplicates.
(fn handle-row ((h i64)) -> i64 ((<&> system-row slot) h))
(fn handle-entry ((h i64)) -> i64 (|> h handle-row rd32))
(fn field32 ((offset i64) (base i64)) -> i64 (rd32 (+ base offset)))
(fn handle-pos ((h i64)) -> i64 (|> h handle-row (partial field32 4)))
(fn handle-move ((h i64) (n i64)) -> i64 (wr32 (+ (handle-row h) 4) n))
(fn device ((h i64)) -> i64 (rd (+ (handle-row h) 10)))
(fn handle-bind ((h i64) (s i64)) -> i64
  (wr (+ (job-shadow job-table) h) s)
  (wr (+ job-table h) s)
  (when (/= s 255)
    (let ((p (share-cell s))) (wr32 p (share-count (rd32 p) 1))))
  h)
; the low status byte and the disk full bit are shared by all aliases
(fn handle-status ((h i64)) -> i64 (+ (handle-row h) 12))
(fn initial-status ((dev i64)) -> i64
  (case dev (1 0xd3) (2 0xc4) ((3 4 7 8) 0xc0) (otherwise 0x40)))
; keep the trusted job count and allocation independent of the public
; psp. a zero count means the segment has no registered dos table.
(fn record-jobs () -> i64
  (let ((seg (? (= job-limit 20) psp (/ (- job-table 0x800000) 16))))
    (wr32 (prefix-record psp) (+ (* seg 65536) job-limit))))
(fn recorded-table ((p i64)) -> i64
  (cpu-address (rd16 (+ p 2)) (? (= (rd16 p) 20) 24 0)))
(static resident-active i64 (declare (mutable)) 0)
; at a fresh launch, only the registered resident tables still hold
; references. count private slot numbers, including duplicates. keep
; file positions, locks and share links on the surviving system rows.
(fn retain-jobs () -> i64
  (zero-bytes 0x5f0400 1024)
  (dotimes (seg 65536)
    (let ((p (prefix-record seg)))
      (when (rd16 p)
        (? (and (>= seg 0x1000) (< seg conventional-top) (rd (+ 0x5f1000 seg)))
          (let ((src (job-shadow (recorded-table p))))
            (dotimes (h (rd16 p))
              (let* ((s (rd (+ src h))) (q (+ 0x5f0400 (* s 4))))
                (when (< s system-limit) (wr32 q (+ (rd32 q) 1))))))
          (wr32 p 0)))))
  (dotimes (s system-limit)
    (let* ((row (system-row s)) (refs (share-cell s)) (n (rd32 (+ 0x5f0400 (* s 4)))))
      (when (rd32 refs)
        (unless n (share-close row) (zero-bytes row 16))
        (wr32 refs n)))) 0)
(fn stream-slot ((s i64)) -> i64
  (cond ((>= s system-limit) 255) ((rd32 (share-cell s)) (musttail stream-slot (+ s 1))) (t s)))
(fn handle-init () -> i64
  (set pending-start 0) (set pending-end 0)
  (? resident-active (retain-jobs) (progn (zero-bytes 0x920000 5120) (share-reset)))
  (set job-limit 20)
  (set job-table (cpu-address psp 24))
  (dotimes (h 20) (handle-bind h 255))
  ; aux, con and prn occupy slots zero through two. redirected
  ; streams have separate slots. dup and inheritance only add references.
  (let ((input (or stdin-file (>= pipe-size 0))) (output (or stdout-file (>= redirect 0))))
    (dotimes (h 5)
      (let ((s (standard-slot h input output)))
        (handle-bind h (? (and resident-active (>= s 3)) (stream-slot 3) s)))
      (wr (+ (handle-row h) 10) (case h (3 3) (4 4) (otherwise 1))))
    (when output (wr (+ (handle-row 1) 10) 6)))
  (cond (stdin-file (wr32 (handle-row 0) stdin-file) (wr (+ (handle-row 0) 10) 0))
        ((>= pipe-size 0) (wr (+ (handle-row 0) 10) 5)))
  (dotimes (h 5) (wr (handle-status h) (initial-status (device h))))
  0)
; ah=26h and hand-built psps can expose an inline table without
; duplicating any dos file references. import only live slot numbers
; on the first ah=50h. a later guest pointer edit cannot redirect it.
(fn adopt-jobs ((seg i64)) -> i64
  (when (prefix-fits seg)
    (let ((base (cpu-address seg 0)))
      (when (and (= (rd16 (+ base 50)) 20)
                 (= (rd32 (+ base 52)) (+ (* seg 65536) 24)))
        (dotimes (h 20)
          (let ((s (rd (+ base 24 h))))
            (wr (+ (job-shadow base) 24 h)
                (? (and (< s system-limit) (rd32 (share-cell s))) s 255))))
        (wr32 (prefix-record seg) (+ (* seg 65536) 20))))) 0)
(fn select-psp ((seg i64)) -> i64
  (let ((p (prefix-record seg)))
    (unless (rd16 p) (adopt-jobs seg))
    (when (rd16 p)
      (set job-limit (rd16 p))
      (set job-table (recorded-table p)))
    (set psp seg)))
(fn inherit-jobs ((src i64)) -> i64
  (dotimes (h 20)
    (let ((s (rd (+ src h))))
      (handle-bind h (? (or (= s 255) (rd (+ (system-row s) 11))) 255 s))))
  (record-jobs))
; preserve the old table until the replacement allocation succeeds
; the mirror gives the guest a readable table without trusting guest pointers
(fn resize-jobs ((count i64)) -> i64
  (block done
    (auto size (job-size count))
    (when (< size 0) (return done size))
    (unless (rd16 (prefix-record psp)) (return done -8))
    (when (= size job-limit) (return done 0))
    (do ((h size (+ h 1))) ((>= h job-limit) 0)
      (unless (= (slot h) 255) (return done -4)))
    (auto saved (cpu-get 3))
    (auto seg (? (= size 20) psp (|> size paragraphs allocate-block)))
    (cpu-set 3 saved)
    (when (< seg 0) (return done seg))
    (auto off (? (= size 20) 24 0))
    (auto dest (cpu-address seg off))
    (auto used (fat-lesser job-limit size))
    (copy-bytes (job-shadow dest) (job-shadow job-table) used)
    (dotimes (i (- size used)) (wr (+ (job-shadow dest) used i) 255))
    (copy-bytes dest (job-shadow dest) size)
    (when (> job-limit 20) (arena-request 0x49 0 (/ (- job-table 0x800000) 16)))
    (wr16 (cpu-address psp 50) size)
    (wr32 (cpu-address psp 52) (+ (* seg 65536) off))
    (set job-table dest) (set job-limit size) (record-jobs) 0))
(fn free-job () -> i64
  (do ((h 0 (+ h 1))) ((or (>= h job-limit) (= (slot h) 255)) (? (= h job-limit) -4 h))))
(fn free-slot () -> i64
  (do ((s 0 (+ s 1))) ((or (= s system-limit) (= (rd32 (share-cell s)) 0))
                          (? (= s system-limit) 255 s))))
(fn handle-close ((h i64)) -> i64
  (? (= (slot h) 255) -6
    (let* ((s (slot h)) (p (share-cell s)))
      (wr32 p (share-count (rd32 p) -1))
      (when (= (rd32 p) 0) (share-close (system-row s)))
      (handle-bind h 255) 0)))
(fn handle-duplicate ((src i64) (dst i64)) -> i64
  (cond ((= (slot src) 255) -6) ((< dst 0) -4) ((>= dst job-limit) -6)
        ((= src dst) dst)
        (t (handle-close dst) (handle-bind dst (slot src)))))
(fn device-name ((path i64)) -> i64
  (cond ((word-is path device-con) 1) ((word-is path device-nul) 2)
        ((word-is path device-aux) 3) ((word-is path device-prn) 4)
        ((and (smart-active) (word-is path device-smart)) 7)
        ((and (ems-active) (word-is path device-ems)) 8) (t 0)))
(fn handle-open ((path i64) (create i64) (mode i64)) -> i64
  (let ((h (free-job)) (s (free-slot)) (dev (device-name path)))
    (cond ((or (< h 0) (= s 255)) -4)
          ((> mode 2) -12)
          ((and (not dev) create (= (fat-write path 0 0 0) 0)) -5)
          (t (let ((entry (? dev 0 (? create (fat-lookup path) (append-file path)))))
               (cond ((and (not dev) (= entry 0)) -2)
                     ((and (not dev) (or (< (fat-file entry) 0)
                                         (and mode (& (fat-attr entry) 1)))) -5)
                     (t (let ((row (system-row s)))
                          (zero-bytes row 16) (wr32 row entry) (wr (+ row 8) mode)
                          (wr (+ row 10) dev) (wr (+ row 12) (initial-status dev))
                          (handle-bind h s)))))))))
; a short read leaves the suffix of the edited line for the next request
(fn console-read ((dest i64) (n i64)) -> i64
  (when (= pending-start pending-end)
    (let ((saved redirect))
      (set redirect -1)
      (let ((length (input-line 0x930000 126)))
        (set pending-start 0) (set pending-end (+ length 2))
        (wr16 (+ 0x930000 length) 0x0a0d))
      (set redirect saved)))
  (let ((amount (stream-size pending-start n pending-end)))
    (copy-bytes dest (+ 0x930000 pending-start) amount)
    (set pending-start (+ pending-start amount)) amount))
(fn handle-read ((h i64) (dest i64) (n i64)) -> i64
  (let ((entry (handle-entry h)) (offset (handle-pos h)))
    (cond ((= (slot h) 255) -6)
          ((= (rd (+ (handle-row h) 8)) 1) -5)
          ((= n 0) 0)
          ((= (device h) 2) (wr (handle-status h) (& (rd (handle-status h)) 0xbf)) 0)
          ((= (device h) 5)
            (let ((amount (stream-size offset n pipe-size)))
              (handle-move h (+ offset amount))
              (copy-bytes dest (+ 0x1c00000 offset) amount)))
          ((= (device h) 7) -5)
          ((= (device h) 8) n)
          ((device h) (console-read dest n))
          ((share-busy (handle-row h) n 0) -5)
          (t (let ((amount (fat-read entry offset dest n)))
               (? (< amount 0) -5 (progn (handle-move h (+ offset amount)) amount)))))))
(fn handle-write ((h i64) (src i64) (n i64)) -> i64
  (let ((entry (handle-entry h)))
    (cond ((= (slot h) 255) -6) ((= (device h) 2) n)
          ((= (device h) 7) (? n -5 0))
          ((= (device h) 8) n)
          ((= (device h) 6) (dotimes (i n) (emit-char (rd (+ src i)))) n)
          ((and (device h) (/= (device h) 5)) (dotimes (i n) (console-char (rd (+ src i)))) n)
          ((= entry 0) -6)
          ((= (rd (+ (handle-row h) 8)) 0) -5)
          ((share-busy (handle-row h) n 0) -5)
          (t (let* ((offset (handle-pos h)) (amount (fat-write-open entry offset src n)))
               (? (< amount 0) -5
                 (progn (wr (handle-status h) 0)
                        (handle-move h (+ offset amount)) amount)))))))
(fn handle-seek ((h i64) (mode i64) (offset i64)) -> i64
  (let ((entry (handle-entry h)))
    (cond ((= entry 0) -6) ((> mode 2) -1)
          (t (let* ((base (case mode (0 0) (1 (handle-pos h)) (otherwise (fat-length entry))))
                    (pos (seek-position base offset)))
               (handle-move h pos) (cpu-set 2 (ash pos -16)) (& pos 65535))))))
