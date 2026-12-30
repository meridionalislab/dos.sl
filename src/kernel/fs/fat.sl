; Copyright (c) 2026 David Lucius Severus

; dos fat allocation and directory services
; the loader copies the first volume to the identity mapped ram disk
; directory handles are addresses of live short entries

(include "fat-rules.sl")
(include "drives.sl")
(include "../../programs/fastopen/fast-rules.sl")
(include "../../drivers/smartdrv/smart-cache.sl")
(static fast-plan i64 (declare (mutable)) 0)
(static fast-files i64 (declare (mutable)) 0)
(static fast-runs i64 (declare (mutable)) 0)
(static fast-tick i64 (declare (mutable)) 0)
(fn fast-purge () -> i64 (set fast-files 0) (set fast-runs 0) 0)
(fn fixed-media () -> i64 (= (rd (+ (fat-base) 21)) 248))
(include "handle-rules.sl")

(static fat-kind i64 (declare (mutable)) 0)
(static sector-bytes i64 (declare (mutable)) 0)
(static disk-sectors i64 (declare (mutable)) 0)
(static fat-table i64 (declare (mutable)) 0)
(static fat-stride i64 (declare (mutable)) 0)
(static fat-copies i64 (declare (mutable)) 0)
(static fat-root i64 (declare (mutable)) 0)
(static fat-root-end i64 (declare (mutable)) 0)
(static fat-data i64 (declare (mutable)) 0)
(static fat-unit i64 (declare (mutable)) 0)
(static fat-limit i64 (declare (mutable)) 0)

; check the boot parameter block before publishing the volume
; keep reserved cluster numbers out of the allocation range
(fn fat-geometry ((base i64) (bytes i64)) -> i64
  (declare (noinline))
  (block done
    (when (or (< bytes 512) (> bytes (fat-capacity))) (return done 0))
    (auto sector (rd16 (+ base 11)))
    (auto span (rd (+ base 13)))
    (auto reserved (rd16 (+ base 14)))
    (auto copies (rd (+ base 16)))
    (auto entries (rd16 (+ base 17)))
    (auto small (rd16 (+ base 19)))
    (auto sectors (? (= small 0) (rd32 (+ base 32)) small))
    (auto stride (* (rd16 (+ base 22)) sector))
    (when (or (< sector (? (>= base 0x3000000) 128 512)) (> sector 4096) (/= (& sector (- sector 1)) 0)
              (= span 0) (/= (& span (- span 1)) 0) (= reserved 0)
              (= copies 0) (> copies 4) (= entries 0) (= stride 0)
              (> (* sectors sector) bytes))
      (return done 0))
    (auto table (+ base (* reserved sector)))
    (auto root (+ table (* stride copies)))
    (auto data (+ root (* sector (fat-ceil (* entries 32) sector))))
    (auto unit (* sector span))
    ; at a fat12 sector boundary the ramdrive sizing loop can alternate
    ; between two sizes. keep the final bpb, but never let a link touch
    ; the first root entry. external images still require a complete fat.
    (auto total (/ (- (+ base (* sectors sector)) data) unit))
    (auto clusters (? (>= base 0x3000000)
                     (fat-lesser total (- (/ (* 2 stride) 3) 2)) total))
    (when (< clusters 1) (return done 0))
    (auto bits (? (>= base 0x3000000) 12 (fat-bits clusters)))
    (when (> (+ (fat-offset bits (+ clusters 1)) 2) stride) (return done 0))
    (when (or (/= (rd table) (rd (+ base 21)))
              (/= (rd16 (+ table 1)) 65535))
      (return done 0))
    ; a damaged mirror cannot be repaired by publishing individual links
    (dotimes (copy (- copies 1))
      (auto mirror (+ table (* stride (+ copy 1))))
      (dotimes (i stride)
        (unless (= (rd (+ table i)) (rd (+ mirror i))) (return done 0))))
    (set fat-table table)
    (set fat-stride stride)
    (set fat-copies copies)
    (set fat-root root)
    (set fat-root-end (+ root (* entries 32)))
    (set fat-data data)
    (set fat-unit unit)
    (set fat-limit (fat-lesser (+ clusters 2) (? (= bits 12) 4080 65520)))
    (set sector-bytes sector) (set disk-sectors sectors)
    (set fat-kind bits)
    bits))

; cache only validated bpb fields. entry pointers identify their owning
; volume across redirection, cross-drive copies and interleaved file handles.
(fn fat-cache ((p i64)) -> i64
  (wr32 (+ p 0) fat-kind)
  (wr32 (+ p 4) sector-bytes)
  (wr32 (+ p 8) disk-sectors)
  (wr32 (+ p 12) fat-table)
  (wr32 (+ p 16) fat-stride)
  (wr32 (+ p 20) fat-copies)
  (wr32 (+ p 24) fat-root)
  (wr32 (+ p 28) fat-root-end)
  (wr32 (+ p 32) fat-data)
  (wr32 (+ p 36) fat-unit)
  (wr32 (+ p 40) fat-limit)
  fat-kind)
(fn fat-choose ((id i64)) -> i64
  (declare (noinline))
  (when (and (/= id volume-id) (mounted-volume id))
    (fast-purge)
    (let ((p (+ 0x9e5100 (* (volume-slot id) 64))))
      (set fat-kind (rd32 (+ p 0)))
      (set sector-bytes (rd32 (+ p 4)))
      (set disk-sectors (rd32 (+ p 8)))
      (set fat-table (rd32 (+ p 12)))
      (set fat-stride (rd32 (+ p 16)))
      (set fat-copies (rd32 (+ p 20)))
      (set fat-root (rd32 (+ p 24)))
      (set fat-root-end (rd32 (+ p 28)))
      (set fat-data (rd32 (+ p 32)))
      (set fat-unit (rd32 (+ p 36)))
      (set fat-limit (rd32 (+ p 40)))
      (set volume-id id)))
  volume-id)
(fn fat-select ((id i64) (root i64)) -> i64
  (fat-choose (row-volume (drive-row id) root)))
(fn fat-own ((entry i64)) -> i64
  (fat-choose (cond ((>= entry 0x3400000) (rd 0x9e53e4)) ((>= entry 0x3000000) (rd 0x9e53e3))
                    ((>= entry 0x2000000) 2) (t 1))))
; sector replacement expires all directory references, including aliases
; rooted under a join. revalidate the bpb and both fats before publishing b.
(fn fat-forget-paths () -> i64
  (smart-clear) (fast-purge) (fat-choose 1)
  (zero-bytes 0x9e0000 3456) (set default-drive 0) (set fat-directory 0)
  (set joined 0) (set join-point 0) (set join-host 0) 0)

(fn fat-forget-secondary () -> i64
  (fat-forget-paths)
  (wr32 0x9e5180 0)
  (when (= physical-count 2) (set physical-count 1)) 0)
(fn fat-reload-secondary () -> i64
  (fat-forget-secondary)
  (when (fat-geometry 0x2000000 (* 512 (disk-secondary)))
    (fat-cache 0x9e5180)
    (when (< physical-count 2) (set physical-count 2))
    (set volume-id 2) (fat-choose 1))
  (mounted-volume 2))

(fn fat-mount ((bytes i64)) -> i64
  (set fat-kind 0) (set fat-root 0) (set fat-root-end 0)
  (zero-bytes 0x9e53c0 928)
  (set volume-id 1) (set physical-count 1)
  (when (fat-geometry (fat-base) bytes)
    (fat-cache 0x9e5140)
    (fat-reload-secondary))
  fat-kind)

; absolute writes can invalidate the mirrors after mount.
(fn fat-consistent () -> i64
  (block done
    (when (or (= fat-kind 0) (> fat-limit 8192)
              (/= (rd fat-table) (rd (+ (fat-origin) 21))) (/= (rd16 (+ fat-table 1)) 65535))
      (return done 0))
    (dotimes (copy (- fat-copies 1))
      (auto other (+ fat-table (* fat-stride (+ copy 1))))
      (dotimes (i fat-stride)
        (unless (= (rd (+ fat-table i)) (rd (+ other i))) (return done 0))))
    1))

(fn fat-cluster ((n i64)) -> i64
  (+ fat-data (* (- n 2) fat-unit)))

(fn fat-link ((n i64)) -> i64
  (fat-unpack fat-kind n (rd16 (smart-window (+ fat-table (fat-offset fat-kind n)) 2))))

(fn fat-mark ((n i64) (value i64)) -> i64
  (set fast-runs 0)
  (unless value (set fast-files 0))
  (auto offset (fat-offset fat-kind n))
  (dotimes (i fat-copies)
    (auto p (+ fat-table offset (* i fat-stride)))
    (wr16 p (fat-pack fat-kind n (rd16 p) value)))
  value)

; the bound rejects cyclic chains without modifying a single link
(fn fat-walk ((n i64) (length i64)) -> i64
  (? (or (< n 2) (>= n fat-limit) (>= length (- fat-limit 2))) -1
    (let ((after (fat-link n)))
      (? (fat-end fat-kind after) (+ length 1)
        (musttail fat-walk after (+ length 1))))))

(fn fat-chain ((start i64)) -> i64 (? (= start 0) 0 (fat-walk start 0)))

(fn fat-count-free ((n i64) (count i64)) -> i64
  (? (>= n fat-limit) count
    (musttail fat-count-free (+ n 1) (? (= (fat-link n) 0) (+ count 1) count))))

(fn fat-available () -> i64 (fat-count-free 2 0))

(fn fat-free () -> i64
  (? (= fat-kind 0) 0 (* (fat-available) fat-unit)))

; callers reserve capacity and validate the old chain before editing it
(fn fat-release ((n i64)) -> i64
  (? (or (< n 2) (>= n fat-limit)) 1
    (let ((after (fat-link n)))
      (fat-mark n 0)
      (musttail fat-release after))))

(fn fat-reserve ((n i64) (head i64) (last i64) (left i64)) -> i64
  (? (>= n fat-limit) 0
    (? (/= (fat-link n) 0)
      (musttail fat-reserve (+ n 1) head last left)
      (let ((first (? (= head 0) n head)))
        (unless (= last 0) (fat-mark last n))
        (? (= left 1)
          (progn
            (fat-mark n (? (= fat-kind 12) 4095 65535))
            first)
          (musttail fat-reserve (+ n 1) first n (- left 1)))))))

(fn fat-allocate ((tail i64) (count i64)) -> i64 (fat-reserve 2 0 tail count))

(fn fat-tail ((n i64)) -> i64
  (auto after (fat-link n))
  (? (fat-end fat-kind after) n (musttail fat-tail after)))

(fn fat-attr ((entry i64)) -> i64 (rd (+ entry 11)))
(fn fat-head ((entry i64)) -> i64 (rd16 (+ entry 26)))
(fn fat-length ((entry i64)) -> i64 (rd32 (+ entry 28)))
(fn fat-cwd () -> i64 (fat-select 0 0) fat-directory)

; the root has a fixed entry count and no cluster chain
(fn fat-begin ((dir i64)) -> i64
  (? (= dir 0) fat-root (fat-cluster dir)))

(fn fat-step ((entry i64)) -> i64
  (fat-own entry)
  (auto after (+ entry 32))
  (? (< entry fat-data)
    (? (< after fat-root-end) after 0)
    (? (/= (% (- after fat-data) fat-unit) 0) after
      (let ((n (fat-link (+ 2 (/ (- entry fat-data) fat-unit)))))
        (? (and (>= n 2) (< n fat-limit)) (fat-cluster n) 0)))))

(fn fat-visible ((entry i64)) -> i64
  (? (or (= entry 0) (= (rd entry) 0)) 0
    (? (or (= (rd entry) 229) (/= (& (fat-attr entry) 8) 0))
      (musttail fat-visible (fat-step entry))
      entry)))

(fn fat-first () -> i64
  (? (= fat-kind 0) 0 ((>> fat-begin fat-visible) (fat-cwd))))

(fn fat-next ((entry i64)) -> i64
  (? (or (= fat-kind 0) (= entry 0)) 0 ((>> fat-step fat-visible) entry)))

; pass zero as destination to measure the name without writing it
(fn fat-render ((entry i64) (dest i64) (i i64) (length i64)) -> i64
  (? (= i 11)
    (progn (unless (= dest 0) (wr (+ dest length) 0)) length)
    (let ((ch (rd (+ entry i))))
      (? (= ch 32) (musttail fat-render entry dest (+ i 1) length)
        (let ((pos (? (= i 8) (+ length 1) length)))
          (unless (= dest 0)
            (when (= i 8) (wr (+ dest length) 46))
            (wr (+ dest pos) (? (and (= i 0) (= ch 5)) 229 ch)))
          (musttail fat-render entry dest (+ i 1) (+ pos 1)))))))

(fn fat-name ((entry i64) (dest i64)) -> i64 (fat-render entry dest 0 0))

(fn fat-separator ((ch i64)) -> i64 (or (= ch 47) (= ch 92)))

(fn fat-illegal ((ch i64)) -> i64
  (or (<= ch 32) (= ch 34) (= ch 42) (= ch 43) (= ch 44)
      (and (>= ch 58) (<= ch 63)) (= ch 91) (= ch 93) (= ch 124)))

(fn fat-component ((dir i64) (path i64) (start i64) (length i64)) -> i64
  (block done
    (when (or (< length 1) (> length 12)) (return done -1))
    (auto dot (block found
      (dotimes (i length)
        (auto ch (rd (+ path start i)))
        (when (fat-illegal ch) (return done -1))
        (when (= ch 46) (return found i)))
      length))
    (when (or (= dot 0) (> dot 8)) (return done -1))
    (auto ext (? (= length dot) 0 (- length dot 1)))
    (when (> ext 3) (return done -1))
    (dotimes (i ext)
      (auto ch (rd (+ path start dot 1 i)))
      (when (or (= ch 46) (fat-illegal ch)) (return done -1)))
    (fat-key dir start dot ext)))

(fn fat-key-byte ((path i64) (key i64) (i i64)) -> i64
  (auto p (+ path (fat-start key)))
  (auto base (fat-stem key))
  (? (< i 8)
    (? (>= i base) 32
      (let ((ch ((>> rd fold-case) (+ p i))))
        (? (and (= i 0) (= ch 229)) 5 ch)))
    (? (>= (- i 8) (fat-suffix key)) 32
      ((>> rd fold-case) (+ p base 1 (- i 8))))))

(fn fat-match ((entry i64) (path i64) (key i64)) -> i64
  (block done
    (dotimes (i 11)
      (unless (= ((>> rd fold-case) (+ entry i)) (fat-key-byte path key i))
        (return done 0)))
    1))

(fn fat-search ((entry i64) (path i64) (key i64)) -> i64
  (? (or (= entry 0) (fat-match entry path key)) entry
    (musttail fat-search (fat-next entry) path key)))

(include "../../programs/fastopen/fast-cache.sl")
(fn fat-find ((path i64) (key i64)) -> i64
  (? (< key 0) 0 (fast-find path key)))

(fn fat-parent ((dir i64)) -> i64
  (block done
    (when (= dir 0) (return done 0))
    (auto up (+ (fat-cluster dir) 32))
    (when (or (/= (rd16 up) 0x2e2e) (= (& (fat-attr up) 16) 0)) (return done -1))
    (auto parent (fat-head up))
    (? (< (fat-chain parent) 0) -1 parent)))

(fn fat-descend ((dir i64) (path i64) (start i64) (length i64)) -> i64
  (block done
    (when (= length 0) (return done dir))
    (when (= (rd (+ path start)) 46)
      (when (= length 1) (return done dir))
      (when (and (= length 2) (= (rd (+ path start 1)) 46))
        (return done (fat-parent dir))))
    (auto entry (fat-find path (fat-component dir path start length)))
    (when (or (= entry 0) (= (& (fat-attr entry) 16) 0)) (return done -1))
    (auto child (fat-head entry))
    (? (and (> (fat-chain child) 0) (= (fat-parent child) dir)) child -1)))

; return a directory for chdir or a validated search key for a file
(fn fat-follow ((row i64) (dir i64) (path i64) (start i64) (length i64)) -> i64
  (let ((parent (and (= length 2) (= (rd16 (+ path start)) 0x2e2e))))
    (cond ((and (= volume-id (row-volume row 1))
                (subst-above (rd row) (rd16 (+ row 2)) dir parent)) -1)
          ((and parent (= dir 0) (= volume-id joined)) (fat-choose join-host) join-parent)
          (t (let ((child (fat-descend dir path start length)))
               (? (join-cross join-point join-host volume-id child)
                 (progn (fat-choose joined) 0) child))))))
(fn fat-path ((path i64) (dir i64) (start i64) (i i64) (directory i64) (row i64)) -> i64
  (? (or (< dir 0) (>= i 128)) -1
    (let ((ch (rd (+ path i))) (length (- i start)))
      (? (= ch 0)
        (? directory
          (fat-follow row dir path start length)
          (fat-component dir path start length))
        (? (fat-separator ch)
          (musttail fat-path path (fat-follow row dir path start length) (+ i 1) (+ i 1) directory row)
          (musttail fat-path path dir start (+ i 1) directory row))))))

(fn fat-resolve ((path i64) (directory i64)) -> i64
  (declare (noinline))
  (block done
    (when (or (= fat-kind 0) (= path 0) (= (rd path) 0)) (return done -1))
    (auto drive (= (rd (+ path 1)) 58))
    (when (and drive (/= (drive-letter (rd path)) 1)) (return done -1))
    (auto start (? drive 2 0))
    (auto row (drive-row (drive-of path)))
    (auto root (fat-separator (rd (+ path start))))
    (fat-choose (row-volume row root))
    (auto dir (rd16 (+ row (? root 2 4))))
    (fat-path path dir start start directory row)))

(fn fat-lookup ((name i64)) -> i64
  ; for functions, <*> passes name to both sides. fat-find receives
  ; name and the search key that fat-resolve builds from it.
  ((<*> fat-find (lambda (path) (fat-resolve path 0))) name))

(fn fat-reverse ((p i64) (length i64)) -> i64
  (dotimes (i (/ length 2))
    (auto a (+ p i))
    (auto b (+ p (- length (+ 1 i))))
    (auto ch (rd a))
    (wr a (rd b))
    (wr b ch))
  length)

; rebuild the absolute path from parent links so a rename is immediately visible
(fn fat-child ((entry i64) (dir i64)) -> i64
  (? (or (= entry 0) (and (= (fat-head entry) dir) (/= (& (fat-attr entry) 16) 0)
                            (/= (rd entry) 46))) entry
    (musttail fat-child (fat-next entry) dir)))

(fn fat-rise ((dir i64) (dest i64) (length i64) (root i64)) -> i64
  (? (= dir root)
    (? (= dest 0) length
      (progn
        (wr (+ dest length) 0)
        (fat-reverse dest length)))
    (let* ((parent (fat-parent dir))
           (entry (? (< parent 0) 0 (fat-child ((>> fat-begin fat-visible) parent) dir)))
           (count (? (= entry 0) 0 (fat-name entry 0)))
           (p (+ dest length)))
      (? (or (= count 0) (> (+ length count 1) 127)) 0
        (progn
          (unless (= dest 0)
            (fat-name entry p)
            (fat-reverse p count)
            (wr (+ p count) 92))
          (musttail fat-rise parent dest (+ length count 1) root))))))

(fn fat-ascend ((dir i64) (dest i64) (length i64)) -> i64 (fat-rise dir dest length 0))
(fn fat-chdir ((name i64)) -> i64
  (let ((dir (fat-resolve name 1)))
    (let* ((row (drive-row (drive-of name))) (n (? (> dir 0) (fat-ascend dir 0 0) 0)))
      (? (or (< dir 0) (and dir (= n 0)) (> (+ n (? (= volume-id joined) join-length 0)) 127)) 0
        (progn (wr16 (+ row 4) dir) (wr (+ row 6) volume-id) (refresh-cwd) 1)))))

; logical names retain the mount point. truename calls fat-ascend instead.
(fn fat-logical ((row i64) (dir i64) (dest i64)) -> i64
  (let ((root (rd16 (+ row 2))))
    (cond ((= fat-kind 0) (wr dest 0) 0)
          ((and (= volume-id joined) (/= (row-volume row 1) joined))
            (let* ((top (progn (fat-choose join-host) (fat-rise join-point dest 0 root)))
                   (n (progn (fat-choose joined) (fat-ascend dir 0 0))))
              (? (> (+ top n) 127) (progn (wr dest 0) 0)
                (+ top (fat-ascend dir (+ dest top) 0)))))
          ((= dir root) (wr16 dest 92) 1)
          (t (fat-rise dir dest 0 root)))))
(fn fat-drive-cwd ((id i64) (dest i64)) -> i64
  (fat-select id 0)
  (fat-logical (drive-row id) (drive-current id) dest))
(fn fat-getcwd ((dest i64)) -> i64 (fat-drive-cwd 0 dest))

; check the full chain before a transfer or a destructive operation
(fn fat-file ((entry i64)) -> i64
  (declare (noinline))
  (when entry (fat-own entry))
  (block done
    (when (or (= fat-kind 0) (< entry fat-root)
              (>= entry (+ fat-data (* (- fat-limit 2) fat-unit)))
              (/= (% entry 32) 0) (= (rd entry) 0) (= (rd entry) 229)
              (/= (& (fat-attr entry) 24) 0))
      (return done -1))
    (auto units (|> entry fat-head fat-chain))
    (? (= units (fat-ceil (fat-length entry) fat-unit)) units -1)))

(fn fat-transfer ((n i64) (offset i64) (buffer i64) (bytes i64) (writing i64)) -> i64
  (declare (noinline))
  (? (= bytes 0) 1
    (? (>= offset fat-unit)
      (musttail fat-transfer (fast-seek n (/ offset fat-unit)) (% offset fat-unit) buffer bytes writing)
      (let* ((amount (fat-portion fat-unit offset bytes))
             (pos (+ (fat-cluster n) offset)) (disk (smart-window pos amount)))
        (cond ((= writing 2) (zero-bytes disk amount))
              (writing (copy-bytes disk buffer amount))
              (t (copy-bytes buffer disk amount)))
        (musttail fat-transfer (fat-link n) 0 (+ buffer amount) (- bytes amount) writing)))))

(fn fat-read ((entry i64) (offset i64) (dest i64) (count i64)) -> i64
  (declare (noinline))
  (block done
    (when (or (< offset 0) (< count 0) (< (fat-file entry) 0)) (return done -1))
    (auto length (fat-length entry))
    (when (or (>= offset length) (= count 0)) (return done 0))
    (when (= dest 0) (return done -1))
    (auto bytes (stream-size offset count length))
    (fat-transfer (fat-head entry) offset dest bytes 0)
    bytes))

; a fixed root cannot grow and an extended directory needs a cluster of its own
(fn fat-vacant ((entry i64)) -> i64
  (? (or (= entry 0) (= (rd entry) 0) (= (rd entry) 229)) entry
    (musttail fat-vacant (fat-step entry))))

(fn fat-slot ((dir i64) (needed i64)) -> i64
  (declare (noinline))
  (block done
    (auto space (fat-available))
    (when (< space needed) (return done 0))
    (auto entry (fat-vacant (fat-begin dir)))
    (when (/= entry 0)
      (when (= (rd entry) 0)
        (auto after (fat-step entry))
        (unless (= after 0) (wr after 0)))
      (return done entry))
    (when (or (= dir 0) (= needed space)) (return done 0))
    (auto fresh (fat-cluster (fat-allocate (fat-tail dir) 1)))
    (zero-bytes fresh fat-unit)
    fresh))

(fn fat-save-key ((entry i64) (path i64) (key i64)) -> i64
  (dotimes (i 11) (wr (+ entry i) (fat-key-byte path key i)))
  entry)

; use the dos epoch until the clock service supplies a packed date and time
(static fat-date i64 (declare (mutable)) 33)
(static fat-time i64 (declare (mutable)) 0)

(fn fat-clock ((date i64) (time i64)) -> i64
  (set fat-date (& date 65535))
  (set fat-time (& time 65535)))

(fn fat-stamp ((entry i64) (head i64) (length i64)) -> i64
  (auto attr (fat-attr entry))
  (unless (& attr 16) (wr (+ entry 11) (| attr 32)))
  (wr16 (+ entry 22) fat-time)
  (wr16 (+ entry 24) fat-date)
  (wr16 (+ entry 26) head)
  (wr32 (+ entry 28) length)
  1)

(fn fat-trim ((n i64) (keep i64)) -> i64
  (auto after (fat-link n))
  (? (> keep 1) (musttail fat-trim after (- keep 1))
    (progn
      (fat-mark n (? (= fat-kind 12) 4095 65535))
      (fat-release after))))

; handle writes of zero bytes truncate at the cursor and keep the prefix
; the caller checks capacity before changing the old chain
(fn fat-resize ((head i64) (used i64) (units i64) (preserve i64)) -> i64
  (cond ((= units 0) (fat-release head) 0)
        ((= head 0) (fat-allocate 0 units))
        ((= preserve 0) (fat-release head) (fat-allocate 0 units))
        ((< units used) (fat-trim head units) head)
        ((> units used) (fat-allocate (fat-tail head) (- units used)) head)
        (t head)))

; update a run of bytes at a record offset and preserve the rest of the file
; a zero byte request sets the length and must fit in full
(fn fat-update ((entry i64) (offset i64) (src i64) (count i64)) -> i64
  (? (or (= entry 0) (& (fat-attr entry) 1)) -1 (fat-write-open entry offset src count)))

; dos checks access when opening the handle. a read-only directory attribute
; applies to the next open, including when a creator requested that attribute.
(fn fat-write-open ((entry i64) (offset i64) (src i64) (count i64)) -> i64
  (declare (noinline))
  (block done
    (auto used (fat-file entry))
    (when (or (< used 0) (< offset 0) (> offset (fat-capacity))
              (< count 0) (and count (= src 0)))
      (return done -1))
    (auto old (fat-length entry))
    (auto owned (* used fat-unit))
    (auto limit (? (<= (+ offset count) owned) owned (+ owned (fat-free))))
    (when (or (> offset limit) (and count (= offset limit))) (return done -1))
    (auto amount (fat-lesser count (- limit offset)))
    (auto end (+ offset amount))
    (auto length (? (and count (< end old)) old end))
    (auto head (fat-resize (fat-head entry) used (fat-ceil length fat-unit) 1))
    (when (> offset old) (fat-transfer head old 0 (- offset old) 2))
    (fat-transfer head offset src amount 1)
    (fat-stamp entry head length)
    amount))

(fn fat-new ((path i64) (key i64) (units i64)) -> i64
  (auto entry (fat-slot (fat-dir key) units))
  (unless (= entry 0)
    (zero-bytes entry 32)
    (fat-save-key entry path key))
  entry)

(fn fat-write-entry ((name i64) (src i64) (count i64) (append i64)) -> i64
  (declare (noinline))
  (block done
    (when (or (< count 0) (> count (fat-capacity)) (and (> count 0) (= src 0)))
      (return done 0))
    (auto key (fat-resolve name 0))
    (when (< key 0) (return done 0))
    (auto old (fat-find name key))
    (auto used (? (= old 0) 0 (fat-file old)))
    (when (or (< used 0) (and (/= old 0) (/= (& (fat-attr old) 1) 0))) (return done 0))
    (auto offset (? (and append (/= old 0)) (fat-length old) 0))
    (auto length (+ offset count))
    (auto units (fat-ceil length fat-unit))
    (when (and (/= old 0) (> units (+ used (fat-available)))) (return done 0))
    (auto entry (? (= old 0) (fat-new name key units) old))
    (when (= entry 0) (return done 0))
    (auto head (fat-resize (fat-head entry) used units append))
    (fat-transfer head offset src count 1)
    (fat-stamp entry head length)
    entry))

(fn fat-write ((name i64) (src i64) (count i64) (append i64)) -> i64
  (/= (fat-write-entry name src count append) 0))

(fn fat-erase ((name i64)) -> i64
  (block done
    (auto entry (fat-lookup name))
    (when (or (< (fat-file entry) 0) (/= (& (fat-attr entry) 1) 0)) (return done 0))
    (fat-release (fat-head entry))
    (wr entry 229)
    1))

; caller has resolved both names on one volume and checked sharing.
; publish a new name only after the entire directory entry fits.
; return its address so a live handle can follow a cross-directory move.
(fn fat-rename ((entry i64) (key i64) (name i64) (dest i64)) -> i64
  (declare (noinline))
  (let ((folder (& (fat-attr entry) 16)) (head (fat-head entry)))
    (cond ((or (not (fat-consistent)) (fat-find name dest)) 0)
          ((? folder
             (or (/= (fat-dir key) (fat-dir dest)) (< (fat-chain head) 1)
                 (/= (fat-parent head) (fat-dir key)) (drive-busy head 1))
             (< (fat-file entry) 0)) 0)
          ((= (fat-dir key) (fat-dir dest)) (fat-save-key entry name dest))
          (t (let ((fresh (fat-slot (fat-dir dest) 0)))
               (? fresh
                 (progn (copy-bytes fresh entry 32) (fat-save-key fresh name dest)
                        (wr entry 229) fresh) 0))))))

(fn fat-dot ((entry i64) (head i64) (dots i64)) -> i64
  (dotimes (i 11) (wr (+ entry i) (? (< i dots) 46 32)))
  (wr (+ entry 11) 16)
  (fat-stamp entry head 0))

(fn fat-mkdir ((name i64)) -> i64
  (declare (noinline))
  (block done
    (auto key (fat-resolve name 0))
    (when (or (< key 0) (/= (fat-find name key) 0)) (return done 0))
    (auto entry (fat-new name key 1))
    (when (= entry 0) (return done 0))
    (auto head (fat-allocate 0 1))
    (auto data (fat-cluster head))
    (zero-bytes data fat-unit)
    (fat-dot data head 1)
    (fat-dot (+ data 32) (fat-dir key) 2)
    (wr (+ entry 11) 16)
    (fat-stamp entry head 0)))

(fn fat-rmdir ((name i64)) -> i64
  (declare (noinline))
  (block done
    (auto key (fat-resolve name 0))
    (when (< key 0) (return done 0))
    (auto entry (fat-find name key))
    (when (or (= entry 0) (/= (& (fat-attr entry) 17) 16)) (return done 0))
    (auto head (fat-head entry))
    (when (or (drive-busy head 1) (< (fat-chain head) 1)
              (/= (fat-parent head) (fat-dir key)))
      (return done 0))
    (auto data (fat-cluster head))
    (when (or (/= (rd16 data) 0x202e) (/= (fat-head data) head)
              (/= (fat-visible (+ data 64)) 0))
      (return done 0))
    (fat-release head)
    (wr entry 229)
    1))

(fn walk-begin () -> i64 (zero-bytes 0x955000 4096))

; a bit per cluster prevents repeated descent through damaged directory links
(fn walk-mark ((dir i64)) -> i64
  (let* ((slot (+ 0x955000 (/ dir 8))) (old (rd slot)) (bit (ash 1 (% dir 8))))
    (wr slot (| old bit))
    (= (& old bit) 0)))
