; Copyright (c) 2026 David Lucius Severus

; recover, sys and backup check fat ownership before writes.
(include "recover-rules.sl")

; the 4 mib volume holds fewer than 8192 clusters. build a reverse index
; before touching the directory. two predecessors imply a cross-link.
(fn rec-prev ((id i64)) -> i64 (+ 0x9d1000 (* id 2)))
(fn rec-slot ((i i64)) -> i64 (+ 0x9d5000 (* i 4)))

(type rec-index (-> () (<?> i64)))
(fn rec-index ()
  (declare (noinline))
  (block done
    (zero-bytes 0x9d1000 (* fat-limit 2))
    (do ((i 2 (+ i 1))
         (used 0 (cond ((or (= link 0) (= link (rec-bad-link fat-kind))) used)
                       ((fat-end fat-kind link) (+ used 1))
                       ((or (not (rec-unit link fat-limit)) (rd16 (rec-prev link)))
                        (return done (<-> (addr rec-read))))
                       (t (wr16 (rec-prev link) i) (+ used 1)))))
        ((>= i fat-limit) (<+> used))
      (auto link (fat-link i)))))

; the reverse table is also an ownership check for a file repair. a valid
; directory entry owns a chain head, never another owner's head or suffix.
; reuse the drive plan buffer as a bounded directory queue.
(fn rec-owners () -> i64
  (declare (noinline))
  (block done
    (wr32 (rec-slot 0) 0)
    (do ((i 0 (+ i 1))
         (end 1
           (do ((e (fat-begin parent) (fat-step e))
                (tail end
                  (cond ((or (= (rd e) 229) (= (rd e) 46) (& attr 8)) tail)
                        ((= head 0) (? (or (& attr 16) (fat-length e)) (return done 0) tail))
                        ((or (not (rec-unit head fat-limit)) (rd16 (rec-prev head))) (return done 0))
                        (t (wr16 (rec-prev head) 65535)
                           (? (& attr 16)
                             (progn
                               (unless (and (> (fat-chain head) 0) (= (chk-dot-error head parent) 0))
                                 (return done 0))
                               (wr32 (rec-slot tail) head) (+ tail 1))
                             tail)))))
               ((or (= e 0) (= (rd e) 0)) tail)
             (auto attr (fat-attr e)) (auto head (fat-head e)))))
        ((>= i end) 1)
      (auto parent (rd32 (rec-slot i))))))
