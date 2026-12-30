; Copyright (c) 2026 David Lucius Severus

(include "disk-rules.sl")
(include "../../drivers/smartdrv/smartdrv.sl")

; expose the dos 4.00 drive parameter block in the guest low memory area
; report all data clusters separately from the safe allocation count.
(fn disk-clusters () -> i64
  (? (< (volume-slot volume-id) 3) (- fat-limit 2)
    (/ (- (+ (fat-origin) (* sector-bytes disk-sectors)) fat-data) fat-unit)))
; four original records precede sysvars. additional devices use a
; separate area of the low guest bus below the shell psp.
(fn dpb-address ((id i64)) -> i64
  (? (<= id 4) (+ 0x800 (* 64 (- id 1))) (+ 0xd000 (* 64 (- id 5)))))
(fn dpb-pointer ((id i64)) -> i64 (ash (dpb-address id) 12))
(fn dpb-next ((id i64)) -> i64
  (cond ((> id physical-count) (? (> physical-count 2) 65535 0xffffffff)) ((mounted-volume id) (dpb-pointer id))
        (t (musttail dpb-next (+ id 1)))))
; each block driver exposes a separate one-unit block header. dos links
; the last installed driver first, followed by the built-in floppy driver.
(fn dpb-device ((id i64)) -> i64
  (? (<= id 2) 0x00a00000 (+ 0x00a00000 (* (- id 2) 0x20000))))
(fn dpb-devices () -> i64
  (wr32 0x800a00 0xffffffff) (wr16 0x800a04 0x0842) (wr 0x800a0a (? (mounted-volume 2) 2 1))
  (do ((id 3 (+ id 1))) ((> id physical-count) 0)
    (let ((driver (+ 0x800a00 (* 32 (- id 2)))))
      (wr32 driver (dpb-device (- id 1))) (wr16 (+ driver 4) (? (external-disk id) 0x0840 0x0800))
      (wr32 (+ driver 6) 0) (wr (+ driver 10) 1))))
(fn dpb-refresh () -> i64
  (let* ((p (+ 0x800000 (dpb-address volume-id))) (span (/ fat-unit sector-bytes)))
    (wr p (- volume-id 1)) (wr (+ p 1) (= volume-id 2)) (wr16 (+ p 2) sector-bytes) (wr (+ p 4) (- span 1))
    (wr (+ p 5) (do ((i 0 (+ i 1)) (n span (/ n 2))) ((<= n 1) i)))
    (wr16 (+ p 6) (/ (- fat-table (fat-origin)) sector-bytes))
    (wr (+ p 8) fat-copies)
    (wr16 (+ p 9) (/ (- fat-root-end fat-root) 32))
    (wr16 (+ p 11) (/ (- fat-data (fat-origin)) sector-bytes))
    (wr16 (+ p 13) (+ (disk-clusters) 1))
    (wr16 (+ p 15) (/ fat-stride sector-bytes))
    (wr16 (+ p 17) (/ (- fat-root (fat-origin)) sector-bytes))
    (wr32 (+ p 19) (dpb-device volume-id)) (wr (+ p 23) (rd fat-table))
    (wr (+ p 24) 0) (wr32 (+ p 25) (dpb-next (+ volume-id 1)))
    (wr16 (+ p 29) 2) (wr16 (+ p 31) (fat-available))
    (dpb-devices)))
(fn dos-dpb ((op i64) (drive-id i64)) -> i64
  (? (not (drive-present drive-id)) (set-al 255)
    (progn
      (fat-select drive-id 1)
      (dpb-refresh)
      (cpu-set 11 (/ (dpb-pointer volume-id) 65536))
      (? (or (= op 0x1b) (= op 0x1c))
        (progn (cpu-set 3 23) (cpu-set 1 sector-bytes) (cpu-set 2 (disk-clusters))
          (set-al (/ fat-unit sector-bytes)))
        (progn (cpu-set 3 0) (set-al 0))))))
; h/cds.h defines an 88-byte packed record. publish a fresh snapshot in
; guest memory. guest edits cannot forge host cluster indexes or pointers.
(fn dos-cds ((id i64)) -> i64
  (let* ((row (subst-row id)) (dir (rd16 (+ row 4))) (alias (rd row))
         (disk (row-volume row 1)) (p (+ 0x801400 (* 88 (- id 1))))
         (available (or alias (mounted-volume id))))
    (zero-bytes p 88)
    (wr p (? alias (rd (+ row 8)) (+ id 64))) (wr16 (+ p 1) 0x5c3a)
    (cond ((= id joined) (copy-bytes p (join-name) (+ 2 join-length)))
          ((and available (= joined (row-volume row 0)))
           (fat-choose joined)
           (let ((n (fat-logical row dir 0x9e1400)))
             (copy-bytes (+ p 2) 0x9e1400 (fat-lesser n 64))))
          (dir
            (fat-choose disk)
            (let ((n (fat-ascend dir 0x9e1400 0)))
              (copy-bytes (+ p 2) 0x9e1400 (fat-lesser n 64)))))
    (when available
      (wr16 (+ p 67) (+ (? (ifs-visible id) 0x4000 0)
                        (cond ((= id joined) 0x2000) (alias 0x1000) (t 0))))
      (wr32 (+ p 69) (dpb-pointer disk)))
    (wr32 (+ p 73) 0xffffffff) (wr16 (+ p 77) 65535)
    (wr16 (+ p 79) (? (rd16 (+ row 2)) (length-of (+ row 8)) 2)) 0))
(fn dos-sysvars () -> i64
  (do ((id physical-count (- id 1))) ((<= id 1) 0)
    (when (mounted-volume id) (fat-choose id) (dpb-refresh)))
  (fat-choose 1) (dpb-refresh)
  (wr16 0x8008fe 0x0fff)
  (wr32 0x800900 0x00800000) (wr16 0x800910 sector-bytes)
  (wr32 0x800916 0x01400000)
  (dotimes (i last-drive) (dos-cds (+ i 1)))
  (wr 0x800920 physical-count) (wr 0x800934 (? joined 1 0)) (wr 0x800921 last-drive)
  (wr32 0x800922 (resident-header (dpb-device physical-count))) (wr16 0x800926 0x8004)
  (wr32 0x80092c 0x204c554e) (wr32 0x800930 0x20202020)
  (wr32 0x80093b 0xffffffff) ; sysi_ifs marks the end of the header chain
  (wr 0x800943 1) (wr16 0x800945 0xfc00)
  (cpu-set 8 0x90) (cpu-set 3 0))
(fn media-id ((drive-id i64) (mode i64) (p i64)) -> i64
  (fat-select drive-id 1)
  (cond ((not (drive-present drive-id)) -15)
        ((or (not (guest-span p 25)) (rd16 p) (/= (rd (+ (fat-origin) 38)) 41)) -1)
        ((= mode 0) (copy-bytes (+ p 2) (+ (fat-origin) 39) 23) 0)
        ((= mode 1) (copy-bytes (+ (fat-origin) 39) (+ p 2) 4) 0)
        (t -1)))
; absolute disk calls leave the caller flags on its stack
(fn dos-absolute ((write i64)) -> i64
  (block done
    (auto p (data-address (cpu-get 3)))
    (auto packet (= (cpu-get 1) 65535))
    (cpu-push (cpu-get 13))
    (auto disk (mapped-drive (+ 1 (& (cpu-get 0) 255))))
    (when (or (not (physical-drive disk)) (and packet (not (guest-span p 10))))
      (return done (return-ax -0x201)))
    (fat-choose disk)
    (auto start (? packet (rd32 p) (cpu-get 2)))
    (auto count (? packet (rd16 (+ p 4)) (cpu-get 1)))
    (auto buf (? packet (cpu-address (rd16 (+ p 8)) (rd16 (+ p 6))) p))
    (auto size (transfer-bytes start count disk-sectors sector-bytes))
    (when (or (< size 0) (not (guest-span buf size))) (return done (return-ax -0x408)))
    (auto pos (smart-window (+ (fat-origin) (* start sector-bytes)) size))
    (? write (progn (fast-purge) (copy-bytes pos buf size)) (copy-bytes buf pos size))
    (cpu-flags 1 0) 0))
; b711h arms a single request in the caller's psp. only a successful
; redirected open returns a replacement spelling through the input buffer.
(fn open-guest-path ((path i64)) -> i64
  (let ((flag (cpu-address psp 0x3d)))
    (? (and (>= append-state 0) (& (rd flag) 1) (guest-span path 128))
      (progn
        (wr flag (& (rd flag) 254))
        (? (or (device-name path) (fat-lookup path) (= (append-open path) 0)) path 0x932000))
      path)))
(fn file-open ((path i64) (flags i64) (attr i64) (create i64)) -> i64
  (let* ((mode (open-mode flags))
         (name (? create path (open-guest-path path)))
         (h (cond ((< mode 0) mode)
                  ((and create (& attr 24)) -5)
                  ((or (= share-limit 0) (device-name name)) (handle-open name create mode))
                  (t (pool-open name flags create mode)))))
    (when (>= h 0)
      (unless (= name path) (copy-bytes path name (+ (length-of name) 1)))
      (wr (+ (handle-row h) 9) (& flags 127))
      (wr (+ (handle-row h) 11) (& flags 128))
      (when (and create (handle-entry h))
        (wr (+ (handle-entry h) 11) (| 32 (& attr 39)))))
    h))
; decide the action before touching the directory. publish cx only on success.
(fn extended-open ((p i64) (flags i64) (attr i64) (action i64)) -> i64
  (? (not (guest-span p 128)) -3
    (let* ((exists (? (= (& action 255) 1) ((<|> device-name append-file) p)
                     ((<|> device-name fat-lookup) p)))
           (act (open-action exists action)))
      (? (< act 0) act
        (let ((h (file-open p flags attr (/= act 1))))
          (when (>= h 0) (cpu-set 1 act))
          h)))))
(include "qualify.sl")
(fn device-info ((h i64)) -> i64
  (let* ((status (rd (handle-status h)))
         (info (cond ((not (& status 128)) status)
                     ((= (device h) 7) (| 0xc800 status))
                     ((= (device h) 8) (| 0xc000 status))
                     ((= (device h) 4) (| 0xa000 status))
                     (t (| 0x8000 status)))))
    (cpu-set 2 info) info))
(fn set-device-info ((h i64) (bits i64)) -> i64
  (? (> bits 511) -13
    (let* ((p (handle-status h)) (old (rd16 p))
           (low (? (& old 128) (| 128 (& bits 255)) (& old 255))))
      (wr16 p (| low (& (| bits old) 256)))
      (| 0x4400 (& old 255)))))
; category 8, operation 60h. the device parameters stay fixed when the
; caller asks for the bpb of the mounted media in place of the default.
(fn drv-parameters ((id i64) (p i64)) -> i64
  (cond ((not (drive-present id)) -15)
        ((not (guest-span p 32)) -1)
        (t (fat-select id 1)
           (? (not (external-disk volume-id)) -1
             (progn
               (copy-bytes (+ p 1) (+ (drv-record volume-id) 1) 31)
               (when (& (rd p) 1) (copy-bytes (+ p 7) (+ (fat-origin) 11) 25))
               (ash (& p 255) 8))))))
(fn drv-active ((id i64)) -> i64
  (? (not (drive-present id)) -15
    (let ((slot (volume-slot (drive-id id))))
      (do ((i 3 (+ i 1)))
          ((or (> i physical-count) (and (external-disk i) (= slot (volume-slot i))))
           (? (> i physical-count) 0 slot))))))

(fn ioctl ((al i64) (bx i64) (cx i64) (dx i64)) -> i64
  (case al
    (8 (? (not (drive-present (& bx 255))) -15
          (progn (fat-select (& bx 255) 1) (= (rd (+ (fat-origin) 21)) 248))))
    (9 (? (not (drive-present (& bx 255))) -15
         (progn (cpu-set 2 (? (external-disk (drive-id (& bx 255))) 0x0840 0x0842)) 0)))
    (14 (drv-active (& bx 255)))
    (13 (case cx
          (0x0860 (drv-parameters (& bx 255) (data-address dx)))
          ((0x0866 0x0846) (media-id (& bx 255) (= cx 0x0846) (data-address dx)))
          (otherwise -1)))
    (otherwise
      (cond ((= (slot bx) 255) -6)
            ((and (= (device bx) 7) (or (= al 2) (= al 3)))
             (smart-ioctl al cx (data-address dx)))
            ((and (= (device bx) 8) (or (= al 2) (= al 3))) cx)
            ((and (>= (device bx) 7) (= al 6)) 255)
            ((and (>= (device bx) 7) (= al 7)) 511)
            ((= al 6)
             (cond ((handle-entry bx) (? (< (handle-pos bx) (fat-length (handle-entry bx))) 255 0))
                   ((= (device bx) 5) (? (< (handle-pos bx) pipe-size) 255 0))
                   ((= (device bx) 2) 255)
                   ((or (< pending-start pending-end) (serial-ready) (keyboard-ready)) 255)
                   (t 0)))
            ((= al 7) 255)
            ((= al 10) (cpu-set 2 (rd16 (handle-status bx))) 0x4400)
            ((= al 1) (set-device-info bx dx))
            ((= al 0) (device-info bx))
            (t -1)))))

; dos/file.asm createtempfile appends a separator and an eight-digit
; hexadecimal time to the caller's directory. keep room for the final nul.
(type temp-leaf (-> (i64 i64) (<?> i64)))
(fn temp-leaf (path n)
  (cond ((> n 119) (<-> 3))
        ((rd (+ path n)) (musttail temp-leaf path (+ n 1)))
        ((and n (fat-separator (rd (+ path (- n 1))))) (pure n))
        ((= n 119) (<-> 3))
        (t (<+> (+ n 1)))))

; a collision advances one hundredth locally even on a coarse host clock.
; check existence before creating so an existing file is never truncated.
(fn temp-create ((path i64) (leaf i64) (attr i64) (now i64)) -> i64
  (let ((stamp (temp-stamp now)))
    (dotimes (i 8)
      (wr (+ leaf i) (temp-digit (& (ash stamp (- (* i 4) 28)) 15))))
    (let ((key (fat-resolve path 0)))
      (cond ((< key 0) -3)
            ((fat-find path key) (musttail temp-create path leaf attr (temp-next now)))
            (t (file-open path 2 attr 1))))))

(fn temp-file ((path i64) (attr i64) (offset i64)) -> i64
  (cond ((& attr (! 39)) -5)
        ((not (guest-span path 128)) -3)
        (t (match (>>= (temp-leaf path 0)
                   (lambda (n) (? (> (+ offset n 9) 65536) (<-> 3) (<+> n))))
             ((<-> err) (- 0 err))
             ((<+> n)
               (let ((leaf (+ path n)))
                 (when (= (rd (- leaf 1)) 0) (wr (- leaf 1) 92))
                 (wr (+ leaf 8) 0)
                 (refresh-clock)
                 (temp-create path leaf attr ticks)))))))
