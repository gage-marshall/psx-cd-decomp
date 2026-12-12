# psx-cd-decomp

A source reconstruction of the PlayStation CD-ROM drive controller firmware:
the Motorola 68HC05 mask ROM inside the drive, not the console's main CPU.

`sc430930` (SCPH-5501, January 1997) is complete — every one of its 16,896
bytes is assembled from commented source and verified byte-identical to the
ROM. `sc430943` builds from the same shared monitor module and register
header.

```
  sc430930   $1000-$4FFF  OK      sc430943   $1000-$4FFF  OK
  sc430930   $FE00-$FFFF  OK      sc430943   $FE00-$FFFF  OK
  19 declared-dead ranges checked — all still unreachable

  294 routines, 294 named (100%), 294 commented (100%)
  345 block comments, median 46 words
```

The goal is understanding rather than byte parity, but byte parity is how the
understanding is checked: if a claim about what an instruction does is wrong,
the source still assembles to the same bytes, so the round trip is a floor
and not a proof. What carries the work is the commentary, and where the bytes
do not settle a question the comments say so explicitly.

## Layout

```
roms/                 the 15 dumps, .s19 and flat .bin (MAME-canonical, CRC verified)
src/hardware.inc      register and memory-map equates, shared
src/monitor.asm       the $FE00 boot ROM and debug monitor — byte-identical
                        across all twelve SC4309xx images
src/sc430930/
  image.asm           build entry point: cpu, includes, per-image tail
  main.asm            generated — do not edit by hand
  ram.inc             generated RAM equates
  symbols.txt         address -> name            } the hand-written
  notes.txt           address -> commentary      }   inputs
  deadcode.txt        unreachable ranges to disassemble anyway
docs/                 the register maps, command table, state machines, and
                        the CXD2545 / CXD1199AQ datasheets the work rests on
tools/                the analysis and emission pipeline
NOTES.md              the full findings log, including every correction made
```

`main.asm` is **generated**. Names live in `symbols.txt` and commentary in
`notes.txt`, so regenerating re-applies them; editing `main.asm` directly
loses the edit on the next build.

## Building

The assembler is [ASL](https://github.com/Macroassembler-AS/asl-releases)
(Macroassembler AS) 1.42 bld 306, built from source into `toolchain/asl/`,
which is not tracked. Upstream's own host was unreachable; the GitHub mirror's
`upstream` branch works.

Use `cpu 68HC08`, not `68HC05` — ASL caps 6805/68HC05 code space at `$1FFF`
(`SegLimits[SegCode]` in `code6805.c`), which rejects any `jmp` into the upper
ROM. The 68HC08 setting accepts the same instructions without that limit.

```sh
python3 -I tools/convert.py          # roms/*.s19 -> build/*.bin
bash   tools/verify.sh               # rebuild every image, diff, check deadness
```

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
| `srec.py` | S-record parser; validates every length byte and checksum |
| `hc05.py` | 68HC05 disassembler, sweeper, and dispatch-table follower |
| `emit.py` | the centre of the pipeline: emits byte-exact ASL with names and commentary |
| `audit.py` | reachability closure; tests a span for every way it could be touched |
| `checkdead.py` | regression test — a block claimed dead that becomes reachable fails the build |
| `inventory.py` | per-routine extent, callers, callees, I/O, RAM, servo traffic |
| `decmap.py` | derives the CXD1199AQ register map from usage |
| `servo.py` | decodes every CXD2545 command the firmware sends |
| `flagmap.py` | per-bit set/clear/test census of the flag bytes |
| `build.py`, `verify.sh` | assemble and diff against the ROM |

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

See `NOTES.md` for the findings in full, and for the corrections — several
early conclusions were wrong and are recorded as such rather than quietly
fixed.
