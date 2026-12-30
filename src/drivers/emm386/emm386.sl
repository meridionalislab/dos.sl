; Copyright (c) 2026 David Lucius Severus

; parse the config.sys options without publishing state. an invalid
; option sets a warning and leaves previously accepted choices in place.
(static config-emm (Str 12) "EMM386.SYS")
(static emm-title (Str 104) "\r\nMICROSOFT Expanded Memory Manager 386  Version 4.00\r\n(C) Copyright MICROSOFT Corporation 1988\r\n")
(static emm-size (Str 48) "Size of expanded memory pool adjusted.\r\n")
(static emm-base (Str 40) "Page Frame Base Address adjusted.\r\n")
(static emm-bad (Str 40) "Invalid parameter specified.\r\n")
(static emm-warn (Str 64) "WARNING - Option ROM or RAM detected within page frame.\r\n")
(static emm-unable (Str 72) "EMM386 not installed - unable to set page frame base address.\r\n")
(static emm-short (Str 56) "EMM386 not installed - insufficient memory.\r\n")
(static emm-already (Str 32) "EMM386 already installed.\r\n")
(static emm-ready (Str 80) "EMM386 Installed.\r\n                   Extended memory allocated:    ")
(static emm-system (Str 128) " KB\r\n                   System memory allocated:        384 KB\r\n                                                 --------\r\n")
(static emm-pool (Str 56) "                   Expanded memory available:    ")
(static emm-address (Str 64) " KB\r\n                   Page frame base address:      ")
(static emm-hex (Str 8) "0 H\r\n")

(fn emm-hex-value ((p i64) (end i64) (n i64)) -> i64
  (? (= p end) n
    (let* ((c (fold-case (rd p)))
           (digit (cond ((and (>= c 48) (<= c 57)) (- c 48))
                        ((and (>= c 65) (<= c 70)) (- c 55)) (t -1))))
      (? (< digit 0) -1
        (musttail emm-hex-value (+ p 1) end (& (+ (* 16 n) digit) 65535))))))

(fn emm-mask ((low i64) (high i64) (i i64)) -> i64
  (? (= i 10) 0
    (let ((seg (ems-frame i)))
      (| (? (and (>= high seg) (< low (+ seg 1024))) (ash 1 i) 0)
         (emm-mask low high (+ i 1))))))
(type emm-exclude (-> (i64 i64) (<?> i64)))
(fn emm-exclude (p end)
  (let ((dash (do ((q (+ p 2) (+ q 1))) ((or (>= q end) (= (rd q) 45)) q))))
    (? (or (< (- end p) 5) (/= (rd (+ p 1)) 58) (= dash (+ p 2)) (>= (+ dash 1) end))
      (<-> 1)
      (let ((low (emm-hex-value (+ p 2) dash 0)) (high (emm-hex-value (+ dash 1) end 0)))
        (? (or (< low 0) (< high 0)) (<-> 1) (<+> (emm-mask low high 4)))))))

(fn emm-default ((mask i64)) -> i64
  (cond ((= (& mask 0xf0) 0) 4) ((= (& mask 0x1e0) 0) 5)
        ((= (& mask 0x3c0) 0) 6) (t -1)))
(fn emm-report ((kb i64) (base i64)) -> i64
  (say emm-ready) (decimal kb 5 32) (say emm-system)
  (say emm-pool) (decimal (+ kb 384) 5 32) (say emm-address)
  (hex-word base) (say emm-hex))

(fn emm-finish ((size i64) (frame i64) (mask i64) (bad i64)) -> i64
  (let* ((index (? (< frame 0) (emm-default mask) frame))
         (base (ems-frame index)) (kb (ems-size size)))
    (cond ((< index 0) (say emm-unable))
          ((> (/ kb 16) (rd32 0x9e53b4)) (say emm-short))
          (t (when (/= kb size) (say emm-size))
             (when (< frame 0) (say emm-base))
             (when bad (say emm-bad))
             (when (or (< index 4) (> index 6) (& mask (ash 15 index))) (say emm-warn))
             (ems-start kb base mask) (emm-report kb base)))))

(fn emm-options ((p i64) (size i64) (frame i64) (mask i64) (bad i64)) -> i64
  (let ((c (fold-case (rd p))))
    (cond ((= c 0) (emm-finish size frame mask bad))
          ((ram-space c) (musttail emm-options (+ p 1) size frame mask bad))
          (t (let ((end (do ((q p (+ q 1))) ((or (= (rd q) 0) (ram-space (rd q))) q))))
               (cond ((= c 72) (musttail emm-options end size frame mask bad))
                     ((= c 88)
                      (match (<$> (lambda (m) (| mask m)) (emm-exclude p end))
                        ((<+> bits) (musttail emm-options end size frame bits bad))
                        ((<-> err) (musttail emm-options end size frame mask err))))
                     ((and (= c 77) (< frame 0) (= end (+ p 2))
                           (>= (rd (+ p 1)) 48) (<= (rd (+ p 1)) 56))
                      (musttail emm-options end size (- (rd (+ p 1)) 48) mask bad))
                     ((and (>= c 48) (<= c 57) (< size 0))
                      (let ((n (chcp-number p end 0)))
                        (musttail emm-options end n frame mask (or bad (< n 0)))))
                     (t (musttail emm-options end size frame mask 1))))))))
(fn emm-install ((p i64)) -> i64
  (say emm-title)
  (? (ems-active) (say emm-already) (emm-options p -1 -1 0 0)))
