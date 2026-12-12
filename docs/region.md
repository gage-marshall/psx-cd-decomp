# The region lock, end to end

Every piece of this is in `sc430930`, and the pieces are further apart than
you would expect: the reading is done in the timer interrupt, the verdict is
reached in a countdown task, and the only code that acts on the verdict is
the two read commands.

## 1. Reading the string

`auth_dispatch` runs an eight-state machine from `irq_tick` - not from the
main loop - over a serial line on `PORTB` bit 1. The format is read off the
states rather than assumed:

| state | |
|---|---|
| 1 | counts up while the line is **low**, resetting on any high, so the line idles low |
| 2 | accepts a high only if the previous sample was high too, so a start bit is a confirmed high |
| 3 | samples every fourth tick, eight times |
| 4 | inverts the byte and compares it against `str_region` |
| 5-6 | gap, then wait for the next start bit |
| 7 | all four matched |

`str_region` is `"SCEA"` in this image. Across all fifteen images it always
matches the model's region, and the development unit has none at all.

When all four bytes match, `auth_done` sets **`auth_flags` bit 2**. That is
the only thing the state machine produces.

## 2. Reaching a verdict

`timer_task_75` is the only writer of `disc_flags` bits 0, 6 and 7, and it
is where the result is decided. It will not even start until `disc_flags`
bit 1 is set, which `avrg_read` does - so the firmware waits until the disc
is actually spinning and readable before judging it.

Then it counts `timer_75` down, and there are three ways out:

| | `disc_flags` | meaning |
|---|---|---|
| `auth_flags` bit 2 set before the timer expires | 7 clear, 6 clear, 4 clear | matched |
| the timer expires first | **7 set**, 6 clear | did not authenticate |
| not ready, or `op_flags` bit 2 | 7 clear, **6 set** | a different failure |

All three paths converge on setting bit 0 and clearing bit 1, then call
`auth_disable` to switch the state machine off. So the check happens once
per disc, on a deadline, and then stops.

## 3. Acting on it

Two places read bit 7.

**The read commands.** `cmd_readn` and `cmd_reads` begin with the same three
tests:

```
        brclr   0,disc_flags,reject     ; nothing to read from
        brset   7,unlock_flags,ok       ; skip the next test entirely
        brset   7,disc_flags,reject     ; the disc did not authenticate
```

That middle line is the whole of the bypass. `unlock_flags` bit 7 is set by
command `$56`, at the end of the `$50`-`$57` sequence in which the host
sends the fragments of `"Licensed by" "Sony" "Computer" "Entertainment"
"of America"` and each is checked for an exact length.  The fifth names the
regional entity and so differs per image - `"of America"` (10 bytes) on
NTSC:U/C, `"(Europe)"` (8) on PAL, `"Inc."` (4) on NTSC:J - with all three
variants present in every ROM and only the matching one referenced.

Nothing else in the ROM sets it.

**GetID.** `resp_push_status_x` branches on bits 7 and 6 when building the
reply, so the host does not run the check - it reads out the verdict this
controller already reached.

## What that adds up to

The lock is not a single routine. The read is in an interrupt, the verdict
in a countdown, and the enforcement in two command handlers, with a single
flag bit joining each stage to the next. Only `disc_flags` bit 7 and
`unlock_flags` bit 7 actually matter, and each has exactly one writer.

Two things worth noting for the later images. From `sc430938` on, the
plaintext `SCEx` and `Copyright (C)` strings disappear while the rest of the
"Licensed by" table stays, so this path was reworked. And the firmware never
stops the disc over a failed check: it sets a bit, and refusing to read is a
decision the two read commands make on their own.

## Where the `SCEx` string went in `sc430938`

The plaintext `SCEI`/`SCEE`/`SCEA` disappears from the image at `sc430938`,
and this is why: from that revision on the magic is **never stored**.  It is
matched one character at a time by a four-state machine, so each character
exists only as the immediate operand of a `cmp`.

One routine per character, each the handler for one state:

| routine | compares | stores to | character |
|---|---|---|---|
| `auth_sce_s` | `cmp #$53` | `$01D0` | `S` |
| `auth_sce_c` | `cmp #$43` | `$01D1` | `C` |
| `auth_sce_e` | `cmp #$45` | `$01D2` | `E` |
| `auth_sce_region` | `cmp #$49`/`#$45`/`#$41` | `$01D3` | `I`/`E`/`A` |

A character that matches is stored and the machine advances; one that does
not sends it back to `auth_sce_reset`, which zeroes all four bytes and
starts over.  `auth_sce_s` also counts attempts in `$022E` and gives up at
`$0F`.

The four bytes it accumulates are not a private flag - they are the last
four bytes of the eight-byte `GetID` response.  `resp_build_id` is
**byte-identical** in `sc430930` and `sc430938`: it copies `$01D0`-`$01D3`
into `$01F4`-`$01F7` and pushes all eight to decoder register `$17`.  So the
same response that older firmware built from a stored string, this firmware
builds from characters it has recognised on the disc.

Only the fourth routine's immediate differs between images, and it agrees
with every model's region:

| image | model | 4th character | plaintext in ROM |
|---|---|---|---|
| `sc430938` | SCPH-7000 (J) | `I` | none |
| `sc430939` | SCPH-7502 (PAL) | `E` | none |
| `sc430940` | SCPH-7501 (U/C) | `A` | none |
| `sc430943` | SCPH-9002 (PAL) | `E` | none |
| `sc430944` | SCPH-9001 (U/C) | `A` | none |

Every image through `sc430934` is the other way round: the plaintext is
present and there is no `cmp #$53` anywhere in the ROM.

### The one image with neither

`sc430920` has no `SCEx` magic in any form - no plaintext, and no
`cmp #$53`.  MAME lists it as a DTL-H1202 devkit, and a unit that accepts
any disc needs no such check, so the absence fits.

Worth flagging rather than resolving: MAME calls that devkit **PAL**, but
`unlock_of_area` in `sc430920` compares ten bytes against `"of America"` -
the NTSC:U/C fragment, the same one `sc430930` uses.  The comparison is
certain from the bytes; the PAL attribution comes from outside this ROM.
The two are not necessarily in conflict, since the licensed-text fragment
and the region magic are separate checks, but nothing here settles it.

### It is the same state machine, rewritten

`tbl_auth_state` is an eight-entry jump table in every image, and
`auth_dispatch` indexes it with `auth_state`.  The 938+ machine did not get
a new table - it reuses that one, with the states repurposed:

| slot | `sc430930` | `sc430938` |
|---|---|---|
| 0 | `auth_reset` | `auth_sce_reset` |
| 1 | `auth_wait_idle` | `auth_sce_idle` |
| 2 | `auth_wait_start` | `auth_sce_s` |
| 3 | `auth_shift_in` | `auth_sce_c` |
| 4 | `auth_compare` | `auth_sce_e` |
| 5 | `auth_gap` | `auth_sce_region` |
| 6 | `auth_next_byte` | `auth_sce_advance` |
| 7 | `auth_done` | `auth_sce_task` |

Slots 0 and 1 keep their jobs.  The change is in the middle: where the older
firmware spent one state shifting a byte in (`auth_shift_in`) and one
comparing it against the stored string (`auth_compare`), the newer one
spends four, a state per character.  That is the same trade the disappearing
string implies - the comparison moved out of a loop over a table and into
the control flow itself.

The two naming schemes are deliberately parallel rather than shared, because
the routines in slots 2-7 do different work; the table above is what ties
them together.
