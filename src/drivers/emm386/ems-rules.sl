; Copyright (c) 2026 David Lucius Severus

; dos 4.00 emm386 uses 16 kib logical pages. handle zero initially owns
; the 24 pages from 256 kib through the end of conventional memory.
(defn ems-size ((kb i64)) i64
  (? (or (< kb 16) (> kb 32768)) 256 (* 16 (/ kb 16))))
(defn ems-context ((n i64)) i64 (* 2 (/ (+ n 1) 2)))
(defn ems-frame ((index i64)) i64 (+ 0xc000 (* 1024 index)))
(defn ems-overlap ((base i64) (segment i64)) i64
  (and (>= segment base) (< segment (+ base 4096))))
(defn ems-charge ((size i64) (prior i64) (free i64) (total i64)) i64
  (cond ((> size total) 0x87) ((> (- size prior) free) 0x88) (t 0)))
(defn ems-check-map ((slot i64) (n i64) (page i64) (pages i64)) i64
  (cond ((>= slot n) 0x8b) ((= page 65535) 0) ((>= page pages) 0x8a) (t 0)))
(defn ems-check-raw ((slot i64) (n i64) (page i64) (total i64)) i64
  (? (or (>= slot n) (and (/= page 65535) (>= page total))) 0xa3 0))

; function 57h uses a byte offset and either a paragraph or a logical page.
(defn ems-origin ((kind i64) (part i64) (offset i64)) i64
  (+ (* part (? kind 16384 16)) offset))
(defn ems-conventional ((end i64) (base i64)) i64
  (cond ((>= end 0x100000) 0xa2)
        ((and (< end 0xe0000) (> end (* base 16))) 0x94)
        (t 0)))
(defn ems-expanded ((pages i64) (page i64) (offset i64) (bytes i64)) i64
  (cond ((< pages 0) 0x83) ((<= pages page) 0x8a)
        ((>= offset 16384) 0x95)
        ((> (+ offset bytes) (* 16384 (- pages page))) 0x93)
        (t 0)))
(defn ems-intersects ((from i64) (to i64) (n i64)) i64
  (and (< from (+ to n)) (< to (+ from n))))
(defn ems-span ((pos i64) (mode i64)) i64
  (let ((offset (% pos 16384)))
    (? (< mode 0) (+ offset 1) (- 16384 offset))))
(defn ems-chunk ((from i64) (to i64) (n i64) (mode i64)) i64
  (let* ((a (ems-span from mode)) (b (ems-span to mode))
         (span (? (< a b) a b)))
    (? (< n span) n span)))

; set zero is permanently allocated. deallocating it is a no-op,
; while deallocating the active nonzero set is an error.
(defn ems-set-status ((id i64) (present i64) (current i64) (release i64)) i64
  (cond ((= id 0) 0) ((>= id 16) 0x9d) ((= present 0) 0x9d)
        ((and release (= current id)) 0x9d) (t 0)))

; the old map follows a far return address, three saved words, the
; frame context, a count byte and the original interrupt frame.
(defn ems-call-bytes ((context i64) (old i64)) i64
  (+ 17 context (* old 4)))
(defn ems-call-limit ((n i64) (new-count i64) (old-count i64)) i64
  (? (or (>= new-count n) (>= old-count n)) 0x8b 0))
(defn ems-control-error ((state i64) (op i64) (same i64)) i64
  (cond ((> op 2) 0x8f)
        ((? (= state 0) (= op 2) (= same 0)) 0xa4)
        (t 0)))
