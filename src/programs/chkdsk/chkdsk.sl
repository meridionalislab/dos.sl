; Copyright (c) 2026 David Lucius Severus

; ms-dos 4.00 chkdsk, ibm and microsoft. inspect a mounted volume.
(include "chkdsk-rules.sl")
(static key-chkdsk (Str 8) "CHKDSK")
(static chk-volume (Str 16) "\r\nVolume ")
(static chk-created (Str 16) " created ")
(static chk-directory (Str 16) "Directory ")
(static chk-in (Str 16) " bytes in ")
(static chk-hidden (Str 24) " hidden files\r\n")
(static chk-dirs (Str 24) " directories\r\n")
(static chk-users (Str 24) " user files\r\n")
(static chk-bad (Str 32) " bytes in bad sectors\r\n")
(static chk-all (Str 40) " total allocation units on disk\r\n")
(static chk-free (Str 48) " available allocation units on disk\r\n\r\n")
(static chk-memory (Str 32) " total bytes memory\r\n")
(static chk-contiguous (Str 48) "All specified file(s) are contiguous\r\n")
(static chk-contains (Str 16) " Contains ")
(static chk-blocks (Str 32) " non-contiguous blocks\r\n")
(static chk-alias (Str 56) "Cannot CHKDSK a SUBSTed or ASSIGNed drive\r\n")
(static chk-warn (Str 48) "Errors found, F parameter not specified\r\n")
(static chk-readonly (Str 48) "Corrections will not be written to disk\r\n")
(static chk-first (Str 64) "   First allocation unit is invalid, entry truncated\r\n")
(static chk-link (Str 56) "   Has invalid allocation unit, file truncated\r\n")
(static chk-size (Str 48) "   Allocation error, size adjusted\r\n")
(static chk-subdir (Str 40) "   Invalid sub-directory entry")
(static chk-cross (Str 48) "   Is cross linked on allocation unit ")
(static chk-lost (Str 48) " lost allocation units found in ")
(static chk-chains (Str 16) " chains.\r\n")

(fn chk-header () -> i64
  (let ((p (volume-entry)))
    (when p
      (let* ((d (rd16 (+ p 24))) (tm (rd16 (+ p 22))) (h (ash tm -11)))
        (say chk-volume) (filter-write p 11) (say chk-created)
        (decimal (& (ash d -5) 15) 2 48) (emit-char 45)
        (decimal (& d 31) 2 48) (emit-char 45)
        (decimal (+ 1980 (ash d -9)) 4 48) (emit-char 32)
        (decimal (+ 1 (% (+ h 11) 12)) 0 0) (emit-char 58)
        (decimal (& (ash tm -5) 63) 2 48) (emit-char (? (< h 12) 97 112)) (crlf))))
  (when (= (rd (+ (fat-origin) 38)) 41)
    (write-str (+ (addr serial-title) 1))
    (hex-word (rd16 (+ (fat-origin) 41))) (emit-char 45) (hex-word (rd16 (+ (fat-origin) 39))) (crlf)) 0)

(fn chk-group ((pair i64) (message i64)) -> i64
  (when (chk-units pair)
    (decimal-row (* fat-unit (chk-units pair)) (addr chk-in))
    (decimal (chk-count pair) 0 0) (write-str message)) 0)
; only the command owns the visited bitmap. stop on a repeated cluster
; before descending, including links back into the current directory.
(fn chk-claim ((n i64) (units i64) (last i64)) -> (tuple i64 i64 i64)
  (cond ((not (chk-head n fat-limit)) (tuple units (? units -2 -1) last))
        ((not (walk-mark n)) (tuple units n last))
        (t (let ((link (fat-link n)))
             (? (chk-eof fat-kind link) (tuple (+ 1 units) 0 n)
               (musttail chk-claim link (+ 1 units) n))))))
(fn chk-warning ((flags i64)) -> i64
  (unless (or (& flags 4) (= (& flags 18) 2))
    (unless (& flags 2) (say chk-warn))
    (say chk-readonly) (crlf))
  (| flags 4))
(fn chk-problem ((flags i64) (error i64)) -> i64
  (let ((next (chk-warning flags)))
    (unless (= error -6) (filter-error 0 0x954100 0))
    (case error
      (-1 (say chk-first)) (-2 (say chk-link)) (-3 (say chk-size)) (-6 0)
      ((-4 -5) (filter-error 0 (addr chk-subdir) 1) (crlf))
      (otherwise (say chk-cross) (decimal error 0 0) (crlf)))
    next))
(fn chk-dot-error ((head i64) (parent i64)) -> i64
  (let ((base (fat-cluster head)))
    (cond ((not (and (= (rd16 base) 0x202e) (= (rd16 (+ base 32)) 0x2e2e)
                     (& (fat-attr base) 16) (& (fat-attr (+ base 32)) 16)
                     (= (fat-length base) 0) (= (fat-length (+ base 32)) 0))) -4)
          ((and (= (fat-head base) head) (= (fat-head (+ base 32)) parent)) 0)
          (t -5))))

; the dos scan corrects only the first defect in each regular entry.
; a shortened chain can require a second invocation to adjust its size.
(fn chk-correct ((entry i64) (parent i64) (units i64) (last i64) (error i64)) -> i64
  (case error
    (-1 (wr16 (+ entry 26) 0) (wr32 (+ entry 28) 0))
    (-2 (fat-mark last (? (= fat-kind 12) 4095 65535)))
    ((-3 -6) (wr32 (+ entry 28) (* units fat-unit)))
    (-5 (let* ((head (fat-head entry)) (base (fat-cluster head)))
          (wr16 (+ base 26) head) (wr16 (+ base 58) parent)))
    (otherwise 0)))
(fn chk-review ((flags i64) (entry i64) (parent i64) (child i64)
                (units i64) (last i64) (error i64)) -> i64
  (cond ((= error 0) flags)
        ((& flags 32) (? (chk-resolvable child error) flags (| flags 16)))
        (t (when (chk-write flags) (chk-correct entry parent units last error))
           (? (& flags 128) flags (chk-problem flags error)))))

; fcb_to_ascz removes trailing padding from each field, retaining spaces
; inside a volume label. the individual name always fits in thirteen bytes.
(fn chk-field ((p i64) (n i64)) -> i64
  (? (or (= n 0) (/= (rd (+ p n -1)) 32)) n (musttail chk-field p (- n 1))))
(fn chk-name ((entry i64) (out i64)) -> i64
  (let* ((n (chk-field entry 8)) (ext (chk-field (+ entry 8) 3))
         (width (+ n (? ext (+ 1 ext) 0))))
    (copy-bytes out entry n)
    (when ext (wr (+ out n) 46) (copy-bytes (+ out n 1) (+ entry 8) ext))
    (wr (+ out width) 0) width))

; the root is fixed in size. each recursive descent has a nonempty
; component and a checked parent link. siblings reuse the same path suffix.
(fn chk-walk ((entry i64) (parent i64) (used i64) (flags i64)
              (hidden i64) (dirs i64) (users i64)) -> (tuple i64 i64 i64 i64)
  (declare (noinline))
  (cond ((or (= entry 0) (= (rd entry) 0)) (tuple flags hidden dirs users))
        ((or (= (rd entry) 229) (= (rd entry) 46) (= (fat-attr entry) 15))
         (musttail chk-walk (fat-step entry) parent used flags hidden dirs users))
        (t
          (let* ((attr (fat-attr entry)) (kind (chk-category attr))
                 (head (? (& attr 8) 0 (fat-head entry)))
                 (name (+ 0x954100 used)) (width (chk-name entry name))
                 (next (+ used width)) (child (= kind 1))
                 (chain (? head (chk-claim head 0 0) (tuple 0 0 0)))
                 (units (at chain 0)) (count (chk-increment units))
                 (error (cond ((at chain 1) (at chain 1))
                              ((& attr 8) (? child -4 0))
                              (child (? (and head width (< next 128)) (chk-dot-error head parent) -4))
                              ((and (= head 0) (fat-length entry)) -6)
                              ((/= units (fat-ceil (fat-length entry) fat-unit)) -3)
                              (t 0))))
            (when (& flags 1)
              (? child (say chk-directory) (fill-spaces 8))
              (write-str 0x954100) (crlf))
            (let ((state (chk-review flags entry parent child units (at chain 2) error)))
              (? (and child (or (= error 0) (= error -5)))
                (progn
                  (wr (+ name width) 92)
                  (let ((sub (chk-walk (fat-cluster head) head (+ 1 next) state
                                       hidden (+ dirs count) users)))
                    (musttail chk-walk (fat-step entry) parent used
                              (at sub 0) (at sub 1) (at sub 2) (at sub 3))))
                (musttail chk-walk (fat-step entry) parent used state
                          (? (= kind 0) (+ hidden count) hidden)
                          (? child (+ dirs count) dirs)
                          (? (= kind 2) (+ users count) users))))))))

; a separate pass distinguishes the bad-sector marker from free space.
; the orphan map is private until a complete scan and an explicit choice.
(fn chk-space ((id i64) (available i64) (bad i64) (lost i64) (chains i64))
    -> (tuple i64 i64 i64 i64)
  (? (>= id fat-limit) (tuple available bad lost chains)
    (let ((link (fat-link id)))
      (cond ((not (walk-mark id)) (musttail chk-space (+ id 1) available bad lost chains))
            ((= link 0) (musttail chk-space (+ id 1) (+ available 1) bad lost chains))
            ((= link (? (= fat-kind 12) 4087 65527))
             (musttail chk-space (+ id 1) available (+ bad 1) lost chains))
            (t (wr (+ 0x9d0000 id) 1)
               (musttail chk-space (+ id 1) available bad (+ lost 1)
                                  (+ chains (not (chk-head link fat-limit)))))))))

(include "chkdsk-lost.sl")

(fn chk-report ((hidden i64) (dirs i64) (users i64) (bad i64) (available i64)
                (flags i64) (lost i64) (recovered i64)) -> i64
  (crlf)
  (decimal-row (* fat-unit (- fat-limit 2)) (addr disk-total))
  (chk-group hidden (addr chk-hidden)) (chk-group dirs (addr chk-dirs))
  (chk-group users (addr chk-users))
  (when (> recovered 0)
    (decimal-row (* lost fat-unit) (? (& flags 2) (addr chk-in) (addr chk-would)))
    (decimal recovered 0 0) (say chk-saved))
  (when bad (decimal-row (* bad fat-unit) (addr chk-bad)))
  (decimal-row (* available fat-unit) (addr disk-available))
  (decimal-row fat-unit (addr disk-unit-size)) (decimal-row (- fat-limit 2) (addr chk-all))
  (decimal-row available (addr chk-free))
  ; chkdsk2 subtracts the program's psp segment from conventional memory.
  (decimal-row (* 16 0xa000) (addr chk-memory))
  (decimal-row (- (* 16 (- 0xa000 0x1000)) (* 1024 (ram-low))) (addr free-count)))

; count runs of consecutive cluster numbers. the main scan already checked
; every chain and directories are never candidates for an fcb file search.
(fn chk-runs ((id i64) (runs i64)) -> i64
  (? (= id 0) runs
    (let ((link (fat-link id)))
      (? (fat-end fat-kind link) runs
        (musttail chk-runs link (+ runs (chk-break id link)))))))
(fn chk-fragments ((entry i64) (pat i64) (out i64) (found i64)) -> i64
  (cond ((= entry 0)
         (case found (0 (filter-error 0 (addr no-file) 1) (crlf))
                     (1 (say chk-contiguous)) (otherwise 0)))
        ((and (fcb-visible entry 0) (pattern-match pat entry) (>= (fat-file entry) 0))
         (let ((n (chk-runs (fat-head entry) 1)))
           (when (> n 1)
             (fat-name entry out) (write-str 0x954100)
             (say chk-contains) (decimal n 0 0) (say chk-blocks))
           (musttail chk-fragments (fat-next entry) pat out
                     (? (or (> n 1) (= found 2)) 2 1))))
        (t (musttail chk-fragments (fat-next entry) pat out found))))

(fn chk-files ((path i64)) -> i64
  (let* ((tail (path-leaf path)) (n (- tail path)))
    (crlf)
    (copy-bytes 0x954200 path n) (wr (+ 0x954200 n) 0)
    (let ((dir (? n (fat-resolve 0x954200 1) (fat-cwd))))
      (cond ((< dir 0) (filter-error 0 (addr path-not-found) 1) (crlf))
            ((= (rd tail) 0) (filter-error 0 (addr no-file) 1) (crlf))
            (t (let ((used (fat-ascend dir 0x954102 0)))
                 (wr (+ 0x954102 used) 92)
                 (chk-fragments (fat-visible (fat-begin dir)) tail (+ 0x954103 used) 0)))))))

; before /f, validate every reachable directory and account for every
; allocation. defer edits if the user still needs to decide about lost files.
(fn chk-prepare ((flags i64)) -> i64
  (? (not (& flags 2)) flags
    (progn
      (walk-begin)
      (let* ((files (chk-walk fat-root 0 3 34 0 0 0))
             (space (chk-space 2 0 0 0 0)))
        (cond ((& (at files 0) 16) (| flags 16))
              ((at space 2) (| flags 64))
              (t flags))))))
(fn chk-run ((options i64) (path i64)) -> i64
  (declare (noinline))
  (chk-header)
  (zero-bytes 0x9d0000 0x8800)
  (auto flags (chk-prepare options))
  (walk-begin)
  (wr32 0x954100 (+ 0x5c3a40 volume-id))
  (when (& flags 1) (say chk-directory) (write-str 0x954100) (crlf))
  (let* ((files (chk-walk fat-root 0 3 flags 0 0 0))
         (space (chk-space 2 0 0 0 0)) (lost (at space 2))
         (state (? lost (chk-warning (at files 0)) (at files 0)))
         (recovered (? lost (chk-orphans state lost (at space 3)) 0))
         (freed (? (and (& state 2) (= recovered 0)) lost 0)))
    (chk-report (at files 1) (at files 2) (at files 3) (at space 1)
                (+ (at space 0) freed) state lost recovered)
    (when (and path (not (& state 4))) (chk-files path))
    (? (or (& state 16) (and (& state 2) (< recovered 0))) 255 0)))

; preserve the original spelling, including switches attached to an operand.
(type chk-option (-> (i64 i64 i64) (<?> i64)))
(fn chk-option (p end flags)
  (let* ((bit (|> (+ p 1) rd fold-case chk-switch))
         (option (the (<?> i64)
                   (? (or (= bit 0) (& flags bit)) (<-> (addr file-switch)) (<+> bit)))))
    (>>= option
      (lambda (b)
        (? (= (- end p) 2) (pure (| flags b))
          (<-> (? (= (rd (+ p 2)) 58) (addr file-format) (addr file-switch))))))))

(type chk-argument (-> (i64 i64 i64 i64) (<?> i64)))
(fn chk-argument (p end start flags)
  (auto count (? start 2 0))
  (<$ flags (filename-check p end count)))

(fn chk-parse ((tail i64) (raw i64) (start i64) (width i64) (flags i64)) -> i64
  (let* ((p (parser-skip raw)) (c (rd p)))
    (cond ((= c 0)
           (let* ((drive-given (and (> width 1) (= (rd (+ start 1)) 58)))
                  (id (? drive-given (|> start rd fold-case assign-letter) (+ default-drive 1)))
                  (n (- width (? drive-given 2 0))))
             (cond ((or (= id 0) (not (drive-present id)))
                    (filter-error 0 (addr invalid-drive) 1) 0)
                   ((or (/= (drive-id id) id) (rd (subst-row id)))
                    (filter-error 0 (addr chk-alias) 1) 0)
                   (t (fat-choose id)
                      (when (> n 0) (filename-copy start 0x954000 width))
                      (? (and (& flags 2) (not (fat-consistent)))
                        (progn (say chk-readonly) 255)
                        (chk-run flags (? (> n 0) 0x954000 0)))))))
          ((or (= c 44) (= c 59))
           (? start (progn (report-argument (addr file-extra) p (+ p 1) 1) 0)
             (musttail chk-parse tail (+ p 1) p 0 flags)))
          (t (let* ((end (filename-end p))
                    (result (? (= c 47) (chk-option p end flags)
                              (chk-argument p end start flags))))
               (match result
                 ((<-> msg)
                  (let ((last (word-end p))
                        (begin (do ((s p (- s 1))) ((or (= s tail) (space-byte (rd (- s 1)))) s))))
                    (report-argument msg begin last 1) 0))
                 ((<+> next)
                  (? (= c 47) (musttail chk-parse tail end start width next)
                    (musttail chk-parse tail (filename-next end 1) p (- end p) flags)))))))))

(fn chkdsk-command ((args i64)) -> i64
  (declare (noinline))
  (chk-parse args args 0 0 0))
