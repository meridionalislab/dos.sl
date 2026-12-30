; Copyright (c) 2026 David Lucius Severus

(fn dos-main ((n i64)) -> i64
  (stage-boot-record)
  (clear-screen)
  (say banner)
  (? (= (fat-mount n) 0) (say invalid-media)
    (progn
      (env-reset)
      (config-init)
      (let ((entry (fat-lookup (addr autoexec))))
        (when entry (start-batch entry (addr autoexec) (+ (addr autoexec) (size autoexec)))))
      (do ((state (shell-switches 1 check-break verify-write) (shell-step state))) ((< state 0) 0)))))
