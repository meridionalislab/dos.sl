; Copyright (c) 2026 David Lucius Severus

; a replaced file contributes its old clusters only after the chain check
(defn asm-reserve ((size i64) (unit i64) (used i64) (free i64) (extend i64)) i64
  (? (<= (+ (/ (+ size (- unit 1)) unit) extend) (+ used free)) 1 0))
(theorem asm-empty-file () (== i64 (asm-reserve 0 512 0 0 0) 1) (refl))
(theorem asm-directory-full () (== i64 (asm-reserve 0 512 0 0 1) 0) (refl))
(theorem asm-directory-last () (== i64 (asm-reserve 512 512 0 2 1) 1) (refl))
(theorem asm-directory-over () (== i64 (asm-reserve 513 512 0 2 1) 0) (refl))
(theorem asm-keep-tail () (== i64 (asm-reserve 4096 1024 4 0 0) 1) (refl))
(theorem asm-grow-tail () (== i64 (asm-reserve 4097 1024 4 1 0) 1) (refl))
(theorem asm-disk-full () (== i64 (asm-reserve 4194304 512 0 8095 0) 0) (refl))

; each batch frame holds 256 bytes of state, the file and a terminator.
(defn asm-batch-frame ((depth i64)) i64 (+ 0x420000 (* 0x10100 depth)))
(theorem asm-final-batch () (== i64 (asm-batch-frame 7) 0x490700) (refl))
(theorem asm-batch-end () (== i64 (+ (asm-batch-frame 7) 256 65535 1) 0x4a0800) (refl))

; suspend_task saves fs and gs after the three interrupt vectors.
; the last write spans offsets 60 through 63 in each 2048-byte slot.
(defn asm-process-frame ((depth i64)) i64 (+ 0x4b0000 (* 2048 depth)))
(defn asm-saved-end ((depth i64)) i64 (+ (asm-process-frame depth) 60 4))
(theorem asm-frame-end () (== i64 (asm-saved-end 7) 0x4b3840) (refl))
(theorem asm-frame-room () (== i64 (- (asm-process-frame 8) (asm-saved-end 7)) 1984) (refl))

; the handle shadow mirrors conventional ram up to the psp records.
(defn asm-handle-table ((table i64)) i64 (- table 0xf0000))
(theorem asm-handle-origin () (== i64 (asm-handle-table 0x600000) 0x510000) (refl))
(theorem asm-handle-start () (== i64 (asm-handle-table 0x610018) 0x520018) (refl))
(theorem asm-handle-end () (== i64 (asm-handle-table 0x6a0000) 0x5b0000) (refl))

; reserve two bytes for the initial return address and check both bytes of each fixup
(defn asm-com-room ((size i64) (paragraphs i64)) i64
  (? (< size 1) 0 (? (> size 65278) 0 (? (> (+ size 258) (* paragraphs 16)) 0 1))))
(defn asm-fixup ((size i64) (segment i64) (offset i64)) i64
  (? (< (+ (* segment 16) offset 1) size) 1 0))
(theorem asm-com-last () (== i64 (asm-com-room 65278 4096) 1) (refl))
(theorem asm-com-over () (== i64 (asm-com-room 65279 4097) 0) (refl))
(theorem asm-com-stack () (== i64 (asm-com-room 65278 4095) 0) (refl))
(theorem asm-fixup-last () (== i64 (asm-fixup 480 29 14) 1) (refl))
(theorem asm-fixup-over () (== i64 (asm-fixup 480 29 15) 0) (refl))

; a pipe copies at most one complete stage into its own input area
(defn asm-pipe-end ((out i64)) i64
  (? (> out 0xc00000) 0 (+ 0x1400000 (- out 0x800000))))
(defn asm-chunk ((start i64) (end i64)) i64
  (? (> (- end start) 4096) 4096 (- end start)))
(defn asm-position ((base i64) (high i64) (low i64)) i64
  (% (+ base (* high 65536) low) 4294967296))
(theorem asm-empty-pipe () (== i64 (asm-pipe-end 0x800000) 0x1400000) (refl))
(theorem asm-full-pipe () (== i64 (asm-pipe-end 0xc00000) 0x1800000) (refl))
(theorem asm-pipe-over () (== i64 (asm-pipe-end 0xc00001) 0) (refl))
(theorem asm-full-line () (== i64 (asm-chunk 6 4103) 4096) (refl))
(theorem asm-line-tail () (== i64 (asm-chunk 4102 4103) 1) (refl))
(theorem asm-seek-high () (== i64 (asm-position 0 65535 65535) 4294967295) (refl))
(theorem asm-seek-wrap () (== i64 (asm-position 4294967295 0 1) 0) (refl))

; the wildcard list occupies two banks outside the pipe and the disk shadow
(defn asm-for-slot ((entry i64)) i64
  (+ (* entry 16) (? (< entry 65536) 0x700000 0x1b00000)))
(defn asm-jobs ((count i64)) i64
  (? (= count 65535) -1 (? (< count 20) 20 count)))
; zero maximum requests high loading and overrides the minimum
(defn asm-image-size ((span i64) (minimum i64) (extra i64) (available i64)) i64
  (let ((n (+ 16 (/ span 16) (? (< extra minimum) minimum extra))))
    (? (= extra 0) available (? (> n available) available n))))
(theorem asm-low-bank () (== i64 (+ (asm-for-slot 65535) 16) 0x800000) (refl))
(theorem asm-high-bank () (== i64 (asm-for-slot 65536) 0x1c00000) (refl))
(theorem asm-last-entry () (== i64 (+ (asm-for-slot 131071) 16) 0x1d00000) (refl))
(theorem asm-first-jobs () (== i64 (asm-jobs 1) 20) (refl))
(theorem asm-last-jobs () (== i64 (asm-jobs 65534) 65534) (refl))
(theorem asm-reserved-job () (== i64 (asm-jobs 65535) -1) (refl))
(theorem asm-small-image () (== i64 (asm-image-size 480 0 1 36864) 47) (refl))
(theorem asm-minimum-image () (== i64 (asm-image-size 480 3 1 36864) 49) (refl))
(theorem asm-high-image () (== i64 (asm-image-size 480 0 0 36864) 36864) (refl))
(theorem asm-large-image () (== i64 (asm-image-size 480 0 65535 36864) 36864) (refl))
; offset arithmetic is independent of the paragraph base
(defn asm-ip ((next i64) (delta i64)) i64 (% (+ 65536 next delta) 65536))
(theorem asm-high-branch () (== i64 (asm-ip 259 -28931) 36864) (refl))
(theorem asm-low-branch () (== i64 (asm-ip 36867 28928) 259) (refl))
(theorem asm-last-byte () (== i64 (asm-ip 0 -1) 65535) (refl))
(asm-reserve 513 512 1 1 0)
