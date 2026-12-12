# Host commands

Thirty commands, `$01` to `$1E`. `host_command_exec` reads the number from
decoder register `$13`, checks the host sent the right number of parameters,
then goes through two parallel 30-entry tables indexed `(cmd - 1) * 3`:
`tbl_cmd_check` is **called** and a set carry rejects the command with error
`$07`, and `tbl_cmd_handler` is then **jumped** to.

Everything below is read straight out of those three tables - the names are
the only editorial part.

| cmd | name | args | precondition |
|---|---|---|---|
| `$01` | `cmd_getstat` | 0 | `check_always_ok` |
| `$02` | `cmd_setloc` | 3 | `check_ready` |
| `$03` | `cmd_play` | 0 | `check_ready` |
| `$04` | `cmd_forward` | 0 | `check_playing` |
| `$05` | `cmd_backward` | 0 | `check_playing` |
| `$06` | `cmd_readn` | 0 | `check_ready` |
| `$07` | `cmd_motoron` | 0 | `check_shell` |
| `$08` | `cmd_stop` | 0 | `check_shell` |
| `$09` | `cmd_pause` | 0 | `check_shell` |
| `$0A` | `cmd_init` | 0 | `check_always_ok` |
| `$0B` | `cmd_mute` | 0 | `check_ready` |
| `$0C` | `cmd_demute` | 0 | `check_ready` |
| `$0D` | `cmd_setfilter` | 2 | `check_shell` |
| `$0E` | `cmd_setmode` | 1 | `check_always_ok` |
| `$0F` | `cmd_getparam` | 0 | `check_always_ok` |
| `$10` | `cmd_getlocl` | 0 | `check_playing_data` |
| `$11` | `cmd_getlocp` | 0 | `check_playing` |
| `$12` | `cmd_setsession` | 1 | `check_session` |
| `$13` | `cmd_gettn` | 0 | `check_shell` |
| `$14` | `cmd_gettd` | 1 | `check_shell` |
| `$15` | `cmd_seekl` | 0 | `check_ready` |
| `$16` | `cmd_seekp` | 0 | `check_ready` |
| `$17` | `cmd_unused` | 7 | `check_reject` |
| `$18` | `cmd_unused` | 0 | `check_reject` |
| `$19` | `cmd_test` | 0 | `check_always_ok` |
| `$1A` | `cmd_getid` | 0 | `check_always_ok` |
| `$1B` | `cmd_reads` | 0 | `check_ready` |
| `$1C` | `cmd_reset` | 0 | `check_always_ok` |
| `$1D` | `cmd_getq` | 2 | `check_playing` |
| `$1E` | `cmd_readtoc` | 0 | `check_always_ok` |

`$17` and `$18` both land on `cmd_unused` behind `check_reject`, and
`host_command_exec` refuses those two numbers before the check even runs -
so they are rejected twice over. They are the two slots with no documented
function, which is the clearest single confirmation that this table is the
host command set and not something internal.

`$17`'s argument count is `$07`, the only nonsense entry in the table, and it
never matters because the number is rejected earlier.

## Preconditions

| check | requires |
|---|---|
| `check_always_ok` | nothing; returns with carry clear |
| `check_shell` | the lid shut and the disc ready |
| `check_ready` | a disc spinning: drive state `$02`, `$04`, `$14` or `$20` |
| `check_playing` | playback running |
| `check_playing_data` | playback running *and* sectors being decoded |
| `check_session` | a session set, for Setsession only |
| `check_reject` | always fails |

## Replies

Responses go out through decoder register `$17` a byte at a time, with a
type code in register `$16`: `cmd_complete` raises 3 for an acknowledge and
`send_error` raises 5 with an error byte.

`send_error` takes a bit **index**, not the byte the host sees. It looks the
index up in `tbl_error_code`, which is just `01 02 04 08 10 20 40 80`, so
the four errors the firmware raises come out as:

| index | host sees | meaning |
|---|---|---|
| 4 | `$10` | invalid parameter |
| 5 | `$20` | wrong number of parameters |
| 6 | `$40` | invalid command |
| 7 | `$80` | drive not ready |

Those are exactly the published host error codes, which is what identifies
both the table and the indices.

### Commands that answer twice

`tbl_cmd_operation` holds one byte per command, stored in `pending_op` when
the command is accepted. Non-zero marks a command whose work outlives its
acknowledge:

| cmd | name | code |
|---|---|---|
| `$07` | MotorOn | 1 |
| `$08` | Stop | 2 |
| `$09` | Pause | 1 |
| `$0A` | Init | 1 |
| `$12` | Setsession | 3 |
| `$15` | SeekL | 4 |
| `$16` | SeekP | 5 |
| `$1D` | GetQ | 7 |
| `$1E` | ReadTOC | 1 |

Those nine reply a second time through one of the three deferred pushers in
the main loop, which is why their handlers do not end in `cmd_complete`.
`send_error` clears `pending_op`, so a command that fails leaves no second
reply pending behind it.

## Drive state

`drive_state` drives most of the preconditions:

| value | meaning |
|---|---|
| `$01` | idle, motor off (set by `reset` and `lid_task`) |
| `$02` | spinning up |
| `$04` | running |
| `$0C` | running, after `error_recovery` or `toc_read` |
| `$14` | running, settled (set by `audio_attenuate`) |
| `$20` | a read or seek is in progress |

`$04`, `$0C` and `$14` are three stages of the same running condition -
Forward and Backward accept all three - but what separates them is not yet
pinned down beyond which routine sets each.

