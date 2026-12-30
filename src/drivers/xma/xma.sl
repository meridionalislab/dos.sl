; Copyright (c) 2026 David Lucius Severus

; the pc model provides neither ps/2 xma emulation hardware nor an xma card.
; both installers check for their hardware before decoding switches.
(static config-xmaem (Str 12) "XMAEM.SYS")
(static config-xma2ems (Str 12) "XMA2EMS.SYS")
(static xmaem-header (Str 112) "80386 XMA Emulator Version 1.10\r\n         (C) Copyright IBM Corporation 1987, 1988  All rights reserved\r\n")
(static xmaem-none (Str 96) "80386 XMA Emulator not installed. This system unit\r\n         is not supported.\r\n")
(static xma2ems-header (Str 120) "XMA2EMS: Expanded Memory Manager\r\n(c)Copyright Microsoft Corporation 1988                     All rights reserved\r\n")
(static xma2ems-none (Str 72) "Cannot find adapter\r\nExpanded Memory Manager has NOT been installed")

(fn xmaem-install () -> i64
  (crlf) (say xmaem-header) (say xmaem-none))
(fn xma2ems-install ((line i64)) -> i64
  (crlf) (say xma2ems-header) (say xma2ems-none)
  (say drv-line) (decimal line 0 0) (crlf))
