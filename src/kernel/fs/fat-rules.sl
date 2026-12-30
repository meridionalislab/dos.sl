; Copyright (c) 2026 David Lucius Severus

(defn fat-base () i64 0x1000000)
(defn fat-capacity () i64 0x400000)
(defn fat-ceil ((bytes i64) (unit i64)) i64 (/ (+ bytes (- unit 1)) unit))
(defn fat-bits ((clusters i64)) i64 (? (< clusters 4085) 12 16))
(defn fat-offset ((bits i64) (cluster i64)) i64
  (? (= bits 12) (+ cluster (/ cluster 2)) (* 2 cluster)))

; even and odd entries share the middle byte
(defn fat-unpack ((bits i64) (cluster i64) (word i64)) i64
  (? (= bits 16) word (? (= (% cluster 2) 0) (% word 4096) (/ word 16))))
(defn fat-pack ((bits i64) (cluster i64) (word i64) (entry i64)) i64
  ; Keep the encoded width even for a wider end marker. In FAT12
  ; the other entry owns the adjacent nibble of the shared byte.
  (? (= bits 16) (& entry 65535)
    (let ((value (& entry 4095)))
      (? (= (% cluster 2) 0)
        (+ (* (/ word 4096) 4096) value)
        (+ (% word 16) (* value 16))))))

; dos also accepts the media marker as a fat12 end marker
(defn fat-end ((bits i64) (value i64)) i64
  (? (= bits 16) (? (>= value 65528) 1 0)
    (? (= value 4080) 1 (? (>= value 4088) 1 0))))
(defn fat-lesser ((a i64) (b i64)) i64 (? (< a b) a b))

; carry a search key as a directory number and a view into the original path
; each length fits in its field and the path offset is at most 127
(defn fat-key ((dir i64) (offset i64) (base i64) (ext i64)) i64
  (+ (* dir 8192) (+ (* offset 64) (+ (* base 4) ext))))
(defn fat-dir ((key i64)) i64 (/ key 8192))
(defn fat-start ((key i64)) i64 (% (/ key 64) 128))
(defn fat-stem ((key i64)) i64 (% (/ key 4) 16))
(defn fat-suffix ((key i64)) i64 (% key 4))

(defn fat-portion ((unit i64) (offset i64) (count i64)) i64
  (fat-lesser count (- unit offset)))

; a file control block names records inside an extent of 128 records
(defn fcb-width ((size i64)) i64 (? (<= size 0) 128 size))
(defn fcb-random-bytes ((size i64)) i64 (? (< size 64) 4 3))
(defn fcb-record ((extent i64) (next i64)) i64 (+ (* 128 (% extent 65536)) (% next 128)))
(defn fcb-extent ((record i64)) i64 (% (/ record 128) 65536))
(defn fcb-next ((record i64)) i64 (% record 128))

; dos computes the byte position with two word products and one carry
(defn fcb-byte-offset ((record i64) (size i64)) i64
  (% (* (% record 4294967296) (% size 65536)) 4294967296))

; the byte count and the transfer offset each occupy one word
(defn fcb-room ((offset i64)) i64
  (? (<= offset 0) 65535 (? (>= offset 65536) 0 (- 65536 offset))))
(defn fcb-count ((offset i64) (size i64) (count i64)) i64
  (fat-lesser count (/ (fcb-room offset) (fcb-width size))))
(defn fcb-boundary ((offset i64) (size i64) (count i64)) i64
  (? (>= (+ (% offset 65536) (* (% size 65536) (% count 65536))) 65536) 2 0))

; a partial input record counts once after padding
; a short transfer of complete records reports end of file
(defn fcb-status ((bytes i64) (size i64) (expected i64) (boundary i64)) i64
  (? (<= size 0) 1
    (? (= (% bytes size) 0)
      (? (= bytes expected) boundary 1) 3)))
