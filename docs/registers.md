# Direct-page register map

Reference ROM: `sc430930` (SCPH-5501, the controller matching the `scph5501`
BIOS tree). Companion chips named in that ROM at `$35EE`: **CXD2545Q** (RF +
servo + signal processor) and **CXD1815Q** (CD-ROM decoder, near-identical to
the **CXD1199AQ** whose datasheet is in `docs/`).

Only 26 direct-page addresses are ever touched, and the set is stable across
all 15 ROMs — see `tools/regmap.py`. Reference counts below are for
`sc430930`; `(hi)` marks a register used only by the `$FE00` monitor module.

## Address space

| Range | Contents |
|---|---|
| `$00-$3F` | I/O registers (this document) |
| `$0040-$00BF` | RAM, cleared at reset by `sub_10F2` (128 B) |
| `$00C0-$00FF` | 68HC05 hardware stack, 64 B, `RSP` sets SP to `$00FF` |
| `$0100-$01FF`, `$0200-$023F` | RAM, cleared at reset (320 B) |
| `$1000-$4FFF` | program ROM |
| `$FE00-$FFFF` | boot/monitor ROM and vectors |

`sub_10F2` clears `$40-$BF`, `$0100-$01FF` and `$0200-$023F` but deliberately
skips `$C0-$FF`: that is the stack it is running on.

## Confirmed: the CD-ROM decoder bus (CXD1815Q / CXD1199AQ)

The decoder is not memory-mapped. The sub-CPU drives its parallel interface
(`D0-D7`, `A0-A4`, `XCS`, `XRD`, `XWR` — see the CXD1199AQ pin table) through
three ports, with `sub_3FC1` and `sub_3FCD` as the only bus cycles.

| Reg | Refs | Role |
|---|---|---|
| `$00` | 8 | **PORTA — decoder data bus `D0-D7`**, bidirectional |
| `$03` | 22 | **control port** (see bit table) |
| `$04` | 136 | **decoder register address `A0-A4`**, written 107× by `STX`, advanced 19× by `INC` |
| `$3E`.0 | 16 | **DDR bank select** (see below) |

```
sub_3FC1  (23 callers)  read decoder register
    BCLR4 $03            XCS low
    BCLR6 $03            XRD low
    NOP                  bus settle
    LDA   $00            sample D0-D7
    BSET6 $03            XRD high
    BSET4 $03            XCS high

sub_3FCD  (82 callers)  write decoder register, value in A
    BSET0 $3E / STX $00 (#$FF) / BCLR0 $3E     data port -> output
    STA   $00            drive D0-D7
    BCLR4 $03            XCS low
    BCLR5 $03            XWR low
    NOP
    BSET5 $03            XWR high, value latched
    BSET4 $03            XCS high
    BSET0 $3E / STX $00 (#$00) / BCLR0 $3E     data port -> input
```

Callers set the address first, e.g. `sub_3FF1`: `LDX #$01; STX $04;
JSR $3FC1` then `LDX #$11; STX $04; JSR $3FC1`, caching the two results in
`$B1` and `$B5`. Every value written to `$04` is `<= $1F`, as `A0-A4` requires.

### `$3E` bit 0 — data-direction bank select

Writing `$00` while `$3E`.0 is **set** writes PORTA's *direction* register;
while **clear** it writes the port itself. `sub_3FCD` uses this to turn the
data bus around, and `sub_10BA` brackets a whole init block with it, writing
`$02`/`$03`/`$04` with different values than the unbracketed `sub_10DD` does:

| | `$00` | `$01` | `$02` | `$03` | `$04` | `$08` | `$09` | `$0A` | `$0B` | `$0E` |
|---|---|---|---|---|---|---|---|---|---|---|
| `sub_10BA` (bank 1, directions) | | | `$3C` | `$FF` | `$FF` | `$0F` | `$40` | `$00` | `$00` | `$00` |
| `sub_10DD` (bank 0, data) | `$00` | `$00` | `$C5` | `$FF` | `$00` | | | | | |

Both routines run from reset, `sub_10BA` first.

## Confirmed: the servo serial bus (CXD2545Q)

`$03` also carries the CXD2545's three-wire command interface. `sub_4233`
shifts eight bits LSB-first; `sub_4225` shifts then pulses the latch.

```
sub_4233  (11 callers)  shift 8 bits out of A
    LDX #$07
  loop:
    BCLR3 $03            CLOK low
    LSRA                 LSB -> carry
    BCC  .zero
    BSET1 $03            DATA = 1
    BRA  .next
  .zero:
    BCLR1 $03            DATA = 0
  .next:
    BSET3 $03            CLOK high, bit clocked in
    DECX
    BPL  loop

sub_4225  (50 callers)  shift A, then latch
    BSR   $4233
    NOP / BCLR2 $03 / NOP NOP NOP / BSET2 $03 / NOP NOP NOP     XLAT pulse
```

`sub_421D` (18 callers) sends `$88` then A — a 16-bit command. `sub_420F`
(12 callers) sends `$89`, `$88`, then A — a 24-bit command. The `NOP`s are
hand-tuned setup/hold padding.

### `$03` bit assignment

The CXD2545Q datasheet names all three (p.6): pin 86 `DATA` "Serial data
input from CPU", pin 87 `XLAT` "Latch input from CPU", pin 88 `CLOK` "Serial
data transfer clock input from CPU".

| Bit | Signal | Evidence |
|---|---|---|
| 1 | `DATA` to CXD2545 (pin 86) | `sub_4233` sets/clears per data bit |
| 2 | `XLAT` to CXD2545 (pin 87) | `sub_4225` pulses it after a byte |
| 3 | `CLOK` to CXD2545 (pin 88) | `sub_4233` toggles once per bit |
| 4 | `XCS` to decoder | asserted around both bus cycles |
| 5 | `XWR` to decoder | asserted in `sub_3FCD` only |
| 6 | `XRD` to decoder | asserted in `sub_3FC1` only |
| 7 | — | 2 `BSET7` / 2 `BCLR7`, role not yet traced |

## Confirmed by the monitor self-test

`$FE60-$FEE6` walks the on-chip peripherals in turn, which pins them down.

### `$12`-`$19` — 16-bit timer with output compare

```
FE60: LDA $13                read status
      LDA $18 / STA $16      counter high -> compare high
      LDA $19 / STA $17      counter low  -> compare low
      LDX #$40 / STX $12     control
      ADD #$0A               compare = counter + 10
      ...
      CMP $18 / CMP $19      read counter back
FE84: BRCLR6 $13,$FE70       poll status bit 6
```

Reading a 16-bit counter high-then-low, writing a compare pair, and polling
bit 6 of a status register is the stock 68HC05 timer block, whose documented
layout is exactly `$12` TCR, `$13` TSR (bit 6 = OCF), `$14/$15` input capture,
`$16/$17` output compare, `$18/$19` counter. `$14/$15` are never referenced.

**The main firmware does not use this timer** — it writes `$12 = $00` once at
reset and never touches `$13`/`$16`-`$19`.

### `$0A`-`$0C` — SPI, reading Sub Q from the CXD2545Q

`$0A` SPCR, `$0B` SPSR, `$0C` SPDR, master mode. The sub-CPU is the only
master; the slave is the **CXD2545Q's `SQSO`/`SQCK` serial output**.

Datasheet pins (`docs/000-1-CXD2545.pdf` p.5):

| Pin | Name | Datasheet description |
|---|---|---|
| 77 | `SQSO` | "Sub Q 80-bit output. PCM peak and level data 16-bit output." |
| 78 | `SQCK` | "SQSO readout clock input." |

80 + 16 = 96 bits = **12 bytes**, which is exactly what the reader takes:

```
sub_1445  (the Sub Q poll, called from the main loop)
    BRCLR7 $09,ret       wait for "new Q frame" flag
    BSET3  $09           acknowledge
    LDA $6C / CMP #$10 / BCC ret     only in states >= $10
    BRSET5 $42,ret
    BRCLR0 $02,ret       SQSO must be idle high
    LDA $50 / STA $89    keep the previous CONTROL/ADR byte
    LDX #$00
  loop:
    JSR $4052            clock one byte in
    STA $50,X
    INCX
    CPX #$0C             12 bytes -> $50-$5B
    BNE loop
    BRCLR7 $09,$146C     a new frame arrived mid-read: the data is torn
    BSET3  $09

sub_4052  (2 callers)   one SPI byte
    LDA $0B              read SPSR, clears the flag
    CLRA / STA $0C       dummy write starts the transfer
    BRCLR7 $0B,*         wait for bit 7 (SPIF) to set
    LDA $0C              take the byte
```

So `$50-$5B` is the Sub Q frame: `$50` CONTROL/ADR, `$51` TNO, `$52` INDEX,
`$53-$55` MIN/SEC/FRAME, `$56` ZERO, `$57-$59` AMIN/ASEC/AFRAME (80 bits),
then `$5A-$5B` the 16-bit PCM peak/level. `$09` bit 7 is the "new Q frame"
flag and `BSET3 $09` acknowledges it.

**The SPI pins are `$02` bits 0 and 2.** `sub_405D` proves it: to read a
field that is not byte-aligned it disables the SPI (`$0A = $31`, SPE clear),
bit-bangs the same two pins by hand, then re-enables it (`$0A = $71`):

```
sub_405D
    CLRA / CLC / BRCLR0 $02,+ / SEC / RORA     sample SQSO
    LDX #$07
  loop:
    BCLR2 $02            SQCK low
    CLC / BRCLR0 $02,+ / SEC / RORA            sample SQSO
    BSET2 $02            SQCK high
    DECX / BNE loop
    STA $88 / BSET2 $02
    LDA #$71 / STA $0A   SPI back on
```

Its one caller `sub_4657` sends the 16-bit servo command `$20 $81` first, then
reads this way, splitting the result into `$0102`, `$0103` (3 bits) and `$0104`
(3 bits) — a mode-dependent readback, not yet identified.

`$0A` values: `$71` enable, `$31` the same with SPE cleared, `$50` in the
monitor's self-test, `$00` at reset.

> Earlier note withdrawn: the self-test's `BRSET7 $0B` loop led me to call the
> bit-7 polarity inverted from a stock `SPIF`. The production path `sub_4052`
> uses `BRCLR7`, waiting for the flag to **set** after a transfer, which is
> exactly stock behaviour. The monitor's loop runs right after an `LDA $0B`
> has already cleared the flag, so it falls straight through.

## Strong, from code context

| Reg | Refs | Reading | Evidence |
|---|---|---|---|
| `$01` | 34 | **input / status port** | 29 of the 31 refs in the main ROM are `BRSET`/`BRCLR` on bits 0,1,2,3,5,6,7; the other two are one `LDA` and the `STA $00` at init. Bit 7 is polled immediately after a servo command is shifted out (`LDA #$38; JSR $4233; BRCLR7 $01`), which is how the CXD2545's `SENS` output is read: datasheet pin 80, "SENS output to CPU", whose meaning is selected by the command just sent. |
| `$02` | 25 | **SPI port + control lines** | Bit 0 = `SQSO` (in), bit 2 = `SQCK` (out) — see the SPI section. Bits 3,4,5 are `BSET`/`BCLR` only. Its direction register is `$3C` = `0011_1100`, i.e. bits 2,3,4,5 out and 0,1,6,7 in, and the code uses **exactly** that split: every `BSET`/`BCLR` is on bits 2-5, every read on bit 0. An independent check on the `$3E`.0 bank. |
| `$08` | 3 | **interrupt mask** | Written `$0C`, `$0F`, `$FF` only, always alongside `$09`. |
| `$09` | 8 | **interrupt status** | Bit 7 = **new Sub Q frame ready**: `sub_1445` polls it with `BRCLR7 $09` and acknowledges with `BSET3 $09`. Write-one-to-clear. Probably fed by the CXD2545's `SCOR` (subcode sync) output, pin 74. |
| `$1C`-`$1F` | 10 | **periodic timer driving the state machine** | `sub_10A1` sets `$1C = $40` (enable), `$1E = $42`, `$1F = $01` (period). The one live interrupt handler at `$4B09` acknowledges with `BSET2 $1D`, and the monitor polls `BRCLR6 $1D`. So `$1C` control, `$1D` status + ack, `$1E`/`$1F` period. |

The interrupt handler confirms the dispatch idiom:

```
4B09: BSET7 $4B            flag it in RAM
      BSET2 $1D            acknowledge the source
      BRCLR1 $44,$4B12
      BSR $4B4A
      RTI
4B4A: LDA $01D5 / LSLA / ADD $01D5    state * 3
      TAX / JMP $4B55,X              into a table of 3-byte JMPs
```

All seven interrupt vectors point at `$4B08` (a bare `RTI`) except one, which
points at `$4B09`. Only one interrupt source is live.

## Not yet determined

| Reg | Refs | What is known |
|---|---|---|
| `$0E` | 1 | written `$00` once by `sub_10BA`, never again |
| `$10` | 1 | written `$82` once by `sub_10A1` |
| `$11` | 4 | `sub_10A1` writes `$08`; monitor writes `$48` then polls bit 7, and later `BSET3 $11`. A peripheral with a busy/ready flag, not yet identified |
| `$20` | 1 | written `$2E` once at reset, right after `sub_10BA` |
| `$3E` | 16 | bit 0 is the DDR bank (confirmed). Reset does `LDA #$02; STA $3E; BRCLR7 $3E,*` — writes a mode, then spins until bit 7 sets. Reads as a clock/PLL or system-ready register; the monitor writes `$81` |
| `$05` (hi) | 12 | the monitor's bit-banged debug UART: bit 0 TX, bit 1 RX, bit 2 direction/enable. Unused by the main firmware, and absent from the gen-1 monitor |
| `$13`,`$16`-`$19` (hi) | 8 | the 16-bit timer above, exercised only by the self-test |

## Cross-generation stability

Counts per ROM, from `tools/regmap.py`:

| | `$00` | `$01` | `$02` | `$03` | `$04` | `$3E` | total |
|---|---|---|---|---|---|---|---|
| `424660` (gen 1) | 68 | 29 | 30 | 22 | 109 | 30 | 340 |
| `424684` (gen 1) | 68 | 28 | 28 | 24 | 137 | 30 | 367 |
| `sc430916` | 53 | 30 | 28 | 23 | 134 | 24 | 357 |
| `sc430930` (SCPH-5501) | 8 | 34 | 25 | 22 | 136 | 16 | 310 |
| `sc430943` (SCPH-9002) | 5 | 34 | 25 | 22 | 132 | 12 | 299 |

The same 26 registers, in the same roles, across every ROM and both companion
chipsets.

`$00` and `$3E` traffic falls sharply from gen 1 onward. Part of that is the
decoder bus cycles being factored into shared subroutines: `$00` is touched by
9 distinct subroutines in `424660` but only 4 in `sc430930`. That accounts for
the direction of the change but not all of its size (68 refs down to 8), so
some of it is a real change in how the decoder is driven. Not yet traced.
