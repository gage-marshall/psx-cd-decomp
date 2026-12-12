# PSX CD controller firmware — analysis notes

## 1. Provenance

All 15 files in `roms/` are byte-exact matches for MAME's canonical
`cdrom_mcu` dumps (MAME PR #419, `src/mame/machine/psxcd.c`). Verified by
CRC32 against every entry in that table — 15/15 match. Note that MAME's CRCs
for the `.s19` entries are CRCs of the **S-record text**, not of the binary.

Two container formats, same content model:

* `.s19` — Motorola S-records. All checksums and length fields validate.
  `S0` header carries an ASCII module name (e.g. `SC430916PB`).
  1056 `S1` records, 16 bytes each.
* `.bin` — flat 16896-byte image.

## 2. Target

**Motorola 68HC05 (CPU05 core), Sony-masked.** Derived from the images, not
assumed:

* Reset vector at `$FFFE`, 8-entry vector table at `$FFF0-$FFFF` — 68HC05 layout.
* Recursive-descent disassembly from the vector table reaches 4,100–4,900
  instructions per image with **zero illegal opcodes in 15/15 images**. Random
  or wrong-ISA data yields several percent illegal.
* `MUL` (`$42`) is present and semantically coherent — used at `$FFA5` as
  `LDX #$10; MUL` to shift a nibble for hex output. `MUL` exists on 68HC05 but
  not on the original MC6805/146805, so the core is HC05-class.
* The monitor's "go" command writes `$FE`/`$FF` then executes `RTI`, which
  matches the 68HC05 SWI stack frame exactly (`$FF`=PCL, `$FE`=PCH, stack
  based at `$00FF`).

MAME declares this MCU only in a TODO comment — "Motorola 68HC05 [?] at 4MHz
[?]" — with both the core and the clock flagged unverified. Secondary sources
claim an MC68HC05G6 in a 52-pin package; **not verified here**, and the memory
map below is not a stock Motorola variant's, so treat the exact part number as
open.

### Memory map (derived)

| Range | Contents |
|---|---|
| `$0000-$003F` | I/O registers (direct page) |
| `$0040-$00FF` | RAM; stack grows down from `$00FF` |
| `$0100-$023F` | RAM (extended addressing) — 512 B total RAM |
| `$1000-$4FFF` | 16 KiB program ROM |
| `$FE00-$FFFF` | 512 B boot/monitor ROM |
| `$FFE0-$FFEF` | 8 pointers into the high page |
| `$FFF0-$FFFF` | 8 CPU vectors; reset = `$1000` |

RAM bounds are confirmed by the monitor's own clear loop, which fills
`$0040-$013F` and `$0140-$023F`, and by the observed extended-addressing
footprint (`$0100-$023F`, 85 distinct addresses).

Heaviest-used I/O registers across all 15 ROMs: `$04` (1475 refs), `$00` (402),
`$02` (337), `$03` (272), `$01` (270), `$3E` (224). `$05` is the bit-banged
serial port used by the monitor.

### The high page is a serial bootloader + hex monitor

`$FE00-$FFFF` is not servo code. It contains:

* `$FE00` — read 512 bytes over serial into `$0040-$023F`, then `JMP $40`:
  a download-and-execute path. This is how these parts get dumped.
* `$FEEB`/`$FF01` — bit-banged serial RX/TX, with a `BSR` chain at
  `$FF11-$FF19` used as the bit-timing delay.
* `$FF94`/`$FFA9` — ASCII hex parse and emit.
* `$FF61` — CR/LF/space prompt formatting.
* `$FF4C` — command loop; `$FF58` implements "go" via the `RTI` trick above.

## 3. How much they differ

Naive byte comparison is misleading: these are absolutely-linked images with no
relocation, so inserting one byte of data rewrites every `JSR`/`JMP` operand
downstream. Same-offset byte identity between close relatives runs as low as
26%, while the code is effectively the same program.

Measured instead on an **address-blinded instruction stream** (reachable code,
16-bit operands and branch displacements masked out):

* All 15 images are one evolving codebase. The most distant pair in the set
  (`424666` ↔ `sc430940`) still matches at **77.3%**.
* Adjacent revisions match at 96–100%.

### Three pairs are the same firmware, differing only by region

`sc430929`/`sc430930`, `sc430939`/`sc430940` and `sc430943`/`sc430944` have
**byte-identical address-blinded instruction streams** — 100% — yet differ in
37–39% of their raw bytes. The entire difference is one data string plus the
relocation it causes:

```
sc430943 (SCPH-9002 PAL)      $3612: "for Europe"   (10 bytes)
sc430944 (SCPH-9001 NTSC:U/C) $3612: "for U/C"      ( 7 bytes)
```

Three bytes shorter, so everything above shifts down by exactly 3: of the
16-bit code operands, 182 targets in `$1000-$2FCB` are unchanged and 283
targets in `$393A-$4EC0` move by `-3`. Nothing else of substance changes.

### Generations

Two hardware generations are distinguishable without touching the code, from
the `$FFE0` pointer table and the format of the build stamp below it:

* **Gen 1** (`4246xx`): `$FFE0` table = `FFC3 FFC7 FFC7 FFCB FFCD FFD1 FFBE FE90`;
  build stamp is 6-digit BCD at `$FFDC-$FFDE` + checksum at `$FFDF`.
* **Gen 2** (`SC4309xx`): `$FFE0` table = `FFBF ×6, FF4C, FE34`;
  build stamp is 8-digit BCD at `$FFDC-$FFDF` + checksum at `$FFDA`.

`424684` is transitional: gen-1 vector layout, but its code is closer to
`sc430916/920/924` (96%) than to `424660/424666` (94%).

### Identity table

Models/regions from MAME PR #419. Companion-chip names and region tag are read
out of each ROM.

| Part | Model / region | Build stamp | Region tag | Companion chips named in ROM |
|---|---|---|---|---|
| 424660 | SCPH-1000 NTSC:J (later) | `424660` | — | — |
| 424666 | SCPH-1000 NTSC:J (early) | `424666` | — | — |
| 424684 | SCPH-1002 PAL (early PU-8) | `424684` | `for Europe` | CXD1782BR* / CXD2510Q / CXD1199BQ |
| SC430916 | SCPH-5000 NTSC:J | `430916` | `for Japan` | CXD1782BR* / CXD2510Q / CXD1199BQ |
| SC430920 | DTL-H1202 PAL (devkit) | `430920` | `for US/AEP` | CXD1782BR* / CXD2510Q / CXD1199BQ |
| SC430924 | SCPH-5903 NTSC:J | `430924` | `for Japan` | CXD1782BR* / CXD2510Q / CXD1199BQ |
| SC430925 | SCPH-5500 NTSC:J | `430925` | `for Japan` | CXD2545Q / CXD2545Q / CXD1815Q |
| SC430929 | SCPH-5502 PAL | `430929` | `for Europe` | CXD2545Q / CXD2545Q / CXD1815Q |
| SC430930 | SCPH-5501 NTSC:U/C | `430930` | `for U/C` | CXD2545Q / CXD2545Q / CXD1815Q |
| SC430934 | SCPH-7000 NTSC:J | `430934` | `for Japan` | CXD1817Q ×3 |
| SC430938 | SCPH-7500 NTSC:J | `430938` | `for Japan` | CXD2940Q ×3 |
| SC430939 | SCPH-7502 PAL | `430939` | `for Europe` | CXD2940Q ×3 |
| SC430940 | SCPH-7501 NTSC:U/C | `430940` | `for U/C` | CXD2940Q ×3 |
| SC430943 | SCPH-9002 PAL | `430943` | `for Europe` | CXD2940Q ×3 |
| SC430944 | SCPH-9001 NTSC:U/C | `430944` | `for U/C` | CXD2940Q ×3 |

The pair-of-two part numbers are region siblings, confirming the code-identity
result above: 929/930 = PAL/U-C, 939/940 = PAL/U-C, 943/944 = PAL/U-C.

### Region-check strings

| ROM | `SCEI` | `SCEE` | `SCEA` | `Copyright (C)` |
|---|---|---|---|---|
| 424660, 424666 | yes | — | — | — |
| 424684 | — | yes | — | yes |
| sc430916, sc430924, sc430925, sc430934 | yes | — | — | yes |
| sc430920 (devkit) | — | — | — | yes |
| sc430929 | — | yes | — | yes |
| sc430930 | — | — | yes | yes |
| sc430938, 939, 940, 943, 944 | — | — | — | — |

Two things worth following up:

* The **devkit** `sc430920` carries no `SCEx` magic at all, consistent with a
  unit that accepts any region.
* From `sc430938` (SCPH-7500) onward the plaintext `SCEx` code and the
  `Copyright (C) ...` string are **gone**, while `Licensed by`/`Sony`/
  `Computer`/`Entertainment` and the `;for <area> area` table remain.
  **Traced** - see `docs/region.md`: the magic is no longer stored at all.
  A four-state machine matches it one character at a time, so each character
  survives only as the immediate operand of a `cmp`, and the four bytes it
  accumulates are the last four of the `GetID` response.

## 4. Caveats

* Code coverage is **74–94%** per image once the sweeper follows the
  command-dispatch tables (`tools/hc05.py:sweep_all`); still zero illegal
  opcodes, now over ~6,900 instructions per image. Vector reachability alone
  gives only 53–63%, because 13 tables of 3-byte `JMP`s (247 entries) gate most
  of the code. What remains uncovered in `sc430930` is ~1,420 bytes, of which
  657 are the `$00` tail padding at `$4D6F-$4FFF`.
* The exact MCU part number and clock are unconfirmed (see §2).
* `sc430934.s19` has an `S0` header reading `SC430944PB`, but its ROM self-
  identifies as `430934` at `$FFDC` and its CRC matches MAME's `sc430934.s19`.
  The header text is wrong upstream; the file is not corrupt.

## 5. Register map

See **`docs/registers.md`**: the direct-page I/O map, derived from the code and
checked against the CXD1199AQ / CXD2545 datasheets in `docs/`. The decoder bus
(`$00` data, `$03` strobes, `$04` address, `$3E`.0 direction bank) and the
CXD2545 serial bus (`$03` bits 1-3) are confirmed; the on-chip timer and serial
blocks are pinned down by the monitor's self-test.

## 6. Tooling

* `tools/srec.py` — S-record parser, validates lengths and checksums.
* `tools/hc05.py` — 68HC05 disassembler + recursive-descent sweeper.
* `tools/rom.py` — image model: address map, vectors, build stamp.
* `tools/convert.py` — normalise `roms/*` to flat `build/*.bin`, print CRC32.
* `tools/disasm.py` — disassemble a ROM, or list its subroutine entries.
* `tools/regmap.py` — profile every direct-page I/O access in a ROM.
* `tools/roundtrip.py` — re-emit a ROM range as ASL source, assemble it, and
  compare against the original bytes.

## 7. Source tree

```
src/hardware.inc              register and memory-map equates, shared
src/monitor.asm               the $FE00-$FFCF boot ROM, shared by 12 ROMs
src/<image>/image.asm         build entry point
src/<image>/main.asm          $1000-$4FFF, generated from the files below
src/<image>/symbols.txt       address -> name   <- hand-edited
src/<image>/notes.txt         address -> comment <- hand-edited
src/<image>/ram.inc           generated from symbols.txt
```

Regenerate and verify:

```sh
python3 tools/emit.py build/sc430930.bin \
        --symbols src/sc430930/symbols.txt \
        --notes   src/sc430930/notes.txt \
        -o src/sc430930/main.asm --ram src/sc430930/ram.inc
tools/verify.sh
```

`main.asm` is generated, so names and comments live in data, not in the
9,600-line output. A rename is one line in `symbols.txt`; `notes.txt` holds
`@ADDR` block comments and `=ADDR` trailing comments. The emitter refuses to
publish a note whose address names neither an instruction nor a label, so a
comment cannot drift onto the wrong line unnoticed. `tools/verify.sh` proves
every edit still assembles to the same bytes.

### State

```
  sc430930   $1000-$4FFF  OK      sc430943   $1000-$4FFF  OK
  sc430930   $FE00-$FFFF  OK      sc430943   $FE00-$FFFF  OK

  294 routines, 294 named (100%), 294 with block comments (100%)
  333 block comments (median 45 words), 34 trailing comments
  0 generated names left: no ram_*, no sub_*, no dat_*, no loc_*
```

**SC430930 is done**: every routine named and commented, every RAM byte
named, the architecture written up in `docs/`, and all 16,896 bytes still
byte-identical to the ROM. `sc430943` builds from the same shared
`monitor.asm` and `hardware.inc`; its names are not transferred, because the
two images' addresses differ.

Intra-routine labels are named from control flow rather than left as
`loc_XXXX`: each is `<routine>_<role>` where the role is read off the
graph - `_loop` for a target branched to from inside the same routine,
`_tail` for one a *later* routine branches back into, `_ret` for a bare
`rts`, `_reject` for a block that reaches an error reply, `_step`
otherwise. 515 steps, 96 returns, 96 loops, 51 rejections, 16 shared
tails. Two refinements were needed to keep those honest: a self-branch
counts as a loop, and a backward branch from a *different* routine is a
shared tail, not a loop - `audio_mute_tail`, which `audio_demute` branches
into, was briefly and wrongly called a loop.

`tools/audit.py` answers the reachability question and `tools/checkdead.py`
turns it into a regression test that `verify.sh` runs: if a block listed as
dead ever becomes reachable, the build fails, so the claim cannot rot. That
is what caught `$42D5` and the thirty-two blocks named after the wrong
routine.

Three guards in `tools/emit.py` keep the comments honest, and each one caught
real mistakes: a note whose address names neither an instruction nor a label
is refused (it found four comments that had drifted onto the wrong line and
five that were being silently dropped), two blocks on one address are refused
(one duplicate), and `tools/addnote.py` takes a routine *name* rather than an
address, which is how the three blocks sitting on the wrong routine were
found. `tools/verify.sh` proves every edit still assembles to the same bytes.

### What the firmware does

Reset brings up the peripherals, sets the CXD2545 to CD-ROM mode at single
speed, and falls into a seven-call loop. Nothing blocks: each task tests its
flags, does one step and returns.

| task | |
|---|---|
| `task_servo_sens` | servo moves that wait on SENS or the limit switch |
| `subq_read` | twelve Sub Q bytes off the CXD2545 over SPI |
| `task_tick` | everything paced by the timer |
| `task_decoder` | decoder status, and the host command interface |
| `resp_push_status*` | three deferred response pushes |

`task_tick` is the scheduler: it increments a counter and gates each later
stage on a different bit of it, so stages run at halving frequencies. Most
of what it calls is a single countdown byte.

**Host commands** arrive through the decoder - command byte in register
`$13`, parameters in `$12`, busy and parameter-ready bits in `$11`. Thirty
commands, `$01` Getstat through `$1E` ReadTOC, dispatched through two
parallel 30-entry tables indexed by `(cmd_code - 1) * 3`: one *called* to
check preconditions, one *jumped* to as the handler. Responses go back
through decoder register `$17` with a type code 1-5 in register `$16` -
`cmd_complete` raises 3 (acknowledge), `send_error` raises 5 (error).

Three independent things confirmed that mapping: commands `$17` and `$18`,
the two slots with no documented function, share one handler; the
argument-count table agrees with the documented host command set in all
thirty slots; and `cmd_getstat` is a two-instruction handler that reads the
lid switch and clears exactly the shell-open bit of the status byte.

**Region authentication** (`docs/decoder.md`) runs from the timer interrupt,
reading a 9-bit serial stream off PORTB bit 1 and matching four bytes
against `str_region` - `"SCEA"` here. Across all fifteen images the string
matches the model's region every time, and the development unit has none.

**Commands `$50`-`$57`** are a separate group reached through
`cmd_extended`: five of them check the host's parameters against fragments
of the plaintext `"Licensed by" "Sony" "Computer" "Entertainment"
"of America"`, each requiring an exact length, with progress in a single
flags byte.

### Two corrections worth keeping

`cmp` on this core sets the carry on a **borrow** - when `A < M` - the
opposite of the 6502. Reading it the other way made `bcd_valid` look like a
broken predicate; read correctly it is clean, carry set meaning valid, and
every caller's `bcc -> error` is right. Anything inferred from a `bcc`/`bcs`
before this was found is worth re-checking.

The MSF borrow constants are not wrong either. BCD here is two digits, so
everything is modulo 100: adding 75 frames *is* subtracting 25, and adding
60 seconds is subtracting 40.

## 8. Assembler

**ASL** (Macroassembler AS 1.42 bld 306), built from source into
`toolchain/asl/`; there is no Homebrew formula and upstream's port 8000 was
unreachable, so it came from the `Macroassembler-AS/asl-releases` mirror.

Use `cpu 68HC08`, not `68HC05`: ASL caps the 6805/68HC05 code segment at
`$1FFF` (`UInt13` in `code6805.c`), because stock parts are 8 KB, while this
one uses the full 16-bit space. The 68HC08 setting gives a 16-bit space and
encodes the base instruction set identically. Since `tools/hc05.py` decodes
strictly 68HC05, a clean round trip also proves no HC08-only instruction has
crept in.

Verified: `tools/roundtrip.py` re-emits and reassembles **all 16384 bytes** of
`$1000-$4FFF` and all 512 bytes of `$FE00-$FFFF` byte-identically, for
`sc430930` and for `424660`, `sc430916`, `sc430925` and `sc430943`.


---

# Step 2: toolchain

## Verdict: hand-written assembly, not compiled C

There is no compiler to identify. Six independent tests on `sc430930`
(SCPH-5501, the controller matching the `scph5501` BIOS tree), all pointing the
same way:

| Test | Result | Reading |
|---|---|---|
| Software-stack adjust at entry | **0 of 179** subroutines | 68HC05 has a 64-byte hardware stack and no stack-relative addressing. Any C compiler supporting locals must adjust a pseudo-SP or use static frames. Neither is present. |
| Function prologues | no two alike | 179 entries, heterogeneous first instructions (`JSR`, `CLRA`, `BRSET3`, `LDA $6C`, `BCLR4 $40`…). A code generator emits one shape. |
| Argument convention | none | Instruction before a `JSR`: `LDA` 24%, another `JSR` 19% (no setup at all), `STX` 12%, `STA` 10%, `LDX` 3%, then a tail of branches, `INC`, `CLR`. |
| Compiler runtime | absent | The most-called routines are hardware primitives, not helpers: `$3FCD` (×82) servo-port write, `$4225`/`$4233` (×50/×11) bit-banged serial shift-out, `$42DB` (×9) nibble split. No 16-bit mul/div/shift helpers anywhere. |
| `NOP` padding | 11, inside the hottest routines | `$4225`: `BSR $4233; NOP; BCLR2 $03; NOP; NOP; NOP`. Hand-tuned bit timing. No compiler emits that. |
| Idiom consistency | mixed | `CLR`/`CLRA`/`CLRX` 89× but `LDA #$00` 29×; `JSR` 529× against `BSR` 9× with 64 missed `BSR` opportunities. A compiler picks one and keeps picking it. |

Two more, same direction:

* **~800 bit instructions** (`BSET`/`BCLR`/`BRSET`/`BRCLR`), ~18% of all code,
  spread evenly across all eight bit positions. Period C compilers for the 6805
  did not pattern-match `x |= 1<<n` into these.
* **Globals, not frames.** Of 114 direct-page RAM bytes, 45 are touched by four
  or more subroutines and one by 31. That is a shared state block behind an
  `EQU` list.

## On the NEWS angle

NEWS is the right instinct for the BIOS and the wrong one here, for two
reasons:

1. There is no C to compile, so a compiler's host is moot.
2. The NEWS-OS 4.2.1R distribution carries **no 6805 support at all**.
   `CC.211` is MIPS-only (`usr/bin/`: `cc`, `as`, `ld`, `dis`, `lint`, `pixie`
   … all 2.11 MIPS). A string search of the full install ISO for `6805`,
   `68HC05`, `asm05`, `as05`, `6809` and `Introl` returns only six hits, all
   coincidental substrings of floating-point literals in 3D model data.

A 68HC05 cross-assembler in 1993 would have been bought separately (P&E
`IASM05`, 2500 A.D., Avocet `AVMAC05`, Introl, Motorola's own) or built
in-house, on whatever host — very plausibly a NEWS box, but nothing in the ROM
says so.

## What the ROM does say about the assembler

Assembler identity leaves far less trace than compiler identity: there is no
code generator making choices, so most of what survives is the programmer's.
The measurable facts:

* **No branch relaxation.** 64 of 527 `JSR`s have targets a 2-byte `BSR` would
  reach; 18 of 130 `JMP`s would fit a `BRA`. The assembler emitted exactly the
  mnemonic written.
* **Direct mode whenever it fits.** Zero extended-mode (`$Cx`) accesses to
  addresses below `$0100`, across the whole ROM.
* **Modular, fixed-origin link.** The `$FE00` monitor page is byte-identical
  across all twelve `SC4309xx` ROMs, and separately identical across the three
  `4246xx` — a distinct source module at `ORG $FE00`, frozen for a whole
  hardware generation. The main ROM ends with 657 bytes of `$00`.
* **Hand-built dispatch tables.** 13 tables of 3-byte `JMP`s, 247 entries,
  indexed by `n*3`. A compiler's `switch` would emit 2-byte address tables and
  an indirect jump.

## Consequence for the reconstruction

The deliverable is an **assembly** source tree, not C: modules, an `EQU` map for
I/O and RAM, named labels, and dispatch tables written as `jmp label` lines. The
assembler becomes a free choice rather than something to recover — nothing in
the image constrains it, and byte parity is reachable with any assembler that
lets you pin direct vs extended mode and does not relax branches. `asl`
(Alfred Arnold's macro assembler, native 68HC05 support, Motorola syntax,
maintained) is the obvious candidate; none of `asl`, `sdas6805`, `as6805` or
`dasm` is installed here yet.

Structure already in hand for the split: 179 subroutine entries, 13 dispatch
tables, the frozen `$FE00` monitor module, and ~760 bytes of real data tables
outside the tail padding.

## 9. Documentation

| | |
|---|---|
| `docs/registers.md` | the 68HC05's own I/O, `$00`-`$3F` |
| `docs/decoder.md` | the CXD1815Q, derived from usage - no register table exists |
| `docs/servo.md` | the CXD2545, from its datasheet, including the SENS multiplexer |
| `docs/commands.md` | all thirty host commands, their preconditions and errors |
| `docs/sequence.md` | the eighteen-step start-up sequence |
| `docs/state.md` | the ten flag bytes, bit by bit |
| `docs/region.md` | the region lock, end to end |

## 9b. Porting names across images

`tools/match.py` matches routines between images structurally, since these are
absolutely-linked and a routine's address moves with every revision. Two
fingerprints per routine: **strict** keeps opcodes, immediates and RAM
operands and blinds only ROM operands; **loose** keeps mnemonics and
addressing modes alone, so it still matches when the RAM map has shifted.

| image | routines | strict | loose | names portable | unmatched / instrs |
|---|---|---|---|---|---|
| 424666 | 227 | 58% | 61% | 56% | 89 / 3251 |
| 424660 | 227 | 58% | 61% | 56% | 89 / 3253 |
| 424684 | 263 | 71% | 75% | 68% | 67 / 2297 |
| sc430916 | 262 | 70% | 73% | 66% | 70 / 2410 |
| sc430920 | 262 | 71% | 75% | 68% | 66 / 2266 |
| sc430924 | 265 | 69% | 72% | 66% | 73 / 2477 |
| sc430925 | 301 | 90% | 93% | 88% | 21 / 749 |
| **sc430929** | 294 | 99% | **100%** | 100% | **0 / 0** |
| sc430934 | 296 | 90% | 91% | 85% | 27 / 1202 |
| sc430938 | 307 | 71% | 73% | 67% | 83 / 3087 |
| sc430939 | 307 | 71% | 74% | 68% | 80 / 3006 |
| sc430940 | 307 | 72% | 74% | 69% | 80 / 3006 |
| sc430943 | 309 | 71% | 73% | 68% | 82 / 3023 |
| sc430944 | 309 | 72% | 73% | 68% | 82 / 3023 |

Routine counts grow 227 → 263 → 295 → 307 → 309 across the run. The largest
rework is **not** the gen-1 to gen-2 transition: `sc430938` (June 1998) is
further from `sc430930` than `424684` (July 1995) is, by unmatched
instructions. `sc430925` and `sc430934` are the closest unexplored images.

`--port` writes a `symbols.txt` for a target image. Routine names transfer on
fingerprint, with ties broken by address order; RAM names transfer by address;
data labels - tables and strings, which have no fingerprint of their own - are
located by finding an instruction that references them in the reference,
stepping to the same offset in the matched routine, and reading the operand
there. Every reference site votes, and disagreement is a miss rather than a
guess. `tools/portnotes.py` then re-keys the commentary from addresses to
names and back.

**sc430929 is complete by this route** - 294/294 routines named, 328 of 345
block comments carried over, byte-identical in both ranges - at the cost of
one `image.asm` and the `rom_xor`/part-number bytes. It was worth doing for
its own sake and because the port disagreed with me about `str_of_area` and
turned out to be right (see the region fragment above).

## 10. Findings worth keeping

**A reachable dispatch overrun.** `cmd_extended` builds its table index
from `cmd_code AND $0F` - 0 to 15 - but `tbl_cmd_5x` has eight entries. The
dispatch is an indexed `jsr`, so it *executes* `tbl_cmd_5x + X`, and
commands `$58`-`$5F` land past the table in `str_licensed`: a host sending
`$58` makes the firmware execute the text `"Lic"` as code. Nothing stops
them arriving - `host_command_exec` sends everything from `$1F` up to
`cmd_extended`, which accepts any byte with a high nibble of `$5`. It is in
all thirteen gen-2 images, 424684 (1995) through sc430944 (1999), with the
same eight-entry table and the same mask each time. `test_dispatch` guards
its own table with `cmp #$06 / bcc reject`; this one has no guard.

**The fifth unlock fragment is region-specific**, which corrected an earlier
mistake of mine. The five `"Licensed by Sony Computer Entertainment ..."`
fragments the host must send end in a suffix naming the regional entity, and
each image carries its own address *and length* for it:

| fragment 5 | len | images | region |
|---|---|---|---|
| `"of America"` | 10 | sc430920, sc430930, sc430940, sc430944 | NTSC:U/C |
| `"(Europe)"` | 8 | 424684, sc430929, sc430939, sc430943 | PAL |
| `"Inc."` | 4 | sc430916, sc430924, sc430925, sc430934, sc430938 | NTSC:J |

All three are present in every image; only the matching one is referenced.
The block interleaves them with a label naming the region each belongs to,
the groups separated by tab characters:

```
$3950  "Licensed by" "Sony" "Computer" "Entertainment" "of America"
$397E  09 09
$3980  ";for North America area"   then  "(Europe)"  at $3997
$399F  09 09
$39A1  ";for Europe area"          then  "Inc."      at $39B1
$39B5  09 09 09
$39B8  ";for Japan area"
```

I had earlier called those three `";for ... area"` strings dead text with no
purpose, having established only that nothing referenced them. They are
never read, in any image - but they are labels for the three variants of
fragment 5, not stray text, and each variant they label is live in its own
images. A leading semicolon on each, tabs between the groups, and the whole
thing embedded in a string table still reads as assembler source commentary
assembled as data; that part is an inference, the layout is not.

This surfaced only because the `sc430929` port disagreed with me: it placed
`str_of_area` at `$399A`, I assumed the tool was wrong, and the tool was
right - `unlock_of_area` there compares eight bytes against `"(Europe)"`
where `sc430930` compares ten against `"of America"`.

The shorter `str_for_uc` that `test_sub2` returns is separately
region-specific: `"for Japan"`, `"for Europe"` or `"for U/C"`. Its length is
what shifts every address above it, and so the whole reason the three region
pairs look so different byte for byte.

**The ROM names its own chips.** `"CXD2545Q"` and `"CXD1815Q"` are string
constants at `$35F5` and `$3605`, returned by the `$6X` Test family. Both
chips had already been identified here from pin behaviour and a datasheet,
and nothing in `docs/servo.md` or `docs/decoder.md` depends on these
strings - which makes them an independent confirmation of the whole
hardware identification.

**The build date is in every image.** Four bytes in a gap after the main
loop, returned by Test `$20`: three BCD bytes `yy mm dd` and a version.
They order the whole set, from `94-09-19` to `99-02-01`; the three
code-identical pairs share a date exactly, and `sc430920` reports version
`$D1` where its retail twins report `$C1`, marking it the development unit.

**501 bytes of dead code, in nineteen ranges.** `tools/audit.py` computes
the reachability closure from the hardware vectors and every dispatch table,
then for a given span reports each way it could be touched: a control
transfer in, an extended data operand, or an indexed operand whose base sits
close enough below the span for an 8-bit index to reach it. Nineteen ranges
survive all three tests, and all of them are valid code - zero illegal
opcodes, clean terminators.

| span | bytes | what it is |
|---|---|---|
| `$111A` | 40 | `clear_ram` with its last loop stopping at `$022F` instead of `$023F` |
| `$1967` | 61 | a seek estimate by division, superseded by `tbl_jump_fwd`/`_back` |
| `$23AC` | 30 | a CD-ROM mode entry behind four conditions |
| `$27ED` | 112 | a servo bring-up, now split into start-up steps 6 and 7 |
| `$297F` | 92 | track-range logic in two fragments, around the live helper that survived |
| `$3697` | 22 | two PORTA direction helpers |
| `$407E` | 12 | three named `wait_ticks` presets |
| `$42F3` | 68 | `bin_to_bcd`, the exact inverse of the routine above it |
| `$435A` | 39 | three position accessors |
| `$42D5` | 6 | a BCD decrement, called only from other dead code |
| `$4D5C` | 19 | a decoder write that does not turn PORTA around |

The clearest single piece of evidence that these were abandoned rather than
bypassed: `dead_servo_wait` builds its focus command from `$01E9`, and
nothing in the ROM ever writes that byte. It is read exactly once, there.
The routine depends on a variable that was never wired up.

They are listed in `src/sc430930/deadcode.txt`, which makes `emit.py`
disassemble them rather than dump opaque bytes - in a tree meant for reading,
every instruction in the ROM should be legible whether it runs or not. Only
1242 bytes remain as `db`, and 657 of those are the tail fill.

The pattern they make is consistent: each is a routine the firmware
outgrew, left in place rather than deleted. Two are especially legible as
history - `$111A` is the live `clear_ram` with a lower bound, exactly the
sixteen bytes the newer sector fields at `$0230` need, and `$297F` brackets
a live helper on both sides, which is why `set_track_range` looks like it
begins in the middle of something. It does.

**`tbl_error_code` is a bit-position table**, so the error numbers the
firmware passes around are indices and the host sees `1 << n`. The four it
uses come out as `$10`, `$20`, `$40`, `$80` - exactly the published codes
for invalid parameter, wrong parameter count, invalid command and not ready.

**Nine commands answer twice**, listed in `tbl_cmd_operation`, through three
deferred pushers in the main loop that wait for the decoder's FIFO rather
than blocking.

**Two decoder interrupt bits are deliberately ignored** - bits 5 and 4 of
register `$07` each `jsr` to a bare `rts`. The author knew what they were
and chose not to handle them.

**`GetParam` has a defect.** It selects an error byte from `err_id`,
`err_seek` or `err_code` exactly as `resp_push_status_err` does, then zeroes
it before it reaches the FIFO, so every GetParam reports error 0. The
mechanism works in the other path, so this is a bug rather than a design.

## 11. Corrections made along the way

`cmp` on this core sets the carry on a **borrow** - when `A < M` - the
opposite of the 6502. Reading it the other way made `bcd_valid` look like a
broken predicate; read correctly it is clean, and every caller's
`bcc -> error` is right.

The MSF borrow constants are not wrong either: BCD here is two digits, so
everything is modulo 100, and adding 75 frames *is* subtracting 25.

The start-up sequence's tables are indexed `(seq_step - 1) * 3`. Reading
them as steps 0 to 17 puts every `seq_stepN_done` name one row out.

The authentication line **idles low** - `auth_wait_idle` counts while the bit
is clear - so the `eor #$FF` in `auth_compare` really does mean the data is
inverted, rather than the idle level being the other way round.

The five host interrupt types are data ready, second response, acknowledge,
data end and error, in that order. An earlier reading had the first two
wrong.

`dec_write` brackets its banked-DDR window with `sei`/`cli` just as
`aux_write` does; the real difference between them is the strobe pin.

`sled_limit_check` and `sled_limit_fwd` return "room left" with **opposite**
carry senses. Reading either in isolation is a good way to get the sled's
direction backwards.

## The dead-code census

Every image carries code that nothing executes. The census is per image, and
it is not the same set twice:

```
  424660   15 blocks   330 bytes      sc430934   17 blocks   513 bytes
  424666   15          330            sc430938   19          581
  424684   17          521            sc430939   18          517
  sc430916 19          598            sc430940   18          517
  sc430920 18          553            sc430943   17          513
  sc430924 20          617            sc430944   17          513
  sc430925 18          544          ------------------------------------
  sc430929 16          448            total     266 blocks  7633 bytes
  sc430930 22          538
```

Each block was put to `tools/audit.py`, which reports every way a span could
be touched — a control transfer in, an extended data operand, an indexed
operand whose base sits close enough below the span for an 8-bit index to
reach it — and only blocks it finds unreachable are listed.
`tools/checkdead.py` re-tests all 266 on every build, so a block that becomes
reachable fails the build instead of leaving a false claim in the tree.

Deadness is per image, not a property of a routine. `wait_255` is dead in
`sc430930` and live in six others. `dead_servo_wait` has real callers in
`424684`, `916`, `920` and `924`, is dead by `925`, and is deleted outright by
`938`. The two PORTA direction helpers go from four callers in `424666`
through `sc430924`, to one in `sc430925`, to none from `sc430929` on — the
code stays in the ROM for two more revisions after the last call to it
disappears.

### Three blocks the first pass missed, and why

The earlier census of `sc430930` found 19 blocks. Re-deriving it from the
reachability gaps found three more, all confirmed unreachable:

- **`$1D09-$1D0E`** is a two-entry jump table naming `dead_track_next` and
  `dead_track_check`. It is the only thing in the ROM that refers to either,
  and nothing refers to the table, so all three are unreachable together.
  This is why searching for routines with no callers does not find dead code:
  those two *have* a caller, and the caller is dead. The walk has to be taken
  to a fixed point.

- **`$4CD6-$4CEF`** sits immediately after `str_region`'s `"...of America"`,
  which is what hid it — it reads as more string data until you notice that
  `auth_compare`'s index stops at `$04` and so never reaches past `"SCEA"`.
  It sends servo command `$39`/`$83` and stores a two-byte readback to
  `$0230`/`$0231`, where live code uses `$0102-$0104`.

- **`$19DB-$19DF`**, five bytes: `lda $0220` and a branch into the dead seek
  path.

### Two mistakes the automation made first

Worth recording, because both produced confident wrong answers.

**A gap is not a run of bytes missing from the instruction map.** The map is
keyed by instruction start, so the operand bytes of every reachable
instruction are absent from it. Testing membership byte by byte therefore
puts the start of a gap two bytes before the block really begins, which is
enough to disassemble it off its instruction boundaries — it produced a
branch to an address that was not an instruction, and broke the build for
`424666`. Gaps have to be found by stepping over each instruction's whole
length.

**Bytes that decode as instructions are not therefore code.** A first
classifier accepted any gap that disassembled end to end and finished on a
return. On `sc430930` it offered `tbl_error_code` — the eight bytes
`01 02 04 08 10 20 40 80`, which happen to decode as two `brclr`s, a `nega`
and an `rti` — and `str_region`, 82 bytes of ASCII ending in a `bra`. Both
are named data labels, and candidates starting at a `tbl_` or `str_` label
are now dropped. The same classifier also missed three real blocks, so it is
used only to *propose* candidates; `audit.py` decides.

### The firmware misnames the RF amplifier

`test_sub3` returns `CXD1782BR` in every gen-1.5 image. No such part exists.
The chip is the **CXA1782BQ/BR**, an RF signal processing servo amplifier for
CD players, and its datasheet is `docs/CXA1782BQ-BR.pdf`. Sony's prefixes
distinguish analogue parts (`CXA`) from digital ones (`CXD`), and a bipolar
silicon monolithic RF amplifier is firmly the former.

So the string in the ROM is a typo of Sony's own, carried in all four
gen-1.5 images. The source reproduces it exactly — it has to, the bytes are
the bytes — and the comment on `test_sub3` says what the part really is.
Marked `*` in the table above.
