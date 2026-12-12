# Firmware state

Ten bytes at `$40`-`$4C` carry essentially all of the firmware's state. They
are only ever touched with `bset`, `bclr`, `brset` and `brclr` - never loaded
as a byte - so each bit is an independent flag, and a single byte can be
shared by forty routines with no coordination beyond which bit each uses.

That is also what makes them recoverable. `tools/flagmap.py` lists, for every
bit of every flag byte, which routines set it, clear it and test it; a bit
whose setters and testers are all in one area belongs to that area, and the
names below come from reading those lists. The tool's raw output is the
evidence for everything here - run it to check any line.

```sh
python3 tools/flagmap.py build/sc430930.bin --symbols src/sc430930/symbols.txt
```

## The bits worth knowing

| bit | meaning | why |
|---|---|---|
| `drive_flags.7` | the TOC has been read | set by `subq_decode`; `first_track` and `last_track` return their `$01`/`$99` defaults unless it is set |
| `drive_flags.6` | disc not ready | set by `seq_abort`, tested by `check_shell`, `cmd_init`, `cmd_getid`, `cmd_getq` |
| `drive_flags.0` | sled homing | set by `sled_home`, tested by `task_servo_sens` |
| `drive_flags.4` | calibration busy | set and cleared by all four `cal_*` routines |
| `sector_flags.6` | a target has been set | set only by `cmd_setloc`, tested only by `cmd_play` and `cmd_reads` - exactly Setloc's documented role |
| `servo_flags.5` | lead-out reached | set by `toc_read`, tested by `cmd_forward`, `cmd_backward`, `subq_leadout` |
| `servo_flags.0` | GFS seen | set by `audio_gfs_check` after reading SENS with register `$A` selected |
| `seek_flags.2` | a read or seek is running | set by `cmd_play`, `cmd_reads`, `cmd_seekl`, `cmd_seekp` |
| `op_flags.0` | an operation has started | set by seven command handlers |
| `disc_present.0` | tested by nineteen routines, the most-shared single bit in the ROM |

## Bytes that are not flags

`tick_phase` is the scheduler's divider: `task_tick` increments it and gates
each later stage on a different bit, so the stages run at halving
frequencies. It is read six times, always as a bit test, and written by
nothing but that one increment.

The countdown bytes - `timer_5C` through `timer_022A` - each belong to one
routine that decrements it and acts when it reaches zero. They are named for
the byte rather than the purpose because the byte is the only thing that
distinguishes them; `symbols.txt` records the value each is loaded with,
which is the useful part.

`$88`-`$8D` is shared scratch with three readings depending on the caller:
servo commands use `$88`/`$89`, MSF arithmetic treats `$88`-`$8A` and
`$8B`-`$8D` as two min:sec:frame values, and `host_command_exec` borrows
`$8B` to count the host's parameter bytes.

## Full map

    $40  drive_flags
       bit 0  set=2 clear=1 test=2   set by: cmd_setsession, sled_home
                                     tested by: task_servo_sens, tracking_monitor
       bit 1  set=1 clear=1 test=1   set by: audio_mute
                                     tested by: dec_ctrl_update
       bit 3  set=2 clear=1 test=1   set by: dec_ctrl_set20, error_recovery
                                     tested by: seq_step16
       bit 4  set=8 clear=8 test=6   set by: cal_apply_a, cal_apply_b, cal_apply_c, cal_sled_apply
                                     tested by: autogain_run, cal_apply_a, cal_apply_b, cal_apply_c
       bit 6  set=1 clear=1 test=10  set by: seq_abort
                                     tested by: check_shell, cmd_getid, cmd_getq, cmd_init
       bit 7  set=1 clear=4 test=10  set by: subq_decode
                                     tested by: cmd_getid, cmd_gettd, cmd_gettn, first_track
    
    $41  servo_flags
       bit 0  set=1 clear=1 test=6   set by: audio_gfs_check
                                     tested by: audio_ctrl_c, audio_gfs_check, autogain_run, error_recovery
       bit 1  set=1 clear=1 test=1   set by: audio_gfs_check
                                     tested by: audio_gfs_check
       bit 2  set=1 clear=3 test=3   set by: audio_gfs_check
                                     tested by: audio_gfs_check, sector_read_header, seek_settle
       bit 3  set=1 clear=4 test=10  set by: spindle_mode
                                     tested by: audio_track_move, clv_mode_pick, lead_in_check, lid_task
       bit 4  set=1 clear=1 test=1   set by: spindle_mode
                                     tested by: clv_mode_pick
       bit 5  set=1 clear=1 test=4   set by: toc_read
                                     tested by: cmd_backward, cmd_forward, subq_leadout, subq_read
       bit 6  set=1 clear=2 test=1   set by: subq_decode
                                     tested by: jump_calc
    
    $42  seek_flags
       bit 0  set=1 clear=2 test=1   set by: track_seek_setup
                                     tested by: toc_read
       bit 1  set=1 clear=2 test=2   set by: set_track_range
                                     tested by: toc_read, track_seek_setup
       bit 2  set=9 clear=1 test=2   set by: cmd_play, cmd_reads, cmd_seekl, cmd_seekp
                                     tested by: error_recovery, toc_read
       bit 3  set=4 clear=5 test=6   set by: audio_attenuate, set_bound_flag, subq_read, toc_read
                                     tested by: error_recovery, jump_calc, msf_to_sectors, seek_execute
       bit 4  set=2 clear=1 test=5   set by: seek_execute, servo_on
                                     tested by: audio_track_move, autogain_step, seek_settle, seq_step_watch
       bit 5  set=1 clear=2 test=7   set by: seek_execute
                                     tested by: error_recovery, sector_read_header, seek_settle, servo_on
       bit 6  set=1 clear=1 test=7   set by: seek_execute
                                     tested by: audio_ctrl_c, drive_reset_state, error_recovery, seek_settle
       bit 7  set=2 clear=1 test=1   set by: seek_execute, seek_settle
                                     tested by: seek_settle
    
    $43  audio_flags
       bit 0  set=4 clear=5 test=4   set by: audio_ctrl_d, cmd_setsession, drive_start, spindle_mode
                                     tested by: audio_apply, audio_state_check, audio_stop, subq_decode
       bit 1  set=3 clear=12 test=10 set by: audio_apply, cmd_setsession, drive_start
                                     tested by: audio_apply, audio_ctrl_c, audio_state_check, cmd_play
       bit 2  set=1 clear=12 test=2  set by: subq_leadout
                                     tested by: audio_ctrl_d, subq_leadout
       bit 3  set=1 clear=1 test=1   set by: seek_execute
                                     tested by: seek_settle
       bit 4  set=1 clear=1 test=1   set by: seek_execute
                                     tested by: seek_execute
       bit 5  set=1 clear=1 test=1   set by: audio_track_move
                                     tested by: audio_track_move
       bit 6  set=1 clear=2 test=1   set by: audio_track_move
                                     tested by: audio_track_move
       bit 7  set=1 clear=2 test=1   set by: audio_track_move
                                     tested by: audio_track_move
    
    $44  auth_flags
       bit 1  set=2 clear=2 test=1   set by: auth_init, delay_a
                                     tested by: delay_a
       bit 2  set=1 clear=2 test=1   set by: auth_done
                                     tested by: timer_task_75
       bit 4  set=1 clear=2 test=1   set by: auth_init
                                     tested by: auth_done
       bit 5  set=2 clear=4 test=2   set by: auth_next_byte, auth_wait_start
                                     tested by: auth_next_byte, auth_wait_start
       bit 6  set=1 clear=3 test=2   set by: spindle_mode
                                     tested by: servo_on, toc_read
    
    $45  read_flags
       bit 0  set=2 clear=3 test=2   set by: error_recovery, sector_read_header
                                     tested by: sector_gate, task_decoder
       bit 1  set=1 clear=1 test=1   set by: subq_decode
                                     tested by: subq_decode
       bit 2  set=2 clear=3 test=4   set by: cmd_getq, cmd_readtoc
                                     tested by: speed_task, subq_read, timer_task_75, toc_read
       bit 3  set=1 clear=2 test=2   set by: cmd_readtoc
                                     tested by: lid_task, subq_read
       bit 4  set=1 clear=3 test=1   set by: cmd_getq
                                     tested by: subq_read
       bit 5  set=4 clear=1 test=1   set by: audio_ctrl_a, audio_ctrl_b, seek_settle, servo_on
                                     tested by: audio_track_move
       bit 6  set=1 clear=1 test=2   set by: sector_seek_cmp2
                                     tested by: sector_read_header, seek_progress
       bit 7  set=1 clear=1 test=1   set by: sector_seek_cmp2
                                     tested by: seek_progress
    
    $46  sector_flags
       bit 0  set=1 clear=1 test=1   set by: seek_execute
                                     tested by: cmd_play
       bit 1  set=1 clear=2 test=2   set by: sled_step_back
                                     tested by: autogain_run, timer_task_010E
       bit 2  set=1 clear=1 test=5   set by: subq_decode
                                     tested by: level_calc, sector_header_save, sector_mode_check, sector_read_header
       bit 3  set=1 clear=1 test=3   set by: sector_read_header
                                     tested by: level_calc, sector_gate, task_decoder
       bit 4  set=1 clear=1 test=1   set by: sled_step
                                     tested by: entry_offset
       bit 6  set=1 clear=8 test=2   set by: cmd_setloc
                                     tested by: cmd_play, cmd_reads
    
    $47  req_flags
       bit 0  set=1 clear=3 test=3   set by: sector_read_header
                                     tested by: check_playing_data, check_ready, task_decoder
       bit 1  set=1 clear=2 test=3   set by: task_decoder
                                     tested by: check_playing_data, check_ready, task_decoder
       bit 2  set=1 clear=2 test=1   set by: cmd_reads
                                     tested by: sector_read_header
       bit 3  set=1 clear=2 test=2   set by: sector_read_header
                                     tested by: dec_wait_ready, task_decoder
       bit 4  set=1 clear=1 test=1   set by: send_error_seek
                                     tested by: resp_push_status_err
       bit 5  set=1 clear=1 test=2   set by: req_resp_status
                                     tested by: cmd_play, resp_push_status
       bit 6  set=8 clear=1 test=2   set by: cmd_getid, cmd_init, cmd_pause, cmd_readtoc
                                     tested by: lid_task, resp_push_status_x
       bit 7  set=2 clear=2 test=1   set by: cmd_getid, timer_task_75
                                     tested by: resp_push_status_x
    
    $48  sled_flags
       bit 0  set=1 clear=1 test=1   set by: reset
                                     tested by: task_decoder
       bit 1  clear=1 test=1         set by: -
                                     tested by: dec_restart
       bit 2  set=1 clear=2 test=1   set by: cmd_readtoc
                                     tested by: seq_step5_done
       bit 3  set=3 clear=1          set by: sled_clamp_high, sled_step, sled_step_fwd
                                     tested by: -
       bit 4  set=3 clear=1 test=1   set by: sled_clamp_high, sled_step, sled_step_back
                                     tested by: autogain_run
       bit 5  set=2 clear=5 test=7   set by: autogain_run, sled_step_back
                                     tested by: cal_sled_apply, entry_scale, sled_limit_check, sled_limit_fwd
       bit 6  set=5 clear=3 test=2   set by: autogain_run, servo_tbl_reset_b, sled_clamp_high, sled_step
                                     tested by: sled_clamp_high, sled_step
       bit 7  set=1 clear=2 test=1   set by: disc_spinup
                                     tested by: task_servo_sens
    
    $49  op_flags
       bit 0  set=7 clear=2 test=2   set by: cmd_init, cmd_motoron, cmd_pause, cmd_play
                                     tested by: sector_read_header, toc_read
       bit 1  set=1 clear=6 test=2   set by: subq_read
                                     tested by: speed_task, subq_read
       bit 2  set=2 clear=4 test=4   set by: speed_task, timer_task_5C
                                     tested by: sector_read_header, sled_home, subq_read, timer_task_75
       bit 3  set=1 clear=3 test=1   set by: sled_pos_preset
                                     tested by: peak_level_task
       bit 4  set=3 clear=5 test=1   set by: autogain_run, sled_step_back, sled_step_fwd
                                     tested by: autogain_run
       bit 5  set=4 clear=1 test=3   set by: servo_cfg_a, servo_cfg_b, servo_tbl_reset_b, timer_task_010F
                                     tested by: autogain_run, peak_level_task, timer_task_010F
       bit 6  set=1 clear=2 test=2   set by: avrg_read
                                     tested by: servo_on, subq_read
       bit 7  set=1 clear=2 test=2   set by: autogain_run
                                     tested by: autogain_run, focus_ok_check
    
    $4A  gain_flags
       bit 0  set=2 clear=1 test=1   set by: autogain_step, autogain_step2
                                     tested by: autogain_step
       bit 1  set=2 clear=1 test=2   set by: autogain_step, autogain_step2
                                     tested by: autogain_step, autogain_step2
       bit 2  set=1 clear=1 test=2   set by: cdda_setup
                                     tested by: disc_spinup, seq_step9_done
       bit 3  set=1 clear=1 test=3   set by: avrg_read
                                     tested by: autogain_setup_a, autogain_setup_b, disc_spinup
       bit 4  set=1 clear=3 test=1   set by: autogain_step
                                     tested by: autogain_step
       bit 5  set=2 clear=2 test=1   set by: autogain_step, autogain_step2
                                     tested by: autogain_step
       bit 6  set=1 clear=2 test=3   set by: autogain_run
                                     tested by: autogain_run, focus_ok_check, servo_cfg_a
       bit 7  set=1 clear=2 test=1   set by: disc_spinup
                                     tested by: servo_cfg_a
    
    $4B  tick_flag
       bit 0  set=1 test=1           set by: autogain_four
                                     tested by: autogain_four
       bit 1  set=1 test=1           set by: autogain_four
                                     tested by: autogain_four
       bit 2  set=1 test=1           set by: autogain_four
                                     tested by: autogain_four
       bit 3  set=1 test=1           set by: autogain_four
                                     tested by: autogain_four
       bit 4  set=1 test=1           set by: autogain_four
                                     tested by: autogain_four
       bit 5  set=1 test=1           set by: seq_step1_run
                                     tested by: autogain_four
       bit 6  set=1 clear=1 test=1   set by: seq_step1_done
                                     tested by: spindle_kick_stop
       bit 7  set=1 clear=2 test=2   set by: delay_a
                                     tested by: task_tick, wait_ticks
    
    $4C  subq_flags
       bit 3  set=1 clear=4 test=2   set by: subq_read
                                     tested by: subq_read, timer_task_5C
       bit 4  set=1 clear=4 test=1   set by: subq_read
                                     tested by: subq_read
       bit 5  set=1 clear=3 test=4   set by: subq_decode
                                     tested by: audio_gfs_check, sector_gate, subq_read, task_decoder
       bit 6  set=2 clear=2 test=1   set by: subq_decode, subq_leadout
                                     tested by: sector_read_header
       bit 7  set=1 clear=1 test=2   set by: subq_decode
                                     tested by: sector_read_header, toc_read
    
