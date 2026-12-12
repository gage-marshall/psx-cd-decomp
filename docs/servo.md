# CXD2545Q servo command interface

Unlike the decoder, this one *is* documented: `docs/000-1-CXD2545.pdf` is the
full datasheet, and §1-2 "CPU Interface Command Table" plus §1-4
"Description of SENS Signals" give the whole command set. Everything here is
from the datasheet, cross-checked against how the firmware uses it.

## Wire format

Three lines on `PORTD`: `DATA` (bit 1, pin 86), `XLAT` (bit 2, pin 87),
`CLOK` (bit 3, pin 88). `servo_shift` clocks eight bits out with `lsra`, so
**bit 0 of the accumulator goes first**; `servo_send` adds the `XLAT` pulse
that latches the command.

Commands are 8, 16 or 24 bits. The register number is the top nibble of the
command word (`D23`-`D20`), and the firmware carries that byte in **A**,
which the multi-byte senders transmit **last**:

| routine | bytes shifted, in order |
|---|---|
| `servo_send` | A |
| `servo_send16` | `servo_arg0`, then A |
| `servo_send24` | `servo_arg1`, `servo_arg0`, then A |

## Registers

| reg | name | `D19`-`D16` |
|---|---|---|
| `$0` | focus control | servo on/off, gain, search voltage |
| `$1` | tracking control | anti-shock, brake, gain, filter select |
| `$2` | tracking mode | tracking servo / track jump, sled servo / sled move |
| `$3` | select | `$30`-`$33` sled kick level; `$34x` filters; `$38` AGT/AGF/AVRG; `$39xx` AVRG read |
| `$4` | auto sequence | `AS3`-`AS0`, `MT3`-`MT0`, `LSSL` |
| `$5` | blind, brake, overflow | `TR3`-`TR0` |
| `$6` | sled kick, brake, kick | `SD3`-`SD0`, `KF3`-`KF0` |
| `$7` | auto-sequence track jump count | 16-bit |
| `$8` | mode setting | `CD-ROM`, `DOUT Mute`, `D.out Mute-F`, `WSEL`, `VCO SEL`, `ASHS`, `SOCT` |
| `$9` | function specification | `DCLV`, `DSPB`, `ASEQ`, `DPLL`, `BiliGL`, `FLFC` |
| `$A` | audio control | `VariUp`, `VariDown`, `Mute`, `ATT`, `PTC1`, `PTC2` |
| `$B` | traverse monitor counter | 16-bit |
| `$C` | spindle servo coefficient | gain `MDP1/0`, `MDS1/0`, `DCLV0` |
| `$D` | CLV control | `DCLV PWM MD`, `TB`, `TP`, gain `CLVS` |
| `$E` | CLV mode | `CM3`-`CM0` |

### `$2X` tracking mode - the one to memorise

Bits 3-2 pick the tracking action, bits 1-0 the sled action:

| | `00` | `01` | `10` | `11` |
|---|---|---|---|---|
| tracking (bits 3-2) | servo off | servo on | forward track jump | reverse track jump |
| sled (bits 1-0) | servo off | servo on | forward move | reverse move |

So `$20` = everything off, `$25` = tracking and sled servo on (normal play),
`$22` = sled crawling forward, `$23` = sled crawling back toward the spindle.

### `$EX` CLV mode

`$E0` STOP, `$E8` KICK (forward), `$EA` BRAKE (reverse), `$EE` CLVS (rough
servo), `$EC` CLVH, `$EF` CLVP (PLL servo), `$E6` CLVA (automatic CLVS/CLVP,
"normally used during playback").

### `$8X` mode setting

`D19` is the `CD-ROM` bit, so the two values the firmware uses are a matched
pair: **`$89` selects CD-ROM mode and `$81` selects audio-CD mode**, both
with `WSEL` set. They are sent by `set_mode_cdrom` (7 callers) and
`set_mode_cdda` (8 callers).

## SENS is a multiplexer - this is the key to the servo code

`PORTB` bit 7 is the CXD2545's `SENS` pin, and **what it reports depends on
the register last addressed** (datasheet §1-4):

| last command | `SENS` reports |
|---|---|
| `$0X` | `FZC` focus zero cross |
| `$1X` | `AS` anti-shock |
| `$2X` | `TZC` traverse zero cross |
| `$30`-`$37`, `$3A`-`$3F` | `SSTP` sled stop |
| `$38` | `AGOK` during AGT/AGF, `XAVEBSY` during AVRG measurement |
| `$4X` | `XBUSY` auto-sequence busy |
| `$5X` | `FOK` focus OK |
| `$AX` | `GFS` frame sync OK |
| `$BX` | `COMP` traverse counter comparison |
| `$CX` | `COUT` |
| `$EX` | `OV64` |

So a servo command is often sent **only to select what `SENS` will report**,
and the next instruction reads `PORTB` bit 7. Every one of the fifteen bit-7
tests in the ROM follows a command whose register makes the signal
meaningful - `$38` then `AGOK`, `$40` then `XBUSY`, `$A0` then `GFS` - which
is what confirms both the pin assignment and the byte order above.

## PORTB bit 2 is a separate switch, not SENS

`sled_home` sends `$32` (sled kick level) and then tests `PORTB` **bit 2**,
not bit 7, to decide between `$23` (keep crawling inward) and `$20` (stop).
Bit 2 is read only three times in the ROM and never in a SENS-like position,
so it is a mechanical input - the sled inner-limit switch - and the `$32`
before it is just setting the kick level for the move it is about to start.

`PORTB` bit 3 behaves like the lid switch: `sub_2F76` clears a bit of
`volume_mask` when it is low, and `status_build` folds it into the status
byte sent to the host. Bits 0 and 1 are the same pins the boot monitor reads
as mode straps; the main firmware reads them too.
