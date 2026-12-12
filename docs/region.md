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
