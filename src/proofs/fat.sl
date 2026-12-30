; Copyright (c) 2026 David Lucius Severus

(include "../kernel/fs/fat-rules.sl")

; pin the last fat12 volume and the first fat16 volume
(theorem fat-last-small () (== i64 (fat-bits 4084) 12) (refl))
(theorem fat-first-large () (== i64 (fat-bits 4085) 16) (refl))
(theorem fat-cross-sector () (== i64 (fat-offset 12 341) 511) (refl))
(theorem fat-last-floppy-entry () (== i64 (fat-offset 12 2848) 4272) (refl))
(theorem fat-zero-size () (== i64 (fat-ceil 0 512) 0) (refl))
(theorem fat-full-sector () (== i64 (fat-ceil 512 512) 1) (refl))
(theorem fat-new-sector () (== i64 (fat-ceil 513 512) 2) (refl))
(theorem fat-partial-read () (== i64 (fat-portion 512 511 2000) 1) (refl))
(theorem fat-short-read () (== i64 (fat-portion 512 0 17) 17) (refl))
(theorem fat-media-end () (== i64 (fat-end 12 4080) 1) (refl))
(theorem fat-bad-small () (== i64 (fat-end 12 4087) 0) (refl))
(theorem fat-bad-large () (== i64 (fat-end 16 65527) 0) (refl))
(theorem fat-first-end-small () (== i64 (fat-end 12 4088) 1) (refl))
(theorem fat-first-end-large () (== i64 (fat-end 16 65528) 1) (refl))
(theorem fat-last-end-small () (== i64 (fat-end 12 4095) 1) (refl))
(theorem fat-last-end-large () (== i64 (fat-end 16 65535) 1) (refl))
(theorem fat-large-word ((n i64) (old i64) (v i64))
  (== i64 (fat-unpack 16 n (fat-pack 16 n old v)) (& v 65535)) (refl))
(theorem fat-large-wrap () (== i64 (fat-pack 16 341 0x1234 65536) 0) (refl))

; check the actual disk bytes as well as the round trip. swapping odd and
; even in both pack and unpack would still return the original value.
(theorem fat-even-word () (== i64 (fat-pack 12 340 0xabcd 0x123) 0xa123) (refl))
(theorem fat-odd-word () (== i64 (fat-pack 12 341 0xabcd 0x123) 0x123d) (refl))
(theorem fat-read-even () (== i64 (fat-unpack 12 340 0xabcd) 0xbcd) (refl))
(theorem fat-read-odd () (== i64 (fat-unpack 12 341 0xabcd) 0xabc) (refl))
(theorem fat-wide-even () (== i64 (fat-pack 12 340 0xa000 65535) 0xafff) (refl))
(theorem fat-wide-odd () (== i64 (fat-pack 12 341 0x000b 65535) 0xfffb) (refl))

; check both nibbles of the shared byte for all 16 neighbour values.
(defn fat-preserved ((n i64) (old i64) (v i64)) i64
  (? (= n 340) (/ (fat-pack 12 n old v) 4096) (% (fat-pack 12 n old v) 16)))

(defn fat-equal ((x i64) (y i64)) i64 (? (= x y) 1 0))

(defn fat-pair ((old i64) (value i64)) i64
  (+ (+ (fat-equal (fat-unpack 12 340 (fat-pack 12 340 old value)) value)
        (fat-equal (fat-unpack 12 341 (fat-pack 12 341 old value)) value))
     (+ (fat-equal (fat-preserved 340 old value) (/ old 4096))
        (fat-equal (fat-preserved 341 old value) (% old 16)))))

(defn fat-neighbour ((n i64)) i64
  (+ (fat-pair (+ (* n 4096) (- 15 n)) 0) (+ (fat-pair (+ (* n 4096) (- 15 n)) 4095) (fat-pair (+ (* n 4096) (- 15 n)) 1440))))

(defn fat-four-nibbles ((n i64)) i64
  (+ (+ (fat-neighbour n) (fat-neighbour (+ n 1)))
     (+ (fat-neighbour (+ n 2)) (fat-neighbour (+ n 3)))))

(theorem fat-adjacent-entries ()
  (== i64 (+ (+ (fat-four-nibbles 0) (fat-four-nibbles 4))
             (+ (fat-four-nibbles 8) (fat-four-nibbles 12))) 192) (refl))

; the largest supported directory and path offset leave both widths intact
(defn fat-key-fields ((base i64) (ext i64)) i64
  (+ (+ (fat-equal (fat-dir (fat-key 8191 127 base ext)) 8191)
        (fat-equal (fat-start (fat-key 8191 127 base ext)) 127))
     (+ (fat-equal (fat-stem (fat-key 8191 127 base ext)) base)
        (fat-equal (fat-suffix (fat-key 8191 127 base ext)) ext))))

(defn fat-widths ((base i64)) i64
  (+ (+ (fat-key-fields base 0) (fat-key-fields base 1))
     (+ (fat-key-fields base 2) (fat-key-fields base 3))))

(theorem fat-short-names ()
  (== i64 (+ (+ (+ (fat-widths 1) (fat-widths 2)) (+ (fat-widths 3) (fat-widths 4)))
             (+ (+ (fat-widths 5) (fat-widths 6)) (+ (fat-widths 7) (fat-widths 8)))) 128) (refl))

; exercise the current extent and both random record widths
(theorem fcb-default-width () (== i64 (fcb-width 0) 128) (refl))
(theorem fcb-short-record () (== i64 (fcb-random-bytes 63) 4) (refl))
(theorem fcb-long-record () (== i64 (fcb-random-bytes 64) 3) (refl))
(theorem fcb-last-in-extent () (== i64 (fcb-record 0 127) 127) (refl))
(theorem fcb-first-in-extent () (== i64 (fcb-record 1 0) 128) (refl))
(theorem fcb-high-bit-ignored () (== i64 (fcb-record 1 255) 255) (refl))
(theorem fcb-extent-max () (== i64 (fcb-record 65535 127) 8388607) (refl))
(theorem fcb-position-roundtrip ()
  (== i64 (fcb-record (fcb-extent 8388607) (fcb-next 8388607)) 8388607) (refl))
(theorem fcb-extent-wrap () (== i64 (fcb-extent 8388608) 0) (refl))

(theorem fcb-byte-cross () (== i64 (fcb-byte-offset 513 128) 65664) (refl))
(theorem fcb-byte-wrap () (== i64 (fcb-byte-offset 0x8000001 32) 32) (refl))

; bound a block transfer by the segment and the word sized byte count
(theorem fcb-word-count () (== i64 (fcb-count 0 2 65535) 32767) (refl))
(theorem fcb-last-whole () (== i64 (fcb-count 65408 128 2) 1) (refl))
(theorem fcb-no-room () (== i64 (fcb-count 65409 128 2) 0) (refl))
(theorem fcb-zero-width () (== i64 (fcb-count 65408 0 65535) 1) (refl))
(theorem fcb-no-request ()
  (== i64 (fcb-boundary 128 1 0) 0) (refl))
(theorem fcb-exact-end () (== i64 (fcb-boundary 65408 128 1) 2) (refl))
(theorem fcb-complete ((boundary i64))
  (== i64 (fcb-status 384 128 384 boundary) boundary) (refl))
(theorem fcb-transfer-clipped () (== i64 (fcb-status 128 128 128 2) 2) (refl))
(theorem fcb-transfer-eof () (== i64 (fcb-status 256 128 384 2) 1) (refl))
(theorem fcb-transfer-partial ((expected i64) (boundary i64))
  (== i64 (fcb-status 257 128 expected boundary) 3) (refl))
(theorem fcb-padded-count () (== i64 (fat-ceil 257 (fcb-width 0)) 3) (refl))

(fat-unpack 12 341 (fat-pack 12 341 0x000f 42))
