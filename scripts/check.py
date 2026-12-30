#!/usr/bin/env python3
"""check proof kernels and boot both implementations in qemu"""

import json
import os
from pathlib import Path
import re
import resource
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT / 'bin/tools'
if not (TOOLS / 'slangsc').is_file():
    TOOLS = Path('/code/C++/meridionalis/slang/bin/tools')
COMPILER = os.environ.get('SLANGSC', TOOLS / 'slangsc')
VM = os.environ.get('SLANGCHECK', TOOLS / 'slangcheck')
CHECKER = os.environ.get('SLANGCHECK_LLVM', TOOLS / 'slangcheck-llvm')
LIMITS = 'arena-bytes heap-bytes region-bytes static-bytes call-depth threads coroutines handles'
CONTROLS = {
    'prefix': ('(- 12 span)', '(- 13 span)', 'prefix-call-range'),
    'qualify': ('(< length 128)', '(<= length 128)', 'name-terminator'),
    'capacity': ('(<= end 0x6000000)', '(< end 0x6000000)', 'capacity-map-end'),
    'debug': ('(<= (+ first n) 65536)', '(< (+ first n) 65536)', 'dbg-range-end'),
    'keyb': ('(* 6 count)', '(* 7 count)', 'kb-directory-end'),
    'sys': ('(+ span 1535)', '(+ span 1536)', 'sys-first'),
    'errors': ('(= code 32)', '(= code 31)', 'error-share'),
    'share': ('(< b (+ a n))', '(<= b (+ a n))', 'share-touch'),
    'replace': ('(> source target)', '(>= source target)', 'replace-equal'),
    'fastopen': ('(> n 999)', '(>= n 999)', 'fast-largest'),
    'recover': ('(< id limit)', '(<= id limit)', 'rec-past-end'),
    'mode': ('(> index 16)', '(>= index 16)', 'mode-fastest'),
    'serial': ('(/ 115200', '(/ 115000', 'uart-110'),
    'ifs': ('(<= n 255)', '(< n 255)', 'ifs-upper'),
    'format': ('(= kb 1440) 9', '(= kb 1440) 8', 'fmt-capacity'),
    'backup': ('(<= offset limit)', '(< offset limit)', 'bk-empty'),
    'select': ('(<= n (- limit p))', '(< n (- limit p))', 'sl-welcome'),
    'fdisk': ('(> stop start)', '(>= stop start)', 'fd-empty'),
    'diskcopy': ('(> count (* width 80))', '(>= count (* width 80))', 'dc-1440'),
    'mem': ('(* 16 (- ceiling psp-base))', '(* 16 (+ 1 (- ceiling psp-base)))', 'mem-transient'),
    'edlin': ('(>= delta here)', '(> delta here)', 'ed-first'),
    'xcopy': ('(< date (/ flags 256))', '(<= date (/ flags 256))', 'xc-cutoff'),
    'chkdsk': ('(< id limit)', '(<= id limit)', 'chk-end-unit'),
    'append': ('(< (+ (+ dir separator) leaf) 128)', '(<= (+ (+ dir separator) leaf) 128)', 'append-terminator'),
    'driver': ('(<= n 127)', '(< n 127)', 'drv-last'),
    'ems': ('(< kb 16)', '(<= kb 16)', 'ems-minimum'),
    'smartdrv': ('(>= kb 128)', '(> kb 128)', 'smart-minimum'),
    'ramdrive': ('(>= kb 16)', '(> kb 16)', 'ram-minimum'),
    'join': ('(<= id count)', '(< id count)', 'join-last'),
    'subst': ('(<= id limit)', '(< id limit)', 'subst-last'),
    'assign': ('(< op 2)', '(<= op 2)', 'assign-bytes'),
    'cpu-induction': ('((O) offset)', '((O) 0)', 'cpu-resume-index'),
    'loader': ('(- (- available used) 1)', '(- available used)', 'mcb-page'),
    'graftabl': ('(< op 248)', '(<= op 248)', 'graft-functions'),
    'geometry': ('(< cell 2000)', '(<= cell 2000)', 'scroll-first'),
    'cpu': ('(< address 0x900000)', '(<= address 0x900000)', 'cpu-high-wrap'),
    'fat': ('(< clusters 4085)', '(< clusters 4084)', 'fat-last-small'),
    'boot': ('(* 64 (/ c 256))', '(* 63 (/ c 256))', 'wrapped-track'),
    'sectors': ('(> n 8192)', '(>= n 8192)', 'disk-limit'),
    'handles': ('(>= index limit)', '(> index limit)', 'hidden-handle'),
    'attrib': ('(> (+ used width) 126)', '(>= (+ used width) 126)', 'attrib-last-child'),
    'more': ('(>= pos 6400)', '(> pos 6401)', 'more-first-pause'),
    'exe2bin': ('(< (+ pos 1) bytes)', '(<= (+ pos 1) bytes)', 'e2b-partial-word'),
    'comp': ('(>= count 10)', '(> count 10)', 'comp-tenth'),
    'nls': ('(< space 5)', '(< space 4)', 'nls-short'),
    'shell': ('(> length 8)', '(> length 9)', 'clipped-label'),
    'streams': ('(- end p) n)', '(- (- end p) 1) n)', 'read-limit'),
    'label': ('(> n 11)', '(> n 12)', 'label-truncate'),
    'cooked': ('(< (+ used 1) limit)', '(<= (+ used 1) limit)', 'empty-line'),
    'tree': ('(< depth 32)', '(<= depth 32)', 'tree-depth-limit'),
    'filters': ('(- 65278 used)', '(- 65279 used)', 'sort-last-byte'),
    'calendar': ('(> y 2099)', '(>= y 2099)', 'last-day'),
    'ansi': ('(< cell (* width 25))', '(<= cell (* width 25))', 'ansi-scroll-first'),
    'ansi_induction': ('(S (ansi-span k suffix))', '(ansi-span k suffix)', 'ansi-resume'),
    'display': ('(* 256 (/ cell 80))', '(* 255 (/ cell 80))', 'page-roundtrip'),
    'bios': ('(>= (% dx 256) 80)', '(> (% dx 256) 80)', 'right-edge'),
    'disk': ('(> count (- total start))', '(>= count (- total start))', 'last-sector'),
    'asm_transfer': ('(stepped x y z zero end ready', '(stepped x y z 0 end ready', 'resume-transfer'),
    'asm_sort': ('(<= left right)', '(< left right)', 'sort-left-tie'),
    'asm': ('(+ used free)', '(+ used (+ free 1))', 'asm-directory-full'),
    'asm_induction': ('((S k) (reserve k (S used)))', '((S k) (reserve k used))', 'reserve-conserves'),
}


EXTRA_CONTROLS = {
    'prefix': [('(< n 4095)', '(< n 4094)', 'prefix-call-range'),
               ('(& (- end base) 65535)', '(- end base)', 'prefix-wrap-grant'),
               ('(& (* span 16) 65535)', '(* span 16)', 'prefix-short-offset')],
    'loader': [('n 4095) 16)', 'n 4096) 16)', 'prefix-cap'),
               ('(* span 16) 65535', '(* span 15) 65535', 'prefix-call'),
               ('(- 12 span)', '(- 13 span)', 'prefix-target'),
               ('(* 4 seg)', '(* 5 seg)', 'prefix-last'),
               ('(<= seg 0x9ff0)', '(< seg 0x9ff0)', 'prefix-high'),
               ('(< n 6) 6 n', '(< n 6) 5 n', 'keep-minimum'),
               ('(& status 0xc0)', '(& status 0x80)', 'clean-commit'),
               ('al 5)))', 'al 0)))', 'dirty-commit'),
               ('(- (- available used) 1)', '(- (- available used) (? (= used 0x100) 0 1))', 'mcb-interior'),
               ('(+ (+ segment 1) size)', '(+ (+ segment (? (= segment 0x25a3) 2 1)) size)', 'mcb-small')],
    'qualify': [('(>= digit 49)', '(> digit 49)', 'name-first'),
                ('(= c 92)', '(= c 47)', 'name-child'),
                ('(? more -3 -2)', '(? more -2 -3)', 'name-parent-error'),
                ('(current 16)', '(current 5)', 'move-current'),
                ('((/= source dest) 17)', '((/= source dest) 5)', 'move-drive')],
    'capacity': [('(< p 0x8f0000)', '(<= p 0x8f0000)', 'aperture-guest-high'),
                 ('(< page (+ 24 capacity))', '(<= page (+ 24 capacity))', 'frame-past-end'),
                 ('(> disk 512)', '(> disk 513)', 'frame-alien'),
                 ('(>= page 2072)', '(>= page 2071)', 'frame-high-last'),
                 ('(boot-ems-count 97152 0x4c00000)', '(boot-ems-count 97151 0x4c00000)', 'capacity-ems-debug'),
                 ('(frame-backing 1919 0', '(frame-backing 1920 0', 'frame-debug-last'),
                 ('(< n 432)', '(<= n 432)', 'capacity-ems-extra'),
                 ('(+ end 16383)', '(+ end 16382)', 'capacity-ems-aligned'),
                 ('(<= end (+ 0x100000', '(< end (+ 0x100000', 'capacity-ram-end'),
                 ('(>= p 256)', '(> p 256)', 'capacity-first'),
                 ('(>= start kernel)', '(> start kernel)', 'capacity-touch'),
                 ('(<= (- end start) 0x400000)', '(< (- end start) 0x400000)', 'capacity-module-max'),
                 ('(<= end 0x1000000)', '(< end 0x1000000)', 'capacity-low-end')],
    'debug': [('(* seg 65536)', '(* seg 65535)', 'dbg-next-byte'),
              ('(< dst (+ src count))', '(<= dst (+ src count))', 'dbg-move-touch'),
              ('(>= c 32)', '(> c 32)', 'dbg-blank'),
              ('(<= c 102)', '(< c 102)', 'dbg-lowercase')],
    'keyb': [('(> limit prior)', '(>= limit prior)', 'kb-reload'),
             ('(* scan 256)', '(* scan 255)', 'kb-regenerate'),
             ('(> depth 1)', '(> depth 2)', 'kb-skip-else')],
    'sys': [('(>= available', '(> available', 'sys-fit'),
            ('(>= n minimum)', '(>= n (- minimum 1))', 'sys-loader'),
            ('(= media 248)', '(= media 240)', 'sys-floppy'),
            ('(<= id 2)', '(< id 2)', 'sys-second'),
            ('(= id mapped)', '(<= id mapped)', 'sys-assigned'),
            ('(= subst 0)', '(<= subst 1)', 'sys-substitute')],
    'errors': [('(& cx 255)', '(& cx 127)', 'error-preserve'),
               ('(= op 0x5b)', '(= op 0x5a)', 'error-attr')],
    'calendar': [('(< digit 10)', '(<= digit 10)', 'temp-hex'),
                 ('(% (+ n 1) 8640000)', '(+ n 1)', 'temp-midnight'),
                 ('(* 65536 (clock-cx n))', '(* 256 (clock-cx n))', 'temp-last')],
    'geometry': [('(< depth 14)', '(<= depth 14)', 'batch-upper'),
                 ('(- depth 14)', '(- depth 13)', 'batch-upper')],
    'share': [('(share-denied request old)', '0', 'share-deny-read'),
              ('(+ 1 (& request 3))', '(+ 1 (& request 1))', 'share-open-matrix'),
              ('(<= (+ bytes (* locks 18)) 62860)', '(< (+ bytes (* locks 18)) 62860)', 'share-room'),
              ('(- 0x9c0000 bytes)', '(- 0x9bffff bytes)', 'share-bytes'),
              ('(? ext (+ 1 ext) 0)', '(? ext ext 0)', 'share-root'),
              ('(< room needed)', '(<= room needed)', 'share-exact'),
              ('(< (- room needed) 18)', '(<= (- room needed) 18)', 'share-split'),
              ('(or create (= (& flags 112) 0))', '(= (& flags 112) 0)', 'share-full-create'),
              ('(+ 0x921400', '(+ 0x921404', 'share-link-first'),
              ('(- letter 65)', '(- letter 64)', 'share-status-a'),
              ('(& count 255)', 'count', 'share-close-wrap'),
              ('(or (= op 3) (= pid owner))', '(= pid owner)', 'share-all-processes'),
              ('(= uid 0)', '1', 'share-other-user')],
    'replace': [('& flags 24', '& flags 8', 'replace-modes'),
                ('0x7f9fbf7d', '0x7fffafbf', 'replace-dates')],
    'fastopen': [('(? n 12 0)', '(? n 9 0)', 'fast-min-run'),
                 ('(* index 16)', '(* index 17)', 'fast-name-limit'),
                 ('(< target end)', '(<= target end)', 'fast-beyond'),
                 ('(fast-page plan drives) 0x404', '(fast-page plan drives) 0x405', 'fast-no-room')],
    'mode': [('(= (mode-field bits 3) 0)', '(= (mode-field bits 3) 2)', 'mode-110-default'),
             ('(? s s', '(? s 1', 'mode-at-message'),
             ('(? (= index 6) 1 index)', '(? (= index 5) 1 index)', 'mode-retry-none')],
    'serial': [('(< p 0x400)', '(<= p 0x400)', 'uart-outside'),
               ('(< p 0x3fa)', '(< p 0x3f9)', 'uart-dlm'),
               ('(ash (& control 12) 4)', '(ash (& control 12) 3)', 'uart-feedback')],
    'ifs': [('(= op 8)', '(= op 9)', 'ifs-disable'),
            ('(& saved 0xff00)', '(& saved 0)', 'ifs-install'),
            ('(<= id last)', '(< id last)', 'ifs-last')],
    'format': [('(>= kb 320)', '(> kb 720)', 'fmt-double'),
               ('(+ (% date 65536) dx)', '(+ (% date 65536) cx)', 'fmt-date'),
               ('(= (& flags 3) 3)', '(= (& flags 3) 1)', 'fmt-exclusive')],
    'backup': [('(= next end)', '(<= next end)', 'bk-cycle'),
               ('(= sequence 1)', '(<= sequence 2)', 'bk-middle'),
               ('(= whole size)', '(>= whole size)', 'bk-truncated')],
    'select': [('(<= w 80)', '(< w 80)', 'sl-last'),
               ('(< slot 6)', '(< slot 5)', 'sl-foreign'),
               ('((= sectors 1440) 720)', '((= sectors 1440) 1440)', 'sl-small')],
    'fdisk': [('(> sectors 1032192)', '(>= sectors 1032192)', 'fd-large'),
              ('(* head 63)', '(* head 64)', 'fd-first-track'),
              ('(>= (% (% scaled 65536)', '(> (% (% scaled 65536)', 'fd-odd-half'),
              ('(% scaled 65536)', 'scaled', 'fd-word-remainder'),
              ('(>= request (fd-mbytes space))', '(> request (fd-mbytes space))', 'fd-fill-32'),
              ('((= request 32) 64)', '((= request 32) 65)', 'fd-size-32')],
    'diskcopy': [('(+ head (* heads track))', '(+ head track)', 'dc-track-stride'),
                 ('(= sig 40)', '(= sig 42)', 'dc-serial-enabled')],
    'recover': [('(<= count slots)', '(< count slots)', 'rec-exact'),
                ('(? (< left size) left size)', 'size', 'rec-partials')],
    'mem': [('(? active (+ base bytes) cursor)', '(+ base bytes)', 'mem-absent'),
            ('(> (- stop start) 40)', '(> (- stop start) 41)', 'mem-diagnostic')],
    'nls': [('(<= (+ offset width) size)', '(< (+ offset width) size)', 'country-exact'),
            ('((= id 6) 256)', '((= id 6) 255)', 'country-sort'),
            ('(< rows 36)', '(<= rows 36)', 'country-refill'),
            ('(/ rows 18)', '(/ rows 19)', 'country-repeat'),
            ('(- -1 key)', '(- 0 key)', 'country-default-page'),
            ('(= page -1)', '(<= page 0)', 'country-zero-page'),
            ('(= pair key)', '(= (% pair 65536) (% key 65536))', 'country-exact-page'),
            ('(= request 65535) active', '(= request 65534) active', 'nls-active-default'),
            ('(= page 0) -1', '(= page 1) -1', 'nls-disk-default'),
            ('(= error 2) 13', '(= error 2) 2', 'nls-invalid-pair'),
            ('(nls-far 0xd00)', '(nls-far 0xcef)', 'nls-query-start'),
            ('(nls-far 0xd00)', '(nls-far 0xdff)', 'nls-query-limit'),
            ('(nls-far 0xd00)', '(nls-far 0xd01)', 'nls-query-buffer'),
            ('(= bytes 6)', '(= bytes 5)', 'country-lead-six'),
            ('(= bytes 4)', '(= bytes 8)', 'country-lead-four')],
    'edlin': [('(ash s -16)', '(ash s -15)', 'ed-prefix'),
              ('(& s 65535)', '(& s 32767)', 'ed-written'),
              ('(ash s -32)', '(ash s -31)', 'ed-line'),
              ('(ed-state 0xa00102 (ed-end (ed-probe)) 1)',
               '(ed-state 0xa00102 (ed-begin (ed-probe)) 1)', 'ed-advance-prefix'),
              ('(& (ash s -16) 65535)', '(& (ash s -16) 32767)', 'ed-offsets')],
    'filters': [
        ('(- (- count 1) index)', '(? (= index 0) (- count 1) 0)', 'sort-small-tables'),
        ('(* 256 (/ count 256))', '0', 'find-keep-high-bytes'),
    ],
    'xcopy': [('(& attr 32)', '(& attr 1)', 'xc-archive'),
              ('(< date (/ flags 256))', '(= date 32)', 'xc-older'),
              ('(| bit (? (= (& bit 12) 0) flags (& flags (! 12))))',
               '(& 255 (| bit (? (= (& bit 12) 0) flags (& flags (! 12)))))', 'xc-switch-dates'),
              ('(& flags (! 12))', 'flags', 'xc-last-m'),
              ('(* 32 month)', '(* 31 month)', 'xc-first-day')],
    'chkdsk': [('& attr 10', '& attr 14', 'chk-all-bytes'),
               ('(* units 4294967296)', '(* units 65536)', 'chk-many-files'),
               ('(= (+ cluster 1) link)', '(< cluster link)', 'chk-fragmented'),
               ('12) 4088', '12) 4080', 'chk-media-marker'),
               ('4088 65528', '4088 65527', 'chk-bad-sector'),
               ('(& flags 114)', '(& flags 18)', 'chk-inspection'),
               ('(& flags 114) 2', '(& flags 114) 0', 'chk-publish'),
               ('(< error 0)', '(/= error 0)', 'chk-crosslink'),
               ('((= i 1) 100)', '((= i 1) 10)', 'chk-orphan-digits'),
               ('(& flags 114)', '(& flags 50)', 'chk-defer')],
    'append': [('(or drive path)', 'path', 'append-drive-path'),
               ('(= extended 0)', '1', 'append-x-off'),
               ('(& mode (! bit))', 'mode', 'append-switches')],
    'disk': [
        ('(= request 0)', '(= request 3)', 'empty-action'),
        ('(% action 256)', 'action', 'code-page-open'),
        ('(> action 511)', '(> action 1023)', 'reserved-open'),
        ('(% flags 128)', 'flags', 'shared-write'),
        ('(> (% flags 16) 2)', '(> (% flags 16) 8)', 'reserved-access'),
        ('(> (% flags 128) 66)', '(> (% flags 128) 80)', 'reserved-share'),
    ],
    'driver': [('(= n 7)', '(= n 6)', 'drv-high'),
               ('(= sectors 8)', '(= sectors 9)', 'drv-single'),
               ('(? (= form 1) 15 9)', '(? (= form 1) 15 18)', 'drv-default'),
               ('(- total 1)', '(- total 256)', 'drv-floppy-fat')],
    'ems': [('(+ n 1)', 'n', 'ems-align'),
            ('(> (- size prior) free)', '(>= (- size prior) free)', 'ems-last-page'),
            ('(>= slot n) 0x8b', '(> slot n) 0x8b', 'ems-slot'),
            ('(>= page pages)', '(> page pages)', 'ems-logical'),
            ('(>= page total)', '(> page total)', 'ems-raw-limit'),
            ('(>= end 0x100000)', '(> end 0x100000)', 'ems-wrap'),
            ('(> end (* base 16))', '(>= end (* base 16))', 'ems-below'),
            ('(>= offset 16384)', '(> offset 16384)', 'ems-offset'),
            ('(> (+ offset bytes)', '(>= (+ offset bytes)', 'ems-fit'),
            ('(< from (+ to n))', '(<= from (+ to n))', 'ems-adjacent'),
            ('(+ offset 1)', 'offset', 'ems-reverse'),
            ('(>= id 16)', '(> id 16)', 'ems-set-limit'),
            ('(and release (= current id))', 'release', 'ems-set-last'),
            ('(+ 17 context', '(+ 16 context', 'ems-call-stack'),
            ('(>= new-count n)', '(> new-count n)', 'ems-call-new'),
            ('(>= old-count n)', '(> old-count n)', 'ems-call-old'),
            ('(> op 2) 0x8f', '(> op 3) 0x8f', 'ems-control-range'),
            ('(= same 0)', '(= same 1)', 'ems-control-release')],
    'smartdrv': [('(< n 3)', '(< n 2)', 'smart-short'),
                 ('(< found capacity)', '(<= found capacity)', 'smart-full'),
                 ('(<= (+ lba count) limit)', '(< (+ lba count) limit)', 'smart-fit')],
    'ramdrive': [('(ram-round kb 16)', '(/ kb 16)', 'ram-ems-part'),
                 ('(> wanted pages)', '(< wanted pages)', 'ram-ems-part'),
                 ('(>= (+ root 2) total)', '(> (+ root 2) total)', 'ram-fallback'),
                 ('(< data 4086)', '(<= data 4086)', 'ram-cluster-edge'),
                 ('(= width 128)', '(= width 64)', 'ram-short-sector')],
    'join': [('(= disk host)', '(/= disk host)', 'join-other'),
             ('(> width 3)', '(> width 66)', 'join-shortest'),
             ('(<= host count)', '(< host count)', 'join-longest'),
             ('(> host 0)', '(>= host 0)', 'join-targets'),
             ('(< width 67)', '(<= width 67)', 'join-long'),
             ('(& attr 30)', '(& attr 28)', 'join-hidden')],
    'subst': [('(< (+ count 3) 67)', '(<= (+ count 3) 67)', 'subst-too-long'),
              ('(= dir root)', '(/= dir root)', 'subst-root')],
    'assign': [
        ('(- source 2)', '(- source 1)', 'assign-ram'),
        ('(& table 255)', '(& table 0)', 'assign-identity-b'),
        ('(? changed 2 255)', '(? changed 2 0)', 'assign-unchanged'),
        ('(> c 90)', '(>= c 90)', 'assign-bytes'),
    ],
    'graftabl': [
        ('(= n 437)', '(or (= n 437) (= n 234))', 'graft-positions'),
        ('(< physical 0xc0000)', '(<= physical 0xc0000)', 'graft-rom-first'),
        ('(> physical 0xcfc00)', '(> physical 0xcfc01)', 'graft-rom-over'),
        ('(= n 865)', '(= n 864)', 'graft-no'),
        ('(% (+ offset 2) 65536)', '(+ offset 2)', 'graft-mail-zero'),
        ('(= op 1) 1 0', '(= op 2) 1 0', 'graft-functions'),
        ('(queries-preserve (graft-next a op) b rest)', '(refl)', 'queries-preserve'),
        ('(query p -1 p', '(query p 860 p', 'graft-observations'),
    ],
    'cpu': [
        ('(<= n (- 0x900000 p))', '(< n (- 0x900000 p))', 'guest-last'),
        ('(>= n 0) (<= n (- 0x900000 p))', '(<= n (- 0x900000 p))', 'guest-negative'),
        ('(cpu-bus (+ (cpu-physical 0x2000 0xffff) 1))', '(cpu-physical 0x2000 0)', 'country-length-high'),
        ('(cpu-physical 0x2000 (+ 0xfffd 3))', '(+ (cpu-physical 0x2000 0xfffd) 3)', 'country-payload-wrap'),
    ],
    'tree': [('(< (+ (tree-column 32) 4 13) 148)', '(< (+ (tree-column 32) 4 13) 145)', 'tree-last-nul')],
    'shell': [('(* 2 checking) (* 4 verify)', '(* 4 checking) (* 2 verify)', 'break-alone'),
              ('((= value 2) state)', '((= value 2) bit)', 'switch-show'),
              ('(& state (! bit))', '(& state bit)', 'switch-off'),
              ('(> n 0) (= last 26)', '(>= n 0) (= last 26)', 'append-empty'),
              ('(= last 26)', '(= last 0)', 'append-mark'),
              ('((= (& mode 3) 2) 0)', '((= (& mode 3) 2) 1)', 'copy-binary'),
              ('((= (& mode 3) 2) 0)', '((& mode 2) 0)', 'copy-both'),
              ('(< before 0) (< after 0)', '(< before 0) (<= after 0)', 'copy-target-binary'),
              ('(and source (= target 0))', '(and source (= target 1))', 'copy-split'),
              ('(or (/= plus 0) (and source', '(or plus (and source', 'copy-plus'),
              ('(<= (+ used width) 0x400000)', '(< (+ used width) 0x400000)', 'copy-limit'),
              ('(or (= c 47) (shell-delimiter c))', '(shell-delimiter c)', 'for-switch'),
              ('(or (= c 47) (shell-delimiter c))', '(or (= c 34) (= c 47) (shell-delimiter c))', 'for-quote'),
              ('(= following 0)', '(<= following 100)', 'for-inside'),
              ('(for-delimiter following)', '(= following 32)', 'for-comma'),
              ('(= following 0)', '(= following 32)', 'for-end'),
              ('(= ch 87) 1', '(= ch 87) 2', 'wide-option'),
              ('(% count 5)', '(% count 6)', 'wide-complete'),
              ('(% rows 23)', '(% rows 24)', 'page-first'),
              ('(+ hour 11)', '(+ hour 10)', 'midnight'),
              ('((= prior 2) 2)', '((= prior 2) 1)', 'erase-mixed'),
              ('(each -1)', '(each 2)', 'erase-prompt'),
              ('((= c 89) 1)', '((= c 89) 0)', 'erase-yes'),
              ('((< c 0) -1)', '((< c 0) 1)', 'erase-eof'),
              ('((= stop 92) 2)', '((= stop 92) 3)', 'rename-path'),
              ('((= first 32) 3)', '((= first 32) 0)', 'rename-blank'),
              ('(? (< id 2) 2 id)', 'id', 'last-floppy'),
              ('(= second 58)', '0', 'last-colon'),
              ('(> id 0)', '(>= id 0)', 'last-none'),
              ('(keyword 2)', '(keyword 1)', 'filename-keyword'),
              ('(< count 2)', '(<= count 2)', 'filename-extra'),
              ('(or adjacent semi)', 'adjacent', 'converter-semicolon'),
              ('(? (= c 43) adjacent 0)', '(? (= c 43) 1 0)', 'spaced-plus'),
              ('(count-positions prev x y prior) b room',
               '(count-positions prev x y prior) (false) room', 'count-positions'),
              ('(trace (Arguments fields i 3))) False\n  (match (count-positions fields i 3 trace)',
               '(trace (Arguments fields i 2))) False\n  (match (count-positions fields i 2 trace)', 'no-third-name'),
              ('(field (field (empty-fields) (false)) (true)) 2 1',
               '(field (field (empty-fields) (true)) (false)) 2 1', 'missing-first')],
    'comp': [('(trace (Scan events 11))) False\n  (match (mismatch-bound events 11 trace)',
              '(trace (Scan events 10))) False\n  (match (mismatch-bound events 10 trace)', 'no-eleventh'),
             ('(mismatch-bound prev n prior) ready', '(level0) ready', 'mismatch-bound'),
             ('(Scan (different (boundary (different (empty-scan)))) 2)',
              '(Scan (different (different (empty-scan))) 2)', 'two-blocks')],
    'attrib': [('(| (& old (! minus)) plus)', '(? (= old 237) 0 (| (& old (! minus)) plus))', 'attrib-byte')],
    'exe2bin': [('(bad (== i64 0 (< (+ (+ (* seg 16) off) 1)', '(bad (== i64 0 (< (+ (+ (* seg 16) off) 2)', 'outside-image'),
                ('(good (== i64 1 (< (+ (+ (* seg 16) off) 1)', '(good (== i64 1 (< (+ (+ (* seg 16) off) 0)', 'inside-image'),
                ('(? (= ready 0) 0', '(? (= ready 0) 1', 'no-recovery'),
                ('(? (< target 0) 0 1)', '(? (< target -1) 0 1)', 'refuse-target'),
                ('(record 1 1 2 1', '(record 1 1 3 1', 'valid-last-word'),
                ('(record 1 1 2 1 (no-fixups) (finish 1))', '(finish 1)', 'valid-last-word')],
    'asm_transfer': [
        ('(> n 0)', '(>= n 0)', 'transfer-empty'),
        ('(law x)', '(law y)', 'source-invariant'),
        ('(law y)', '(law x)', 'dest-invariant'),
        ('(source-invariant 0xaa flags prefix a b', '(source-invariant 0xaa flags prefix b a', 'stores-keep-source'),
        ('(source-invariant 0xab flags prefix a b', '(source-invariant 0xab flags prefix b a', 'word-stores-keep-source'),
        ('(source-invariant 0xae flags prefix a b', '(source-invariant 0xae flags prefix b a', 'scans-keep-source'),
        ('(source-invariant 0xaf flags prefix a b', '(source-invariant 0xaf flags prefix b a', 'word-scans-keep-source'),
        ('(dest-invariant 0xac flags prefix a b', '(dest-invariant 0xac flags prefix b a', 'loads-keep-dest'),
        ('(dest-invariant 0xad flags prefix a b', '(dest-invariant 0xad flags prefix b a', 'word-loads-keep-dest'),
        ('(stepped 65534 65535 1', '(stepped 65534 65534 1', 'two-moves'),
        ('(& opcode 0xfe)', 'opcode', 'word-store-index'),
        ('(= (transfer-family kind) 0xae) si', '(= (transfer-family kind) 0xaf) si', 'scas-preserves-si'),
        ('(= (% (transfer-family kind) 8) 6)', '(= (% (transfer-family kind) 8) 4)', 'word-compare-stop'),
        ('(< pc 0x60102c)', '(<= pc 0x60102c)', 'after-mapper'),
        ('(& old 0xf72a)', '(& old 0xf32a)', 'preserve-control'),
        ('(% (+ 1 address) 0x100000)', '(% address 0x100000)', 'wrapped-high'),
        ('(+ 1 (& kind 1))', '2', 'movs-source'),
        ('(& flags 0x400) (- 0 width)', '(& flags 0x200) (- 0 width)', 'movs-source'),
        ('(or (= prefix 0xf2) (= prefix 0xf3))', '1', 'no-prefix'),
        ('(transfer-ready cx)))', '1))', 'no-count'),
        ('(/= (transfer-family kind) 0xa8)', '1', 'no-accumulator-test'),
        ('(transfer-again kind prefix (transfer-step cx -1) (& zero 1))',
         '(transfer-ready (transfer-step cx -1))', 'compare-mismatch'),
        ('(stepped 1 4 2 1 (registers', '(stepped 1 4 2 0 (registers', 'scan-match'),
        ('(Transfers 0xa4 0x400 0xf3 (registers 0 1 2 1)',
         '(Transfers 0xa5 0x400 0xf3 (registers 0 1 2 1)', 'two-byte-moves'),
    ],
    'asm_induction': [
        ('(Reservation (S n) (S free) left)', '(Reservation (S n) free left)', 'reserve-conserves'),
        ('(Reservation 0 free free)', '(Reservation 0 free (S free))', 'reserve-conserves'),
        ('(trace (Reservation 3 2 left))) False\n  (match (reserve-exact 3 2 left',
         '(trace (Reservation 2 2 left))) False\n  (match (reserve-exact 2 2 left', 'directory-one-short'),
    ],
    'cpu-induction': [
        ('(cpu-repeat-more 4 cx 0xf3 0)', '(cpu-repeat-more 6 cx 0xf3 0)', 'cpu-last-move'),
        ('(? (= cx 0) 0', '(? (= cx 0) 1', 'cpu-empty-cx'),
        ('(? (= wide 0) -1 -2)', '-2', 'cpu-movsb-backward'),
        ('(? (= wide 0) 1 2)', '1', 'cpu-movsw-forward'),
        ('(cpu-move-step n n -1)', '(cpu-move-step n n 1)', 'cpu-resume-cx'),
        ('(cpu-remaining earlier cx) step)))', 'cx step)))', 'cpu-resume-movs'),
    ],
    'asm_sort': [('(<= left right)', '(= left right)', 'sort-left-first'),
                 ('(+ 1 (/ n 2))', '(/ n 2)', 'sort-max-lines'),
                 ('(sort-pick (/ b 4) (/ d 4) d b)', '(sort-pick (/ b 4) (/ d 4) b d)', 'sort-merge-cases'),
                 ('(- 65278 used)', '(- 65277 used)', 'sort-merge-cases')],
    'asm': [
        ('(asm-process-frame depth) 60 4', '(asm-process-frame depth) 60', 'asm-frame-end'),
        ('(- table 0xf0000)', '(- table 0x100000)', 'asm-handle-origin'),
        ('(% (+ 65536 next delta) 65536)', '(+ next delta)', 'asm-high-branch'),
        ('(> out 0xc00000)', '(>= out 0xc00000)', 'asm-full-pipe'),
        ('(> (- end start) 4096)', '(> (- end start) 4097)', 'asm-full-line'),
        ('(% (+ base (* high 65536) low) 4294967296)', '(+ base (* high 65536) low)', 'asm-seek-wrap'),
        ('(< entry 65536)', '(<= entry 65536)', 'asm-high-bank'),
        ('(+ 16 (/ span 16)', '(+ 15 (/ span 16)', 'asm-small-image'),
        ('(? (< extra minimum) minimum extra)', 'extra', 'asm-minimum-image'),
    ],
    'fat': [('(>= value 4088)', '(> value 4088)', 'fat-first-end-small'),
            ('(>= value 65528)', '(> value 65528)', 'fat-first-end-large'),
            ('(& entry 65535)', 'entry', 'fat-large-word'),
            ('(& entry 4095)', 'entry', 'fat-wide-even'),
            ('(* (/ word 4096) 4096)', '0', 'fat-even-word'),
            ('(+ (% word 16) (* value 16))', '(* value 16)', 'fat-odd-word'),
            ('(% word 4096)', '(/ word 16)', 'fat-read-even'),
            ('(/ word 16)', '(% word 4096)', 'fat-read-odd'),
            ('(>= (+ (% offset 65536)', '(> (+ (% offset 65536)', 'fcb-exact-end')],
    'handles': [('(< n 20)', '(< n 0)', 'minimum-handles'),
                ('(>= n 8)', '(> n 8)', 'files-first'),
                ('(<= n 255)', '(< n 255)', 'files-last'),
                ('(? input 3 1)', '(? input 1 1)', 'files-input'),
                ('(? input 4 3)', '(? input 3 3)', 'files-both')],
    'sectors': [('(< lba 8192)', '(<= lba 8192)', 'pio-one-past'),
                ('(+ 8192 lba)', '(+ 8191 lba)', 'pio-first-retry'),
                ('(< p 0x3804000)', '(<= p 0x3804000)', 'pio-over-slot'),
                ('(< p 0x9ed000)', '(<= p 0x9ed000)', 'pio-over-line'),
                ('(< upper 28672)', '(<= upper 28672)', 'disk-window-exact'),
                ('(? (= flushed 0) -29 1)', '1', 'flush-retry'),
                ('(? (= attempt 0) changed 1)', 'changed', 'retry-reverted'),
                ('(await-flush old earlier)', '(refl)', 'await-flush')],
    'streams': [('(read-next end a n) (read-next end a n)', '(read-next end a n) b', 'shared-reads'),
                ('(resume-reads end h u v p x y before prior)',
                 '(resume-reads end h u v p x x before prior)', 'resume-reads'),
                ('(<= n 0) 0 (? (>= p end)', '(= n 0) 0 (? (>= p end)', 'no-negative-read'),
                ('(Aliases 9 2 (request (request (empty) (false) 4) (true) 6)',
                 '(Aliases 9 2 (request (request (empty) (true) 4) (false) 6)', 'shared-limit')],
}


def check_shorthand():
    # skip quoted text, character constants and comments. the declaration
    # of result supplies the two labels required by the shorthand itself.
    literal = re.compile(r'#\\(?:\w+|.)|"(?:\\.|[^"\\])*"|;[^\n]*')
    long_form = re.compile(
        r'\(\s*(?:if|fmap|bind|ap|String|Volatile|Ptr|Own|Ref|RefMut|Result|Ok|Failed)(?=[\s)])'
        r'|\(\s*variant\s+(?:Ok|Failed)(?=[\s)])'
        r'|(?<=[(\s])(?:Functor|Applicative|Monad|Alternative|Type|>>==)(?=[\s)])')
    count = 0
    for folder in ('src', 'asm', 'tests/rigor'):
        for path in sorted(Path(folder).rglob('*.sl')):
            count += 1
            text = literal.sub(lambda m: '\n' * m[0].count('\n'), path.read_text())
            text = re.sub(r'\(sum\s+\(Failed\s+i64\)\s+\(Ok\s+A\)\)', '', text)
            if match := long_form.search(text):
                line = text.count('\n', 0, match.start()) + 1
                raise SystemExit(f'{path}:{line} use shorthand for {match[0]}')
    print(f'checked shorthand in {count} Slang sources')


def slang(command, reject=None, *, diagnostic=None):
    run = subprocess.run(command, capture_output=True, text=True, timeout=120)
    output = run.stdout + run.stderr
    rejected = (run.returncode == 2 and 'error [type-error]' in output
                and f"theorem '{reject}' declared here" in output)
    if diagnostic:
        passed = run.returncode == 2 and f'error [{diagnostic}]' in output
    elif reject:
        passed = rejected
    else:
        passed = run.returncode == 1 and 'warning [dubious-assert]' not in output
    if not passed:
        raise SystemExit(f'failed {command}\n{output}')


def strict_bounds(check, vm, machine):
    cases = [
        ('(let ((a (arr (10 11 12 9)))) (at a 3))', '3)', ['-1)', '4)']),
        ('(let ((a (arr (10 11 12 9)))) (loop for i from 0 below 4 sum (at a i)))',
         'below 4', ['below 5']),
        ('(let ((a (arr (0 1)))) (declare (mutable a)) '
         '(let ((i (at a 0))) (at a 0 2) (at a i)))', '(at a i)', ['(at a (at a 0))']),
        # a packed fat12 entry may straddle the last two bytes of the fat.
        ('(let ((fat (arr (240 255 255 1 2 3)))) (let ((p (+ 3 (/ 3 2)))) '
         '(+ (at fat p) (* 256 (at fat (+ p 1))))))', '1 2 3', ['1 2']),
    ]
    with tempfile.TemporaryDirectory(dir='bin') as folder:
        path = Path(folder) / 'bounds.sl'
        for source, old, changes in cases:
            path.write_text(source)
            for tool in (check, vm, machine):
                slang([*tool, path])
            for new in changes:
                path.write_text(source.replace(old, new))
                for tool in (check, vm, machine):
                    slang([*tool, path], diagnostic='memory-proof')
        # the compiler warns about explicit admissions. certification must fail.
        path.write_text('(theorem admitted () (Eq Nat 0 1) (assert true)) 0')
        for tool in (vm, machine):
            slang([*tool, path], diagnostic='safety-assumption')
    print('strict bounds passed with five rejected accesses and an excluded assumption', flush=True)


def restricted_flags(depth=65536, *, work=10000000):
    limits = [arg for key in LIMITS.split()
              for arg in ('--limit', f'{key}={depth if key == "call-depth" else 65536}')]
    return ['--restricted', f'--work-limit={work}', *limits]


def loader_stack(source):
    command = [CHECKER, '--backend=sysv', '--machine-code', *restricted_flags(9)]
    run = subprocess.run([*command, '--format=json', source],
                         capture_output=True, text=True, timeout=120)
    if run.returncode != 1:
        raise SystemExit(f'failed to check loader stack\n{run.stdout}{run.stderr}')
    entry = json.loads(run.stdout)['verification']['machine_entry']
    if 'stack_peak' not in entry:
        # older checkers report an estimate and cannot enforce a byte limit.
        print('machine stack limit skipped on the earlier checker', flush=True)
        return
    peak = entry['stack_peak']
    size = entry['stack_bytes']
    if not peak or size < 1 or size != (sum(f['bytes'] for f in peak['frames'])
                                       + peak['red_zone_bytes'] + peak['service_return_bytes']):
        raise SystemExit(f'inconsistent loader stack peak {entry}')
    slang([*command, '--limit', f'stack-bytes={size}', source])
    slang([*command, '--limit', f'stack-bytes={size - 1}', source], diagnostic='resource-proof')
    print(f'closed SysV loader passed with {size} stack bytes and was rejected at {size - 1}', flush=True)


def proof_backends(source=None):
    # evaluating all 4096 psp sizes takes more checker steps. the program
    # and its negative controls still have the same resource limits.
    flags = restricted_flags(work=32000000) if source and source.stem == 'prefix' else restricted_flags()
    return [VM, '--backend=vm', *flags], [CHECKER, '--backend=sysv', '--machine-code', *flags]


def proofs():
    inputs = sorted(Path('src/proofs').glob('*.sl'))
    inputs.append(Path('tests/rigor/cpu-induction.sl'))
    if {source.stem for source in inputs} != CONTROLS.keys():
        raise SystemExit('missing proof or negative control')
    check = [COMPILER]
    if os.environ.get('OPT', 'flash') == 'flash':
        check.append('flash')
    check += ['--strict-memory', '--type-work', '200000000', '--run']
    vm, machine = proof_backends()
    strict_bounds(check, vm, machine)
    # check the executable scanner predicates as well as the proof files.
    for entry in ('space-byte', 'assign-stop', 'assign-separator'):
        slang([*vm, '--check-entry=' + entry, 'src/programs/bits/separators.sl'])
    for source in inputs:
        vm, machine = proof_backends(source)
        slang([*check, source])
        slang([*vm, source])
        slang([*machine, source])
        text = source.read_text()
        # keep the concatenated proof self-contained in the temporary directory.
        for line in text.splitlines():
            if line.startswith('(include'):
                text = text.replace(line, (source.parent / line.split('"')[1]).read_text())
        checks = [CONTROLS[source.stem], *EXTRA_CONTROLS.get(source.stem, [])]
        for old, new, proof in checks:
            if text.count(old) != 1:
                raise SystemExit(f'stale control for {source}')
            with tempfile.TemporaryDirectory(dir='bin') as folder:
                mutation = Path(folder) / source.name
                mutation.write_text(text.replace(old, new))
                slang([*check, mutation], reject=proof)
                slang([*machine, mutation], reject=proof)
                slang([*vm, mutation], reject=proof)
            print(f'{source} passes and rejects a change to {proof}', flush=True)


def combinators():
    level = os.environ.get('OPT', 'flash')
    command = [COMPILER, level if level == 'flash' else '-' + level, '--strict-memory', '--run', 'tests/rigor/combinators.sl']
    run = subprocess.run(command, capture_output=True, text=True, timeout=60)
    if run.returncode != 1 or run.stdout.strip() != '513':
        raise SystemExit(f'failed {command}\n{run.stdout}{run.stderr}')
    print('513 reader and applicative loader cases passed', flush=True)
    # check the same loader without host i/o. reducing the source depth
    # by one must fail even when optimization emits a constant result.
    source = 'tests/rigor/loader-closed.sl'
    for tool in ([VM, '--backend=vm'], [CHECKER, '--backend=native'],
                 [CHECKER, '--backend=sysv', '--machine-code']):
        slang([*tool, *restricted_flags(9), source])
        slang([*tool, *restricted_flags(8), source], diagnostic='resource-proof')
    print('closed loader passed at call depth 9 and was rejected at 8 on all three targets', flush=True)
    loader_stack(source)


def check_layout(variant, folder=Path('bin')):
    image = folder / f'{variant}.bin'
    data = image.read_bytes()
    layout = json.loads(image.with_suffix('.bin.map.json').read_text())
    header = struct.unpack_from('<8I', data)
    entries = {item['name']: item for item in layout['functions']}
    sections = {item['name']: item for item in layout['sections']}
    bootstrap, stack = sections['.slang.stack.0'], sections['.slang.stack.1']
    origin, size, bound = ((0x4000000, 1048576, 0x5800000) if variant == 'native'
                           else (0x100000, 262144, 0x400000))
    if (header[:2] != (0x1badb002, 0x10003) or sum(header[:3]) & 0xffffffff
            or int(layout['base'], 0) != origin or header[3:5] != (origin, origin)
            or header[5] != origin + len(data) or header[5] > int(bootstrap['address'], 0)
            or bootstrap['memory_bytes'] != 16384 or stack['memory_bytes'] != size
            or int(bootstrap['address'], 0) + 16384 > int(stack['address'], 0)
            or not int(stack['address'], 0) + size == header[6] <= bound
            or header[7] != int(entries['boot32']['address'], 16)
            or entries['boot32']['mode'] != 'protected32' or entries['kernel64']['mode'] != 'long64'):
        raise SystemExit(f'invalid handoff in {variant}')
    if variant == 'native':
        # Follow the compiler's offsets in the actual file. Other mutable
        # statics can precede the page tables in .bss.
        folder = folder / 'boot-native'
        records = [json.loads(line) for line in (folder / 'obligations.jsonl').read_text().splitlines()]
        facts = {f['binding']: f for r in records if (f := r.get('memory_obligation'))}
        boot = facts['boot32']['observed']
        pages = boot['load_offset']
        gdt = boot['gdt_address'] - origin
        high = facts['expanded-high']['expected']
        # The Multiboot module starts above both stacks. After consuming it,
        # the remaining 2048 - 432 - 192 frames must fit the identity map.
        upper = min(header[6] + (2048 - 432 - 192) * 16384, 0x6000000)
        payload = (folder / 'msboot.bin').read_bytes()
        offset = facts['system-boot']['observed']['load_offset']
        if (high['base'] != header[6] or high['bytes'] != upper - header[6]
                or boot['run_address'] != origin + pages or pages % 4096 or gdt % 16
                or data[pages:pages + 12288] != bytes(12288)
                or data[gdt:gdt + 24] != struct.pack('<3Q', 0, 0x00af9b000000ffff, 0x00cf93000000ffff)
                or len(payload) != 832 or data[offset:offset + 832] != payload):
            raise SystemExit('native image disagrees with the linked memory report')
    if variant == 'assembly':
        payload = (folder / 'asm.bin').read_bytes()
        # check the physical placement of all three independent raw units.
        end = 0
        for unit, address in [('shell', 0x200000), ('guest', 0x280000), ('utility', 0x300000)]:
            part = folder / f'asm-{unit}.bin'
            chunk = part.read_bytes()
            offset = address - 0x200000
            if (int(json.loads(part.with_suffix('.bin.map.json').read_text())['base'], 0) != address
                    or any(payload[end:offset]) or not 0 < len(chunk) <= 0x80000
                    or payload[offset:offset + len(chunk)] != chunk):
                raise SystemExit(f'invalid assembly unit {unit}')
            end = offset + len(chunk)
        if end != len(payload) or data[0x100000:0x100000 + end] != payload:
            raise SystemExit('assembly payload changed at link time')


if __name__ == '__main__':
    os.chdir(ROOT)
    resource.setrlimit(resource.RLIMIT_STACK, (64 << 20, resource.getrlimit(resource.RLIMIT_STACK)[1]))
    Path('bin').mkdir(exist_ok=True)
    check_shorthand()
    proofs()
    combinators()
    for test in ('cpu', 'fat', 'images', 'prebuilt', 'baked', 'capacity', 'module', 'transfers', 'integer', 'dos_services', 'prefix', 'lifecycle', 'char_oper', 'startup_flags', 'file_pool', 'temporary', 'errors',
                 'clock', 'timestamps', 'bios', 'parse_fcb', 'fcb', 'asm', 'persist', 'batch', 'for_loop', 'directories', 'listing', 'erase', 'type_file', 'copy_file', 'rename', 'move', 'redirection', 'truename',
                 'backup', 'ramdrive', 'driver', 'fdisk', 'setup_dos',
                 'smartdrv', 'ems',
                 'filters', 'tree', 'attrib', 'exe2bin', 'label', 'comp', 'fc', 'replace', 'recover', 'diskcopy', 'format', 'system', 'xcopy', 'edlin', 'utilities',
                 'nls', 'nlsfunc', 'country', 'keyb', 'debug', 'ifs', 'serial', 'mode', 'fastopen', 'mem', 'share', 'chkdsk', 'append', 'assign', 'subst', 'join', 'graftabl', 'glyphs', 'multiplex', 'ansi', 'console'):
        subprocess.run(['python3', f'tests/rigor/{test}.py'], check=True)
    if Path("bin/reference/reference.img").is_file():
        for test in ("reference", "programs"):
            subprocess.run(["python3", f"tests/rigor/{test}.py"], check=True)
    else:
        print("original system comparisons skipped because bin/reference/reference.img is absent")
    for name in ('native', 'assembly'):
        check_layout(name)
