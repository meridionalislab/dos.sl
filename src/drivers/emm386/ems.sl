; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft emm386 for dos 4.00. the manager owns a stack of
; free page numbers and one ordered vector of pages per handle.
(include "ems-rules.sl")
(fn ems-frame-base () -> i64 (rd16 0x3810002))
(fn ems-free () -> i64 (rd16 0x3810004))
(fn ems-total () -> i64 (rd16 0x3810006))
(fn ems-handles () -> i64 (rd16 0x3810008))
(fn ems-windows () -> i64 (rd16 0x381000a))
(fn ems-segment ((slot i64)) -> i64 (rd16 (+ 0x3810100 (* slot 2))))
(fn ems-current ((slot i64)) -> i64 (rd16 (+ 0x3810200 (* slot 2))))
(fn ems-bound ((slot i64)) -> i64 (rd16 (+ 0x3810280 (* slot 2))))
(fn ems-row ((id i64)) -> i64 (+ 0x3820000 (* id 4224)))
(fn ems-vector ((row i64) (n i64)) -> i64 (+ row 32 (* n 2)))
(fn ems-top ((n i64)) -> i64 (+ 0x3811000 (* 2 (- (ems-total) n))))

(fn ems-window ((slot i64) (segment i64) (page i64)) -> i64
  (wr16 (+ 0x3810100 (* 2 slot)) segment)
  (wr16 (+ 0x3810200 (* 2 slot)) page)
  (wr16 (+ 0x3810280 (* 2 slot)) page)
  (+ slot 1))

; the first four physical numbers always belong to the selected frame.
; append the remaining upper windows in address order, then conventional ram.
(fn ems-upper ((slot i64) (mask i64) (base i64) (index i64)) -> i64
  (? (= index 10) slot
    (let* ((seg (ems-frame index))
           (skip (or (& mask (ash 1 index)) (ems-overlap base seg))))
      (musttail ems-upper (? skip slot (ems-window slot seg 65535)) mask base (+ index 1)))))

(fn ems-start ((kb i64) (base i64) (mask i64)) -> i64
  (let* ((free (/ kb 16)) (total (+ 24 free)) (first (ems-upper 4 mask base 4)))
    (wr16 0x3810002 base) (wr16 0x3810004 free) (wr16 0x3810006 total)
    (wr16 0x3810008 1) (wr16 0x381000a (+ first 24))
    (dotimes (i 4) (ems-window i (+ base (* i 1024)) 65535))
    (dotimes (i 255) (zero-bytes (ems-row i) 20))
    (wr 0x3820000 1) (wr16 0x3820002 24)
    (dotimes (i 24)
      (ems-window (+ first i) (+ 0x4000 (* i 1024)) i)
      (wr16 (ems-vector 0x3820000 i) i))
    (wr16 (+ 0x3810200 (* 2 (+ first 24))) 65535)
    (dotimes (i free) (wr16 (+ (ems-top free) (* 2 i)) (+ 24 i)))
    (zero-bytes 0x3813000 total)
    (zero-bytes 0x3815000 (* total 2))
    (zero-bytes 0x3810500 0x700) (wr 0x3810600 1)
    (wr 0x3810518 (? (smart-active) 1 0))
    (wr32 0x9e53b0 1)))

(fn ems-header ((next i64)) -> i64
  (wr32 0x805000 next) (wr16 0x805004 0xc000) (wr32 0x805006 0)
  (copy-bytes 0x80500a (addr device-ems) 8) 0x05000000)

; detach aliases while the top-level loader clears the conventional bus.
; restore the previous mapping and publish the dos device signature.
(fn ems-rebind ((restore i64)) -> i64
  (when (ems-active)
    (dotimes (i (ems-windows))
      (let* ((seg (ems-segment i)) (page (ems-bound i)))
        (unless (or (= page 65535) (= seg (+ 0x4000 (* page 1024))))
          (frame-bind seg (? restore page 65535)))))
    (when restore
      (wr32 0x8050e0 0x00cf67cd) (wr32 0x8050e4 0x00cf67cd)
      (wr32 0x80019c 0x050000e0)
      (ems-header 0xffffffff))) 0)

; guest transfer addresses wrap both the 16-bit index and the 20-bit bus.
(fn ems-source ((off i64)) -> i64 (data-address (+ (cpu-get 6) off)))
(fn ems-dest ((off i64)) -> i64 (cpu-address (cpu-get 8) (+ (cpu-get 7) off)))
(fn ems-in ((off i64)) -> i64 (cpu-read (ems-source off) 1))
(fn ems-out ((off i64) (value i64)) -> i64 (cpu-write (ems-dest off) 1 value))
(fn ems-reg ((index i64) (value i64)) -> i64 (cpu-set index value) 0)

(fn ems-valid ((id i64)) -> i64 (and (< id 255) (rd (ems-row id))))
(fn ems-find ((id i64)) -> i64
  (? (or (= id 255) (not (ems-valid id))) id (musttail ems-find (+ id 1))))
(fn ems-physical ((segment i64)) -> i64
  (block found
    (dotimes (i (ems-windows))
      (when (= segment (ems-segment i)) (return found i)))
    65535))
(fn ems-bind ((slot i64) (page i64)) -> i64
  (? (frame-bind (ems-segment slot) page)
    (progn (wr16 (+ 0x3810200 (* slot 2)) page)
           (wr16 (+ 0x3810280 (* slot 2)) page)) 0xa3))

; a released range goes to the top of the free stack in logical order.
; map registers keep referring to their physical pages after deallocation.
(fn ems-resize ((row i64) (n i64)) -> i64
  (let* ((old (rd16 (+ row 2))) (free (ems-free)) (after (+ free (- old n)))
         (error (ems-charge n old free (ems-total))))
    (? error error
      (progn
        (when (> n old) (copy-bytes (ems-vector row old) (ems-top free) (* 2 (- n old))))
        (when (< n old) (copy-bytes (ems-top after) (ems-vector row n) (* 2 (- old n))))
        (wr16 0x3810004 after) (wr16 (+ row 2) n)))))

(type ems-reserve (-> (i64) (<?> i64)))
(fn ems-reserve (n)
  (? (>= (ems-handles) 255) (<-> 0x85)
    (let* ((id (ems-find 1)) (row (ems-row id)) (error (ems-resize row n)))
      (? error (<-> error)
        (progn (wr row 1) (wr16 0x3810008 (+ (ems-handles) 1)) (<+> id))))))

; a live ramdrive page is backed by the same physical bytes as its
; mounted volume. tags are one-based indices within the two ram slots.
(fn ems-disk ((slot i64) (kb i64)) -> i64
  (let ((n (/ kb 16)))
    (match (ems-reserve n)
      ((<-> error) error)
      ((<+> id)
       (dotimes (i n)
         (let ((page (rd16 (ems-vector (ems-row id) i))))
           (wr16 (+ 0x3815000 (* 2 page)) (+ 1 (* 256 slot) i)))) 0))))

(fn ems-allocate ((n i64) (raw i64)) -> i64
  (cond ((>= (ems-handles) 255) 0x85)
        ((and (= n 0) (= raw 0)) 0x89)
        (t (match (<$> (lambda (id) (ems-reg 2 id)) (ems-reserve n))
             ((<-> error) error) ((<+> rc) rc)))))

(fn ems-release ((id i64) (row i64)) -> i64
  (cond ((= id 0) (ems-resize row 0))
        ((rd (+ row 1)) 0x86)
        (t (ems-resize row 0) (zero-bytes row 20) (wr16 0x3810008 (- (ems-handles) 1)))))

; map, save and restore use the four legacy page-frame windows. function
; 44h can also address any window advertised by the lim 4.0 table.
(fn ems-map ((row i64) (slot i64) (page i64)) -> i64
  (let ((error (ems-check-map slot (ems-windows) page (rd16 (+ row 2)))))
    (? error error (ems-bind slot (? (= page 65535) page (rd16 (ems-vector row page)))))))
(fn ems-save ((row i64)) -> i64
  (? (rd (+ row 1)) 0x8d
    (progn (copy-bytes (+ row 12) 0x3810200 8) (wr (+ row 1) 1))))
(fn ems-restore ((row i64)) -> i64
  (? (= (rd (+ row 1)) 0) 0x8e
    (progn (dotimes (i 4) (ems-bind i (rd16 (+ row 12 (* 2 i))))) (wr (+ row 1) 0))))

(fn ems-context-size () -> i64 (* 2 (+ 1 (ems-context (ems-windows)))))
(fn ems-raw ((slot i64) (page i64)) -> i64
  (let ((error (ems-check-raw slot (ems-windows) page (ems-total))))
    (? error error (ems-bind slot page))))
(fn ems-get-map () -> i64
  (auto count (ems-context (ems-windows)))
  (ems-out 0 count)
  (dotimes (i count) (ems-out (+ 2 (* 2 i)) (ems-current i))) 0)
(fn ems-apply-map ((map i64)) -> i64
  (block bad
    (dotimes (i (ems-windows))
      (when (ems-raw i (rd16 (+ map (* 2 i)))) (return bad 0xa3))) 0))
(fn ems-set-map () -> i64
  (block bad
    (unless (= (ems-in 0) (ems-context (ems-windows))) (return bad 0xa3))
    ; snapshot the map before changing any window containing the caller.
    (dotimes (i (ems-windows))
      (wr16 (+ 0x3810300 (* 2 i)) (ems-in (+ 2 (* 2 i)))))
    (ems-apply-map 0x3810300)))
(fn ems-partial ((op i64) (bx i64)) -> i64
  (block bad
    (when (> op 2) (return bad 0x8f))
    (auto count (? (= op 2) bx (ems-in 0)))
    (when (= op 0) (ems-out 0 count))
    (when (> count (ems-windows)) (return bad (? (= op 1) 0xa3 0x8b)))
    (when (= op 2) (return bad (ems-reg 0 (+ 2 (* 4 count)))))
    (dotimes (i count)
      (let ((p (+ 2 (* 4 i))))
        (? op (when (ems-raw (ems-in p) (ems-in (+ p 2))) (return bad 0xa3))
          (let ((slot (ems-physical (ems-in (+ 2 (* 2 i))))))
            (when (= slot 65535) (return bad 0x8b))
            (ems-out p slot) (ems-out (+ p 2) (ems-current slot)))))) 0))

; names are eight bytes, including any embedded zeroes.
(fn ems-same ((p i64) (i i64)) -> i64
  (cond ((= i 8) 1) ((/= (rd (+ p i)) (cpu-byte (ems-source i))) 0)
        (t (musttail ems-same p (+ i 1)))))
(type ems-lookup (-> (i64 i64) (<?> i64)))
(fn ems-lookup (id found)
  (cond ((= id 255) (? (< found 0) (<-> 0xa0) (<+> found)))
        ((and (ems-valid id) (ems-same (+ (ems-row id) 4) 0))
         (? (>= found 0) (<-> 0xa1) (musttail ems-lookup (+ id 1) id)))
        (t (musttail ems-lookup (+ id 1) found))))
(fn ems-name-out ((row i64) (off i64)) -> i64
  (dotimes (i 8) (cpu-put-byte (ems-dest (+ off i)) (rd (+ row 4 i)))) 0)
(fn ems-name-in ((row i64)) -> i64
  (dotimes (i 8) (wr (+ row 4 i) (cpu-byte (ems-source i)))) 0)
(fn ems-set-name ((id i64) (row i64)) -> i64
  (match (ems-lookup 0 -1)
    ((<-> error) (? (= error 0xa0) (ems-name-in row) error))
    ((<+> other) (? (= other id) 0 0xa1))))
(fn ems-find-name () -> i64
  (match (<$> (lambda (id) (ems-reg 2 id)) (ems-lookup 0 -1))
    ((<-> error) error) ((<+> value) value)))

(fn ems-directory ((names i64) (id i64) (offset i64)) -> i64
  (cond ((= id 255) (ems-reg (? names 0 3) (ems-handles)))
        ((not (ems-valid id)) (musttail ems-directory names (+ id 1) offset))
        (t (ems-out offset id)
           (? names (ems-name-out (ems-row id) (+ offset 2))
             (ems-out (+ offset 2) (rd16 (+ (ems-row id) 2))))
           (musttail ems-directory names (+ id 1) (+ offset (? names 10 4))))))

(fn ems-window-table ((i i64) (off i64)) -> i64
  (when (< i 60)
    (let* ((seg (* i 1024)) (slot (ems-physical seg)))
      (when (/= slot 65535) (ems-out off seg) (ems-out (+ off 2) slot))
      (musttail ems-window-table (+ i 1) (? (= slot 65535) off (+ off 4))))))
(fn ems-count () -> i64 (cpu-set 3 (ems-free)) (ems-reg 2 (ems-total)))
(fn ems-hardware () -> i64
  (ems-out 0 1024) (ems-out 2 15) (ems-out 4 (ems-context-size)) (ems-out 6 0) (ems-out 8 0))

(include "ems-branch.sl")
(fn ems-handle-call ((op i64) (al i64) (bx i64) (id i64)) -> i64
  (cond ((and (or (= op 0x50) (= op 0x53)) (> al 1)) 0x8f)
        ((not (ems-valid id)) 0x83)
        (t (let ((row (ems-row id)))
             (case op
               (0x44 (ems-map row al bx))
               (0x45 (ems-release id row))
               (0x47 (ems-save row))
               (0x48 (ems-restore row))
               (0x4c (ems-reg 3 (rd16 (+ row 2))))
               (0x50 (ems-map-list row al (cpu-get 1) (cpu-get 11) (cpu-get 6)))
               (0x51 (ems-resize row bx))
               (0x53 (? al (ems-set-name id row) (ems-name-out row 0)))
               (otherwise 0x84))))))

(include "ems-move.sl")
(include "ems-sets.sl")
; the original samples pit channel zero twice on the first os/e request.
(fn ems-counter () -> i64
  (declare (noinline))
  (progn
    (x86::out8 0x43 0)
    (let* ((lo (->i64 (x86::in8 0x40))) (hi (->i64 (x86::in8 0x40))))
      (+ lo (* 256 hi)))))

(fn ems-control ((op i64)) -> i64
  (let* ((state (rd 0x3810510)) (token (+ (cpu-get 3) (* 65536 (cpu-get 1))))
         (error (ems-control-error state op (= token (rd32 0x3810514)))))
    (? error error
      (progn
        (when (= state 0)
          (let* ((a (ems-counter)) (b (ems-counter)) (pair (* a b)))
            (wr32 0x3810514 pair) (cpu-set 3 pair) (cpu-set 1 (ash pair -16))))
        (when (= op 2) (wr32 0x3810514 0))
        (wr 0x3810510 (? (= op 2) 0 (+ op 1)))))))

(fn ems-service ((op i64) (al i64) (bx i64) (id i64)) -> i64
  (case op
    (0x40 0)
    (0x41 (ems-reg 3 (ems-frame-base)))
    (0x42 (ems-count))
    ((0x43 0x5a) (ems-allocate bx (= op 0x5a)))
    ((0x44 0x45 0x47 0x48 0x4c 0x50 0x51 0x53) (ems-handle-call op al bx id))
    (0x46 (ems-reg 0 0x40))
    (0x4b (ems-reg 3 (ems-handles)))
    (0x4d (ems-directory 0 0 0))
    (0x4e (case al (0 (ems-get-map)) (1 (ems-set-map)) (2 (ems-get-map) (ems-set-map))
            (3 (ems-reg 0 (ems-context-size))) (otherwise 0x8f)))
    (0x4f (ems-partial al bx))
    (0x52 (case al (0 (? (ems-valid id) 0 0x83)) (1 0x91) (2 (ems-reg 0 0)) (otherwise 0x8f)))
    (0x54 (case al (0 (ems-directory 1 0 0)) (1 (ems-find-name)) (2 (ems-reg 3 255)) (otherwise 0x8f)))
    ((0x55 0x56) (ems-branch (= op 0x56) al id))
    (0x57 (ems-move al))
    (0x58 (? (> al 1) 0x8f
            (progn (when (= al 0) (ems-window-table 16 0)) (ems-reg 1 (ems-windows)))))
    (0x59 (? (= (rd 0x3810510) 2) 0xa4
            (case al (0 (ems-hardware)) (1 (ems-count)) (otherwise 0x8f))))
    (0x5b (? (= (rd 0x3810510) 2) 0xa4 (ems-alternate al (& bx 255))))
    (0x5c 0)
    (0x5d (ems-control al))
    (otherwise 0x84)))
(fn ems-interrupt () -> i64
  (declare (noinline))
  (let* ((ax (cpu-get 0))
         (status (? (and (= (cpu-get 9) 0x500) (= (cpu-get 12) 0xe6)) (ems-call-return)
                   (ems-service (ash ax -8) (& ax 255) (cpu-get 3) (cpu-get 2)))))
    (cpu-set 0 (| (ash status 8) (& (cpu-get 0) 255)))))
