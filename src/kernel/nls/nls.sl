; Copyright (c) 2026 David Lucius Severus

(include "nls-rules.sl")
(include "country.sl")

; the guest calls the case mapper with the character in al
; preserve ascii and use xlat with a cs override for the upper half
; bx is the upper table address plus two minus 128
(static nls-mapper (Str 16) "\x3c\x80\x72\x07\x53\xbb\x82\x00\x2e\xd7\x5b\xcb")
(static nls-file-chars (Str 24) "\x01\0\xff\0\0 \x02\x0e.\"/\\[]:|<>+=;,")
(static nls-format (Str 20) "\0\0$\0\0\0\0,\0.\0-\0:\0\0\x02\0")

; the tables share the command processor conversions for code page 437
(type nls-fill (-> (i64 i64 i64 (-> (i64) i64)) i64))
(fn nls-fill (p first n convert)
  (wr16 p n)
  (dotimes (i n) (wr (+ p i 2) (convert (+ first i)))) 0)

(fn nls-address ((id i64)) -> i64 (+ 0x801000 (nls-offset id)))
(fn nls-table ((id i64)) -> i64
  (let ((p (nls-address id)))
    (cond ((= id 7) (zero-bytes p 18) (when nls-loaded (copy-bytes p 0x990336 8)))
          (nls-loaded
           (wr16 p (country-width id))
           (copy-bytes (+ p 2) (+ 0x990000 (country-slot id)) (country-width id)))
          (t (case id
               ((2 4) (nls-fill p 128 128 label-upper))
               (5 (wr16 p 22) (copy-bytes (+ p 2) (addr nls-file-chars) 22))
               (6 (nls-fill p 0 256 sort-weight))))))
  (|> id nls-offset nls-far))

; the old country record starts after the country and code page words
(fn nls-country () -> i64
  (nls-table 2)
  (copy-bytes 0x801020 (addr nls-mapper) 12)
  (let ((p 0x801040))
    (? nls-loaded (copy-bytes p 0x990040 38)
      (progn (wr16 p 1) (copy-bytes (+ p 4) (addr nls-format) 18)
             (wr16 (+ p 26) 44) (zero-bytes (+ p 28) 10)))
    (wr16 (+ p 2) nls-active-page)
    (wr32 (+ p 22) (nls-far 32)) p))

; bind the destination segment once and wrap the offset for each movsb
; the record length is a single word store before the payload copy
(type nls-copy (-> ((-> (i64) i64) i64 i64 i64) i64))
(fn nls-copy (destination offset source count)
  (dotimes (i count)
    (cpu-put-byte (destination (+ offset i)) (rd (+ source i)))) 0)

(fn nls-legacy ((id i64) (dx i64)) -> i64
  (let* ((current (country-active)) (set-country (= dx 65535))
         (code (? (or id set-country) id current)))
    (cond ((= code current)
           (unless set-country
             (nls-copy data-address dx (+ (nls-country) 4) 24) (cpu-set 3 code))
           (return-ax code))
          ((not nls-resident) (return-ax -1))
          (set-country (country-reply (country-open 0x990800 code -1) 0))
          (t (match (country-query code 0 1)
               ((<-> error) (country-failure error))
               ((<+> p)
                (nls-country) (nls-copy data-address dx (+ p 4) 24)
                (cpu-set 3 code) (return-ax code)))))))

(fn nls-reply ((id i64) (n i64) (source i64)) -> i64
  (let ((destination (partial cpu-address (cpu-get 8))) (di (cpu-get 7)))
    (cpu-put-byte (destination di) id)
    (? (= id 1)
      (progn
        (cpu-write (destination (+ di 1)) 1 (- n 3))
        (nls-copy destination (+ di 3) source (- n 3)))
      (dotimes (i 4)
        (cpu-put-byte (destination (+ di 1 i)) (ash source (* -8 i)))))
    (cpu-set 1 n) (return-ax (nls-page))))

(fn nls-info ((id i64) (bx i64) (cx i64) (dx i64)) -> i64
  (let ((n (nls-count id cx)) (code (country-active)))
    (cond ((or (= n 0) (> id 7)) (return-ax -1))
          ((and (nls-current bx nls-active-page) (nls-current dx code))
           (cond ((= id 1) (nls-reply id n (nls-country)))
                 ((nls-offset id) (nls-reply id n (nls-table id)))
                 (t (return-ax -1))))
          ((not nls-resident) (return-ax -1))
          (t (match (country-query (nls-pick dx code) (nls-pick bx nls-active-page) id)
               ((<-> error) (country-failure error))
               ((<+> source) (progn (when (= id 1) (nls-country))
                                    (nls-reply id n source))))))))

(fn nls-uppercase-byte ((offset i64)) -> i64
  (let* ((p (data-address offset)) (upper (|> p rd label-upper)))
    (wr p upper) upper))

; a counted string may contain nul. a nul-terminated string must fit in one segment.
(fn nls-capitalize ((op i64) (cx i64) (dx i64)) -> i64
  (let ((n (? (= op 0x21) cx
             (do ((i 0 (+ i 1))) ((or (= i 65536) (= (|> (+ dx i) data-address rd) 0)) i)))))
    (? (= n 65536) -1
      (do ((i 0 (+ i 1)) (last 0x21 (nls-uppercase-byte (+ dx i))))
          ((= i n) (+ 0x6500 (? (= op 0x21) last 0)))))))

(fn dos-nls ((ax i64) (bx i64) (cx i64) (dx i64)) -> i64
  (declare (noinline))
  (let ((al (& ax 255)))
    (case (ash ax -8)
      (0x38 (nls-legacy (? (= al 255) bx al) dx))
      (0x63
        ; the single byte build leaves the interim console functions unchanged
        (when (= al 0)
          (nls-table 7)
          (cpu-set 11 0x100) (cpu-set 6 (+ (nls-offset 7) 2))) (return-ax ax))
      (0x66 (cond ((= al 1) (cpu-set 3 nls-active-page) (cpu-set 2 (nls-page)) (return-ax ax))
                  ((and (= al 2) nls-resident) (country-reply (country-change bx) 0x3e00))
                  (t (return-ax -1))))
      (0x65
        (case al
          (0x20 (let ((c (label-upper (& dx 255))))
                  (cpu-set 2 (| (& dx 0xff00) c)) (return-ax (+ 0x6500 c))))
          ((0x21 0x22) (return-ax (nls-capitalize al cx dx)))
          (0x23 (|> (& dx 255) fold-case nls-answer return-ax))
          (otherwise (nls-info al bx cx dx))))
      (otherwise (return-ax -1)))))

(static key-chcp (Str 8) "CHCP")
(static chcp-active (Str 24) "Active code page: ")
(static chcp-missing (Str 32) "NLSFUNC not installed\r\n")
(static chcp-outside (Str 48) "Parameter value not in allowed range - ")

(fn chcp-number ((p i64) (end i64) (number i64)) -> i64
  (? (= p end) number
    (let ((digit (- (rd p) 48)))
      (? (or (< digit 0) (> digit 9) (> (+ (* number 10) digit) 0xffffffff)) -1
        (musttail chcp-number (+ p 1) end (+ (* number 10) digit))))))

(fn chcp-digit ((c i64)) -> i64 (and (>= c 48) (<= c 57)))

; a slash between digits belongs to the parameter
(fn chcp-end ((p i64)) -> i64
  (do ((s (+ p 1) (+ s 1)))
      ((or (= (rd s) 0) (= (rd s) 44) (space-byte (rd s))
           (and (= (rd s) 47)
                (not (and (chcp-digit (rd (- s 1))) (chcp-digit (rd (+ s 1))))))) s)))

; keyword errors include every following comma
(fn chcp-keyword-end ((p i64)) -> i64
  (let ((next (skip-space p)))
    (? (= (rd next) 44) (musttail chcp-keyword-end (+ next 1)) p)))

; a comma consumes a parameter even if the value is omitted
; the diagnostic includes spaces after a comma and before the next comma
(static chcp-invalid (Str 24) "Invalid code page\r\n")
(static chcp-code (Str 16) "Code page ")
(static chcp-unprepared (Str 32) " not prepared for system\r\n")
(fn chcp-change ((page i64)) -> i64
  (? (= nls-resident 0) (filter-error 0 (addr chcp-missing) 1)
    (case (country-change page)
      (0 0)
      (1 (let ((saved redirect))
           (set redirect -1)
           (say chcp-code) (decimal page 0 0) (say chcp-unprepared)
           (set redirect saved) 1))
      (2 (filter-error 0 (addr chcp-invalid) 1))
      (otherwise (filter-error 0 (addr no-file) 1)))))

(fn chcp-parse ((start i64) (first i64) (page i64)) -> i64
  (let* ((p (skip-space start)) (c (rd p)))
    (cond ((= c 0)
            (? first (progn (say chcp-active) (decimal nls-active-page 0 0) (crlf))
              (chcp-change page)))
          ((= c 44)
            (? first (musttail chcp-parse (+ p 1) 0 0)
              (report-argument (addr file-extra) start (+ p 1) 0)))
          (t
            (let* ((end (chcp-end p)) (next (skip-space end))
                   (comma (= (rd next) 44)) (keyword (< (find-char p 61) end))
                   (last (? keyword (chcp-keyword-end end) (? comma (+ next 1) end)))
                   (number (chcp-number p end 0)))
              (cond ((= c 47) (report-argument (addr file-switch) start (? keyword last end) 0))
                    (keyword (report-argument (addr file-keyword) start last 0))
                    ((not first) (report-argument (addr file-extra) start last 0))
                    ((< number 0) (report-argument (addr file-format) start last 0))
                    ((not (chcp-range number)) (report-argument (addr chcp-outside) start last 0))
                    (t (musttail chcp-parse (? comma last next) 0 number))))))))

; internal commands leave the last program status intact
(fn chcp-command ((tail i64)) -> i64
  (chcp-parse tail 1 0)
  errorlevel)
