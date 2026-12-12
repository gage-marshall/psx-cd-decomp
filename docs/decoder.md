# CXD1815Q sub-CPU register map

Derived from how `sc430930` drives the bus, not from a datasheet. The
`CXD1199AQ.pdf` in `docs/` is the short-form datasheet: it confirms the
sub-CPU interface (`A0-A4`, `D0-7`, `XCS`, `XRD`, `XWR`, `XINT`) and gives
pin timings, but contains **no internal register table**. Everything below is
inferred from the firmware, and labelled with how firm the inference is.

Addresses are the 5-bit value the controller latches into `PORTE` before a
`dec_read` or `dec_write` cycle. Counts are from `tools/decmap.py`, which
resolves each latch by scanning backwards from the call site.

| reg | reads | writes | what the firmware does with it |
|---|---|---|---|
| `$00` | 1 | 1 | read into `dec_reg00`, then dissected bit by bit — status |
| `$01` | 1 | 1 | read by `dec_read_status` into `dec_reg01` |
| `$02` | 1 | 1 | read into `dec_reg02`; non-zero aborts sector processing — error flags |
| `$03` | 4 | 13 | **sector header**, read four times in a row (see below) |
| `$04` | 1 | 2 | **sector subheader**, read four times into `subhdr_file..` |
| `$05` | 1 | 2 | read immediately before the header |
| `$06` | 0 | 2 | write-only |
| `$07` | 2 | 5 | **read: interrupt status; write: control** — see below |
| `$09`-`$0F` | 0 | 1-7 each | write-only configuration |
| `$0A` | 1 | 7 | control, shadowed in `dec_ctrl0A`; bit 5 clears the response FIFO, bit 6 ends a reply |
| `$10` | 0 | 6 | write-only |
| `$11` | **9** | 6 | **status**; bits 0-2 polled as a busy/ready handshake |
| `$12` | 2 | 6 | **host parameter FIFO**, read while `$11` bit 4 is set |
| `$13` | 1 | 0 | read-only |
| `$16` | 0 | 1 | **host interrupt type**, 3 bits; see below |
| `$17` | **0** | **44** | **write-only FIFO**, fed from `dec_out0-7` (see below) |
| `$19` | 0 | 1 | |
| `$1B` | 0 | 1 | written with `subhdr_coding AND $55` - XA audio configuration |

Unresolved: 5 reads and 5 writes whose latch is computed rather than
immediate, all inside `sub_36EB`.

## `$03` and `$04` are auto-incrementing or FIFO ports

`sub_2BF1` is the clincher:

```
        ldx     #$03
        stx     PORTE
        jsr     dec_read        ; -> hdr_min
        jsr     dec_read        ; -> hdr_sec
        jsr     dec_read        ; -> hdr_frame
        jsr     dec_read        ; -> hdr_mode
```

Four reads, one latch, four different destinations. The register either
auto-increments or pops a FIFO. Four bytes is exactly a **CD-ROM sector
header** - minute, second, frame, mode - and the first three are then each
passed through `bcd_valid`, which is what you would do to a BCD
timecode and not to anything else. Register `$04` is read the same way into
four more bytes, which is the **Mode 2 subheader**: file, channel, submode,
coding info.

`subhdr_coding AND $55` going to register `$1B` fits that reading: the
coding-info byte carries the XA-ADPCM mono/stereo, sample-rate and
bits-per-sample fields in alternating bit positions.

## `$17` is fed from a staging buffer

44 writes from 24 different routines, never read. The byte written comes
from:

| source | sites |
|---|---|
| `dec_out0` (`$01F0`) | 12 |
| `dec_out0,x` | 7 |
| `dec_out1` (`$01F1`) | 7 |
| `dec_out2` (`$01F2`) | 4 |
| `volume_mask` (`$BC`) | 3 |
| `dec_out3`-`dec_out7` | 1 each |
| ROM tables at `$35EE`-`$3605` | 4 |

So routines stage bytes in the eight-byte buffer at `$01F0` and then push
them into `$17`. Three of the pushers - `dec_apply_4/5/6` in the main loop -
first poll register `$11` until bits 0-2 clear, which is a FIFO-space or
busy handshake.

## What is still open

* Which side `$17` faces. The CXD1815Q has a separate host interface
  (`HD0-7`, `HA0-1`, `XHCS`, `HINT`), and a write-only FIFO fed by 24
  routines looks like the path by which command responses reach the
  PlayStation CPU - but nothing yet proves it is host-facing rather than an
  internal command port.
* ~~`bcd_digit_test`'s carry polarity is strange.~~ **Resolved, and the
  earlier note here was wrong.** On this core `cmp` sets the carry on a
  *borrow* - that is, when `A < M` - which is the opposite of the 6502
  convention. Read that way the routine is a clean BCD validator:

  ```
          tax
          and     #$0F
          cmp     #$0A            ; C=1 when the low nibble is 0-9
          bcc     .out            ; taken only when it is $A-$F: invalid
          txa
          and     #$F0
          cmp     #$A0            ; C=1 when the high nibble is 0-9 too
  .out:   txa
          rts
  ```

  So **carry set means the byte is valid BCD**, and every caller's
  `bcc -> error` is exactly right. `cmd_setloc` is the clearest example: it
  validates minutes and seconds, rejects seconds `>= $60` and frames
  `>= $75`, and answers error `$04` on any failure.
* `sub_36EB` computes its register addresses, so its accesses are not in the
  table above.

# Region authentication

`auth_dispatch` is an eight-state machine run straight from the timer
interrupt. `PORTB` bit 1 carries a 9-bit asynchronous serial stream from the
RF path - one start bit then eight inverted data bits - and the machine
samples it every fourth tick, assembles four bytes, and compares them
against `str_region`.

In `sc430930` that string is `"SCEA"`. Checking all fifteen images against
MAME's model list, it matches the region in every single one:

| string | images | region |
|---|---|---|
| `SCEI` | 424660, 424666, sc430916, sc430924, sc430925, sc430934 | Japan |
| `SCEE` | 424684, sc430929 | Europe |
| `SCEA` | sc430930 | America |
| none | sc430920 (DTL-H1202 devkit) | - |
| none | sc430938, 939, 940, 943, 944 | reworked |

The devkit having no string at all is the expected result for a development
unit. The five later images are the ones where the plaintext `SCEx` and
`Copyright (C)` strings vanish, noted back in `NOTES.md` §3 before any of
this was understood - so that change was to this mechanism.

The comparison target is economical: in `sc430930` the four bytes at
`str_region` are the start of the plaintext
`"SCEACopyright (C) Sony Computer Entertainment of America"`, so the same
bytes are both the thing matched against and part of the message.

## Mute, and how the control registers are written

`$07` and `$0A` are write-only, so the firmware keeps a shadow of each in
RAM - `dec_ctrl` and `dec_ctrl0A` - and every update is a `bset`/`bclr` on
the shadow followed by a write of the whole byte. There is no
read-modify-write anywhere, because there is nothing to read.

`audio_mute` ors `$E0` into `dec_ctrl` and `audio_demute` ands `$1F`, which
puts the mute controls in bits 5-7. Three bits for a stereo mute suggests
left, right and a master, but only the pair is ever set together, so that
split is not confirmed.

The two pulses on `$0A` are both bset / write / bclr, so the bit is high
for exactly one write: bit 5 empties the response FIFO before a reply is
loaded, and bit 6 marks a reply complete.

## `$07` reads back something different from what is written

Writing `$07` sets control bits: `audio_mute` ors `$E0` into the `dec_ctrl`
shadow and `audio_demute` ands `$1F`, putting the mute controls in bits 5-7,
and bit 4 selects CD-ROM mode.

Reading `$07` gives an **interrupt status** instead, and `dec_status_07` is
the dispatcher for it - one handler per bit, acknowledged by writing the
value back to register `$0B` with bit 1 masked off:

| bit | handler |
|---|---|
| 7 | `dec_filter_set` |
| 6 | `mode_from_ctladr` |
| 5 | `ret_nop1` — recognised, does nothing |
| 4 | `ret_nop2` — recognised, does nothing |
| 3 | `sector_gate` |
| 2 | `sector_read_header` |
| 0 | `warm_reset` |

Bits 5 and 4 having a `jsr` to a bare `rts` is worth noticing: the author
knew what those two conditions were and deliberately left them unhandled,
rather than not testing them. Two empty slots in an otherwise full
dispatcher usually means the hardware reports something this firmware does
not need.

## Host interrupt types

`$16` takes a 3-bit code, and the five the firmware raises line up exactly
with the interrupt types documented on the host side:

| code | meaning | raised by |
|---|---|---|
| 1 | data ready | `dec_wait_ready`, and the Sub Q path |
| 2 | second response | `resp_push_status_x` |
| 3 | acknowledge | `cmd_complete`, and nothing else |
| 4 | data end | `req_resp_status`, `resp_push_status` |
| 5 | error | `send_error`, `resp_push_status_err` |
