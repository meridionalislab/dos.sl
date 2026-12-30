; Copyright (c) 2026 David Lucius Severus

; lim 4.0 fast register sets. save the active page vector on a switch
; and copy it when allocating a new set. set zero also keeps es:di.
(fn ems-bank ((id i64)) -> i64 (+ 0x3810600 (* id 96)))
(fn ems-bank-store ((id i64)) -> i64
  (copy-bytes (+ (ems-bank id) 4) 0x3810200 (- (ems-context-size) 2)))
(fn ems-bank-id ((id i64)) -> i64 (ems-reg 3 (| (& (cpu-get 3) 0xff00) id)))

(type ems-bank-free (-> (i64) (<?> i64)))
(fn ems-bank-free (id)
  (cond ((= id 16) (<-> 0x9b))
        ((rd (ems-bank id)) (musttail ems-bank-free (+ id 1)))
        (t (pure id))))
(fn ems-bank-create ((id i64)) -> i64
  (wr (ems-bank id) 1) (ems-bank-store id) (ems-bank-id id))

(fn ems-bank-get ((id i64)) -> i64
  (ems-bank-id id)
  (when (= id 0)
    (cpu-set 7 (rd16 0x3810504)) (cpu-set 8 (rd16 0x3810506))
    (when (rd32 0x3810504) (ems-get-map))) 0)

; the user buffer for set zero starts with a word count. dos ignores
; an incompatible size and uses the existing internal map instead.
(fn ems-bank-user ((map i64)) -> i64
  (wr16 0x3810504 (cpu-get 7)) (wr16 0x3810506 (cpu-get 8))
  (when (and (rd32 0x3810504)
             (= (cpu-read (ems-dest 0) 1) (ems-context (ems-windows))))
    (dotimes (i (ems-windows))
      (wr16 (+ map (* 2 i)) (cpu-read (ems-dest (+ 2 (* 2 i))) 1)))) 0)

(fn ems-bank-select ((id i64) (current i64)) -> i64
  (? (and id (= id current)) 0
    (let ((map (+ (ems-bank id) 4)))
      (ems-bank-store current)
      (when (= id 0) (ems-bank-user map))
      (wr 0x3810500 id)
      (ems-apply-map map))))

(fn ems-alternate ((op i64) (id i64)) -> i64
  (declare (noinline))
  (let ((current (rd 0x3810500)))
    (case op
      (0 (ems-bank-get current))
      ((1 4)
       (let* ((present (and (< id 16) (rd (ems-bank id))))
              (error (ems-set-status id present current (= op 4))))
         (cond (error error) ((= op 1) (ems-bank-select id current))
               (id (wr (ems-bank id) 0)) (t 0))))
      (2 (ems-reg 2 (ems-context-size)))
      (3 (match (<$> ems-bank-create (ems-bank-free 1))
           ((<-> error) error) ((<+> status) status)))
      ((5 6 7 8) 0x9e)
      (otherwise 0x8f))))
