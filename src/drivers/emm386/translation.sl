; Copyright (c) 2026 David Lucius Severus

; Native DOS translates only guest addresses. The initial AMD64 page
; tables never change. Every backing store keeps a single fixed mapping.
; Zero selects the original 16 KiB slot, including during guest-clear.
(fn frame-address ((p i64)) -> i64
  (? (frame-window p)
    (let ((base (->i64 (region-at ems-bindings u32 (& (ash p -14) 63)))))
      (? base (+ base (& p 16383)) p)) p))
(fn frame-reset () -> i64
  (dotimes (i 64) (region-at ems-bindings u32 i 0)) 0)
; Zero a fresh frame at its backing address, independently of any
; temporary guest binding. RAMDrive pages are already initialized.
(macro clear-frame (syntax-rules ()
  ((_ id p base words)
    (let ((first (/ (- p base) 8)))
      (dotimes (i 2048)
        (auto k (+ first i))
        (when (and (>= k 0) (< k words)) (region-at id u64 k 0)))
      1))))
(macro zero-page (syntax-rules ()
  ((_ high limit extent words)
    (fn frame-clear ((p i64)) -> i64
      (cond ((/= (& p 16383) 0) 0)
            ((and (>= p 0x3940000) (< p 0x4000000)) (clear-frame expanded-low p 0x3940000 884736))
            ((and (>= p 0x1d00000) (< p 0x2000000)) (clear-frame expanded-spare p 0x1d00000 393216))
            ((and (>= p high) (< p limit)) (clear-frame expanded-high p high words))
            (t 0))))))
(with-high-memory zero-page)
(fn frame-bind ((segment i64) (page i64)) -> i64
  (block done
    (auto capacity (rd32 0x9e53b4))
    (unless (frame-valid segment page capacity) (return done 0))
    (let* ((disk (? (or (< page 24) (= page 65535)) 0 (rd16 (+ 0x3815000 (* page 2)))))
           (base (frame-backing page disk (->i64 (link u64 (address "kernel.end"))))))
      (when (< base 0) (return done 0))
      ; The high frames can contain the spent Multiboot module.
      (when (and (= disk 0) (>= page 24) (/= page 65535) (= (rd (+ 0x3813000 page)) 0))
        (unless (frame-clear base) (return done 0))
        (wr (+ 0x3813000 page) 1))
      (region-at ems-bindings u32 (& (ash segment -10) 63) (->u32 base))
      1)))
