; Copyright (c) 2026 David Lucius Severus

; accept a request only when a complete built in table exists
(defn graft-page ((n i64)) i64
  (? (= n 437) n (? (= n 850) n (? (= n 860) n
    (? (= n 863) n (? (= n 865) n 0))))))
; a damaged table still owns the resident storage
(defn graft-status ((current i64)) i64 (? (> current 0) 1 2))
(defn graft-installed ((current i64)) i64 (? (= current 0) 0 1))
(defn graft-next ((current i64) (request i64)) i64
  (? (graft-page request) request current))
(defn graft-reply ((resident i64) (op i64)) i64
  (? resident (? (< op 248) 255 op) op))
(defn graft-locator ((resident i64) (op i64)) i64
  (? resident (? (= op 1) 1 0) 0))
(defn graft-segment-slot ((offset i64)) i64 (% (+ offset 2) 65536))

; a complete firmware font must fit inside the video option rom window
(defn graft-rom ((physical i64)) i64
  (? (< physical 0xc0000) 0 (? (> physical 0xcfc00) 0 1)))
