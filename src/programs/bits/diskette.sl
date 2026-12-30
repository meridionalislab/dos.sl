; Copyright (c) 2026 David Lucius Severus

; diskcomp and diskcopy share the diskette geometry and prompt loop.
; ibm and microsoft us dos 4.00 diskcomp and diskcopy
; cmd/diskcomp/dcomppar.asm, cmd/diskcopy/dcopypar.asm and usa-ms.msg.
(include "diskcopy-rules.sl")

(static dc-comp-help (Str 80) "Do not specify filename(s)\r\nCommand format: DISKCOMP d: d: [/1][/8]\n\r")
(static dc-copy-help (Str 80) "Do not specify filename(s)\r\nCommand Format: DISKCOPY d: d: [/1]\r\n")
(static dc-invalid (Str 96) "\r\nInvalid drive specification\r\nSpecified drive does not exist\r\nor is non-removable\r\n")
(static dc-first (Str 48) "\r\nInsert FIRST diskette in drive ")
(static dc-second (Str 48) "\r\nInsert SECOND diskette in drive ")
(static dc-source (Str 48) "\r\nInsert SOURCE diskette in drive ")
(static dc-target (Str 48) "\r\nInsert TARGET diskette in drive ")
(static dc-press (Str 48) "\r\nPress any key to continue . . .\r\n")
(static dc-comparing (Str 16) "\r\nComparing ")
(static dc-copying (Str 16) "\r\nCopying ")
(static dc-track-text (Str 16) " tracks\r\n")
(static dc-comp-width (Str 32) " sectors per track, ")
(static dc-copy-width (Str 32) " Sectors/Track, ")
(static dc-comp-side (Str 16) " side(s)\r\n")
(static dc-copy-side (Str 16) " Side(s)\r\n")
(static dc-ok (Str 16) "\r\nCompare OK\r\n")
(static dc-error (Str 32) "\r\nCompare error on\r\nside ")
(static dc-track (Str 16) ", track ")
(static dc-comp-more (Str 48) "\r\nCompare another diskette (Y/N) ?")
(static dc-copy-more (Str 48) "\r\nCopy another diskette (Y/N)? ")
(static dc-formatting (Str 32) "\r\nFormatting while copying\r\n")
(static dc-bad (Str 56) "\r\nDrive types or diskette types\r\nnot compatible\r\n")
(static dc-comp-ended (Str 32) "\r\nCompare process ended\r\n")
(static dc-copy-ended (Str 32) "\r\nCopy process ended\r\n")
(static dc-fault (Str 40) "\r\nTarget diskette may be unusable\r\n")

; bits 0 and 1 select /1 and /8, bit 2 selects diskcopy. the next two
; bytes hold one-based source and target numbers, zero for an omission.
(type dc-switch (-> (i64 i64 i64) (<?> i64)))
(fn dc-switch (p end flags)
  (let* ((ch (rd (+ p 1))) (bit (cond ((= ch 49) 1) ((= ch 56) 2) (t 0)))
         (value (and (> (- end p) 2) (= (rd (+ p 2)) 58))))
    (cond ((or (= bit 0) (& flags bit) (and (& flags 4) (= bit 2))
               (and (/= (- end p) 2) (not value))) (<-> (addr file-switch)))
          ((and value (not (& flags 4))) (<-> (addr file-format)))
          (t (<+> (| flags bit))))))

(type dc-token (-> (i64 i64 i64) (<?> i64)))
(fn dc-token (p end flags)
  (let ((id (|> p rd fold-case assign-letter)))
    (cond ((= (rd p) 47) (dc-switch p end flags))
          ((< (find-char p 61) end) (<-> (addr file-keyword)))
          ((>= flags 65536) (<-> (addr file-extra)))
          ((or (/= (- end p) 2) (/= (rd (+ p 1)) 58) (= id 0)) (<-> (addr file-format)))
          (t (<+> (+ flags (* id (? (< flags 256) 256 65536))))))))

(type dc-parse (-> (i64 i64) (<?> i64)))
(fn dc-parse (raw flags)
  (let ((p (parser-skip raw)))
    (? (= (rd p) 0) (<+> flags)
      (let ((end (filename-end p)))
        (match (dc-token p end flags)
          ((<-> msg) (filename-report msg raw end)
             (<-> (? (& flags 4) (addr dc-copy-help) (addr dc-comp-help))))
          ((<+> next) (musttail dc-parse (filename-next end 0) next)))))))

(type dc-drive (-> (i64) (<?> i64)))
(fn dc-drive (drive)
  (let ((n (? drive drive (+ default-drive 1))))
    (? (or (= n 1) (and (= n 2) (disk-secondary))) (<+> n) (<-> (addr dc-invalid)))))
(type dc-drives (-> (i64) (<?> i64)))
(fn dc-drives (args)
  (let ((source (dc-drive (& (ash args -8) 255))) (target (dc-drive (ash args -16))))
    (<*> (<$> (lambda (a) (lambda (b) (+ (& args 7) (* a 256) (* b 65536)))) source)
         target)))

(fn dc-base ((n i64)) -> i64 (? (= n 1) 0x1000000 0x2000000))
(fn dc-count ((base i64)) -> i64
  (? (= base 0x1000000) (? drive-sectors drive-sectors disk-sectors) (disk-secondary)))
(fn dc-spt ((base i64)) -> i64 (rd16 (+ base 24)))
(fn dc-sides ((base i64)) -> i64 (rd16 (+ base 26)))
(fn dc-geometry ((base i64)) -> i64
  (let ((count (dc-count base)))
    (? (and (= (rd16 (+ base 11)) 512) (= (rd16 (+ base 19)) count))
      (dc-tracks count (dc-spt base) (dc-sides base)) 0)))
(fn dc-same ((a i64) (b i64) (size i64)) -> i64
  (do ((i 0 (+ i 1)))
      ((or (= i size) (/= (rd (+ a i)) (rd (+ b i)))) (= i size))))
(fn dc-has-serial ((base i64)) -> i64 (dc-extended (rd (+ base 21)) (rd (+ base 38))))

; check all fat bounds and replicas before modifying another volume.
; an incoming boot sector must preserve the layout of the mounted a.
(fn dc-source-fat ((base i64)) -> i64
  (block done
    (auto unit (rd (+ base 13)))
    (auto reserved (rd16 (+ base 14)))
    (auto copies (rd (+ base 16)))
    (auto entries (rd16 (+ base 17)))
    (auto size (rd16 (+ base 22)))
    (auto overhead (+ reserved (* size copies) (fat-ceil entries 16)))
    (when (or (= unit 0) (& unit (- unit 1)) (= reserved 0) (= entries 0)
              (= copies 0) (> copies 4) (= size 0) (>= overhead (dc-count base)))
      (return done 0))
    (auto clusters (/ (- (dc-count base) overhead) unit))
    (auto table (+ base (* reserved 512)))
    (auto stride (* size 512))
    (when (or (= clusters 0) (> (+ 2 (fat-offset (fat-bits clusters) (+ clusters 1))) stride)
              (/= (rd table) (rd (+ base 21))) (/= (rd16 (+ table 1)) 65535))
      (return done 0))
    (dotimes (i (- copies 1))
      (unless (dc-same table (+ table (* stride (+ i 1))) stride) (return done 0)))
    1))

(fn dc-at ((base i64) (track i64) (head i64)) -> i64
  (+ base (dc-offset track head (dc-sides base) (dc-spt base))))

(fn dc-insert ((copy i64) (n i64) (second i64)) -> i64
  (? second (? copy (say dc-target) (say dc-second))
    (? copy (say dc-source) (say dc-first)))
  (emit-char (+ 64 n)) (emit-char 58) (crlf))
(fn dc-confirm () -> i64
  (say dc-press)
  (let ((key (dos-get 0 1))) (and (>= key 0) (/= key 3))))
(fn dc-status ((copy i64) (tracks i64) (heads i64) (sectors i64)) -> i64
  (? copy (say dc-copying) (say dc-comparing))
  (decimal tracks 0 0) (say dc-track-text) (decimal sectors 0 0)
  (? copy (say dc-copy-width) (say dc-comp-width))
  (decimal heads 0 0)
  (? copy (say dc-copy-side) (say dc-comp-side)))
(fn dc-incompatible ((copy i64)) -> i64
  (say dc-bad) (? copy (say dc-copy-ended) (say dc-comp-ended)) 0)
(fn dc-pass ((args i64)) -> i64
  (declare (noinline))
  (block done
    (auto copy (& args 4))
    (auto first (& (ash args -8) 255))
    (auto second (ash args -16))
    (auto src (dc-base first))
    (auto dst (dc-base second))
    (dc-insert copy first 0)
    (unless (= first second) (dc-insert copy second 1))
    (unless (dc-confirm) (return done 2))
    (auto tracks (dc-geometry src))
    (unless tracks (return done (dc-incompatible copy)))
    (auto heads (dc-heads args (dc-sides src)))
    (auto sectors (dc-sectors args (dc-spt src)))
    (dc-status copy tracks heads sectors)
    (when (= first second)
      (dotimes (i (dc-swaps copy tracks (* heads sectors)))
        (dc-insert copy first (= (% i 2) 0))
        (unless (dc-confirm) (return done 2))))
    (cond (copy (? (dc-safe-target src dst heads)
                  (dc-copy src dst tracks heads sectors) (dc-incompatible copy)))
          ((or (/= tracks (dc-geometry dst)) (> heads (dc-sides dst)) (> sectors (dc-spt dst)))
           (dc-incompatible copy))
          (t (dc-compare src dst tracks heads sectors)))))

(fn dc-again ((copy i64)) -> i64
  (? copy (say dc-copy-more) (say dc-comp-more))
  (let ((key (dos-get 0 1)))
    (when (>= key 0) (emit-char key)) (crlf)
    (cond ((< key 0) 0) ((= key 3) 2)
          ((= (fold-case key) 89) 1) ((= (fold-case key) 78) 0)
          (t (when copy (crlf)) (musttail dc-again copy)))))
(fn dc-run ((args i64)) -> i64
  (? (= (dc-pass args) 2) 2
    (let ((more (dc-again (& args 4))))
      (? (= more 1) (musttail dc-run args) more))))
(fn diskette-command ((args i64) (copy i64)) -> i64
  (declare (noinline))
  (handle-init)
  (match (<$> dc-run (>>= (dc-parse args copy) dc-drives))
    ((<-> msg) (write-str msg) 1)
    ((<+> status) status)))

(fn bytes-equal-value ((p i64) (bytes i64) (value i64)) -> i64
  (block done
    (dotimes (i bytes) (unless (= (rd (+ p i)) value) (return done 0)))
    1))
