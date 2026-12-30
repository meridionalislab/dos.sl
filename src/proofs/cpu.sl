; Copyright (c) 2026 David Lucius Severus

(include "../kernel/cpu/cpu-rules.sl")

(theorem guest-last () (== i64 (cpu-span 0x8fffff 1) 1) (refl))
(theorem guest-outside () (== i64 (cpu-span 0x900000 1) 0) (refl))
(theorem guest-below () (== i64 (cpu-span 0x7fffff 1) 0) (refl))
(theorem guest-crossing () (== i64 (cpu-span 0x8fffff 2) 0) (refl))
(theorem guest-negative () (== i64 (cpu-span 0x800000 -1) 0) (refl))
(theorem guest-oversize () (== i64 (cpu-span 0x800000 0x7fffffffffffffff) 0) (refl))

; pin the last byte before the carry and the first aliases after it
(theorem cpu-origin () (== i64 (cpu-physical 0 0) 0x800000) (refl))
(theorem cpu-psp-alias ()
  (== i64 (cpu-physical 0x1000 0x100) (cpu-physical 0x1010 0)) (refl))
(theorem cpu-last-byte () (== i64 (cpu-physical 0xffff 15) 0x8fffff) (refl))
(theorem cpu-high-wrap () (== i64 (cpu-physical 0xffff 16) 0x800000) (refl))
(theorem cpu-last-pair () (== i64 (cpu-physical 0xffff 0xffff) 0x80ffef) (refl))
(theorem cpu-word-carry () (== i64 (cpu-bus (+ (cpu-physical 0xffff 15) 1)) 0x800000) (refl))

; country data uses byte increments while the length is one word store
(theorem country-length-low () (== i64 (cpu-physical 0x2000 0xffff) 0x82ffff) (refl))
(theorem country-length-high () (== i64 (cpu-bus (+ (cpu-physical 0x2000 0xffff) 1)) 0x830000) (refl))
(theorem country-payload-wrap () (== i64 (cpu-physical 0x2000 (+ 0xfffd 3)) 0x820000) (refl))
(theorem country-pointer-wrap () (== i64 (cpu-physical 0x2000 (+ 0xffff 4)) 0x820003) (refl))

; check every memory addressing mode including the direct displacement exception
(defn cpu-addressing-row ((mode i64)) i64
  (+ (+ (+ (cpu-default-segment mode 0) (* 0x10 (cpu-default-segment mode 1)))
        (+ (* 0x100 (cpu-default-segment mode 2)) (* 0x1000 (cpu-default-segment mode 3))))
     (+ (+ (* 0x10000 (cpu-default-segment mode 4)) (* 0x100000 (cpu-default-segment mode 5)))
        (+ (* 0x1000000 (cpu-default-segment mode 6)) (* 0x10000000 (cpu-default-segment mode 7))))))
(theorem cpu-no-displacement () (== i64 (cpu-addressing-row 0) 0xbbbbaabb) (refl))
(theorem cpu-byte-displacement () (== i64 (cpu-addressing-row 1) 0xbabbaabb) (refl))
(theorem cpu-word-displacement () (== i64 (cpu-addressing-row 2) 0xbabbaabb) (refl))

; a sum of squares isolates an error at any short jump displacement
(defn cpu-square ((value i64)) i64 (* value value))
(defn cpu-displacement-error ((byte i64)) i64
  (cpu-square (- (cpu-signed byte 0) (? (< byte 128) byte (- byte 256)))))
(defn cpu-four-jumps ((base i64)) i64
  (+ (+ (cpu-displacement-error base) (cpu-displacement-error (+ base 1)))
     (+ (cpu-displacement-error (+ base 2)) (cpu-displacement-error (+ base 3)))))
(defn cpu-sixteen-jumps ((base i64)) i64
  (+ (+ (cpu-four-jumps base) (cpu-four-jumps (+ base 4)))
     (+ (cpu-four-jumps (+ base 8)) (cpu-four-jumps (+ base 12)))))
(defn cpu-jump-block ((base i64)) i64
  (+ (+ (cpu-sixteen-jumps base) (cpu-sixteen-jumps (+ base 16)))
     (+ (cpu-sixteen-jumps (+ base 32)) (cpu-sixteen-jumps (+ base 48)))))
(theorem cpu-displacements ()
  (== i64 (+ (+ (cpu-jump-block 0) (cpu-jump-block 64))
             (+ (cpu-jump-block 128) (cpu-jump-block 192))) 0) (refl))
(theorem cpu-positive-word () (== i64 (cpu-signed 32767 1) 32767) (refl))
(theorem cpu-negative-word () (== i64 (cpu-signed 32768 1) -32768) (refl))
(theorem cpu-negative-one () (== i64 (cpu-signed 65535 1) -1) (refl))

; include both endpoints and the first faults outside each quotient range
(theorem cpu-zero-divisor ((n i64) (wide i64) (signed i64))
  (== i64 (cpu-quotient n 0 wide signed) 65536) (refl))
(theorem cpu-byte-last () (== i64 (cpu-quotient 511 2 0 0) 255) (refl))
(theorem cpu-byte-overflow () (== i64 (cpu-quotient 512 2 0 0) 65536) (refl))
(theorem cpu-byte-min () (== i64 (cpu-quotient -257 2 0 1) -128) (refl))
(theorem cpu-byte-underflow () (== i64 (cpu-quotient -258 2 0 1) 65536) (refl))
(theorem cpu-byte-max () (== i64 (cpu-quotient 255 2 0 1) 127) (refl))
(theorem cpu-byte-signed-overflow () (== i64 (cpu-quotient 256 2 0 1) 65536) (refl))
(theorem cpu-word-last () (== i64 (cpu-quotient 131071 2 1 0) 65535) (refl))
(theorem cpu-word-overflow () (== i64 (cpu-quotient 131072 2 1 0) 65536) (refl))
(theorem cpu-word-min () (== i64 (cpu-quotient -65537 2 1 1) -32768) (refl))
(theorem cpu-word-underflow () (== i64 (cpu-quotient -65538 2 1 1) 65536) (refl))
(theorem cpu-word-max () (== i64 (cpu-quotient 65535 2 1 1) 32767) (refl))
(theorem cpu-word-signed-overflow () (== i64 (cpu-quotient 65536 2 1 1) 65536) (refl))
(theorem cpu-wide-negation () (== i64 (cpu-quotient -2147483648 -1 1 1) 65536) (refl))

; an exhausted repeat count dominates the comparison
(theorem cpu-repeat-empty ((kind i64) (rep i64) (zero i64))
  (== i64 (cpu-repeat-more kind 0 rep zero) 0) (refl))
(theorem cpu-repeat-copy ((rep i64) (zero i64))
  (== i64 (cpu-repeat-more 4 1 rep zero) 1) (refl))
(theorem cpu-repeat-scan () (== i64 (cpu-repeat-more 14 2 0xf2 1) 0) (refl))
(theorem cpu-repeat-compare () (== i64 (cpu-repeat-more 6 2 0xf3 1) 1) (refl))

(theorem cpu-repeat-scan-different () (== i64 (cpu-repeat-more 14 2 0xf2 0) 1) (refl))
(theorem cpu-repeat-compare-different () (== i64 (cpu-repeat-more 6 2 0xf3 0) 0) (refl))

; check byte and word transfers at both ends of a segment
(theorem cpu-move-size-forward () (== i64 (cpu-stride 0 0) 1) (refl))
(theorem cpu-move-size-reverse () (== i64 (cpu-stride 0 0x400) -1) (refl))
(theorem cpu-move-word-forward () (== i64 (cpu-stride 1 0) 2) (refl))
(theorem cpu-move-word-reverse () (== i64 (cpu-stride 1 0x400) -2) (refl))
(theorem cpu-move-wrap () (== i64 (cpu-advance 65535 (cpu-stride 1 0)) 1) (refl))
(theorem cpu-move-back () (== i64 (cpu-advance 1 (cpu-stride 1 0x400)) 65535) (refl))
(theorem cpu-counter-wrap () (== i64 (cpu-advance 0 -1) 65535) (refl))
(theorem cpu-mask-negative () (== i64 (cpu-word -65537) 65535) (refl))
(theorem cpu-register-wrap () (== i64 (cpu-physical -1 65552) 0x800000) (refl))

; the last vector occupies the final four bytes in the table
(theorem cpu-vector-zero () (== i64 (cpu-vector 0) 0x800000) (refl))
(theorem cpu-vector-dos () (== i64 (cpu-vector 0x21) 0x800084) (refl))
(theorem cpu-vector-last () (== i64 (cpu-vector 255) 0x8003fc) (refl))
(theorem cpu-vector-wrap () (== i64 (cpu-vector 256) 0x800000) (refl))

; the multiply flags and bounds trap use signed limits
(theorem cpu-imul-under () (== i64 (cpu-product-flags -32769) 0x801) (refl))
(theorem cpu-imul-low () (== i64 (cpu-product-flags -32768) 0) (refl))
(theorem cpu-imul-high () (== i64 (cpu-product-flags 32767) 0) (refl))
(theorem cpu-imul-over () (== i64 (cpu-product-flags 32768) 0x801) (refl))
(theorem cpu-bound-under () (== i64 (cpu-in-bounds -2 -1 1) 0) (refl))
(theorem cpu-bound-low () (== i64 (cpu-in-bounds -1 -1 1) 1) (refl))
(theorem cpu-bound-high () (== i64 (cpu-in-bounds 1 -1 1) 1) (refl))
(theorem cpu-bound-over () (== i64 (cpu-in-bounds 2 -1 1) 0) (refl))

; the signed bit index selects a word and a position within that word
(theorem cpu-bit-min () (== i64 (cpu-bit-word -32768) -2048) (refl))
(theorem cpu-bit-max () (== i64 (cpu-bit-word 32767) 2047) (refl))
(theorem cpu-bit-cross-word () (== i64 (cpu-bit-word -17) -2) (refl))
(theorem cpu-bit-cross-position () (== i64 (cpu-bit-position -17) 15) (refl))
(theorem cpu-bit-base-word () (== i64 (cpu-bit-word -16) -1) (refl))
(theorem cpu-bit-base-position () (== i64 (cpu-bit-position -16) 0) (refl))
(theorem cpu-bit-tail-word () (== i64 (cpu-bit-word -1) -1) (refl))
(theorem cpu-bit-tail-position () (== i64 (cpu-bit-position -1) 15) (refl))

; guest ports select a private latch or an unassigned input
(theorem cpu-port-disk ((selector i64)) (== i64 (cpu-port-cell 0x1f0 selector) 0) (refl))
(theorem cpu-port-debug ((selector i64)) (== i64 (cpu-port-cell 0xe9 selector) 0) (refl))
(theorem cpu-port-first () (== i64 (cpu-port-cell 0x3d5 0) 5) (refl))
(theorem cpu-port-last () (== i64 (cpu-port-cell 0x3d5 31) 36) (refl))
(theorem cpu-port-wrap () (== i64 (cpu-port-cell 0x3d5 32) 5) (refl))

; each bit identifies a byte with even parity
(defn cpu-four-parities ((base i64)) i64
  (+ (+ (cpu-parity base) (* 2 (cpu-parity (+ base 1))))
     (+ (* 4 (cpu-parity (+ base 2))) (* 8 (cpu-parity (+ base 3))))))
(defn cpu-parities ((base i64)) i64
  (/ (+ (+ (cpu-four-parities base) (* 16 (cpu-four-parities (+ base 4))))
        (+ (* 256 (cpu-four-parities (+ base 8))) (* 4096 (cpu-four-parities (+ base 12))))) 4))
(theorem cpu-parity-00 () (== i64 (cpu-parities 0x00) 0x9669) (refl))
(theorem cpu-parity-10 () (== i64 (cpu-parities 0x10) 0x6996) (refl))
(theorem cpu-parity-20 () (== i64 (cpu-parities 0x20) 0x6996) (refl))
(theorem cpu-parity-30 () (== i64 (cpu-parities 0x30) 0x9669) (refl))
(theorem cpu-parity-40 () (== i64 (cpu-parities 0x40) 0x6996) (refl))
(theorem cpu-parity-50 () (== i64 (cpu-parities 0x50) 0x9669) (refl))
(theorem cpu-parity-60 () (== i64 (cpu-parities 0x60) 0x9669) (refl))
(theorem cpu-parity-70 () (== i64 (cpu-parities 0x70) 0x6996) (refl))
(theorem cpu-parity-80 () (== i64 (cpu-parities 0x80) 0x6996) (refl))
(theorem cpu-parity-90 () (== i64 (cpu-parities 0x90) 0x9669) (refl))
(theorem cpu-parity-a0 () (== i64 (cpu-parities 0xa0) 0x9669) (refl))
(theorem cpu-parity-b0 () (== i64 (cpu-parities 0xb0) 0x6996) (refl))
(theorem cpu-parity-c0 () (== i64 (cpu-parities 0xc0) 0x9669) (refl))
(theorem cpu-parity-d0 () (== i64 (cpu-parities 0xd0) 0x6996) (refl))
(theorem cpu-parity-e0 () (== i64 (cpu-parities 0xe0) 0x6996) (refl))
(theorem cpu-parity-f0 () (== i64 (cpu-parities 0xf0) 0x9669) (refl))
(theorem cpu-zero-flags () (== i64 (cpu-szp 0 128) 0x44) (refl))
(theorem cpu-byte-sign () (== i64 (cpu-szp 128 128) 0x80) (refl))
(theorem cpu-word-sign () (== i64 (cpu-szp 32768 32768) 0x84) (refl))
(theorem cpu-word-parity () (== i64 (cpu-szp 256 32768) 4) (refl))

; bit n records the truth of condition n for every combination of tested flags
(defn cpu-four-conditions ((base i64) (flags i64)) i64
  (+ (+ (cpu-condition base flags) (* 2 (cpu-condition (+ base 1) flags)))
     (+ (* 4 (cpu-condition (+ base 2) flags)) (* 8 (cpu-condition (+ base 3) flags)))))
(defn cpu-conditions ((flags i64)) i64
  (+ (+ (cpu-four-conditions 0 flags) (* 16 (cpu-four-conditions 4 flags)))
     (+ (* 256 (cpu-four-conditions 8 flags)) (* 4096 (cpu-four-conditions 12 flags)))))
(theorem cpu-flags-000 () (== i64 (cpu-conditions 0x000) 0xaaaa) (refl))
(theorem cpu-flags-001 () (== i64 (cpu-conditions 0x001) 0xaa66) (refl))
(theorem cpu-flags-004 () (== i64 (cpu-conditions 0x004) 0xa6aa) (refl))
(theorem cpu-flags-005 () (== i64 (cpu-conditions 0x005) 0xa666) (refl))
(theorem cpu-flags-040 () (== i64 (cpu-conditions 0x040) 0x6a5a) (refl))
(theorem cpu-flags-041 () (== i64 (cpu-conditions 0x041) 0x6a56) (refl))
(theorem cpu-flags-044 () (== i64 (cpu-conditions 0x044) 0x665a) (refl))
(theorem cpu-flags-045 () (== i64 (cpu-conditions 0x045) 0x6656) (refl))
(theorem cpu-flags-080 () (== i64 (cpu-conditions 0x080) 0x59aa) (refl))
(theorem cpu-flags-081 () (== i64 (cpu-conditions 0x081) 0x5966) (refl))
(theorem cpu-flags-084 () (== i64 (cpu-conditions 0x084) 0x55aa) (refl))
(theorem cpu-flags-085 () (== i64 (cpu-conditions 0x085) 0x5566) (refl))
(theorem cpu-flags-0c0 () (== i64 (cpu-conditions 0x0c0) 0x595a) (refl))
(theorem cpu-flags-0c1 () (== i64 (cpu-conditions 0x0c1) 0x5956) (refl))
(theorem cpu-flags-0c4 () (== i64 (cpu-conditions 0x0c4) 0x555a) (refl))
(theorem cpu-flags-0c5 () (== i64 (cpu-conditions 0x0c5) 0x5556) (refl))
(theorem cpu-flags-800 () (== i64 (cpu-conditions 0x800) 0x5aa9) (refl))
(theorem cpu-flags-801 () (== i64 (cpu-conditions 0x801) 0x5a65) (refl))
(theorem cpu-flags-804 () (== i64 (cpu-conditions 0x804) 0x56a9) (refl))
(theorem cpu-flags-805 () (== i64 (cpu-conditions 0x805) 0x5665) (refl))
(theorem cpu-flags-840 () (== i64 (cpu-conditions 0x840) 0x5a59) (refl))
(theorem cpu-flags-841 () (== i64 (cpu-conditions 0x841) 0x5a55) (refl))
(theorem cpu-flags-844 () (== i64 (cpu-conditions 0x844) 0x5659) (refl))
(theorem cpu-flags-845 () (== i64 (cpu-conditions 0x845) 0x5655) (refl))
(theorem cpu-flags-880 () (== i64 (cpu-conditions 0x880) 0xa9a9) (refl))
(theorem cpu-flags-881 () (== i64 (cpu-conditions 0x881) 0xa965) (refl))
(theorem cpu-flags-884 () (== i64 (cpu-conditions 0x884) 0xa5a9) (refl))
(theorem cpu-flags-885 () (== i64 (cpu-conditions 0x885) 0xa565) (refl))
(theorem cpu-flags-8c0 () (== i64 (cpu-conditions 0x8c0) 0x6959) (refl))
(theorem cpu-flags-8c1 () (== i64 (cpu-conditions 0x8c1) 0x6955) (refl))
(theorem cpu-flags-8c4 () (== i64 (cpu-conditions 0x8c4) 0x6559) (refl))
(theorem cpu-flags-8c5 () (== i64 (cpu-conditions 0x8c5) 0x6555) (refl))

; exercise the checked arithmetic on a closed entry
(+ (- (cpu-physical 0xffff 57) 0x800000) (cpu-repeat-more 6 1 0xf3 1))
