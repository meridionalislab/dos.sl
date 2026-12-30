; Copyright (c) 2026 David Lucius Severus

; the resident us tables describe the system and active page
(defn nls-page () i64 437)
(defn nls-current ((request i64) (active i64)) i64
  (? (= request 65535) 1 (? (= request active) 1 0)))

; a country record has a type byte and a word counting only the payload
(defn nls-count ((id i64) (space i64)) i64
  (? (< space 5) 0 (? (= id 1) (? (> space 41) 41 space) 5)))
(defn nls-answer ((upper i64)) i64
  (? (= upper 89) 1 (? (= upper 78) 0 2)))

; offsets in the resident segment include the length word of each table
(defn nls-offset ((id i64)) i64
  (? (= id 2) 0x100
    (? (= id 4) 0x182
      (? (= id 5) 0x204
        (? (= id 6) 0x234 (? (= id 7) 0x336 0))))))
(defn nls-far ((offset i64)) i64 (+ 0x01000000 offset))
(defn chcp-range ((number i64)) i64
  (? (< number 100) 0 (? (> number 999) 0 1)))

; the file and all directory offsets must fit inside the staging area.
(defn country-span ((size i64) (offset i64) (width i64)) i64
  (? (< offset 0) 0 (? (< width 0) 0 (? (<= (+ offset width) size) 1 0))))
(defn country-width ((id i64)) i64
  (cond ((= id 1) 38) ((or (= id 2) (= id 4)) 128) ((= id 5) 22) ((= id 6) 256) (t 0)))
(defn country-slot ((id i64)) i64 (? (= id 1) 64 (+ 2 (nls-offset id))))

; nlsfunc.asm find_cty restarts each 256-byte buffer at the last
; record of its predecessor from the second refill onwards. each
; repeated record consumes one search iteration. config reads all rows.
(defn country-scanned ((rows i64)) i64
  (? (< rows 36) rows (+ 1 (- rows (/ rows 18)))))

; nlsfunc distinguishes the current request from its on-disk default.
; zero is the default page only for a dos call.
(defn nls-pick ((request i64) (active i64)) i64
  (? (= request 65535) active request))
(defn nls-disk-page ((page i64)) i64 (? (= page 0) -1 page))
(defn nls-query-far () i64 (nls-far 0xd00))
(defn nls-extended-error ((error i64)) i64
  (? (= error 2) 13 (? (= error 3) 2 1)))

; a missing startup page selects the first entry for this country.
; keep 0 and 65535 distinct from an omitted page.
(defn country-key ((code i64) (page i64)) i64
  (? (= page -1) (- 0 (+ code 1)) (+ code (* page 65536))))
(defn country-match ((key i64) (pair i64)) i64
  (? (< key 0) (= (% pair 65536) (- -1 key)) (= pair key)))
(defn country-lead-size ((bytes i64)) i64
  (or (= bytes 0) (= bytes 4) (= bytes 6)))
