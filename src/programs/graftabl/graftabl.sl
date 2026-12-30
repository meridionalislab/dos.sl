; Copyright (c) 2026 David Lucius Severus

(include "../../../asm/glyphs.sl")
(static key-graftabl (Str 12) "GRAFTABL")
(static graft-active (Str 24) "Active Code Page: ")
(static graft-previous (Str 24) "Previous Code Page: ")
(static graft-none (Str 8) "None")
(static graft-other (Str 16) "Non-standard")
(static graft-help (Str 224) "\r\nDOS command line parameters supported:\r\n\n    /STA - Request Status only\r\n    ?    - Display this summary of parameters\r\n\r\n    Code Pages available:\r\n    437  - USA Graphic Character Set\r\n")
(static graft-sets (Str 224) "    850  - Multi-lingual Graphic Character Set\r\n    860  - Portuguese Graphic Character Set\r\n    863  - Canadian French Graphic Character Set\r\n    865  - Nordic Graphic Character Set\r\n")

(fn graft-source ((page i64)) -> i64
  (case page
    (437 (addr glyphs437)) (850 (addr glyphs850)) (860 (addr glyphs860))
    (863 (addr glyphs863)) (865 (addr glyphs865)) (otherwise 0)))

; the page word selects a candidate but the entire record must match
(fn graft-current () -> i64
  (cond ((not graft-resident) 0)
        ((/= (rd32 0x80007c) 0x02000000) -1)
        (t (let* ((page (rd16 0x802400)) (p (graft-source page)))
             (? p
               (do ((i 0 (+ i 1)))
                   ((or (= i 1040) (/= (rd (+ p i)) (rd (+ 0x802000 i))))
                    (? (= i 1040) page -1)))
               -1)))))

(fn graft-show ((message i64) (page i64)) -> i64
  (write-str message)
  (cond ((< page 0) (say graft-other)) ((= page 0) (say graft-none))
        (t (decimal page 0 0))) (crlf))

(fn graft-apply ((current i64) (request i64)) -> i64
  (let ((next (graft-next current request)))
    (? (graft-page request)
      (progn
        (graft-show (addr graft-previous) current)
        (when (/= current next)
          (copy-bytes 0x802000 (graft-source next) 1040)
          (wr32 0x80007c 0x02000000)
          (set graft-resident 1)
          (graft-show (addr graft-active) next))
        (graft-installed current))
      (progn
        (graft-show (addr graft-active) current)
        (when request (say graft-help) (say graft-sets))
        (? (< request 0) 3 (graft-status current))))))

; preserve the first failing token until the diagnostic is written
(type graft-token (-> (i64 i64) (<?> i64)))
(fn graft-token (p end)
  (let ((n (- end p)))
    (cond ((= (rd p) 47)
            (let* ((colon (= (rd (- end 1)) 58)) (width (- n colon)))
              (cond ((not (and (or (= width 4) (= width 7))
                               (equal-name p (addr status-switch) width)))
                     (<-> (addr file-switch)))
                    (colon (<-> (addr file-format)))
                    (t (<+> 0)))))
          ((< (find-char p 61) end) (<-> (addr file-keyword)))
          ((and (= n 1) (= (rd p) 63)) (<+> 1))
          (t (let ((page (? (= n 3) (graft-page (chcp-number p end 0)) 0)))
               (? page (<+> page) (<-> (addr file-value))))))))

(fn graft-extra ((raw i64) (value i64)) -> i64
  (let ((p (parser-skip raw)))
    (? (rd p)
      (progn (filename-report (addr file-extra) raw (parameter-last p (parameter-end p))) -1)
      value)))

; map the trailing argument check over a successful page or switch
; commas after switches count as arguments of their own
(fn graft-parse ((start i64)) -> i64
  (let* ((p (parser-skip start)) (c (rd p)))
    (cond ((= c 0) 437)
          ((and (= c 44) (rd (parser-skip (+ p 1)))) (graft-extra (+ p 1) -1))
          (t
            (let* ((end (parameter-end p)) (q (parser-skip end))
                   (next (? (and (/= c 47) (= (rd q) 44)) (+ q 1) q)))
              (match (<$> (partial graft-extra next) (graft-token p end))
                ((<-> message) (filename-report message start (parameter-last p end)) -1)
                ((<+> value) value)))))))

(fn graft-command ((args i64)) -> i64
  (declare (noinline))
  (graft-apply (graft-current) (graft-parse args)))
