; Copyright (c) 2026 David Lucius Severus

; dos file control blocks use a drive byte and two space padded name fields
; the optional seven byte prefix supplies attributes for extended calls

(fn fcb-error ((code i64)) -> i64 (record-error code 2) 255)

(fn fcb-span ((p i64) (offset i64) (count i64)) -> i64
  (and (<= (+ offset count) 65536) (guest-span p count)))

(fn fcb-dta () -> i64 (cpu-address (ash dta -16) dta))

; parse one optional separator after the leading blanks
(fn fcb-separator ((ch i64)) -> i64
  (case ch ((43 44 58 59 60 61 62 124) 1) (otherwise 0)))

(fn fcb-stop ((ch i64)) -> i64
  (or (<= ch 32) (= ch 34) (= ch 46) (fat-separator ch)
      (= ch 91) (= ch 93) (fcb-separator ch)))

(fn fcb-blanks ((p i64) (limit i64)) -> i64
  (do ((i p (+ i 1))) ((or (>= i limit) (not (space-byte (rd i)))) i)))

; BUG: the original getword scans past a full field without checking
; the segment boundary. stop at limit even if no delimiter follows.
(fn fcb-word-end ((p i64) (limit i64)) -> i64
  (do ((i p (+ i 1))) ((or (>= i limit) ((>> rd fcb-stop) i)) i)))

; store only the bytes that fit the field
(fn fcb-fill ((dest i64) (width i64) (src i64) (length i64)) -> i64
  (block done
    (do ((i 0 (+ i 1)) (wild 0 (? (= (rd (+ dest i)) 63) 1 wild)))
        ((= i width) wild)
      (auto ch (? (< i length) ((>> rd fold-case) (+ src i)) 32))
      (when (= ch 42)
        (dotimes (j (- width i)) (wr (+ dest i j) 63))
        (return done 1))
      (wr (+ dest i) ch))))

; return the number of source bytes consumed above the status byte
(fn fcb-parse-name ((src i64) (limit i64) (dest i64) (flags i64)) -> i64
  (declare (noinline))
  (block done
    (auto first (fcb-blanks src limit))
    (when (>= first limit) (return done 255))
    (auto start (? (and (& flags 1) (fcb-separator (rd first)))
                    (fcb-blanks (+ first 1) limit) first))
    (when (>= start limit) (return done 255))
    (auto drive (and (< (+ start 1) limit) (not (fcb-stop (rd start))) (= (rd (+ start 1)) 58)))
    (auto letter (? drive (& (- ((>> rd fold-case) start) 64) 255) 0))
    (auto base (? drive (+ start 2) start))
    (auto dot (fcb-word-end base limit))
    (when (>= dot limit) (return done 255))
    (auto ext (? (= (rd dot) 46) (+ dot 1) dot))
    (auto end (? (= ext dot) dot (fcb-word-end ext limit)))
    (when (>= end limit) (return done 255))
    (when (or drive (= (& flags 2) 0)) (wr dest letter))
    (auto name-wild
      (? (and (= base dot) (& flags 4)) 0
        (fcb-fill (+ dest 1) 8 base (- dot base))))
    (auto ext-wild
      (? (and (= ext dot) (& flags 8)) 0
        (fcb-fill (+ dest 9) 3 ext (- end ext))))
    (wr32 (+ dest 12) 0)
    (+ (* 256 (- end src)) (? (and drive (or (< letter 1) (and (> letter 2) (not (drive-present letter))))) 255 (| name-wild ext-wild)))))

(fn fcb-parse ((flags i64)) -> i64
  (auto si (cpu-get 6))
  (auto di (cpu-get 7))
  (auto src (data-address si))
  (auto dest (cpu-address (cpu-get 8) di))
  (? (not (fcb-span dest di 16)) (fcb-error 9)
    (let* ((limit (fat-lesser 0x900000 (+ src (- 65536 si))))
           (result (fcb-parse-name src limit dest flags)))
      (cpu-set 6 (+ si (/ result 256)))
      (& result 255))))

; question marks match individual bytes including padding
; the first deleted marker is escaped when it occurs in a live name
(fn fcb-letter ((name i64) (i i64)) -> i64
  (auto c ((>> rd fold-case) (+ name i)))
  (? (and (= i 0) (= c 229)) 5 c))

(fn fcb-name-ok ((name i64) (wild i64)) -> i64
  (block done
    (when (= (rd name) 32) (return done 0))
    (dotimes (i 11)
      (auto c (rd (+ name i)))
      (when (or (and (/= c 32) (fcb-stop c))
                (and (= wild 0) (or (= c 42) (= c 63))))
        (return done 0)))
    1))

(fn fcb-match ((name i64) (entry i64)) -> i64
  (block done
    (do ((i 0 (+ i 1)) (star 0 (and (/= i 7) (or star (= (rd (+ name i)) 42)))))
        ((= i 11) 1)
      (auto c (fcb-letter name i))
      (unless (or star (= c 42) (= c 63) (= c (fcb-letter entry i))) (return done 0)))))

(fn fcb-visible ((entry i64) (attr i64)) -> i64
  (auto found (fat-attr entry))
  (and (/= (rd entry) 229) (/= (& found 15) 15)
       (? (= (& attr 30) 8) (= (& found 8) 8)
         (and (= (& found 8) 0) (= (& found 22 (! attr)) 0)))))

; the continuation identifies a physical directory slot without a host pointer
(fn fcb-directory ((dir i64)) -> i64
  (and fat-kind (or (= dir 0)
                    (and (> (fat-chain dir) 0) (> (fat-ascend dir 0 0) 0)))))

(fn fcb-find ((name i64) (attr i64) (dir i64) (start i64) (state i64)) -> i64
  (declare (noinline))
  (block done
    (do ((entry (fat-begin dir) (fat-step entry)) (i 0 (+ i 1)))
        ((or (= entry 0) (= (rd entry) 0) (>= i 65535)) 0)
      (when (and (>= i start) (fcb-visible entry attr) (fcb-match name entry))
        (when state
          (wr (+ state 12) attr)
          (wr16 (+ state 13) i)
          (wr16 (+ state 15) dir)
          (wr32 (+ state 17) 0)
          (wr (+ state 21) 1))
        (return done entry)))))

; fcbs carry a padded pattern, not a path string. search each appended
; directory with the original pattern, preserving its directory for resume.
(fn fcb-in-list ((p i64) (limit i64) (name i64) (attr i64) (state i64)) -> i64
  (? (or (>= p limit) (= (rd p) 0)) 0
    (let* ((end (append-end p limit 59)) (n (- end p))
           (dir (? n (progn (copy-bytes 0x932000 p n) (wr (+ 0x932000 n) 0)
                             (fat-resolve 0x932000 1)) -1))
           (entry (? (< dir 0) 0 (fcb-find name attr dir 0 state))))
      (cond (entry (| (ash dir 32) entry))
            ((or (= end limit) (= (rd end) 0)) 0)
            (t (musttail fcb-in-list (+ end 1) limit name attr state))))))
(fn fcb-lookup ((name i64) (attr i64) (state i64)) -> i64
  (let* ((dir (drive-current (rd (- name 1)))) (local (fcb-find name attr dir 0 state)))
    (cond (local (| (ash dir 32) local))
          ((or (< append-state 0) (= (& attr 30) 8)
               (not (append-allow append-state 0 0 state))) 0)
          (t (let ((p (append-list)))
               (? (or (= p 0) (= (rd p) 59) (= (rd p) 32)) 0
                 (fcb-in-list p (+ p 127) name attr state)))))))

(fn fcb-search ((p i64) (prefix i64) (attr i64) (first i64)) -> i64
  (block done
    (auto dest (fcb-dta))
    (unless (fcb-span dest (& dta 65535) (+ prefix 33)) (return done (fcb-error 9)))
    (auto mask (? first attr (rd (+ p 12))))
    (auto dir (? first (? (= (& mask 30) 8) 0 (drive-current (rd p))) (rd16 (+ p 15))))
    (auto start (? first 0 (+ 1 (rd16 (+ p 13)))))
    (unless (and (fcb-directory dir) (fcb-name-ok (+ p 1) 1)
                 (or first (= (rd (+ p 21)) 1)))
      (return done (fcb-error 18)))
    (auto entry (? (and first (/= (& mask 30) 8))
                    (& (fcb-lookup (+ p 1) mask p) 0xffffffff)
                    (fcb-find (+ p 1) mask dir start p)))
    (unless entry (return done (fcb-error 18)))
    (when prefix
      (wr dest 255)
      (zero-bytes (+ dest 1) 5)
      (wr (+ dest 6) attr))
    (auto q (+ dest prefix))
    (wr q (? (rd p) (rd p) (+ default-drive 1)))
    (copy-bytes (+ q 1) entry 32)
    (when (= (rd entry) 5) (wr (+ q 1) 229))
    0))

; regenerate an open file from its checked directory and slot
; copied control blocks keep working after the current directory changes
(fn fcb-save ((p i64) (entry i64) (dir i64)) -> i64
  (auto sector sector-bytes)
  (auto relative (- entry (fat-origin)))
  (wr32 (+ p 16) (fat-length entry))
  (wr16 (+ p 20) (rd16 (+ entry 24)))
  (wr16 (+ p 22) (rd16 (+ entry 22)))
  (wr16 (+ p 24) dir)
  (wr (+ p 26) (? (& (fat-attr entry) 1) 64 66))
  (wr16 (+ p 27) (fat-head entry))
  (wr16 (+ p 29) (/ relative sector))
  (wr (+ p 31) (/ (% relative sector) 32))
  0)

(fn fcb-restore ((p i64)) -> i64
  (declare (noinline))
  (block done
    (auto dir (rd16 (+ p 24)))
    (unless (and (= (& (rd (+ p 26)) 253) 64) (fcb-directory dir))
      (return done 0))
    (auto sector sector-bytes)
    (auto slot (* 32 (rd (+ p 31))))
    (when (>= slot sector) (return done 0))
    (auto target (+ (fat-origin) (* sector (rd16 (+ p 29))) slot))
    (do ((entry (fat-begin dir) (fat-step entry)))
        ((or (= entry 0) (= (rd entry) 0)) 0)
      (when (= entry target)
        (return done
          (? (and (/= (rd entry) 229) (= (fat-head entry) (rd16 (+ p 27)))
                   (fcb-match (+ p 1) entry))
            entry 0))))))

; a label lives in the root and has no data chain
(static fcb-empty-label (Str 12) "NO LABEL   ")
(fn fcb-label ((entry i64)) -> i64
  (auto boot (fat-origin))
  (when (= (rd (+ boot 38)) 41)
    (copy-bytes (+ boot 43) (? entry entry (addr fcb-empty-label)) 11))
  0)

(fn fcb-store-name ((entry i64) (name i64)) -> i64
  (do ((i 0 (+ i 1)) (star 0 (and (/= i 7) (or star (= (rd (+ name i)) 42)))))
      ((= i 11) entry)
    (auto ch (fcb-letter name i))
    (unless (or star (= ch 42) (= ch 63)) (wr (+ entry i) ch))))

(fn fcb-create ((name i64) (attr i64)) -> i64
  (declare (noinline))
  (block done
    (when (& attr 0xd0) (return done 0))
    (auto label (& attr 8))
    (auto dir (? label 0 (drive-current (rd (- name 1)))))
    (when label
      (do ((slot fat-root (+ slot 32)))
          ((or (>= slot fat-root-end) (= (rd slot) 0)) 0)
        (when (fcb-visible slot 8) (return done 0))))
    (auto old (? label 0 (fcb-find name 22 dir 0 0)))
    (when old
      (when (or (< (fat-file old) 0) (& (fat-attr old) 1) (not (fcb-visible old attr)))
        (return done 0))
      (fat-release (fat-head old)))
    (auto entry (? old old (fat-slot dir 0)))
    (unless entry (return done 0))
    (zero-bytes entry 32)
    (fcb-store-name entry name)
    (? label
      (progn
        (wr (+ entry 11) 8)
        (wr16 (+ entry 22) fat-time)
        (wr16 (+ entry 24) fat-date)
        (fcb-label entry))
      (progn
        (wr (+ entry 11) (& attr 39))
        (fat-stamp entry 0 0)))
    entry))

(fn fcb-open ((p i64) (attr i64) (create i64)) -> i64
  (block done
    (auto name (+ p 1))
    (unless (fcb-name-ok name (not create)) (return done (fcb-error 3)))
    (auto found (? create (| (ash (drive-current (rd p)) 32) (fcb-create name attr))
                    (fcb-lookup name attr 0)))
    (auto entry (& found 0xffffffff))
    (unless entry (return done (fcb-error (? create 5 2))))
    (unless (or (and create (& attr 8)) (>= (fat-file entry) 0))
      (return done (fcb-error 5)))
    (when (= (rd p) 0) (wr p (+ default-drive 1)))
    (wr16 (+ p 12) 0)
    (wr16 (+ p 14) 128)
    (fcb-save p entry (? (& attr 8) 0 (ash found -32)))))

(fn fcb-close ((p i64)) -> i64
  (block done
    (auto entry (fcb-restore p))
    ; applications can close a control block more than once
    (unless entry (return done 0))
    (when (= (fat-attr entry) 8) (return done 0))
    (when (< (fat-file entry) 0) (return done (fcb-error 5)))
    (auto bytes (rd32 (+ p 16)))
    (unless (= bytes (fat-length entry))
      (when (< (fat-update entry bytes 0 0) 0) (return done (fcb-error 5)))
      (wr16 (+ p 27) (fat-head entry)))
    (unless (& (fat-attr entry) 1)
      (wr16 (+ entry 22) (rd16 (+ p 22)))
      (wr16 (+ entry 24) (rd16 (+ p 20))))
    (wr (+ p 26) 0)
    0))

; check the concrete destination after substituting every wildcard
(static fcb-target (Array u8 11) (declare (mutable)))
(static fcb-spelling (Array u8 13) (declare (mutable)))
(fn fcb-reserved ((name i64)) -> i64
  (fat-name name (addr fcb-spelling))
  (dir-device (addr fcb-spelling)))
(fn fcb-rename-one ((entry i64) (name i64) (dir i64) (label i64)) -> i64
  (auto scratch (addr fcb-target))
  (copy-bytes scratch entry 11)
  (fcb-store-name scratch name)
  (? (or (not (fcb-name-ok scratch 0)) (and (not label) (fcb-reserved scratch))
          (fcb-find scratch (? label 8 22) dir 0 0)) 0
    (progn
      (copy-bytes entry scratch 11)
      (when label (fcb-label entry))
      1)))

(fn fcb-change ((entry i64) (name i64) (attr i64) (rename i64) (dir i64)) -> i64
  (let ((label (= (& attr 30) 8)))
    (cond ((or (not (fcb-visible entry attr)) (not (fcb-match name entry))) 0)
          ((and (not label) (< (fat-file entry) 0)) -1)
          (rename (? (fcb-rename-one entry (+ name 16) dir label) 1 -1))
          ((and (& (fat-attr entry) 1) (= (& attr 1) 0)) 0)
          (t (? label (fcb-label 0) (fat-release (fat-head entry)))
             (wr entry 229) 1))))

; keep the active directory separate from the fcb. a shell command
; can name a different parent without changing the caller's directory.
; earlier successful renames survive a later duplicate in scan order.
(type fcb-alter-in (-> (i64 i64 i64 i64) (<?> i64)))
(fn fcb-alter-in (name attr rename dir)
  (declare (noinline))
  (? (or (not (fcb-name-ok name 1)) (and rename (not (fcb-name-ok (+ name 16) 1)))) (<-> 3)
    (block done
      (do ((entry (fat-begin dir) (fat-step entry))
           (changed 0 (let ((n (fcb-change entry name attr rename dir)))
                        (? (< n 0) (return done (<-> 5)) (+ changed n)))))
          ((or (= entry 0) (= (rd entry) 0)) (? changed (<+> changed) (<-> 2)))))))

(fn fcb-alter ((p i64) (attr i64) (rename i64)) -> i64
  (let ((dir (? (= (& attr 30) 8) 0 (drive-current (rd p)))))
    (? (not (fat-consistent)) (fcb-error 5)
      (match (fcb-alter-in (+ p 1) attr rename dir)
        ((<-> code) (fcb-error code)) ((<+> n) 0)))))

(fn fcb-position ((p i64)) -> i64
  (fcb-record (rd16 (+ p 12)) (rd (+ p 32))))

(fn fcb-position-set ((p i64) (index i64)) -> i64
  (wr16 (+ p 12) (fcb-extent index))
  (wr (+ p 32) (fcb-next index)))

(fn fcb-random ((p i64) (size i64)) -> i64
  (? (= (fcb-random-bytes size) 4) (rd32 (+ p 33))
    (+ (rd16 (+ p 33)) (* 65536 (rd (+ p 35))))))

(fn fcb-random-set ((p i64) (size i64) (index i64)) -> i64
  (wr16 (+ p 33) index)
  (wr (+ p 35) (ash index -16))
  (when (= (fcb-random-bytes size) 4) (wr (+ p 36) (ash index -24)))
  0)

(fn fcb-size ((p i64) (attr i64)) -> i64
  (block done
    (unless (fcb-name-ok (+ p 1) 1) (return done (fcb-error 3)))
    (auto entry (& (fcb-lookup (+ p 1) attr 0) 0xffffffff))
    (when (< (fat-file entry) 0) (return done (fcb-error 2)))
    (auto width (fcb-width (rd16 (+ p 14))))
    (auto records (fat-ceil (fat-length entry) width))
    ; dos leaves the fourth byte untouched when the count fits in three bytes
    (fcb-random-set p 128 records)))

; random single record calls set the sequential cursor without advancing it
; block calls advance both cursors and return the actual count in cx
(fn fcb-io ((op i64) (p i64) (cx i64)) -> i64
  (declare (noinline))
  (block done
    (auto multi (>= op 0x27))
    (auto random (>= op 0x21))
    (auto reading (or (= op 0x14) (= op 0x21) (= op 0x27)))
    (auto size (fcb-width (rd16 (+ p 14))))
    (auto index (? random (fcb-random p size) (fcb-position p)))
    (auto want (? multi cx 1))
    (auto dma (& dta 65535))
    (auto buf (fcb-dta))
    (auto bytes (* size (fcb-count dma size want)))
    (auto boundary (fcb-boundary dma size want))
    (wr16 (+ p 14) size)
    (fcb-position-set p index)
    (when (or (and want (= bytes 0)) (not (guest-span buf bytes))) (return done 2))
    (auto entry (fcb-restore p))
    (when (< (fat-file entry) 0) (record-error 6 2) (return done 1))
    (auto offset (fcb-byte-offset index size))
    (auto moved (? reading (fat-read entry offset buf bytes)
                  (fat-update entry offset buf bytes)))
    (when (< moved 0) (record-error 5 2) (return done 1))
    (auto records (fat-ceil moved size))
    (auto after (+ index records))
    (when (and reading (/= (% moved size) 0))
      (zero-bytes (+ buf moved) (- (* records size) moved)))
    (unless reading (fcb-save p entry (rd16 (+ p 24))))
    (when (or (not random) multi) (fcb-position-set p after))
    (when multi
      (fcb-random-set p size after)
      (cpu-set 1 (? reading records (/ moved size))))
    (? (and (not reading) (< moved bytes)) 1
      (fcb-status moved size bytes boundary))))

; a sequential operation does not require the random record field
(fn fcb-required ((op i64) (p i64)) -> i64
  (case op
    ((0x0f 0x10 0x16) 32)
    ((0x11 0x12) 22)
    (0x13 12)
    ((0x14 0x15) 33)
    (0x17 28)
    (0x23 36)
    (0x24 (+ 33 (fcb-random-bytes (rd16 (+ p 14)))))
    (otherwise (+ 33 (fcb-random-bytes (fcb-width (rd16 (+ p 14))))))))

(fn dos-fcb ((op i64) (al i64) (cx i64) (dx i64)) -> i64
  (declare (noinline))
  (block done
    (when (= op 0x29) (return done (fcb-parse al)))
    (when (or (= op 0x27) (= op 0x28)) (cpu-set 1 0))
    (auto base (data-address dx))
    (auto prefix (? (= (rd base) 255) 7 0))
    (auto p (+ base prefix))
    (unless (and (fcb-span base dx (+ prefix (? (= op 0x13) 12 16)))
                 (fcb-span base dx (+ prefix (fcb-required op p))))
      (return done (fcb-error 9)))
    (when (= op 0x24)
      (return done (fcb-random-set p (rd16 (+ p 14)) (fcb-position p))))
    (when (or (= fat-kind 0) (not (drive-present (rd p)))) (return done (fcb-error 15)))
    (fat-select (rd p) 0)
    (auto attr (? prefix (rd (+ base 6)) 0))
    (case op
      ((0x0f 0x16) (fcb-open p attr (= op 0x16)))
      (0x10 (fcb-close p))
      ((0x11 0x12) (fcb-search p prefix attr (= op 0x11)))
      ((0x13 0x17) (fcb-alter p attr (= op 0x17)))
      ((0x14 0x15 0x21 0x22 0x27 0x28) (fcb-io op p cx))
      (0x23 (fcb-size p attr))
      (otherwise (fcb-error 1)))))
