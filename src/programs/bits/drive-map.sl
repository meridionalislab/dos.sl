; Copyright (c) 2026 David Lucius Severus

; join and subst parse drive mappings with the same path rules.
; subst, ibm and microsoft ms-dos 4.00. the c startup removes quotes before
; the shared parser sees a drive, an optional file specification and /d.

(static subst-arrow (Str 8) ": => ")
(static subst-extra (Str 40) "Incorrect number of parameters - ")

(deftype SubstRequest ()
  (sum (SubstList) (SubstDelete i64 i64) (SubstAdd i64 i64) (SubstFault i64 i64)))

(fn subst-args ((p i64) (out i64)) -> i64
  (case (rd p)
    (0 (wr out 0))
    (34 (musttail subst-args (+ p 1) out))
    (otherwise (wr out (rd p)) (musttail subst-args (+ p 1) (+ out 1)))))

(fn subst-end ((p i64)) -> i64
  (do ((q (+ p 1) (+ q 1))) ((or (|> q rd (<|> assign-stop argument-delimiter)) (parser-blank q)) q)))

; keep spans in the original case for both parse and drive diagnostics.
(fn subst-parse ((args i64) (from i64) (path i64) (remove i64)) -> SubstRequest
  (let* ((p (parser-skip args)) (c (rd p)))
    (? (= c 0)
      (cond ((and remove path) (variant SubstFault (addr subst-extra) remove))
            ((and remove (= from 0)) (variant SubstFault (addr file-parameter) remove))
            (remove (variant SubstDelete from remove))
            ((= from 0) (variant SubstList))
            (path (variant SubstAdd from path))
            (t (variant SubstFault (addr file-parameter) from)))
      (let* ((end (subst-end p)) (next (filename-next end 0)) (n (- end p)))
        (cond ((= c 47)
               (cond ((or remove (/= (fold-case (rd (+ p 1))) 68))
                      (variant SubstFault (addr file-switch) p))
                     ((/= n 2) (variant SubstFault (? (= (rd (+ p 2)) 58)
                                    (addr file-parameter) (addr file-switch)) p))
                     (t (musttail subst-parse next from path p))))
              (path (variant SubstFault (addr subst-extra) p))
              ((= from 0)
                (? (and (= n 2) (drive-of p)) (musttail subst-parse next p 0 remove)
                  (variant SubstFault (addr file-parameter) p)))
              ((or (= c 43) (= c 59) (< (find-char p 61) end))
               (variant SubstFault (addr file-parameter) p))
              (t (musttail subst-parse next from p remove)))))))

(fn subst-report ((message i64) (p i64)) -> i64
  (filename-report message p (subst-end p)) 1)

; qualify dot components before asking dos to check existence. a path such
; as missing\..\bin is equivalent to bin even if missing never existed.
(fn subst-parts ((p i64) (base i64) (n i64)) -> i64
  (cond ((< n 0) -1)
        ((= (rd p) 0)
          (cond ((= n 0) (wr16 base 92) 1)
                ((= (rd (- p 1)) 92) -1)
                (t (wr (+ base n) 0) n)))
        ((= (rd p) 92) (musttail subst-parts (+ p 1) base n))
        (t (let* ((q (find-char p 92)) (width (- q p))
                  (after (cond ((and (= width 1) (= (rd p) 46)) n)
                               ((and (= width 2) (= (rd16 p) 0x2e2e)) (subst-parent base n))
                               (t (wr (+ base n) 92)
                                  (filename-copy p (+ base n 1) width)
                                  (+ n width 1)))))
             (musttail subst-parts q base after)))))

(type subst-qualify (-> (i64 i64) (<?> i64)))
(fn subst-qualify (p dest)
  (let* ((id (? (= (rd (+ p 1)) 58) (drive-of p) (+ default-drive 1)))
         (text (? (= (rd (+ p 1)) 58) (+ p 2) p)) (base (+ dest 2)))
    (cond ((drive-only p) (<-> 10))
          ((or (= id 0) (not (drive-present id))) (<-> 3))
          (t (wr dest (+ 64 id)) (wr (+ dest 1) 58)
             (let* ((n (? (= (rd text) 92) 0 (fat-drive-cwd id base)))
                    (length (subst-parts text base (? (= n 1) 0 n))))
               (? (< length 0) (<-> 3) (<+> dest)))))))
