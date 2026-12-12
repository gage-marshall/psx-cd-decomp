# The start-up sequence

Getting a disc from stopped to readable takes eighteen steps, and the
firmware runs them from the tick rather than from the main loop. `seq_step`
says which step is current and `seq_timer` how long it has left.

`servo_seq_tick` is the whole engine:

```
                lda     seq_step
                beq     seq_run_dispatch   ; 0 = not running, nothing to do
                lda     seq_timer
                beq     loc_1E86
                lda     seq_step
                deca
                ldx     #$03
                mul                        ; (seq_step - 1) * 3
                tax
                dec     seq_timer
                bne     loc_1EC0           ; time left  -> the run table
                jmp     tbl_seq_done,x     ; expired    -> the done table
```

So each step has **two** handlers. While its timer is counting down the run
entry is called on every tick; when the timer reaches zero the done entry is
called once. A step advances by storing a new `seq_timer` and incrementing
`seq_step`, which is why so many of the done handlers end in `inc seq_step`.

Step 0 means the sequence is not running. The index is therefore
`(seq_step - 1) * 3`, computed with `mul` - one of the few places the
CPU05's multiply earns its keep.

`seq_run_dispatch` is a bare `rts`, used as the table's no-op for a step
that only needs to wait.

| step | every tick | on expiry |
|---|---|---|
| 1 | `seq_step1_run` | `seq_step1_done` |
| 2 | `spindle_start` | `focus_search` |
| 3 | `seq_run_dispatch` | `seq_step1_done` |
| 4 | `spindle_start` | `focus_search` |
| 5 | `seq_run_dispatch` | `seq_step5_done` |
| 6 | `seq_run_dispatch` | `seq_step6_done` |
| 7 | `servo_on` | `seq_step7_done` |
| 8 | `autogain_step` | `autogain_step2` |
| 9 | `disc_spinup` | `seq_step9_done` |
| 10 | `seq_run_dispatch` | `seq_run_dispatch` |
| 11 | `audio_ctrl_b` | `set_speed_double` |
| 12 | `seq_run_dispatch` | `seq_run_dispatch` |
| 13 | `audio_ctrl_a` | `set_speed_single` |
| 14 | `seq_run_dispatch` | `seq_run_dispatch` |
| 15 | `seq_run_dispatch` | `seq_run_dispatch` |
| 16 | `seq_step16` | `seq_step16` |
| 17 | `spindle_brake` | `seq_step17_done` |
| 18 | `seq_run_dispatch` | `seq_step18_done` |

The step numbers in the handler names are the firmware's own, and they line
up with this table exactly - `seq_step1_done` at step 1, `seq_step5_done` at
5, `seq_step9_done` at 9, `seq_step17_done` at 17. That agreement is what
confirms the `- 1` in the index; reading the table as steps 0 to 17 puts
every one of those names one row out.

## What the shape tells you

Steps 2 and 4 are identical - `spindle_start` then `focus_search` - so the
firmware tries to catch focus twice before giving up. Steps 11 and 13 are
`set_speed_double` and `set_speed_single`, which is the speed being chosen
after the servo is already tracking rather than before.

Steps 10, 12, 14 and 15 have nothing in either column: they are pure delays,
there so the mechanism has time to settle between the steps around them.

`seq_abort` is the failure exit. It clears `seq_step`, stops the spindle,
sets `drive_flags` bit 6 - the flag `check_shell` tests - and writes `$41`
to `disc_flags`, leaving bits 0 and 6 set. Every "disc not ready" the host
eventually sees comes from here.

`seq_watchdog` is the other end of it: at steps 10 and 12 it counts
`timer_70` down and, if the drive has not got anywhere, raises a seek error
and resets the playback state.

