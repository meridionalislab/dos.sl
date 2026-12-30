; Copyright (c) 2026 David Lucius Severus

; driver.sys exposes the selected removable disk under its own letter.
; validate the full request before publishing the next block device.
(include "driver-rules.sl")
(static config-driver (Str 16) "DRIVER.SYS")
(static drv-loaded (Str 48) "Loaded External Disk Driver for Drive ")
(static drv-none (Str 24) "No drive specified")
(static drv-extra (Str 24) "Too many parameters")
(static drv-bad (Str 16) "Invalid switch")
(static drv-number (Str 32) "Required parameter missing")
(static drv-format (Str 16) "Parse Error 9")
(static drv-limit (Str 40) "Parameter value not in allowed range")
(static drv-choice (Str 32) "Parameter value not allowed")
(static drv-line (Str 32) "\r\nError in CONFIG.SYS line ")
(static drv-full (Str 40) "Too many block devices")

(fn drv-end ((p i64)) -> i64
  (do ((q p (+ q 1))) ((or (ram-space (rd q)) (= (rd q) 47) (= (rd q) 0)) q)))

; ten bits per numeric option. store d and f one higher so a valid
; zero is distinct from an omitted switch. c has no numeric argument.
(fn drv-get ((bits i64) (slot i64)) -> i64 (& (ash bits (* -10 slot)) 1023))
(type drv-parse (-> (i64 i64) (<?> i64)))
(fn drv-parse (p bits)
  (cond ((= (rd p) 0) (? (drv-get bits 0) (pure bits) (<-> (addr drv-none))))
        ((ram-space (rd p)) (musttail drv-parse (+ p 1) bits))
        ((/= (rd p) 47) (<-> (? bits (addr drv-extra) (addr drv-none))))
        (t (let* ((slot (drv-slot (fold-case (rd (+ p 1)))))
                  (end (drv-end (+ p 1))) (field (+ p 2)))
             (cond ((or (< slot 0) (/= (drv-get bits slot) 0)) (<-> (addr drv-bad)))
                   ((= end field)
                    (? (= slot 5) (musttail drv-parse end (| bits (ash 1 50)))
                      (<-> (addr drv-number))))
                   ((or (< end field) (/= (rd field) 58)) (<-> (addr drv-bad)))
                   ((or (= slot 5) (= end (+ field 1))) (<-> (addr drv-format)))
                   (t (let ((n (chcp-number (+ field 1) end 0)))
                        (cond ((< n 0) (<-> (addr drv-format)))
                              ((not (drv-range slot n))
                               (<-> (? (= slot 1) (addr drv-choice) (addr drv-limit))))
                              (t (musttail drv-parse end
                                   (| bits (ash (+ n (< slot 2)) (* 10 slot)))))))))))))

(fn drv-publish ((bits i64)) -> i64
  (let* ((id (next-block)) (p (drv-record id))
         (form (? (drv-get bits 1) (- (drv-get bits 1) 1) 2))
         (tracks (drv-tracks form (drv-get bits 2)))
         (heads (? (drv-get bits 3) (drv-get bits 3) 2))
         (sectors (drv-sectors form (drv-get bits 4)))
         (total (drv-total tracks heads sectors)))
    (zero-bytes p 32) (wr (+ p 1) form) (wr16 (+ p 4) tracks)
    (wr16 (+ p 7) 512) (wr (+ p 9) (drv-span form heads))
    (wr16 (+ p 10) 1) (wr (+ p 12) 2) (wr16 (+ p 13) (drv-root form))
    (wr16 (+ p 15) total) (wr (+ p 17) (drv-media form heads sectors))
    (wr16 (+ p 18) (drv-stride form total))
    (wr16 (+ p 20) sectors) (wr16 (+ p 22) heads)
    (wr (+ 0x9e53c0 id) (? (<= (drv-get bits 0) 2) (drv-get bits 0) 255))
    (set physical-count id)
    (say drv-loaded) (emit-char (+ 64 id)) (crlf) 0))

(type drv-capacity (-> (i64) (<?> i64)))
(fn drv-capacity (bits)
  (? (> (next-block) 26) (<-> (addr drv-full)) (<+> bits)))
(fn drv-install ((p i64) (line i64)) -> i64
  (declare (noinline))
  (match (<$> drv-publish (>>= (drv-parse p 0) drv-capacity))
    ((<-> msg) (write-str msg)
     (unless (= msg (addr drv-full)) (say drv-line) (decimal line 0 0)) (crlf))
    ((<+> rc) rc)))
