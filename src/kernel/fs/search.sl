; Copyright (c) 2026 David Lucius Severus

; the first twenty one bytes belong to the search continuation
; store an ordinal so resuming from a copied dta never trusts a guest pointer
(fn search-start ((buf i64) (name i64) (attr i64)) -> i64
  (block fail
    (let* ((split (do ((i 0 (+ i 1))
                       (last 0 (let ((c (rd (+ name i))))
                                 (? (or (fat-separator c) (= c 58)) (+ i 1) last))))
                       ((or (= i 128) (= (rd (+ name i)) 0)) last)))
           (p (+ name split)))
      (when (> split 115) (return fail 0))
      (copy-bytes 0x931000 name split) (wr (+ 0x931000 split) 0)
      (let ((dir (? split (fat-resolve 0x931000 1) (fat-cwd))))
        (when (< dir 0) (return fail 0))
        (wr16 (+ buf 18) dir) (wr (+ buf 20) volume-id))
      (zero-bytes buf 18)
      (wr (+ buf 4) attr)
      (dotimes (i 13)
        (let ((c (rd (+ p i))))
          (when (= c 0) (return fail 1))
          (wr (+ buf 5 i) c)))
      0)))
(fn search-emit ((buf i64) (entry i64) (index i64)) -> i64
  (wr32 buf (+ index 1))
  (wr (+ buf 21) (fat-attr entry))
  (copy-bytes (+ buf 22) (+ entry 22) 4)
  (wr32 (+ buf 26) (fat-length entry))
  (fat-name entry (+ buf 30)) 0)
(fn search-in-directory ((first i64) (path i64) (attr i64)) -> i64
  (block done
    (auto buf (cpu-address (ash dta -16) dta))
    (unless (guest-span buf 43) (return done -3))
    (when (and first (= (search-start buf path attr) 0)) (return done -3))
    (wr (+ buf 17) 0)
    (let ((id (rd (+ buf 20))))
      (fat-choose (? (mounted-volume id) id 1)))
    (auto dir (rd16 (+ buf 18)))
    (when (< (fat-chain dir) 0) (return done -3))
    (when (= (rd (+ buf 4)) 8)
      (let ((entry (volume-entry)))
        (? (and entry (= dir 0) (= (rd32 buf) 0) (pattern-match (+ buf 5) entry))
          (return done (search-emit buf entry 0)) (return done -18))))
    (let ((start (rd32 buf)) (exclude (& 22 (! (rd (+ buf 4))))))
      (do ((entry (fat-visible (fat-begin dir)) (fat-next entry)) (index 0 (+ index 1)))
          ((= entry 0) -18)
        (when (and (>= index start) (= (& (fat-attr entry) exclude) 0)
                   (pattern-match (+ buf 5) entry))
          (return done (search-emit buf entry index)))))))

; findnext uses the directory and ordinal saved by the successful findfirst.
(fn search-candidate ((attr i64) (name i64)) -> i64
  (= (search-in-directory 1 name attr) 0))
(fn dos-search ((first i64) (path i64) (attr i64)) -> i64
  (? (and first (not (guest-span path 128))) -3
    (let ((rc (search-in-directory first path attr)))
      (? (and first (< rc 0) (append-search path 1 (partial search-candidate attr))) 0 rc))))

; the command processor includes hidden and system names in existence tests
(fn path-exists ((path i64)) -> i64
  (block found
    (auto tail (path-leaf path))
    (unless (wildcard tail)
      (return found (/= (fat-lookup path) 0)))
    (copy-bytes 0x931000 path (- tail path)) (wr (+ 0x931000 (- tail path)) 0)
    (auto dir (? (= path tail) (fat-cwd) (fat-resolve 0x931000 1)))
    (when (< dir 0) (return found 0))
    (do ((entry (fat-visible (fat-begin dir)) (fat-next entry))) ((= entry 0) 0)
      (when (and (= (& (fat-attr entry) 16) 0) (pattern-match tail entry)) (return found 1)))))
