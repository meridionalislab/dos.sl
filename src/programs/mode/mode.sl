; Copyright (c) 2026 David Lucius Severus

; ibm and microsoft cmd/mode/modepars.asm and modecom.asm, serial device.
(include "mode-rules.sl")
(static key-mode (Str 8) "MODE")
(static mode-unsupported (Str 48) "Function not supported on this computer - ")
(static mode-missing (Str 24) "Baud rate required")
(static mode-extra (Str 32) "Invalid number of parameters")
(static mode-absent (Str 32) "Illegal device name - COM")
(static mode-label (Str 8) "COM1: ")
(static mode-status (Str 64) "Status for device COM1:\r\n-----------------------\r\nRETRY=")
(static mode-none (Str 8) "NONE")
(static mode-parity (Str 8) "eeon")
(static mode-retry (Str 8) "--pber")
(static mode-query (Str 8) "--BBER")
(static mode-devices (Str 48) "com     com1    com2    com3    com4    ")
(static mode-switches (Str 32) "/sta    /stat   /status ")
(static mode-keys (Str 48) "baud    parity  data    stop    retry   ")
(static mode-rates (Str 152) "110     150     300     600     1200    2400    4800    9600    11      15      30      60      12      24      48      96      19      19200   ")
(static mode-checks (Str 88) "e       o       n       even    odd     none    m       s       mark    space   ")
(static mode-widths (Str 40) "7       8       5       6       ")
(static mode-stops (Str 32) "1       2       1.5     ")
(static mode-retries (Str 56) "n       p       b       e       r       none    ")

(static mode-resident i64 (declare (mutable)) 0)

(fn mode-find ((table i64) (p i64) (n i64) (i i64)) -> i64
  (cond ((or (>= n 8) (= n 0) (= (rd table) 0)) 0)
        ((and (= (rd (+ table n)) 32) (equal-name table p n)) i)
        (t (musttail mode-find (+ table 8) p n (+ i 1)))))
(fn mode-options ((slot i64)) -> i64
  (case slot (0 (addr mode-rates)) (1 (addr mode-checks)) (2 (addr mode-widths))
    (3 (addr mode-stops)) (otherwise (addr mode-retries))))
(fn mode-end ((p i64) (key i64)) -> i64
  (do ((q p (+ q 1))) ((or (space-byte (rd q)) (= (rd q) 0)
    (= (rd q) 44) (= (rd q) 58) (and key (= (rd q) 61))) q)))
(fn mode-next ((p i64)) -> i64
  (let ((q (skip-space p)))
    (? (or (= (rd q) 44) (= (rd q) 58)) (skip-space (+ q 1)) q)))

; retain a diagnostic, start pointer and length until the command
; boundary. parsing never updates com1 and never writes the argument.
(fn mode-issue ((reason i64) (p i64) (end i64)) -> i64
  (+ (ash p 24) (ash (- end p) 8) reason))

(type mode-scan (-> (i64 i64 i64 i64) (<?> i64)))
(fn mode-scan (p pos flags bits)
  (cond
    ((= (rd p) 0)
     (? (and bits (= (& bits 15) 0)) (<-> 4) (pure bits)))
    ((> pos 4) (<-> 5))
    ((= (rd p) 44)
     (cond ((= pos 0) (? (rd (+ p 1)) (<-> 7) (<-> (mode-issue 1 p (+ p 1)))))
           (t (musttail mode-scan (skip-space (+ p 1)) (+ pos 1) flags bits))))
    ((= (rd p) 47)
     (let ((end (mode-end p 0)))
       (cond ((= (mode-find (addr mode-switches) p (- end p) 1) 0)
              (<-> (mode-issue 2 p end)))
             ((& flags 32) (<-> 5))
             (t (musttail mode-scan (mode-next end) pos (| flags 32) bits)))))
    (t
      (let* ((key (mode-end p 1)) (eq (skip-space key)) (named (= (rd eq) 61))
             (slot (? named (- (mode-find (addr mode-keys) p (- key p) 1) 1) pos))
             (value (? named (skip-space (+ eq 1)) p))
             (end (? named (mode-end value 0) key)))
        (cond ((or (< slot 0) (and (not named) (& flags 31)))
               (<-> (mode-issue 1 p end)))
              ((= value end) (<-> (mode-issue 6 p end)))
              (t (let* ((bit (ash 1 slot))
                        (index (mode-find (mode-options slot) value (- end value) 1))
                        (code (mode-value slot index)))
                   (cond ((or (= code 0) (& flags bit)) (<-> (mode-issue 1 p end)))
                         ((< code 0) (<-> (mode-issue 3 p end)))
                         (t (musttail mode-scan (mode-next end) (? named pos (+ pos 1))
                              (? named (| flags bit) flags)
                              (? (mode-field bits slot) bits (| bits (ash code (* 4 slot))))))))))))))

(type mode-device (-> (i64) (<?> i64)))
(fn mode-device (p)
  (let* ((end (mode-end p 1)) (id (mode-find (addr mode-devices) p (- end p) 1)))
    (cond ((= (rd p) 47) (<-> (mode-issue 2 p end)))
          ((= id 0)
           (let ((last (? (and (= (rd end) 58) (= (rd (+ end 1)) 0)) (+ end 1) end)))
             (<-> (mode-issue 1 p last))))
          ((= (rd end) 61) (<-> (mode-issue 1 end (mode-end end 0))))
          (t (>>= (mode-scan (mode-next end) 0 0 0)
               (lambda (bits) (? (> id 2) (<-> (+ 8 (ash (- id 1) 8))) (<+> bits))))))))

(fn mode-diagnostic ((issue i64)) -> i64
  (let ((tag (& issue 255)) (p (ash issue -24)) (n (& (ash issue -8) 65535)))
    (write-str (case tag (2 (addr file-switch)) (3 (addr mode-unsupported))
      (4 (addr mode-missing)) (5 (addr mode-extra)) (6 (addr file-format))
      (8 (addr mode-absent)) (otherwise (addr file-parameter))))
    (cond ((= tag 8) (emit-char (+ 48 n))) ((= tag 7) (emit-char 32))
          (t (dotimes (i n) (emit-char (rd (+ p i)))))))
  (crlf) 1)

(fn mode-set ((bits i64)) -> i64
  (uart-init (mode-line bits))
  (set mode-resident (mode-field bits 4))
  (say mode-label) (decimal (uart-baud (mode-rate bits)) 0 32)
  (emit-char 44) (emit-char (rd (+ (addr mode-parity) (mode-field bits 1))))
  (emit-char 44) (emit-char (+ 48 (mode-width bits)))
  (emit-char 44) (emit-char (+ 48 (mode-stop bits)))
  (emit-char 44) (emit-char (rd (+ (addr mode-retry) mode-resident)))
  (crlf) 0)

(fn mode-command ((tail i64)) -> i64
  (declare (noinline))
  (crlf)
  (match (mode-device (skip-space tail))
    ((<-> error) (mode-diagnostic error))
    ((<+> bits)
     (? bits (mode-set bits)
       (progn (say mode-status)
         (? (< mode-resident 2) (say mode-none)
           (emit-char (rd (+ (addr mode-query) mode-resident))))
         (crlf) 0)))))
