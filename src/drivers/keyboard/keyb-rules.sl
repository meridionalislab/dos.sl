; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft, dos 4.00 kdfnow and keybi9. the file is little
; endian. no offset or size is trusted before the enclosing record fits.
(defn kb-fits ((p i64) (n i64) (limit i64)) i64
  (and (>= p 0) (>= n 0) (<= (+ p n) limit)))
(defn kb-records ((p i64) (count i64) (end i64)) i64
  (kb-fits p (* 6 count) end))
(defn kb-entry-width ((options i64)) i64 (? (& options 0xa0) 1 2))
(defn kb-character ((options i64) (scan i64) (pair i64)) i64
  (let ((ascii (& pair 255)))
    (cond ((= ascii 255) -1)
          ((& options 32) ascii)
          ((& options 128) (+ (* scan 256) ascii))
          (t pair))))
; keybtbbl saves the required end when the current shared data still
; contains the unallocated sentinel. a successful reload copies the
; transient header back, including that sentinel.
(defn kb-end-offset ((logic i64) (common i64) (page i64) (prior i64)) i64
  (let ((limit (+ 0x110c logic common page)))
    (cond ((or (> limit prior) (> limit 0x18dc)) 0)
          ((= prior 65535) limit) (t 65535))))
(defn kb-three ((n i64)) i64
  (cond ((>= n 10000) (/ n 100)) ((>= n 1000) (/ n 10)) (t n)))
(defn kb-step ((op i64)) i64
  (cond ((or (= op 2) (= op 3) (>= op 10)) 1)
        ((>= op 8) 3) (t 2)))
; count only inactive nested blocks. an else at depth one reactivates
; the current branch. a deeper else still belongs to a skipped parent.
(defn kb-branch ((op i64) (depth i64) (test i64)) i64
  (cond
    ((= op 1) (? depth depth (? test 0 1)))
    ((= op 2) (? (> depth 1) depth (- 1 depth)))
    ((= op 3) (? depth (- depth 1) 0))
    (t (? (and (= depth 0) test) 0 (+ depth 1)))))
(defn kb-flags ((bits i64) (alt i64) (e0 i64) (numeric i64) (dead i64)) i64
  (let ((bios (+ (? (& bits 2) 64 0) (? numeric 32 0) (? alt 8 0) (& bits 4)))
        (enhanced (+ (? (= alt 2) 8 0) (? e0 2 0)))
        (both (+ (? (& bits 1) 128 0) (? (& bits 4) 64 0) (? alt 32 0))))
    (+ bios (ash enhanced 24) (ash both 32) (ash dead 40))))
(defn kb-test ((opcode i64) (mask i64) (flags i64)) i64
  (? (= opcode 128) (& mask 0x1000)
    (let ((hit (& flags (ash mask (* 8 (& opcode 7))))))
      (? (& opcode 8) (= hit 0) hit))))
