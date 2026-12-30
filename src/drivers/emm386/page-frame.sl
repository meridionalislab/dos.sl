; Copyright (c) 2026 David Lucius Severus

; split just the 2 mib directory entry containing the guest bus. four
; hardware pages make one lim page. other regions retain identity maps.
; WARNING: the guest supplies a pool index. only the kernel page table
; can select the physical page that backs an expanded memory window.
(fn frame-entry ((base i64) (slot i64) (physical i64)) -> i64
  (unsafe (at* (i->ptr (^# u64) base) slot (->u64 (+ physical 3)))) 0)

(fn frame-bind ((segment i64) (page i64)) -> i64
  (declare (used) (link-name "frame_bind"))
  (block done
    (auto capacity (rd32 0x9e53b4))
    (when (or (= capacity 0) (> capacity 2048) (& segment 1023)
              (not (or (and (>= segment 0x4000) (<= segment 0x9c00))
                       (and (>= segment 0xc000) (<= segment 0xec00))))
              (and (/= page 65535) (or (< page 0) (>= page (+ 24 capacity)))))
      (return done 0))
    (let* ((bus (ems-bus)) (table 0x381f000)
           (directory (+ (->i64 (link u64 (address "dos_pages"))) 8192))
           (index (/ bus 0x200000))
           (disk (? (or (< page 24) (= page 65535)) 0 (rd16 (+ 0x3815000 (* page 2)))))
           (physical (cond ((= page 65535) (+ bus (* segment 16)))
                           ((< page 24) (+ bus 0x40000 (* page 16384)))
                           ((and (> disk 0) (<= disk 512)) (+ 0x3000000 (* (- disk 1) 16384)))
                           (t (* 16384 (boot-ems-index (- page 24)
                                  (->i64 (link u64 (address "kernel.end")))))))))
      (when (> disk 512) (return done 0))
      ; the high range can contain old boot records. clear each backing
      ; page before its first guest alias, even after a handle was freed.
      (when (and (= disk 0) (>= page 24) (/= page 65535) (= (rd (+ 0x3813000 page)) 0))
        (zero-bytes physical 16384)
        (wr (+ 0x3813000 page) 1))
      (when (& (rd (+ directory (* 8 index))) 128)
        (dotimes (i 512) (frame-entry table i (+ bus (* i 4096))))
        (frame-entry directory index table))
      (dotimes (i 4)
        (frame-entry table (+ (/ segment 256) i) (+ physical (* i 4096))))
      (unsafe (x86::write-cr 'cr3 (x86::read-cr 'cr3)))
      1)))
