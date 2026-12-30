; Copyright (c) 2026 David Lucius Severus

; NOTE: <?> names this result type. <-> carries a failure and <+> a
; success. match uses the same symbols to extract the stored value.
(deftype Result ((A *)) (sum (Failed i64) (Ok A)))
(instance (<$> <?>)
  (fn fmap (r f)
    (match r ((<-> e) (<-> e)) ((<+> x) (<+> (f x))))))
(instance (<*> <?>)
  (fn pure (x) (<+> x))
  (fn ap (rf r)
    (match rf ((<-> e) (<-> e))
      ((<+> f) (<$> f r)))))
(instance (>>= <?>)
  (fn bind (r k) (match r ((<-> e) (<-> e)) ((<+> x) (k x)))))

; * is the kind of a type. *=>* is the kind of a type constructor with
; one type argument. inst chooses <?> for the constructor in com-image.
; >>= runs the next check only on success, keeping the first error.
(type validate (forall ((F *=>* >>=) (A *))
  (-> ((F A) (-> (A) (F A)) (-> (A) (F A))) (F A))))
(fn validate (x first second) (>>= (>>= x first) second))
(type com-size (-> (i64) (<?> i64)))
(fn com-size (n) (? (> n 0xff00) (<-> 8) (<+> n)))
(type nonempty (-> (i64) (<?> i64)))
(fn nonempty (n) (? (<= n 0) (<-> 11) (<+> n)))
(type com-image (-> (i64) (<?> i64)))
(fn com-image (n) ((inst validate <?>) (the (<?> i64) (<+> n)) nonempty com-size))

; <$> applies f to the first successful value. the result holds a function
; that <*> applies to the second value. a failure on the left wins.
(type combine (forall ((F *=>* <*>) (A *) (B *) (C *))
  (-> ((-> (A) (-> (B) C)) (F A) (F B)) (F C))))
(fn combine (f a b) (<*> (<$> f a) b))

; the first free byte follows the psp and the com image. the initial
; stack word at sp holds the return address, so the image must end below it.
(fn com-end ((bytes i64)) -> i64 (+ 256 bytes))
(fn stack-if-fits (end) (lambda (sp) (? (> end sp) -8 sp)))
(type com-stack (-> (i64 i64) (<?> i64)))
(fn com-stack (bytes span)
  (>>= ((inst combine <?> i64 i64 i64) stack-if-fits
         (<$> com-end (com-image bytes)) (pure (stack-top span)))
        (lambda (sp) (? (< sp 0) (<-> 8) (<+> sp)))))
