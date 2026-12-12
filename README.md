# psx-cd-decomp

A source reconstruction of the PlayStation CD-ROM drive controller firmware:
the Motorola 68HC05 mask ROM inside the drive, not the console's main CPU.

**All fifteen images are complete.** Every one of their 16,896 bytes is
assembled from commented source and verified byte-identical to the ROM, from
`424666` (SCPH-1000, November 1994) to `sc430944` (SCPH-9001, 1999). They
share one monitor module per generation and one register header.

```
  30 of 30 range checks OK        (15 images x 2 ranges, byte identical)
  266 declared-dead ranges checked — all still unreachable

  4260 routines, 4260 named (100%), 4260 commented (100%)
  266 dead blocks,  266 named (100%),  266 commented (100%)
  5004 block comments
  0 generated labels left anywhere in the tree
```

Nothing in the fifteen source trees is still called `sub_1234`, `loc_5678`,
`dat_9ABC` or `ram_7F`: every routine, data table, string and RAM variable
carries a name that says what it is, or - in the few cases the bytes do not
settle - a name that says what is known and a comment that says what is not.

The goal is understanding rather than byte parity, but byte parity is how the
understanding is checked: if a claim about what an instruction does is wrong,
the source still assembles to the same bytes, so the round trip is a floor
and not a proof. What carries the work is the commentary, and where the bytes
do not settle a question the comments say so explicitly.

## Layout

```
roms.manifest         size, CRC32, MD5 and SHA1 of the fifteen dumps, which
                        are not included — see Building
src/hardware.inc      register and memory-map equates, shared
src/monitor.asm       the $FE00 boot ROM and debug monitor — byte-identical
                        across all twelve SC4309xx images
src/monitor_gen1.asm  the gen-1 monitor, $FE00-$FFD7 — byte-identical across
                        the three 4246xx images, and sharing only 6 of its
                        452 bytes with the gen-2 one
src/shared_names.txt  fingerprint -> name, applied tree-wide
src/shared_notes.txt  name -> block comment, applied tree-wide
src/<image>/
  image.asm           build entry point: cpu, includes, per-image tail
  main.asm            generated — do not edit by hand
  ram.inc             generated RAM equates
  symbols.txt         generated: ported names plus the passes below
  notes.txt           generated: ported commentary
  extra.txt           hand-written names for this image alone, applied last
  deadcode.txt        generated: verified-unreachable ranges, which are
                        disassembled rather than dumped as bytes
docs/                 the register maps, command table, state machines, and
                        the CXD2545 / CXD2510Q / CXD1199AQ / CXA1782 datasheets
                        the work rests on
tools/                the analysis and emission pipeline
NOTES.md              the full findings log, including every correction made
```

`main.asm` is **generated**, and so are `symbols.txt` and `notes.txt` for
every image but the reference. Editing any of them loses the edit on the next
build. The hand-written inputs are:

- `src/sc430930/symbols.txt` and `notes.txt` — the reference image
- `src/shared_names.txt` — a name keyed by a routine's structural
  fingerprint, so it reaches every image containing that routine
- `src/shared_notes.txt` — a block comment keyed by routine *name*, so it
  follows the name wherever it lands
- `src/shared_dead.txt` — a name for a dead block the reference does not
  have, keyed by its contents
- `src/<image>/extra.txt` — names for one image only: data labels, RAM
  variables, and anything the matcher gets wrong

`tools/port.sh <image>` runs the whole pipeline for one image.

## Building

The assembler is [ASL](https://github.com/Macroassembler-AS/asl-releases)
(Macroassembler AS) 1.42 bld 306, built from source into `toolchain/asl/`,
which is not tracked. Upstream's own host was unreachable; the GitHub mirror's
`upstream` branch works.

Use `cpu 68HC08`, not `68HC05` — ASL caps 6805/68HC05 code space at `$1FFF`
(`SegLimits[SegCode]` in `code6805.c`), which rejects any `jmp` into the upper
ROM. The 68HC08 setting accepts the same instructions without that limit.

**The firmware dumps are not in this repository.** They are Sony's, and
distributing them is not what this is for. They are the canonical MAME dumps,
fifteen files, six flat `.bin` and nine Motorola `.s19`; `roms.manifest`
records the size, CRC32, MD5 and SHA1 of each, so you can confirm you have
the same bytes the source was reconstructed against.

```sh
# put the fifteen dumps in roms/, then:
python3 -I tools/checkroms.py        # are these the right files?
python3 -I tools/convert.py          # roms/* -> build/*.bin
bash   tools/verify.sh               # rebuild every image, diff, check deadness
```

`verify.sh` is the whole claim of this repository: it assembles all fifteen
images and diffs each against the dump. If your dumps are right it prints
30 of 30 OK.

To regenerate a source file after editing `symbols.txt` or `notes.txt`:

```sh
python3 -I tools/emit.py build/sc430930.bin \
    --symbols src/sc430930/symbols.txt \
    --notes   src/sc430930/notes.txt \
    --dead    src/sc430930/deadcode.txt \
    -o src/sc430930/main.asm --ram src/sc430930/ram.inc
```

## Tools

| | |
|---|---|
| `checkroms.py` | tests a `roms/` directory against `roms.manifest` |
| `srec.py` | S-record parser; validates every length byte and checksum |
| `port.sh` | the per-image pipeline: match, name, comment, emit, verify |
| `match.py` | cross-image routine matcher; ports names by structural fingerprint |
| `portnotes.py` | re-keys commentary from one image's addresses to another's |
| `cmdmap.py` | names host-command handlers by dispatch slot |
| `seqmap.py` | names start-up handlers by sequence-table slot |
| `tabmap.py` | names routines by slot in any paired jump table |
| `vecnames.py` | names interrupt handlers by vector slot |
| `hostint.py` | names the host-interrupt raisers by the code each writes |
| `callpos.py` | names a routine by its position in a named caller's call sequence |
| `datmap.py` | names data labels by matching their contents |
| `portdead.py` | proposes dead blocks, then verifies each with `audit.py` |
| `coverage.py` | per-image naming and commentary coverage |
| `hc05.py` | 68HC05 disassembler, sweeper, and dispatch-table follower |
| `emit.py` | the centre of the pipeline: emits byte-exact ASL with names and commentary |
| `audit.py` | reachability closure; tests a span for every way it could be touched |
| `checkdead.py` | regression test — a block claimed dead that becomes reachable fails the build |
| `inventory.py` | per-routine extent, callers, callees, I/O, RAM, servo traffic |
| `decmap.py` | derives the CXD1199AQ register map from usage |
| `servo.py` | decodes every CXD2545 command the firmware sends |
| `flagmap.py` | per-bit set/clear/test census of the flag bytes |
| `build.py`, `verify.sh` | assemble and diff against the ROM |

Names are placed by position wherever position is available — a dispatch
slot, a vector slot, a sequence slot, a call position inside an already-named
caller — because those are exact. Structural similarity is only a fallback,
and it has been wrong: it once identified `cmd_readtoc` as `cmd_init`, the two
sharing a four-instruction prologue.

## A note on the target

Nothing here was compiled. Six independent tests say the firmware is
hand-written assembly: no software-stack adjustment in any of 179
subroutines, no two prologues alike, no argument-passing convention, no
compiler runtime, eleven `NOP`s used as bit timing, and mixed idioms for the
same operation. NEWS-OS, the likely build host, has no 6805 support at all.
So the assembler is a free choice rather than something to recover.

Two things to keep in mind when reading the source:

- **`CMP`/`SUB` set carry on a borrow** — the opposite of the 6502. `bcc` is
  "branch if A >= M". Getting this backwards inverts the sense of most error
  checks in the image, and it did once.
- **`SBC` subtracts the carry too**, so `sec / sbc #$82` is `A - $83`.
- **`BRSET`/`BRCLR` copy the tested bit into the carry**, which both UART
  loops rely on to shift a sampled pin straight into a register.

See `NOTES.md` for the findings in full, and for the corrections — several
early conclusions were wrong and are recorded as such rather than quietly
fixed.

## No licence

None is offered, and that is deliberate rather than an oversight. The
firmware is Sony's; the names and commentary are a description of it. Nobody
involved — Sony, me, or the model I worked with — has a clean claim to what
this tree represents, so putting a licence on it would assert something none
of us is in a position to assert.

The datasheets in `docs/` are Sony's too. They are kept because the notes
cite them by section and the work is unreadable without them; they are also
the kind of document suppliers publish openly. The dumps are a different
matter and are not here.
