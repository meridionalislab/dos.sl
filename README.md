# MS-DOS v4.0 rewritten in Slang (for AMD64)

This repo contains an AMD64 port of MS-DOS v4.0 written in Slang.

The **native kernel is verified** under Slang's
[`--strict-kernel` memory policy](#native-kernel-verification), subject to
[83 platform obligations](#kernel-verification-obligations).
The [rule proofs](src/proofs/) cover selected kernel and command behavior.

There are two main variants, `asm/` and `src/`.

`asm/` provides the source of the Slang assembly kernel.

`src/` provides the source of the high-level Slang kernel.

[`src/native.sl`](src/native.sl) is the main entry point and 
builds the high-level Slang image.
The [kernel](src/kernel/) handles DOS services and the guest CPU.
[Drivers](src/drivers/) have their own directories.
Each [program](src/programs/) keeps its code and rules together.
The [command processor](src/programs/command/) includes the shell
built-ins. Programs share routines in [bits](src/programs/bits/).

> [!CAUTION]
> The Slang compiler is still not publicly released. With a prebuilt
> kernel you can run MS-DOS and [write DOS programs](#write-a-dos-program)
> without installing Slang.

Slang's assembly is S-expression framed, source first, Intel-style operands. 

Both boot in QEMU and run the default interactive command processor. 
The native kernel uses Slang. The assembly kernel uses Slang
assembly with a shared Slang bootstrap. The [command guide](COMMAND_GUIDE.md)
tracks MS-DOS v4.0 compatibility and known gaps. Display and printer
commands are outside the current port scope.

## Test it out

With QEMU installed, boot the [prebuilt native disk](ms-dos.qcow2)
directly from a checkout. The disk contains the bootloader, the
optimized AMD64 Slang kernel and the DOS examples.

```bash
./launch.sh              # serial terminal, changes discarded on exit
./launch.sh --vga        # also open a VGA window
./launch.sh --persist    # keep changes in bin/drive.qcow2
```

Press **Ctrl-A** then **X** at the serial terminal to quit. The first
persistent launch copies the tracked disk. Later launches reuse your
copy, including after a rebuild.

### Regenerate the native disk

Run `./bake.sh` to replace `ms-dos.qcow2` with a fresh `-O2` build
from `src/native.sl`. Baking requires the [Slang and disk tools](INSTALL),
GRUB's BIOS modules and `qemu-img`. To enable automatic builds in
a new clone, run this once from the repository root.

```bash
git config --local core.hooksPath scripts/hooks
```

The [commit hook](scripts/hooks/pre-commit) rebuilds and stages the
QCOW2 from the Git index. It skips the build when the only staged
changes are to `*.md` files or the root `LICENSE`. Unstaged source
edits and your saved DOS files stay out of the image. A failed build
stops the commit.

### Run a separate kernel and volume

Install QEMU and put the kernel in `bin/native.bin` or `bin/assembly.bin`.
The examples below use the sample disk in `bin/disk.img`.

```bash
./run.sh              # runs the high-level kernel
./run.sh --assembly   # runs the assembly kernel
./run.sh --vga        # opens a VGA window
```
The serial terminal accepts commands. Press **Ctrl-A** then **X** there to stop QEMU.

`./run.sh` uses the selected kernel if present. If it is missing, the
launcher calls `./compile.sh` to build it with the
[pinned Slang tools](scripts/vendor-tools.sh). After editing the kernel
sources, run `./compile.sh` to rebuild both images.
See [INSTALL](INSTALL) for tool paths and build requirements.

At the `A>` prompt try these commands.

```text
ver
dir
type readme.txt
copy readme.txt note.txt
echo Second line>>note.txt
type note.txt
hello
readfile
demo
assign b=a
type b:readme.txt
assign /sta
assign
```

Note that DOS is case insensitive. 

The sample disk contains a COM example, an MZ executable with a
relocation, a text file and a batch file. NASM builds the DOS clients.

To share a writable volume between the ports, start one with
`./run.sh native --persist`, make changes and wait for the next prompt.
Stop QEMU and run `./run.sh assembly --persist`. Both use
`bin/drive.img`, initialized once from the sample. With an explicit
path, **`--persist` writes to the supplied image**. Use a disposable
copy and only one writer at a time. See [INSTALL](INSTALL) for limits
and recovery after a failed write.

## Write a DOS program

Both kernels run the 16-bit DOS programs in [user_programs](user_programs/).
On Linux, install [FASM](https://flatassembler.net/download.php),
dosfstools and mtools. From the repository root, create a new floppy
image once.

```bash
mkfs.fat -C -F 12 bin/programs.img 1440
```

Assemble the programs, copy them to the floppy and load it as drive A.

```bash
fasm user_programs/greet.asm bin/GREET.COM
fasm user_programs/upper.asm bin/UPPER.COM
mcopy -o -i bin/programs.img bin/GREET.COM bin/UPPER.COM ::/
./run.sh native bin/programs.img
```

At the `A>` prompt try these commands.

```text
greet Ada
greet Ada>note.txt
upper<note.txt
```

[GREET](user_programs/greet.asm) prints `Hello, Ada`. The second command
saves the greeting in `NOTE.TXT` for this session. [UPPER](user_programs/upper.asm) reads
it and prints `HELLO, ADA`. Stop QEMU and run
`./run.sh assembly bin/programs.img` to try the other kernel.

For your own program, start with `greet.asm`. Keep `org 100h` and use a
name of up to eight characters followed by `.COM`. DOS loads the code,
data and stack into one 64 KiB segment. The examples use `INT 21h`
to read, write and return an exit code. Both kernels implement a subset
of the x86 instructions and DOS services.

After each edit, stop QEMU, assemble the file and repeat the `mcopy`
and `./run.sh` steps. You can also assemble either source with NASM,
for example `nasm -f bin user_programs/greet.asm -o bin/GREET.COM`.

## Native kernel verification

`./compile.sh native` builds [the complete native image](src/native.sl)
with `slangsc flash --strict-kernel --metal --generic-cpu`. The same
checks run at `OPT=O0` through `OPT=O3`. Slang checks memory access
bounds, the widths and directions of port operations, and the linked
size and location of the DOS boot data.

The [boot transition](src/boot.sl) is part of that check. Slang checks
the GDT load, updates to CR4, CR3 and EFER, the switch from protected
mode to long mode, and the segment loads. It verifies the code and data
selectors (8 and 16), the handoff from `boot32` to `kernel64`, and the
linked page tables and stacks. [Native EMS](src/drivers/emm386/translation.sl)
translates guest addresses without changing those processor page tables.

The [build](scripts/kernel.py) requires a completed link with zero
memory errors, unsafe boundaries, blocked or unvisited checks, foreign
contracts, assertions and logical axioms. Slang reports **`assumed`**
because verification depends on the platform obligations below.
The result covers the native kernel's memory policy. DOS compatibility,
the independent assembly implementation and guest programs have
separate [tests](tests/rigor/).

### Kernel verification obligations

The [image declarations](src/native.sl) specify 83 external obligations.
The machine or loader must meet each one for the verification to hold.

| Contract | Count | What to verify on the target |
|---|---:|---|
| [Boot transition](src/boot.sl) | 1 | Enter in privileged 32-bit protected mode with paging off, PAE and long mode available, `EAX = 0x2badb002` and `EBX` pointing to the Multiboot record. Check interrupt handling, the 96 MiB identity map, usable RAM and exclusive ownership of the page tables and both stacks. |
| [Memory regions](src/native.sl#L11-L56) | 48 | Keep each declared address range mapped with the specified permissions and alignment. Initialize bytes before reads and prevent conflicting aliases or other writers. |
| [I/O ports](src/native.sl#L69-L101) | 33 | Confirm port ownership, I/O privileges and device behavior for the declared widths and directions. |
| [Boot data](src/boot-record.sl) | 1 | Keep the linked 832 bytes readable and unchanged for the image lifetime. |

After a build, open `bin/boot-native/verification.md` for the individual
ranges, ports and boot operations. The compiler's JSON Lines log is
`bin/boot-native/obligations.jsonl`. Each `memory_obligation` records
the affected source locations and the evidence still required. The
final `memory_summary` records the result. `./bake.sh` keeps the same
two files for the optimized disk kernel in `bin/boot-baked/`. These
reports are local build outputs. See [INSTALL](INSTALL) for the exact
compiler invocation.

With QEMU and GDB installed, run the [live boot check](tests/rigor/boot.py)
after building the native kernel.

```bash
./compile.sh native
python3 tests/rigor/boot.py
```

It checks the incoming CPU state, handoff registers and stack pointers,
then compares all 1,536 page-table entries at long-mode entry and at
the DOS prompt. It also checks the active segment selectors and the
number of backed EMS frames. The result applies to that QEMU configuration.

### What the rule proofs cover

[The test runner](scripts/check.py) runs each proof through `slangsc`,
`slangcheck` and `slangcheck-llvm`. It also changes one rule or claim at
a time and requires each tool to reject the change at the named theorem.
The scope depends on the statement being checked.

* The [shared cursor proof](src/proofs/streams.sl) covers any sequence of
  reads through two handles after a successful duplication, assuming a
  fixed file length and no seeks.
* The [string instruction model](src/proofs/asm_transfer.sl) derives the
  index step from the opcode and direction flag. It tracks the repeat
  condition and the remaining count. [Guest tests](tests/rigor/transfers.py)
  check register results and copied bytes on both ports and, when available,
  the original DOS.
* The [FAT rules](src/proofs/fat.sl) describe entry widths and the shared
  byte in FAT12. The [executable checks](tests/rigor/fat.sl) exercise all
  65,536 possible words. [Disk tests](tests/rigor/fat.py) compare the FAT
  copies and read the files back.

These checks cover the stated rules and tested executions. Equivalence
between either complete implementation and the original DOS remains open.

## Command guide

See [COMMAND_GUIDE](COMMAND_GUIDE.md)

## License

**David Lucius Severus** is the author of this AMD64 port of MS-DOS v4.0 written in Slang.

Copyright (c) IBM and Microsoft Corporation.

IBM and Microsoft jointly developed MS-DOS 4.00. The source reference is
[Microsoft MS-DOS v4.0](https://github.com/microsoft/MS-DOS/tree/2d04cacc5322951f187bb17e017c12920ac8ebe2/v4.0)
at revision `2d04cacc5322951f187bb17e017c12920ac8ebe2`.
Meridionalis Software ported MS-DOS 4.00 to Slang. The original software
and the port share the [MIT license](LICENSE).
The original developers retain credit for the design and implementation.
This independent port is unaffiliated with IBM and Microsoft.

### Credits

The boot sector history in
[MSBOOT.ASM](https://github.com/microsoft/MS-DOS/blob/2d04cacc5322951f187bb17e017c12920ac8ebe2/v4.0/src/BOOT/MSBOOT.ASM)
credits ChrisP, AaronR and others, MarkZ, LeeAc, D.C.L., MarkT and J.K.
The 4.00 loader changes in
[MSLOAD.ASM](https://github.com/microsoft/MS-DOS/blob/2d04cacc5322951f187bb17e017c12920ac8ebe2/v4.0/src/BIOS/MSLOAD.ASM)
are credited to J.K. The upstream files retain the individual revision
histories. This work uses the main 4.00 tree and excludes the separate
Ozzie archive.

The [graphics tables](asm/glyphs.sl) transcribe the pixels, page numbers
and names from IBM and Microsoft's GRTABUS, GRTABML, GRTABPO, GRTABCF
and GRTABNO. [GRTAB and GRTABHAN](https://github.com/microsoft/MS-DOS/tree/2d04cacc5322951f187bb17e017c12920ac8ebe2/v4.0/src/CMD/GRAFTABL)
define the command and resident service behavior.

The command behavior follows the US message catalog, PATH1, TENV,
TCMD and the batch routines in [COMMAND](https://github.com/microsoft/MS-DOS/tree/2d04cacc5322951f187bb17e017c12920ac8ebe2/v4.0/src/CMD/COMMAND).
The [DOS sources](https://github.com/microsoft/MS-DOS/tree/2d04cacc5322951f187bb17e017c12920ac8ebe2/v4.0/src/DOS)
and [layout definitions](https://github.com/microsoft/MS-DOS/tree/2d04cacc5322951f187bb17e017c12920ac8ebe2/v4.0/src/INC)
supply the service contracts, process header, arena and disk formats.
The original GETSET, SEARCH, TIME and ALLOC histories credit ARR.
Thanks to the original IBM and Microsoft teams, all contributors named
in those histories, and the maintainers who preserved and released the
archive. The Slang project by David Lucius Severus and Meridionalis
Software supplied the compilers and the Howdy Multiboot reference.
