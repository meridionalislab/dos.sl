## Command guide

The [directory command tests](tests/rigor/directories.py) check CD,
CHDIR, MD, MKDIR, RD, RMDIR and TRUENAME on original DOS and both ports.
The shell resolves dot components before accessing the disk and folds
long names into 8.3 fields. TRUENAME expands wildcards even for missing
directories. Errors leave the previous exit status intact and go to the
console when normal output goes to a file.

[DIR and VOL](tests/rigor/listing.py) use the selected volume's
label and serial number. `DIR BOX` lists the directory. `DIR BOX\Z`
also finds `Z.TXT`, while `DIR BOX\Z.` asks for the name without an
extension. `DIR /W` prints five entries per line and `DIR /P` pauses
after 23 rows. Both switches work together. Dates and times use the
active country record. A redirected listing includes the clusters
already used by its own output when it reports free space.

The tests compare exact output, console diagnostics and exit status
with the US release. Run `python3 tests/rigor/listing.py --all-pages`
to check all 46 country and code page pairs. The two-drive tests
read B and write to A. They require a mounted B volume. A single
floppy drive cannot yet switch diskettes in response to `VOL B:`.

[DEL and ERASE](tests/rigor/erase.py) accept a single filename,
directory or 8.3 pattern. `DEL BOX` and `DEL BOX\*.*` ask once before
deleting files in BOX. **`DEL BOX\*` deletes extensionless files
without asking.** Subdirectories and hidden, system and read-only files
stay in place. Changes to a disk mounted with `--persist` survive a reboot.

Use `DEL B:\BOX\*.TXT /P` to confirm each file. Put `/P` last on the
original release. With `/P` first, DOS can ask to delete files on A
even when the path specifies B. Both ports keep the explicit drive
in either order. They require a complete reply ending with Enter and
stop on end of input or Ctrl-C. A mismatched pair of FATs prevents
deletion.

[TYPE](tests/rigor/type_file.py) takes one file. It stops before the
first Ctrl-Z and preserves the other bytes, including zero, when
writing to a file. For example, `TYPE NOTES.TXT >SHORT.TXT` saves
the text before Ctrl-Z. Wildcards are invalid. A missing file, a
missing directory and an attempt to read a directory produce different
diagnostics on standard error. APPEND searches with the original
argument after a local lookup fails.

[COPY](tests/rigor/copy_file.py) copies a file in binary mode by
default. Use `COPY /V DATA.BIN B:\SAVE` to verify the bytes on B after
writing them. An existing directory keeps the source name. With no
destination the current directory is used. `COPY BOX\*.TXT *.BAK` makes
one file per match and `COPY BOX\*.TXT NOTES` combines the matches
in directory order. Hidden and system files stay out of the search.

`COPY A.TXT+B.TXT NOTES` stops each input at Ctrl-Z and writes a
final Ctrl-Z. Use `COPY /B A.BIN+B.BIN BOTH.BIN` for binary data.
An `/A` or `/B` after a source changes the mode for that source and
the ones that follow it. A switch on the destination controls the
final marker. A wildcard going to one literal name can change modes
at the first close and leave a marker between files.

Use `COPY CON NOTE.TXT` to type a file. Press Enter after each
complete line. Finish with Ctrl-Z or F6 and then Enter. Text before
that key on the last line is saved without a newline. Add `/A` after
the filename to include a final Ctrl-Z. `COPY NOTE.TXT CON` sends
the text to the console up to the first Ctrl-Z. Use `/B` to send
all bytes. A named console stays on the keyboard or screen when
the other streams are redirected. DOS refuses binary reads from
`CON` or `NUL`. **A failed binary device read in a list can delete
the destination, even when it was the first source.**

**COPY replaces an existing writable destination without asking.**
An empty transfer can remove it. In a list, name the destination
first if it also supplies input. Using it again later can lose its
contents. With wildcard lists on both sides, DOS takes the next
matching name from the first search and opens it under the last
input directory. Both ports follow this rule. Use one directory for
all the inputs to avoid that change of path.

[REN and RENAME](tests/rigor/rename.py) keep files in their original
directory. `REN BOX\*.TXT *.BAK` changes the extension of each matching
file, including read-only files. Hidden files, system files and
directories stay in place. The second argument takes a name without a
drive or directory. Each `?` keeps the source character at that position.

**A duplicate name stops the command and leaves earlier renames in
place.** For example, `REN BOX\*.TXT SAME.TXT` can rename the first
match and fail on the second. The tests also check the FCB rename
service, reserved names, timestamps and file contents after a reboot.

Programs can use [INT 21h/56h](tests/rigor/move.py) to move a file to
another directory on the same drive or rename a directory in place.
Pass the source at DS:DX and the destination at ES:DI. Both must be
zero-terminated paths without wildcards. A root destination keeps the
original filename. On success carry clears and AX holds 0012h. A move
between drives returns error 17. Renaming the current directory returns
error 16. With SHARE installed, a rename can close compatibility-mode
handles, including duplicates. The tests use the Fail response for
sharing violations. Interactive critical-error handling remains open.

The [INT 21h/60h tests](tests/rigor/truename.py) check the translated
name, AX, carry, and writes to the caller's buffer. They run in the
root directory and a subdirectory, with separate and overlapping
buffers. Both ports translate UNC names without contacting a server.
The ports return error 2 when the result and its terminator exceed
128 bytes. Original DOS can write past that limit.

`ASSIGN B=A` makes B an alias for the mounted A volume. `ASSIGN /STA`
reports the aliases. Run `ASSIGN` without arguments to reset them. Both
ports expose the resident drive table through INT 2Fh function 06h and
preserve it across program loads alongside GRAFTABL. ASSIGN accepts both
floppy letters and any installed RAM drives. The alias shares the disk
and current directory. Physical floppy swaps remain open.

[SUBST](tests/rigor/subst.py) maps a logical drive to an existing directory
on a mounted volume. Each mapping has a separate working directory. For example,
`SUBST D: A:\SRC` creates D and `SUBST D: /D` removes it. LASTDRIVE
sets the highest available letter. The default is E. Both `LASTDRIVE=Z`
and `LASTDRIVE=Z:` work. The table always includes A and B and expands
to cover installed drives. INT 21h/52h exposes current directory
records. Direct guest edits to these records and network targets remain open.

A program can read or set the DOS switch character with
[INT 21h/37h](tests/rigor/char_oper.py) and AL equal to 0 or 1.
DL holds the character. It starts as `/` and persists across program
loads. Subfunction 2 always returns FFh in DL for device availability.
Subfunction 3 leaves the setting unchanged. Unsupported subfunctions
return FFh in AL. All preserve carry and the previous DOS error.

The original COMMAND.COM reads the switch character when it starts.
The guest tests run its relocated code with `/C DIR` and `/C ECHO`.
The built-in shells still use `/` for their own switches.

`BREAK=ON` in CONFIG.SYS enables the extended Ctrl-C check flag before
AUTOEXEC.BAT. COMMAND and guests share the flag through INT 21h/33h.
Subfunctions 0, 1 and 2 read, set and exchange it. Subfunctions 3 and
4 leave the CPSW state unchanged as in DOS 4.00. Subfunction 5 returns
the boot drive A. The [startup tests](tests/rigor/startup_flags.py)
check the flag, VERIFY and drive count. Invalid lines leave earlier
settings intact. CPSW and MULTITRACK accept ON or OFF. The ports use
sector transfers and do not emulate BIOS multi-track scheduling or
all DOS Ctrl-C interruption points.

Use `BREAK`, `VERIFY` or `ECHO` alone to see the current setting.
Each accepts ON or OFF, with an optional equals sign and a trailing
comma. `BREAK ON extra` and `VERIFY ON extra` leave the setting
unchanged and report the error on the console. `ECHO ON extra`
prints `ON extra`. ECHO preserves spaces after the first separator.
Use `ECHO.` to write a blank line.

[JOIN](tests/rigor/join.py) attaches a volume to an empty root directory
on the other drive. For example, `JOIN B: A:\DATA` makes B available
under `A:\DATA`. Run `JOIN` to list the attachment and `JOIN B: /D` to
remove it. The ports support one attachment between mounted volumes.
Detaching while a SUBST working directory lies within the joined tree can reset
that directory differently from the original.

`APPEND \DOC;\SRC` searches those directories in order after ordinary opens
fail. `/X` extends the search to FindFirst and guest EXEC. `/PATH:OFF`
limits it to unqualified names. Install with `/E` to use the APPEND
environment variable. The [guest tests](tests/rigor/append.py) cover
INT 2Fh state, extended open, true names and FCB operations. TopView,
legacy APPEND clients and all combinations of shell PATH and EXEC
are still incomplete.

[DEBUG](tests/rigor/debug.py) accepts console and redirected commands.
Try `debug`, `e 100 01 02 03`, `d 100 l3`, then `q`. The two ports
support C, D, E, F, H, M, N, R, S and Q. L reads up to FF00h bytes from
a binary or COM file. W saves up to FFFFh bytes. The ports use their
own guest PSP at 1000h.

A and U cover common 8086 integer, memory and branch forms, plus DB
and DW for assembly. G, T and P use each port’s interpreter with a
65,536-instruction limit. G accepts up to ten breakpoints. P steps
over direct near calls. The debugger handles INT 20h, INT 3 and DOS
functions 00h, 02h, 09h and 4Ch. Other interrupts, tracing into DOS,
full instruction syntax, EXE and Intel HEX loading, sector transfers,
port I/O and EMS commands remain open. The tests compare the original
DEBUG.COM on its own floppy, accounting for the different PSP segments.

[EDLIN](tests/rigor/edlin.py) edits numbered lines, transfers text and
saves the prior file as a backup. The editor accepts up to 65,532 source
bytes and stages up to 65,534 edited bytes. Streaming larger files
through W and A and advanced console recall are still open.
[XCOPY](tests/rigor/xcopy.py) handles recursive copies, empty directories,
archive selection, date thresholds and interactive prompts. Its /V
reads back the mounted volume. Physical media verification and swaps
are outside this implementation.

[CHKDSK](tests/rigor/chkdsk.py) inspects mounted FAT12 and FAT16
volumes, file fragmentation, hidden files and allocation totals.
**/F changes the disk.** It corrects file sizes, clears invalid file
heads, ends broken file chains and repairs the cluster numbers in
intact dot entries. As in DOS, after a chain is shortened a second
/F may be needed to adjust the file size. For lost chains, enter
`Y` to create FILE0000.CHK and subsequent available names in the
root, or `N` to **free the lost clusters**. Without /F both replies
only report the proposed result. Recovery keeps complete allocation
units, which may contain old bytes past the original end of a file.

A cross-link between live files, a cyclic chain, a malformed directory
or inconsistent FAT copies block repairs and return 255. An interrupted
prompt or insufficient room for recovered entries also leaves the
volume unchanged. The ports avoid the original's wrapped count when
the root is full. The reported free memory reflects the guest PSP at
1000h, which leaves 480 more bytes available than on the reference boot.

DATE and TIME set a per-boot offset from the emulated hardware clock.
They affect INT 21h functions 2Ah through 2Dh, the prompt and FAT write
times. A straight binary COPY preserves the write time. Combined files
receive a new timestamp. Clock updates have one-second resolution plus
the requested hundredths offset. Original DOS rounds to
timer ticks. Both ports clear unwritten gaps before a random record write.
On the reference disk a write past a truncated file could reveal old data.

The command processor handles unqualified ported utility names.
An explicit executable name such as `FIND.EXE` selects a guest
program supplied on the volume. The integration tests exercise some
original programs this way. Running the guest program does not establish
feature parity for its Slang counterpart. The unqualified names
`SELECT.COM` and `SELECT.EXE` are exceptions. They invoke the two
built-in stages of DOS setup. A path such as `A:\SELECT.EXE` still
selects a guest file.

[Redirection](tests/rigor/redirection.py) follows COMMAND's search
order. A missing external command leaves its output file alone. With
`CALL`, `IF` or a pipeline the shell may already have created or
truncated the file when it reports the missing command. Appending
with `>>` starts at the last byte if it is Ctrl-Z. A command that
writes nothing leaves that byte in place. Hidden and system files
accept appends but reject truncation. Read-only files reject both.

[FOR](tests/rigor/for_loop.py) takes one variable. At the prompt,
use `FOR %i IN (BOX\*.TXT) DO ECHO %i`. In a batch file double each
percent sign. The variable is case sensitive. DOS keeps the directory
prefix you typed and supplies the matching short filename. Literal
items run even if they name no file. A wildcard with no matches
contributes no items.

Use `FOR %%i IN (one two three) DO GREET %%i>>LOG.TXT` in a batch
file to save all three greetings. The loop reopens the same output
name each time. With `>` only the last greeting remains. If the body
starts with `IF`, the first true condition uses the redirection and
later iterations use the console. DOS rejects nested loops when
the inner command runs.

[MODE](tests/rigor/mode.py) configures the serial port with commands
such as `MODE COM1:96,N,8,1` and `MODE COM1 BAUD=24 PARITY=E DATA=7`.
`MODE COM1 /STA` reports the current retry setting. The AT BIOS profile
supports the eight rates from 110 through 9600. DOS reports an explicit
`STOP=2` in the message but only sets the UART bit when it defaults to
two stops at 110 baud. Both ports reproduce this behavior. Extended
initialization, the resident retry handler, additional serial devices
and keyboard repeat settings remain open. Other device modes are outside
this implementation.

[Guest COM1](tests/rigor/serial.py) maintains its own UART registers
across program loads. INT 14h and port instructions at 3F8h through
3FFh share the divisor, line control, scratch and loopback state.
Outgoing bytes stay inside the guest. The BIOS simulates a receive
timeout on an empty buffer. IRQ delivery, hardware timing, full FIFO
behavior and external serial connections remain open.

[IFSFUNC and FILESYS](tests/rigor/ifs.py) model the US boot with no
installable file system drivers. IFSFUNC accepts `NAMES=0` through
`NAMES=255`. It reports an invalid configuration and installs a
resident handler. FILESYS lists no entries. Attach and detach return
the US build's error levels and change diagnostics after installation.
INT 21h functions 5F07h and 5F08h enable and disable local drive records.
Loading file system drivers and redirecting network requests remain open.

[DRIVER.SYS](tests/rigor/driver.py) gives a floppy another drive
letter. For example, `DEVICE=DRIVER.SYS /D:0 /F:7 /S:18` exposes the
first floppy as C when it is the first block driver in CONFIG.SYS.
`/D:1` selects B. **Writes through either name change the same image.**
Each letter has its own current directory. DRIVER and RAMDRIVE take
letters in configuration order up to Z. The guest sees DOS drive
parameter blocks, device headers and current directory records.
INT 21h function 440Dh with CX=0860h returns the configured geometry
or the mounted disk's BPB. The [geometry proofs](src/proofs/driver.sl)
cover the accepted forms, bounds, FAT size and media descriptors.

Both ports keep the same media inserted. They skip disk swap prompts,
accept `/C` without a hardware change line and leave mappings to absent
BIOS drives unavailable. Dynamic disk ownership and hardware timing
remain open.

Both CONFIG.SYS readers recognize the final path component in
`DEVICE=A:\DOS\RAMDRIVE.SYS 256 512 64 /E`. The built-in block driver
creates a fresh 256 KiB FAT12 disk with 512-byte sectors and 64 root
entries. With no other block drivers, the first disk is C even on
the single-floppy reference PC and the second is D. Up to two RAM
disks can be installed. Both disappear at shutdown, including
when the physical images use `--persist`. The guest can access files,
directories, absolute sectors, drive parameter blocks and device headers.

The defaults are 64 KiB, 512 bytes and 64 entries. The driver accepts
128-, 256- or 512-byte sectors and 2 to 1024 root entries, rounded up
to whole sectors. Without `/E` the allocation reduces the transient
arena by its data size, with a combined limit of 525 KiB. `/E` uses
the private upper memory slots without reducing guest conventional
memory. With EMM386 installed first, `/A` allocates a handle from
expanded memory. The disk rounds up to whole 16 KiB pages and shrinks
to fit the free pool. INT 67h and DOS disk I/O share the same bytes.
Without a manager, the request reports the missing driver. A 1024-byte
sector request prints the DOS boot error and continues without a key
prompt. General binary driver loading, direct strategy calls and memory
preservation across a warm reset remain open. The
[RAMDrive tests](tests/rigor/ramdrive.py) compare the original block
layout, guest operations, mappings and cold restarts. The
[proofs](src/proofs/ramdrive.sl) cover argument and geometry boundaries.

`DEVICE=EMM386.SYS 256 M4` reserves 256 KiB of expanded memory and puts
the four 16 KiB page windows at D000h. The system handle initially
owns 384 KiB of conventional memory. Omit the arguments for these
defaults. The manager accepts sizes up to 32768 KiB, subject to backed
RAM. M0 through M8 select a frame and `X:D000-D3FF` excludes a range
from automatic selection. The ports keep the same PC memory layout
when DOS warns about an explicit frame overlapping an option ROM.

The [Slang](src/drivers/emm386/ems.sl) and [assembly](asm/ems.sl) managers
support INT 67h allocation, resizing, mapping by slot or segment,
handle names, page directories, saved contexts and partial maps.
Function 5Bh switches among 16 register sets. Set zero accepts a
caller-supplied map at ES:DI. New sets inherit the current page map.
The [register tests](tests/rigor/ems_sets.asm) check exhaustion, reuse,
mapped bytes and the driver's response to unsupported DMA operations.

Programs can open `EMMXXXX0` and query it with DOS device calls.
The [device check](tests/rigor/ems_device.asm) covers the character
header, path translation, status and transfers that leave the input
buffer untouched. Function 5Ch acknowledges warm boot preparation.
Function 5Dh controls access to the hardware information and alternate
register sets. The [OS/E client](tests/rigor/ems_control.asm) uses
the values returned by the manager for that boot.

INT 67h function 57h moves and exchanges regions across logical pages
and conventional memory. The [Slang](src/drivers/emm386/ems-move.sl) and [mx](asm/ems-move.sl) routines
restore the previous frame map. [Guest tests](tests/rigor/ems_move.asm)
check overlap direction, both ends of a 64 KiB transfer and rejected
exchanges, including the original driver's overlap warning for a zero
DX on transfers between different address spaces.
Mapping one page twice creates live aliases. Handles and expanded
data survive the next program load. The [guest tests](tests/rigor/ems.py)
use 16 MiB for live aliases on original DOS. With larger memory sizes
the original can report success while retaining the old mappings.
The ports also check all 2048 pages in a 32 MiB pool.

Functions 55h and 56h run guest jumps and calls with a supplied map.
The [branch tests](tests/rigor/ems_branch.asm) include a routine in
expanded memory and a nested call. On return, DOS restores the saved
logical map and changes only the physical windows named in the return
list. An empty list can leave the callee's data visible. The ports do
not virtualize a running 386 or support arbitrary protected-mode guests.

The current PC has no IBM XMA adapter. `DEVICE=XMAEM.SYS` reports the
unsupported system and `DEVICE=XMA2EMS.SYS` reports the missing adapter
and the CONFIG.SYS line. [Startup tests](tests/rigor/ems.py) compare
both messages with DOS. Installation on supported IBM machines and XMA
emulation remain open.

`DEVICE=SMARTDRV.SYS 256` enables the built-in SMARTDrive 2.10 cache.
The first fixed disk is the optional `--fixed` image. Mounted A and B
volumes with an F8h media byte and 512-byte sectors also qualify.
Removable images and RAM disks are excluded. The default 256 KiB allows eight tracks of
63 sectors. The driver accepts sizes from 128 to 8192 KiB. A guest can open `SMARTAAR` and use INT 21h functions
4402h and 4403h to read the 40-byte record, flush or invalidate the
cache, disable it, lock the current tracks and change its settings.

The [native](src/drivers/smartdrv/smart-cache.sl) and [assembly](asm/smartdrv.sl)
implementations share sectors with the resident FAT volumes. The raw IDE
slave has four additional 512-byte data buffers in the private 9EC000h
page. Reads hit those buffers until replacement or invalidation. Writes
go through to the disk, and partition edits expire the data buffers.
A failed flush preserves track state for retry. The [guest tests](tests/rigor/smartdrv.py)
compare the device and sector results with the rebuilt driver. An
injected controller fault checks that a hit avoids a physical read and
invalidation forces the next read to reach the disk. The
[proofs](src/proofs/smartdrv.sl) cover selected bounds and packet rules.

INT 13h supports fixed disk reset, geometry, CHS read, write and range
verification while SMARTDrive is installed. There is no general BIOS
interrupt chain. The raw drive has no whole-track read-ahead. Timed
write-behind, an EMS provider and direct driver strategy calls remain
open. The tick and buffering controls record settings. The released
driver leaves the four statistics counters zero in the comparison tests.

The native CONFIG.SYS reader recognizes DEVICE entries for ANSI.SYS.
It activates a built-in implementation.

Both ports default to the US country tables and system code page 437.
Copy the release COUNTRY.SYS to the root of the boot volume. Set
`COUNTRY=033,850` in CONFIG.SYS to start with French conventions and
code page 850. With `COUNTRY=033` DOS uses the first matching page in
the file. The optional third field selects another file, as in
`COUNTRY=044,,CUSTOM.SYS`. `NLSFUNC` reuses the configured path unless
given an explicit one. It reopens the file for each `CHCP` switch.
The system code page remains 437.

The [startup comparisons](tests/rigor/country.py) exercise INT 21h
functions 38h, 63h, 65h and 66h, including the double-byte lead-byte
ranges. Run `python3 tests/rigor/country.py --all-pages` to compare
every release directory entry. NLSFUNC repeats a directory row when
it refills its control buffer a second time. This makes the last pair
in the release file, 088/437, available at startup but unreachable
when switching from 088/938. Both ports reproduce this behavior.
The [resident tests](tests/rigor/nlsfunc.py) also check INT 2Fh/1400h
and pointers retained across a switch. Files are limited to 65,535
bytes.

After installing NLSFUNC, an application can use INT 21h/38h to read
another country's formats or set its default page with DX=FFFFh.
Function 65h can return a record or table for a different country or
page without changing either active setting. Copy a nonresident table
before requesting another one. The [guest reports](tests/rigor/country_calls.asm)
check these calls before installation, with the file present and after
deletion. DOS returns AX=2 for both a missing pair and a missing file.
Function 59h distinguishes them with codes 13 and 2. A nonresident
collation table in the original extends ten bytes past the NLSFUNC
read buffer. The comparison covers the first 246 data bytes. The ports
supply all 256 from the file. Application-level double-byte text
handling and device-specific code page preparation remain open.

`GRAFTABL 850` installs the multilingual graphics font. Use
`GRAFTABL /STA` to check the selected font. Both kernels implement
the five character tables, INT 1Fh vector lookup and the B0h multiplex
requests. The graphics font and CHCP setting are independent. The
console remains in text mode. The installation reserves space on the
guest bus for the session. General resident program support and CGA
graphics rendering remain open. Both ports reject a lone comma and
nonempty values such as `/STA:850`. The original can print binary data
and install a nonstandard table for these inputs.

[FC](tests/rigor/fc.py) compares byte streams and text files, with line
numbers, whitespace and case options. The line window is limited to 227.
Repeated lines in unequal windows can resynchronize differently.
[REPLACE](tests/rigor/replace.py) handles additions, recursive searches,
date comparisons and confirmations. **On a full disk REPLACE removes the
failed destination, even if it replaced a read-only file with /R.** It
continues with later files and returns code 8. This matches the release.
Use a disposable volume. Extended attributes remain open.

[SYS](tests/rigor/system.py) transfers IO.SYS and MSDOS.SYS to the
root of a mounted physical floppy. Run `SYS A:\SRC A:` on a disposable
image, or `SYS B:` to use the root of A as the source when A is current.
The explicit forms `SYS A: B:` and `SYS B: A:` work in either direction.
**SYS replaces the boot code and both system files.** It preserves the
volume parameters and relocates regular files occupying the first
three sectors of the data area. Supply COMMAND.COM separately. The
transfer uses the original DOS boot record from the local reference
build. Without that record both kernels build and refuse the transfer.
The current ports require a DOS 4 extended BPB, 512-byte sectors and
system files no larger than 64 KiB each. They cannot relocate a
directory head in the boot area. Interactive media changes and
destinations beyond physical A and B remain open.

[SELECT](tests/rigor/setup_dos.py) creates a bootable STARTUP diskette.
Follow [INSTALL](INSTALL) to make two private images from the local DOS
build. `SELECT MENU` and `SELECT.COM MENU` prompt for the SELECT diskette
before starting setup. `SELECT.EXE MENU` opens the welcome page directly.
Like the rebuilt US 4.00 utility, SELECT requires the MENU argument for
a fresh installation. The FDISK restart sequence remains open.

**Confirming the final warning with Y replaces drive B.** The text
menus offer three workspace profiles and US, UK, German or French
country and keyboard settings. SELECT generates CONFIG.SYS and
AUTOEXEC.BAT, transfers the system files and copies supported startup
utilities from A. It stages the new FAT12 diskette separately, checks
the required files and publishes the image only after all copies fit.
This covers one 360, 720, 1200 or 1440 KiB startup diskette. Additional
distribution disks, fixed disk installation, the DOS Shell, printer
and display setup, and general configuration editing remain open.

Both ports expand SELECT.DAT and read topics from SELECT.HLP. In the
local archive rebuild, the panel records contain seven border bytes.
CASTRUC.INC specifies eight. The ports validate row widths, lengths
and bounds for both layouts. The unmodified reference guest produced
unreadable text on its welcome page. Comparisons with that guest cover
the diskette prompt, cancellation and command line diagnostics. The
installation tests check file contents and boot the generated 720 and
1440 KiB images directly through the PC BIOS.

[FDISK](tests/rigor/fdisk.py) reports `No fixed disks present.` on a
normal boot. To attach a disposable raw image as fixed disk 1, use
`./run.sh native --fixed "$fixed"` as shown in [INSTALL](INSTALL).
**FDISK writes to that file immediately, even without `--persist`.**
The image remains separate from A, B and any RAM drives. The ports do
not mount its partitions. Like the rebuilt US 4.00 utility, FDISK
rejects `/STATUS` and `/MBR` as invalid switches. Run `FDISK`, choose
4 to display partition information and press Esc to return.

On a blank 32 MiB image, `FDISK 1 /PRI:3 /EXT:10 /LOG:4 /Q` creates
an active primary DOS partition, an extended partition and one logical
drive. A later `FDISK 1 /LOG:2 /Q` appends another. Sizes are in MiB
and round to cylinders. `/Q` alone opens the menu. On exit it returns
1 without a DOS primary or 2 with one. A successful creation command
with `/Q` and a DOS primary returns 0.

The text menus support creation, activation, inspection and confirmed
deletion of the last unformatted volume. They return to the shell
without rebooting. The two ports support one QEMU disk with 16 heads
and 63 sectors per track, one primary partition followed by at most
one extended partition and 23 contiguous logical volumes. They reject
unsupported tables, cyclic links and occupied boot sectors. They write
the partition records and the F6h marker in each new boot sector,
leaving the rest of the track intact. The original writes full tracks.
Percentage input, volume labels, deletion of formatted partitions,
other geometries and multiple fixed disks remain open.

**`FORMAT B: /V:DATA` replaces the boot record, both FATs and the root
directory after ENTER.** Use disposable images. The [FORMAT tests](tests/rigor/format.py)
compare the full command output, allocations and disk contents with DOS.
The ports preserve unallocated data. FORMAT does not securely erase a disk.
They accept standard 160, 180, 320, 360, 720, 1200 and 1440 KiB FAT12
images and refuse changes to the layout of a mounted A. A formatted B
is remounted and stale mappings are cleared. A pending output file on
the target prevents a format. The supplied DOS 4 boot template is required.
The 1.44 MB profile reproduces the reference PC's ROM rejection of explicit
`/F` and paired `/T` and `/N` geometry. Omit these switches for the standard layout.

`/S` transfers IO.SYS, MSDOS.SYS and COMMAND.COM from A and produces a
bootable DOS floppy. Each file must fit in 64 KiB. `/B` reserves 35000
and 37000 bytes for the system files. Only the original 102-byte warning
stub is initialized in the reference program. The ports zero the remaining
file contents to avoid exposing unrelated memory. Low-level track
formatting, bad-sector scans, fixed disks, 1.x directory conversion
and hot swapping are open.

**`DISKCOPY A: B:` overwrites the destination diskette.** Supply two
distinct disposable images with `./run.sh native --persist a.img b.img`.
Both kernels support physical track copies, regenerated volume serials
and comparison by side and track. `/1` selects the first side. DISKCOMP
also accepts `/8` for the first eight sectors of each selected track.
It ignores the extended boot serial and returns zero on differences, as
observed with the original [diskette tests](tests/rigor/diskcopy.py).

The raw diskette commands require 512-byte sectors, one or two heads,
8 to 36 sectors per track and up to 80 complete cylinders. Copying requires
equal capacities and intact source FAT replicas. A blank B is accepted.
A partial side copy may leave B without a readable filesystem. Replacing
the mounted A from B requires identical layout, all heads and no pending
output file. With one drive, confirming each swap reuses the loaded
medium. An in-place DISKCOPY can update the serial. Physical media
changes, low-level floppy formatting, BIOS retries and old media without
a usable source BPB remain open.

**`BACKUP A:\*.TXT B: /S` erases the files in the root of B after
confirmation.** Use two disposable FAT images. Both ports preserve
subdirectories on B. They write the US DOS 4.00 volume label,
`CONTROL.001` directory and file records and the `BACKUP.001` data stream.
The source archive bit clears after the pair has been saved. Use `/M` to
select files with the archive bit set and `/A` to append to an existing set.

**`RESTORE B: A:\*.TXT /S` can overwrite matching files on A.** The
ports restore directories, file dates, times and attributes. Use `/N`
for missing files, `/M` for changed targets and `/P` to confirm
replacement of a read-only or newer target. On both utilities `/S`
includes subdirectories. Enter the two drive operands before switches.

The [interchange tests](tests/rigor/backup.py) use original DOS to read
each port's archives and both ports to read DOS archives. They also
check malformed control records, a cancelled erase and a failed restore.
The ports require a single complete diskette, 512-byte sectors, mounted
physical A and B, no JOIN and no ASSIGN remapping of either drive.
The data stream is limited to 3 MiB and the control stream to 768 KiB.
They stage changes in RAM before committing the destination. A power
failure or interrupted physical write can still leave partial changes.
Multi-disk sets, older formats, automatic formatting, other drive pairs,
logging and date or time selection remain open.

**`RECOVER A:` replaces the root directory with `FILEnnnn.REC` entries.**
Use a disposable image. The ports preserve the allocation chains and data
sectors but lose original names, the directory hierarchy and exact file
lengths. A successful drive rebuild clears SUBST mappings, working
directories and cached entries into the old tree. The rebuild stops on
ambiguous chains, insufficient directory space or redirected file output.
`RECOVER filename` checks a single matching file. On a persistent volume it retries ATA read errors
and removes unreadable allocation units from the chain. If the first unit
fails, both ports point the directory entry at the next readable unit.
If a partial final unit fails, they retain the entire readable prefix.
These two safeguards differ from US DOS 4.00. Media swaps
and physical faults during initial volume loading remain open. The
[RECOVER tests](tests/rigor/recover.py) inject errors into disposable
IDE disks and check both FAT copies, directory entries and data.

INT 21h/5Ah appends a separator when needed and creates an exclusive
temporary file named from the eight uppercase hexadecimal digits of
the DOS time registers. A collision advances the candidate by one
hundredth locally. Both ports require a contiguous 128-byte guest
path window and return a storage error if creation fails on a full
directory. The [temporary file client](tests/rigor/tempfile.asm) checks
the returned path, initial write access and read-only reopens.

The [extended error client](tests/rigor/errors.asm) checks the original
error, class, action, locus and saved ES:DI from INT 21h/59h. Function
5D0Ah restores the record from the DOS parameter list. Function 5D01h
commits pending writes on the local volume.

Functions 68h and 6Ah commit the file in BX. Both return AH=68h on
success. A clean file or device preserves AL. The local dirty-file
path returns AL=05h on the tested US release. The [commit client](tests/rigor/commit.asm)
checks invalid handles, a failed write, the saved extended error and
a successful retry through the other function.

Functions 03h and 04h use handle 3 for AUX. The default AUX device
uses the guest COM1 port. A duplicated file handle reads or writes
at its shared file position. Function 0Ch flushes console input and
selects 01h, 06h, 07h, 08h or 0Ah in AL. Other selectors just flush.
Redirected input keeps its position.

Functions 18h, 1Dh, 1Eh, 20h and 61h clear AL and preserve carry.
Function 53h builds a drive parameter block at ES:BP from the BIOS
parameter block at DS:SI. The [service client](tests/rigor/compat.asm)
checks every byte for FAT12, FAT16, a 32-bit sector count and a
non-FAT device. Function 5E01h saves the local 15-byte name at DS:DX
and number in CX. Function 5E00h returns the name with a trailing NUL
and restores the number. The record lasts for the current boot.

With SHARE installed, INT 21h/5D05h lists open files. The DOS parameter
list at DS:DX contains the file index at offset 2 and the independent
open index at offset 4. Both start at zero. ES:DI points to a temporary
ASCIIZ name, BX is the local user ID zero and CX counts the locks held
by that open. Copy the name before the next request. The [file list
client](tests/rigor/share_list.asm) checks the order after duplicates,
reopens and final closes. A missing entry gives error 18. Without
SHARE the call gives error 1.

INT 21h/5D02h closes every open of the exact uppercase physical name
returned by 5D05h. Pass its address in the DS and DX fields of the DOS
parameter list. A relative name or a change of case returns error 3.
Function 5D03h closes files for a user ID and 5D04h also requires the
process ID. Local files have user ID zero. A close can invalidate handles
in both a [parent and child](tests/rigor/share_parent.asm). On a regular
INT 21h/3Eh close, AH is 3Eh and AL is the low byte of the previous
reference count. The [bulk close client](tests/rigor/share_close.asm)
tests failed reads and closes after an open has been removed. Network
files, remote user IDs and other server calls remain open.

CONFIG.SYS accepts `FILES=8` through `FILES=255`. The default is eight
system file slots. AUX, CON and PRN use three. Standard input, standard
output and standard error share CON until redirection gives a stream
its own slot. A program starts with 20 handle numbers. INT 21h/67h can
enlarge that table, while FILES still limits system opens. Duplicate
and inherited handles refer to the same slot. The [file table tests](tests/rigor/file_pool.py)
compare the initial job table, simultaneous opens, duplicates, last
close and error 4 with DOS. A bad FILES line keeps the last valid value.

[INT 21h/26h and 55h](tests/rigor/prefix.py) create a 256-byte program
segment prefix (PSP) at DX:0. Function 26h copies the caller's CS prefix
and its first 20 file numbers without switching processes or adding
references. Function 55h copies the current PSP, sets the end paragraph
from SI and makes the child current. It duplicates inheritable handles
only. Reads through an inherited handle advance the parent's file position.

Use 51h or 62h to get the current PSP in BX and 50h to switch back.
Both ports track handle tables for loaded programs and 55h children
whose prefixes fit in conventional memory. On first selection of a
26h copy or hand-built PSP, the ports recognize a 20-entry inline
table at PSP:18h and validate each slot. They borrow the references.
Later edits to the public table pointer cannot redirect handle operations.
The DOS dispatcher publishes the saved SS:SP at PSP:2Eh. That pointer
addresses the 24-byte register frame, including the returned results.
Calls that return directly, including 50h, 51h and 62h, leave the
pointer intact.
The CP/M entry at PSP:5 takes the function number in CL through 24h.

INT 21h/4B00h executes a child. Function 4B01h loads it and returns
on the caller's stack with the child PSP and disk transfer area active.
The parameter block contains the child's initial SS:SP at byte 14
and CS:IP at byte 18, each offset first. Pop AX before entering the
child. Function 4B03h loads an overlay without a PSP. For an MZ
overlay the relocation factor applies to both the fixup address
and the word at that address. The ports check that each word fits
inside the load module before copying it into guest memory.

INT 21h/31h keeps at least six paragraphs and returns the status in
AL. INT 27h rounds DX up to whole paragraphs and returns status zero.
The parent can read termination type 3 and the status once with 4Dh.
The next program uses the largest free block. Resident handlers can
chain through saved DOS vectors and switch to their own file tables.
The [execution tests](tests/rigor/lifecycle.py) exercise a nested
resident child, a second installation, a chained INT 21h hook,
continued file reads and removal of the hook.

`SHARE` activates sharing checks on local file handles and provides
INT 21h/5Ch byte-range locks. Duplicate handles share ownership. Closing
the last handle releases its locks. `/L` can increase the default 20
locks. `/NC` disables the sharing check until a normal reload or public
installation query. The [SHARE tests](tests/rigor/share.py) cover 225
ordered mode pairs, extended errors, I/O and range lifetimes.

`SHARE /F:4096` reserves 4096 bytes for open file names. The default
and minimum are 2048 bytes. Each distinct file uses a 12-byte header
and its full physical name including the terminating zero. Redirected
files count too. Aliases share a record until the last close. DOS
retains a short unused tail on a record and compacts fragmented space
when needed. Exhaustion returns error 5. The extended error is 83 for
a create, replacement or compatibility open and 32 for other opens.
`/NC` still enforces the limit. The [file table tests](tests/rigor/file_pool.py)
check the one-byte boundary between two capacities, fragmentation,
and unchanged disk contents on a failed create or replacement.
Network locks, FCB sharing and critical error callbacks remain open.

`FASTOPEN A:=(48,12)` caches directory entries and contiguous file
extents on a fixed volume with media byte F8h. A bare drive requests
48 entries in each cache. The stock floppy is removable. The
[FASTOPEN tests](tests/rigor/fastopen.py) use A for a disposable
fixed volume on either port and C on the original release. Both ports
answer INT 2Fh AX=122Ah installation queries. `/X` checks the EMS
size limit. Expanded memory, guest callback installation and caching
multiple volumes remain open. The native caches occupy 9C0000h
through 9C7FFFh. Assembly reserves its own 32 KiB data block.

`KEYB GR,850` loads the German layout for code page 850. Put the rebuilt
`bin/reference/KEYBOARD.SYS` on the guest volume, or specify another
file as the third field. The command accepts keyboard codes, numeric IDs
and `/ID:` variants. Run `KEYB` alone for the installed layout. Press
Ctrl+Alt+F1 for US or Ctrl+Alt+F2 to restore the national layout.

The [KEYB tests](tests/rigor/keyb.py) compare the 17 language entries
and three alternate hardware layouts across all 43 page selections.
They send physical PS/2 keys and read the resident tables and INT 2Fh
AD80h through AD82h results with guest clients. Both ports select the
enhanced AT keyboard and keep the active table below the PSP at guest
offset 44DCh. The file limit is 65,535 bytes and the filtered table must
fit in 2 KiB. Other keyboard hardware, prepared CON pages, keyboard
beeps, arbitrary third-party rules and chaining guest interrupt handlers
remain open. Serial input bypasses scan-code translation.

`MEM` reports the conventional memory available to a new application.
`MEM /PROGRAM` shows the shell and environment reservations, resident
tables and free application block. `MEM /DEBUG` adds built-in devices.
With EMM386 installed, all three reports include the total and free
expanded memory. `/DEBUG` also lists the number, name and byte count of
each allocated handle, including the system and RAMDrive handles.
Both switches require their full names. The ports leave the application
block free while the original EXE occupies part of it. The rebuilt DOS
utility exits with level 212 after listing the handles, 102 on other
successful reports and 1 on a parser error.
The extended memory report uses the legacy INT 15h/88h ceiling of
63 MiB on the 96 MiB machine. The BIOS reserves 1 KiB above the
conventional arena in the tested QEMU configuration. The ports show
retained blocks as Resident. A complete driver chain and individual
owner names remain open. The [MEM tests](tests/rigor/mem.py) check each report against a
[guest client](tests/rigor/mem.asm) that reads the BIOS data area, PSP
and memory control blocks.

Both systems have bounded execution budgets. The native shell stages up
to 1 MiB per pipe. The assembly staging area holds 4 MiB. Both loaders
can run MZ files larger than 64 KiB within the available guest arena.
The COM format still uses a single segment. The native and assembly
loaders limit suspended parents to 128 and 8 respectively.

Both real-mode interpreters handle the tested [386 word operations](tests/rigor/extended.asm),
including near conditional branches, SETcc, bit scans and tests, double
shifts, signed multiplication, segment loads and byte extension. The
[BIOS client](tests/rigor/hardware.asm) checks the equipment word,
memory size, clock, extended BIOS data area, idle interrupt, direct
console output and input flushing. Guest-installed vectors take priority.

Run `scripts/reference.py --inventory` to see the status of each file
in the release CPY.BAT. Of 62 entries, 51 have partial implementations
in native Slang and 50 in assembly. The additional native entry is ANSI.SYS.
The inventory counts built-in behavior, including country table selection.
It lists 11 and 12 open entries respectively, including the out-of-scope
printer and display files. The separate original build
manifest identifies which archive outputs are available for comparison.

For a program count, the 38 implemented COM and EXE entries include
GRAFTABL and two stages of SELECT. Grouping SELECT and excluding
GRAFTABL leaves 36 programs including COMMAND. The following groups
summarize the current audit. A program appears once even when several
of its behaviors remain open.

| Area | Programs | Examples of remaining work |
| --- | --- | --- |
| Shell, drive paths and search | COMMAND, APPEND, ASSIGN, JOIN, SUBST | Shell diagnostics, legacy clients and drive changes |
| Disks and setup | CHKDSK, DISKCOMP, DISKCOPY, FDISK, FORMAT, RECOVER, SELECT, SYS | Repair, media changes, fixed disk installation |
| Files and archives | ATTRIB, BACKUP, FC, REPLACE, RESTORE, XCOPY | Extended attributes, multiple disks, comparison windows |
| Residents and system reporting | FASTOPEN, FILESYS, IFSFUNC, KEYB, MEM, MODE, NLSFUNC, SHARE | Device support, network operations and memory reports |
| Interactive tools | DEBUG, EDLIN | Instruction coverage, larger documents and recall |
| Deliberate differences | EXE2BIN, LABEL, SORT | Invalid inputs, redirected EOF or undefined trailing data |
| Further verification | COMP, FIND, MORE, TREE | The current tests cover selected cases |

Full release compatibility remains open. Missing work includes additional
instruction and interrupt families, general loadable drivers, startup
installation of resident programs, networking, other code pages, the remaining external utilities,
other installation paths and hardware-specific behavior. Shell diagnostics and mixed
redirection also differ on some inputs. The persistent driver retries
failed writes while the system runs. There is no crash journal. Use
trusted volumes and programs for experimentation.
