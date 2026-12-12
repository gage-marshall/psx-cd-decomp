                org     $1000


;==========================================================================
;  Reset
;  -----
;  Normal-mode reset comes straight here from $FFFE; the boot monitor at
;  $FE00 is only reached through bootstrap mode and is not involved.
;
;  Brings up the on-chip peripherals, clears RAM, then sets the CXD2545 to a
;  known state - MODE $89 (CD-ROM), audio control $A0 (no mute, no
;  attenuation) and function spec $9B (single speed, DCLV and DPLL on) -
;  before falling into the main loop.
;==========================================================================
reset:
                sei
                lda     #$02
                sta     SYSCTL

reset_loop1:
                brclr   7,SYSCTL,reset_loop1
                rsp
                jsr     init_timers            ; on-chip timers and the periodic tick
                jsr     init_ports             ; port data registers
                jsr     init_port_dirs         ; port directions, interrupt mask, SPI
                lda     #$2E
                sta     $20
                jsr     clear_ram              ; $0040-$00BF, $0100-$023F; the stack at $00C0-$00FF is left alone
                lda     #$71
                sta     SPCR
                cli
                ldx     #$64
                jsr     wait_ticks
                sei
                ldx     #$0A
                stx     PORTE
                lda     #$71
                jsr     dec_write              ; PORTA is driven, so turn it around first
                lda     #$0C
                sta     INTMASK
                bset    3,INTSTAT
                bset    2,INTSTAT
                cli
                jsr     dec_init
                bset    0,sled_flags
                jsr     dec_ctrl_set20
                jsr     autoseq_wait
                jsr     clv_stop
                jsr     servo_cfg_b
                jsr     servo_init_coeffs
                lda     #$89
                ldx     #$80
                stx     servo_arg0
                clrx                           ; MODE $89: CD-ROM mode, WSEL set
                stx     servo_arg1
                jsr     servo_send24
                lda     #$A0
                ldx     #$40
                stx     servo_arg0
                jsr     servo_send16
                lda     #$9B
                ldx     #$10
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jsr     servo_send24
                jsr     clv_config
                lda     #$01
                sta     drive_state
                bset    4,status
                lda     #$20
                sta     drive_mode
                jsr     status_clear_active
                lda     #$01
                sta     subq_phase2
                sta     subq_phase
                jsr     sled_volt_9
                jsr     servo_misc_init

reset_loop2:
                jsr     task_servo_sens
                jsr     subq_read
                jsr     task_tick
                jsr     task_decoder
                jsr     resp_push_status_x
                jsr     resp_push_status_err
                jsr     resp_push_status
                bra     reset_loop2

;==========================================================================
;  Build date
;  ----------
;  Three BCD bytes, yy mm dd, reported by Test $20.
;  See the test_sub0 block for the table across all fifteen images.
;==========================================================================
fw_year:
                db      $99

fw_month:
                db      $02

fw_day:
                db      $01

;==========================================================================
;  Build version
;  -------------
;  One byte, $C2 here.  A $Dx high nibble marks a development unit.
;  See the test_sub0 block.
;==========================================================================
fw_version:
                db      $C3

;==========================================================================
;  Reset-time initialisation
;  -------------------------
;  Three routines called in order from reset: init_timers sets up the periodic
;  tick, init_port_dirs writes the data-direction registers through the SYSCTL
;  bank, and init_ports sets the initial port levels.
;
;  They are separate because the order matters - directions before levels,
;  and both before the tick is allowed to fire.
;==========================================================================
init_timers:
                lda     #$82
                sta     $10
                lda     #$08
                sta     $11
                clra
                sta     TCR
                lda     #$40
                sta     TICKCTL
                lda     #$42
                lda     #$41
                sta     TICKHI
                lda     #$01
                sta     TICKLO
                rts

;==========================================================================
;  Port directions
;  ---------------
;  Writes the data-direction registers through the SYSCTL bank.  Called from
;  reset between init_timers and init_ports; see the init_timers block for why
;  the order matters.
;==========================================================================
init_port_dirs:
                bset    0,SYSCTL
                lda     #$3C
                sta     PORTC
                lda     #$0F
                sta     INTMASK
                lda     #$40
                sta     INTSTAT
                lda     #$00
                sta     SPCR
                lda     #$00
                sta     SPSR
                lda     #$00
                sta     $0E
                lda     #$FF
                sta     PORTD
                sta     PORTE
                bclr    0,SYSCTL
                rts

;==========================================================================
;  Set the initial port levels
;  ---------------------------
;  Writes the idle level to each port, after init_port_dirs has established
;  which way each pin faces.
;
;  The order matters: driving a pin before its direction is set would put the
;  wrong level on it for however long the two writes are apart, and on the
;  servo's latch lines that would be a spurious command.
;==========================================================================
init_ports:
                clra
                sta     PORTA
                sta     PORTB
                lda     #$C5
                sta     PORTC
                lda     #$FF
                sta     PORTD
                clra
                sta     PORTE
                rts

;==========================================================================
;  Clear RAM
;  ---------
;  Zeroes $0040-$00BF, $0100-$01FF and $0200-$023F, and deliberately skips
;  $00C0-$00FF: that is the hardware stack, and the routine is running on it.
;==========================================================================
clear_ram:
                clra
                ldx     #$80

clear_ram_loop1:
                decx
                bmi     clear_ram_step1
                sta     drive_flags,x
                bra     clear_ram_loop1

clear_ram_step1:
                ldx     #$FF
                sta     toc_table,x

clear_ram_loop2:
                decx
                beq     clear_ram_step2
                sta     toc_table,x
                bra     clear_ram_loop2

clear_ram_step2:
                sta     toc_table
                ldx     #$3F
                sta     resp_buf,x

clear_ram_loop3:
                decx
                bmi     clear_ram_ret
                sta     resp_buf,x
                bra     clear_ram_loop3

clear_ram_ret:
                rts

;==========================================================================
;  Dead:  an earlier clear_ram
;  ---------------------------
;  Byte for byte the same job as the live clear_ram at $10F2 - clra, then
;  three loops filling $40-$BF, $0100-$01FF and the start of page 2 - except
;  that this one stops page 2 at $022F and the live one carries on to $023F.
;
;  Sixteen bytes more RAM to clear is exactly what the newer sector and
;  subheader fields at $0230-$023F need, so the live version looks like this
;  one with its last loop bound raised.  Unreachable: see tools/audit.py.
;==========================================================================
dead_clear_ram:
                clra
                ldx     #$80

dead_clear_ram_loop1:
                decx
                bmi     dead_clear_ram_step1
                sta     drive_flags,x
                bra     dead_clear_ram_loop1

dead_clear_ram_step1:
                ldx     #$FF
                sta     toc_table,x

dead_clear_ram_loop2:
                decx
                beq     dead_clear_ram_step2
                sta     toc_table,x
                bra     dead_clear_ram_loop2

dead_clear_ram_step2:
                sta     toc_table
                ldx     #$2F
                sta     resp_buf,x

dead_clear_ram_loop3:
                decx
                bmi     dead_clear_ram_ret
                sta     resp_buf,x
                bra     dead_clear_ram_loop3

dead_clear_ram_ret:
                rts

;==========================================================================
;  Sled move voltage $9
;  --------------------
;  Stages $49 and $AA and branches into send_sled_volt for the $37 register
;  byte, so the three bytes sent are $AA, $49, $37.
;
;  The fastest of the four presets, and the one sled_home uses for the crawl
;  to the inner limit - the sled is being moved deliberately rather than
;  tracked, so there is no reason to go slowly.
;==========================================================================
sled_volt_9:
                ldx     #$49
                stx     servo_arg0
                ldx     #$AA
                stx     servo_arg1
                bra     send_sled_volt

;==========================================================================
;  Sled move voltage $7
;  --------------------
;  Stages $47 and $AA and branches into send_sled_volt, which supplies the
;  $37 register byte.  The three bytes sent are $AA, $47, $37.
;
;  One of four presets that differ only in that nibble; sled_volt_0 spells the
;  command out in full and the other three share this tail.
;==========================================================================
sled_volt_7:
                ldx     #$47
                stx     servo_arg0
                ldx     #$AA
                stx     servo_arg1
                bra     send_sled_volt

;==========================================================================
;  Sled move voltage $6
;  --------------------
;  Stages $46 and $AA and falls through into sled_volt_7's branch, so it does
;  not even need its own transfer.  The slowest of the three moving speeds.
;==========================================================================
sled_volt_6:
                ldx     #$46
                stx     servo_arg0
                ldx     #$AA
                stx     servo_arg1

;==========================================================================
;  Send the sled command's tail
;  ----------------------------
;  Loads $37 and sends the three bytes the caller has already staged in
;  servo_arg0 and servo_arg1.  Shared by three of the four voltage presets.
;==========================================================================
send_sled_volt:
                lda     #$37
                jmp     servo_send24

;==========================================================================
;  Load the servo coefficients
;  ---------------------------
;  A straight run of multi-byte commands that writes the filter coefficients
;  the CXD2545 needs before it will track: registers $3B, $34 and $11 among
;  others, each a 24-bit command with its two data bytes staged in
;  servo_arg0 and servo_arg1.
;
;  The values are constants in the ROM with no computation anywhere near
;  them, so they are tuning for this mechanism rather than anything derived.
;  servo_variant_cfg chooses between sets of them from the PORTB straps.
;==========================================================================
servo_init_coeffs:
                lda     #$3B
                ldx     #$72
                stx     servo_arg0
                ldx     #$50
                stx     servo_arg1
                jsr     servo_send24
                clrx
                stx     servo_arg0
                ldx     #$E6
                stx     servo_arg1
                jsr     send_reg34
                ldx     #$11
                stx     servo_arg0
                ldx     #$4A
                stx     servo_arg1
                jsr     send_reg34
                ldx     #$1D
                stx     servo_arg0
                ldx     #$6F
                stx     servo_arg1
                jsr     send_reg34
                ldx     #$1F
                stx     servo_arg0
                ldx     #$64
                stx     servo_arg1
                jsr     send_reg34
                ldx     #$22
                stx     servo_arg0
                ldx     #$20
                stx     servo_arg1
                jsr     send_reg34
                ldx     #$2D
                stx     servo_arg0
                ldx     #$28
                stx     servo_arg1
                jsr     send_reg34
                ldx     #$3E
                stx     servo_arg0
                ldx     #$70
                stx     servo_arg1

;==========================================================================
;  Send a register $34 command
;  ---------------------------
;  Stages the two data bytes and sends the 24-bit command.  One of the
;  coefficient writers servo_init_coeffs uses.
;==========================================================================
send_reg34:
                lda     #$34
                jmp     servo_send24

;==========================================================================
;  Servo moves that wait on SENS
;  -----------------------------
;  The first call of the main loop.  Everything here is a servo operation
;  that cannot finish in one pass because it has to wait for a status bit:
;  the sled crawl to the limit switch, the auto-sequencer going idle, focus
;  catching.
;
;  It is a chain of flag tests rather than a state machine - each request
;  flag belongs to one operation, and whichever is set gets one step of
;  attention per turn of the loop.
;==========================================================================
task_servo_sens:
                brset   0,drive_flags,sled_home
                brset   7,sled_flags,task_servo_sens_tail
                rts

;==========================================================================
;  Crawl the sled to the inner limit
;  ---------------------------------
;  Sends $11 to put tracking gain back to normal, sets the sled move voltage
;  and the kick level, then reads the limit switch and either keeps the sled
;  crawling inward with $23 or stops it with $20.
;
;  The switch is PORTB bit 2, not SENS on bit 7 - this is a mechanical input,
;  and the $32 sent just before it is setting the kick level for the move,
;  not selecting a SENS source.  The two halves of this routine are the same
;  logic driven by two different request flags.
;==========================================================================
sled_home:
                lda     #$11
                jsr     servo_send
                jsr     sled_volt_9
                lda     #$32
                jsr     servo_send
                brset   2,PORTB,sled_home_step2
                bclr    0,drive_flags
                lda     #$20
                jsr     servo_send
                brset   0,drive_state,sled_home_ret1
                brclr   1,drive_state,sled_home_step1
                brset   7,drive_flags,sled_home_ret1
                brset   2,op_flags,sled_home_ret1
                brset   6,drive_flags,sled_home_ret1

sled_home_step1:
                jmp     tracking_monitor

sled_home_ret1:
                rts

sled_home_step2:
                bset    0,drive_flags
                lda     #$23
                jmp     servo_send

task_servo_sens_tail:
                lda     seq_step
                cmp     #$09
                bne     sled_home_ret2
                lda     #$32
                jsr     servo_send
                lda     #$5F
                sta     seq_timer
                brset   2,PORTB,sled_home_step3
                bclr    7,sled_flags
                lda     #$20
                jsr     servo_send

sled_home_ret2:
                rts

sled_home_step3:
                lda     #$23
                jmp     servo_send

;==========================================================================
;  Is the disc up to speed?
;  ------------------------
;  Addresses register $A with servo_shift to put GFS - frame sync found - on
;  SENS, and reads PORTB bit 7 into servo_flags bit 0.
;
;  The interesting part is the confirmation.  Bit 1 holds the previous
;  sample, and status bit 1 is only set when two consecutive reads both say
;  GFS is good.  So the host's "motor on" bit does not mean the motor was
;  commanded on - it means frame sync has been stable for two checks, which
;  is the real test of whether the disc is turning at the right speed.
;
;  Once set, bit 2 latches the condition so the test is not repeated.
;==========================================================================
audio_gfs_check:
                lda     seq_step
                beq     audio_gfs_check_ret
                lda     #$A0
                jsr     servo_shift
                bset    0,servo_flags
                brset   7,PORTB,audio_gfs_check_step1
                bclr    0,servo_flags

audio_gfs_check_step1:
                brset   5,subq_flags,audio_gfs_check_ret
                brset   2,servo_flags,audio_gfs_check_ret
                brclr   1,servo_flags,audio_gfs_check_step2
                brclr   0,servo_flags,audio_gfs_check_step2
                bset    2,servo_flags
                bset    1,status

audio_gfs_check_step2:
                bset    1,servo_flags
                brset   0,servo_flags,audio_gfs_check_ret
                bclr    1,servo_flags

audio_gfs_check_ret:
                rts

;==========================================================================
;  Are we in the lead-in?
;  ----------------------
;  Tests whether the current position is before the first track, which is
;  where the TOC lives.  toc_read uses it to decide whether a Sub Q frame
;  should be treated as a TOC entry or as a position.
;==========================================================================
lead_in_check:
                brset   3,servo_flags,lead_in_check_ret
                lda     subq_tno
                bne     lead_in_check_ret
                lda     recovery_code
                bne     lead_in_check_ret
                lda     drive_state
                cmp     #$14
                beq     lead_in_check_step
                brclr   2,drive_state,lead_in_check_ret
                rts

lead_in_check_step:
                brset   0,disc_present,lead_in_check_ret
                jsr     req_resp_status
                jsr     first_track
                clrx
                jmp     set_track_range

lead_in_check_ret:
                rts

;==========================================================================
;  Keep the track position
;  -----------------------
;  Updates the current track and index from the decoded Sub Q, and keeps the
;  in-track time that GetlocP reports.
;==========================================================================
track_pos_update:
                brclr   2,drive_state,track_pos_update_ret
                brset   3,drive_state,track_pos_update_ret
                lda     recovery_code
                bne     track_pos_update_ret
                jsr     target_plus2
                brclr   6,subq_ctladr,track_pos_update_ret
                lda     last_min
                sta     track_min
                lda     last_sec
                sta     track_sec
                lda     last_frame
                sta     track_frame

track_pos_update_ret:
                rts

;==========================================================================
;  Two frames ahead
;  ----------------
;  Adds two frames to the Setloc target to get the sector actually read.  CD
;  reads are pipelined, so by the time a sector is decoded the head is already
;  past it; asking for the position two frames on is what makes the data
;  arrive where the host asked for it.
;==========================================================================
target_plus2:
                lda     pos_min
                sta     servo_arg0
                lda     pos_sec
                sta     servo_arg1
                lda     pos_frame
                sta     servo_tmp
                clra
                sta     arg_b0
                sta     arg_b1
                lda     #$02
                sta     arg_b2
                clc
                jsr     msf_add
                lda     msf_res_min
                sta     read_min
                lda     msf_res_sec
                sta     read_sec
                lda     msf_res_frame
                sta     read_frame
                rts

subq_read_tail1:
                lda     recovery_code
                bne     target_plus2_step1
                brset   3,servo_flags,target_plus2_step1
                lda     drive_state
                cmp     #$04
                bne     target_plus2_step1
                brset   4,seek_flags,target_plus2_step1
                lda     seq_step
                cmp     #$0A
                beq     target_plus2_step2
                cmp     #$0C
                beq     target_plus2_step2

target_plus2_step1:
                jmp     target_plus2_step4

target_plus2_step2:
                lda     subq_amin
                sta     servo_arg0
                lda     subq_asec
                sta     servo_arg1
                lda     subq_aframe
                sta     servo_tmp
                lda     pos_min
                sta     arg_b0
                lda     pos_sec
                sta     arg_b1
                lda     pos_frame
                sta     arg_b2
                jsr     msf_cmp
                bcs     target_plus2_step3
                clc
                jsr     msf_sub
                lda     msf_res_min
                bne     target_plus2_step3
                lda     msf_res_sec
                bne     target_plus2_step3
                lda     msf_res_frame
                cmp     #$30
                bcs     target_plus2_step4

target_plus2_step3:
                lda     #$01
                sta     recovery_code
                bset    2,seek_flags
                lda     #$20
                sta     drive_state
                lda     #$7D
                sta     timer_70
                clra
                sta     servo_arg0
                sta     servo_arg1
                lda     #$30
                sta     servo_tmp
                lda     pos_min
                sta     arg_b0
                lda     pos_sec
                sta     arg_b1
                lda     pos_frame
                sta     arg_b2
                clc
                jsr     msf_add
                lda     msf_res_min
                sta     read_min
                lda     msf_res_sec
                sta     read_sec
                lda     msf_res_frame
                sta     read_frame
                clra
                sta     servo_arg0
                sta     servo_arg1
                lda     #$30
                sta     servo_tmp
                lda     last_min
                sta     arg_b0
                lda     last_sec
                sta     arg_b1
                lda     last_frame
                sta     arg_b2
                clc
                jsr     msf_add
                lda     msf_res_min
                sta     track_min
                lda     msf_res_sec
                sta     track_sec
                lda     msf_res_frame
                sta     track_frame
                jsr     dec_ctrl_set20

target_plus2_step4:
                lda     pos_tno
                cmp     subq_tno
                beq     target_plus2_step5
                jsr     subq_leadout
                jsr     subq_save
                bra     target_plus2_ret

target_plus2_step5:
                lda     pos_tno
                cmp     subq_tno
                bne     target_plus2_step6
                lda     pos_index
                cmp     subq_index
                bne     target_plus2_step6
                lda     pos_tmin
                cmp     subq_min
                bne     target_plus2_step6
                lda     pos_tsec
                cmp     subq_sec
                bne     target_plus2_step6
                lda     pos_tframe
                cmp     subq_frame
                bne     target_plus2_step6
                rts

target_plus2_step6:
                jsr     subq_save

target_plus2_ret:
                rts

;==========================================================================
;  Keep the last good position
;  ---------------------------
;  Copies nine bytes of decoded Sub Q into the pos_* block.  Counting down
;  with decx and stopping on bne means index 0 is never copied, so
;  subq_ctladr itself stays behind - only the position fields are kept.
;==========================================================================
subq_save:
                ldx     #$09

subq_save_loop:
                lda     subq_ctladr,x
                sta     pos_ctladr,x
                decx
                bne     subq_save_loop
                rts

;==========================================================================
;  Watch for the lead-out
;  ----------------------
;  Track number $AA is the lead-out.  When it appears, subq_phase2 is counted
;  up towards subq_phase and the session is only considered finished when
;  they agree, which is how a multi-session disc's sessions are told apart.
;
;  Everything after that is deciding what to do about reaching the end:
;  answer the host through req_resp_status, stop the audio, or move to state
;  $0C, depending on drive_mode bit 1 and where the drive is.
;==========================================================================
subq_leadout:
                bcc     subq_leadout_step9
                lda     subq_tno
                cmp     #$AA
                bne     subq_leadout_step6
                lda     subq_phase2
                cmp     subq_phase
                beq     subq_leadout_step1
                lda     subq_phase2
                inca
                sta     subq_phase2
                cmp     subq_phase
                bne     subq_leadout_ret
                bset    6,subq_flags

subq_leadout_ret:
                rts

subq_leadout_step1:
                brclr   6,subq_ctladr,subq_leadout_step2
                brset   0,disc_present,subq_leadout_step3

subq_leadout_step2:
                brset   4,drive_state,subq_leadout_step4
                brclr   2,drive_state,subq_leadout_loop2
                brclr   3,drive_state,subq_leadout_step4
                jsr     drive_state_0C

subq_leadout_step3:
                lda     #$AA
                sta     pos_tno
                rts

subq_leadout_step4:
                jsr     req_resp_status
                brclr   1,drive_mode,subq_leadout_step5
                brset   3,drive_state,subq_leadout_loop2
                jsr     audio_apply
                rts

subq_leadout_step5:
                jsr     audio_stop
                rts

subq_leadout_step6:
                brset   5,drive_state,subq_leadout_loop2
                brclr   1,drive_mode,subq_leadout_step7
                brset   3,drive_state,subq_leadout_loop2
                brclr   2,audio_flags,subq_leadout_step8
                lda     misc_79
                cmp     subq_tno
                bne     subq_leadout_loop2
                bclr    2,audio_flags

subq_leadout_loop1:
                jsr     dec_ctrl_update
                rts

subq_leadout_step7:
                brset   1,audio_flags,subq_leadout_loop2
                bra     subq_leadout_loop1

subq_leadout_step8:
                lda     pos_tno
                beq     subq_leadout_loop2
                brset   5,servo_flags,subq_leadout_loop2
                bset    2,audio_flags
                lda     subq_tno
                sta     misc_79
                jsr     audio_apply
                jsr     req_resp_status

subq_leadout_loop2:
                rts

subq_leadout_step9:
                brset   5,drive_state,subq_leadout_loop2
                brclr   1,drive_mode,subq_leadout_loop2
                brset   3,drive_state,subq_leadout_loop2
                brclr   2,audio_flags,subq_leadout_step10
                lda     misc_79
                cmp     subq_tno
                bne     subq_leadout_loop2
                bclr    2,audio_flags
                rts

subq_leadout_step10:
                bset    2,audio_flags
                lda     pos_tno
                sta     misc_79
                jsr     audio_apply
                jsr     req_resp_status
                rts

;==========================================================================
;  Read one Sub Q frame
;  --------------------
;  The CXD2545 presents 80 bits of Sub Q followed by its 16-bit PCM peak and
;  level reading on SQSO, which is 96 bits - the twelve bytes read here.
;
;  Entered only when INTSTAT bit 7 says a new frame is ready, and the same
;  bit is re-tested at the end: if a frame boundary passed while the twelve
;  bytes were being clocked in, the data is a mix of two frames and the read
;  is abandoned.
;==========================================================================
subq_read:
                brclr   7,INTSTAT,subq_read_loop2
                bset    3,INTSTAT
                lda     seq_step
                cmp     #$10
                bcc     subq_read_loop2
                brset   5,seek_flags,subq_read_loop2
                bclr    0,level_tmp
                brclr   0,PORTC,subq_read_step1
                bset    0,level_tmp

subq_read_step1:
                lda     subq_ctladr
                sta     servo_arg1
                clrx

subq_read_loop1:
                jsr     spi_read_byte
                sta     resp_buf,x
                incx
                cpx     #$0C
                bne     subq_read_loop1
                brclr   7,INTSTAT,subq_read_step2
                bset    3,INTSTAT

subq_read_loop2:
                rts

subq_read_step2:
                jsr     auth_sce_tick
                brclr   0,level_tmp,subq_read_loop2
                lda     servo_arg1
                sta     servo_arg0
                ldx     #$0B
                stx     arg_index

subq_read_loop3:
                lda     resp_buf,x
                sta     subq_ctladr,x
                decx
                bpl     subq_read_loop3
                lda     servo_arg1
                sta     servo_arg0
                lda     subq_ctladr
                and     #$0B
                cmp     #$01
                bne     subq_read_loop2
                lda     subq_ctladr
                cmp     servo_arg0
                bne     subq_read_step3
                lda     subq_ctladr
                sta     pos_ctladr

subq_read_step3:
                lda     subq_tno
                cmp     #$AB
                bcc     subq_read_loop2
                lda     subq_index
                cmp     #$D1
                bcc     subq_read_loop2
                cmp     #$C0
                beq     subq_read_step4
                and     #$F0
                cmp     #$B0
                beq     subq_read_step4
                lda     subq_zero
                bne     subq_read_loop2
                ldx     #$06
                stx     arg_index

subq_read_loop4:
                ldx     arg_index
                lda     subq_min,x
                and     #$0F
                cmp     #$0A
                bcc     subq_read_loop2
                lda     subq_min,x
                and     #$F0
                cmp     #$A0
                bcc     subq_read_loop2
                jsr     bcd_valid
                dec     arg_index
                bpl     subq_read_loop4

subq_read_step4:
                brclr   2,drive_mode,subq_read_step8
                brset   1,audio_flags,subq_read_step8
                brset   5,servo_flags,subq_read_step8
                brset   4,drive_state,subq_read_step5
                lda     pos_frame
                and     #$F0
                sta     servo_arg0
                lda     subq_aframe
                and     #$F0
                cmp     servo_arg0
                beq     subq_read_step8
                brclr   7,status,subq_read_step8

subq_read_step5:
                ldx     #$11
                stx     PORTE
                jsr     dec_read
                sta     dec_reg11
                and     #$07
                bne     subq_read_step8
                lda     drive_state
                cmp     #$14
                bne     subq_read_step6
                jsr     pos_build_settled
                bra     subq_read_step7

subq_read_step6:
                jsr     pos_build

subq_read_step7:
                lda     subq_peak_hi
                sta     dec_out6
                lda     subq_peak_lo
                sta     dec_out7
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                clrx

subq_read_loop5:
                lda     dec_out0,x
                jsr     dec_write
                incx
                cpx     #$08
                bcs     subq_read_loop5
                jsr     host_int1

subq_read_step8:
                bclr    0,sector_flags
                lda     #$FA
                sta     timer_74
                brset   3,servo_flags,subq_read_step17
                brset   2,read_flags,subq_read_step9
                brset   7,drive_flags,subq_read_step17
                brset   2,op_flags,subq_read_step17
                brset   5,subq_flags,subq_read_step11

subq_read_step9:
                brset   6,op_flags,subq_read_step10
                rts

subq_read_step10:
                lda     subq_tno
                beq     subq_read_step15
                bclr    3,seek_flags
                lda     #$80
                jmp     seek_execute_loop3

subq_read_step11:
                lda     subq_tno
                brset   4,subq_flags,subq_read_step12
                cmp     #$00
                beq     subq_read_step13
                bset    4,subq_flags
                bclr    3,subq_flags
                lda     #$64
                sta     timer_subq
                rts

subq_read_step12:
                cmp     #$00
                beq     subq_read_step14
                brset   3,subq_flags,subq_read_step13
                cmp     #$AA
                bne     subq_read_step13
                bset    3,subq_flags
                lda     #$64
                sta     timer_subq

subq_read_step13:
                bset    3,seek_flags
                lda     #$80
                jmp     seek_execute_loop3

subq_read_step14:
                bclr    4,subq_flags
                bclr    5,subq_flags
                bclr    3,subq_flags
                rts

subq_read_step15:
                brset   1,op_flags,subq_read_step16
                brset   3,read_flags,subq_read_step19
                brset   4,read_flags,subq_read_step20
                bset    1,op_flags
                lda     #$9C
                sta     timer_speed

subq_read_step16:
                jsr     subq_decode
                jmp     subq_read_tail2

subq_read_step17:
                brclr   1,auth_flags,subq_read_step18
                rts

subq_read_step18:
                jsr     lead_in_check
                jsr     track_pos_update
                jsr     toc_read
                jmp     subq_read_tail1

subq_read_step19:
                brset   1,disc_flags,subq_read_ret
                clr     timer_70
                jmp     subq_read_tail4

subq_read_ret:
                rts

subq_read_step20:
                jmp     subq_read_tail3

;==========================================================================
;  Build the six-byte position report
;  ----------------------------------
;  status, track and index into dec_out0-2, then a three-byte MSF into
;  dec_out3-5, copied high-to-low with a decx/bpl loop.
;
;  Which MSF depends on a bit of the frame counter.  With the bit clear it
;  copies subq_amin - the absolute time from the start of the disc; with it set
;  it copies subq_min, the time within the current track, and then ORs $80 into
;  dec_out4.
;
;  subq_read picks between this routine and pos_build_settled on the drive
;  state: $14 (running, settled) uses the other one, every other state uses
;  this.  The two are otherwise identical - 21 instructions each, differing in
;  a single byte, the bit number in the brset.  This one tests bit 4 of the
;  frame count, pos_build_settled tests bit 0.
;
;  What the bit test is for I cannot establish from the code.  The frame
;  counter is BCD and runs 00-74, so bit 0 alternates every frame and bit 4
;  every ten, which would make the reported position switch between absolute
;  and track-relative on that cadence.  The $80 in dec_out4 marks which kind
;  the host is being given.  That is the mechanism; the reason for choosing it,
;  and for the two states wanting different periods, is not something the bytes
;  settle.
;==========================================================================
pos_build:
                lda     status
                sta     dec_out0
                lda     subq_tno
                sta     dec_out1
                lda     subq_index
                sta     dec_out2
                ldx     #$02
                brset   4,subq_aframe,pos_build_loop2

pos_build_loop1:
                lda     subq_amin,x
                sta     dec_out3,x
                decx
                bpl     pos_build_loop1
                bra     pos_build_ret

pos_build_loop2:
                lda     subq_min,x
                sta     dec_out3,x
                decx
                bpl     pos_build_loop2
                lda     dec_out4
                ora     #$80
                sta     dec_out4

pos_build_ret:
                rts

;==========================================================================
;  The same, for the settled state
;  -------------------------------
;  Identical to pos_build above except that it tests bit 0 of the frame count
;  where that one tests bit 4.  Used when drive_state is $14.
;==========================================================================
pos_build_settled:
                lda     status
                sta     dec_out0
                lda     subq_tno
                sta     dec_out1
                lda     subq_index
                sta     dec_out2
                ldx     #$02
                brset   0,subq_aframe,pos_build_settled_loop2

pos_build_settled_loop1:
                lda     subq_amin,x
                sta     dec_out3,x
                decx
                bpl     pos_build_settled_loop1
                bra     pos_build_settled_ret

pos_build_settled_loop2:
                lda     subq_min,x
                sta     dec_out3,x
                decx
                bpl     pos_build_settled_loop2
                lda     dec_out4
                ora     #$80
                sta     dec_out4

pos_build_settled_ret:
                rts

;==========================================================================
;  Decode a lead-in Q frame
;  ------------------------
;  In the lead-in, the Q channel carries the table of contents one entry at a
;  time, and this routine reads it exactly the way the CD standard describes.
;
;  The low nibble of subq_ctladr is ADR, and only two values matter.  ADR 1
;  means the frame describes a TOC entry, and subq_index is then the POINT
;  field: below $A0 it is an ordinary track, and $A0, $A1 and $A2 are the
;  three special entries - first track, last track, and the lead-out's start
;  time, which is what lands in leadout_min, leadout_sec and leadout_frame.
;
;  ADR 5 is the multi-session group, where POINT $B0, $B1 and $C0 describe
;  further sessions; $C0 stores one byte into id_byte1.
;
;  Recognising this is what makes the TOC path readable: the firmware is not
;  inventing a format, it is reading the one on the disc, and the magic
;  numbers are all from the standard.
;==========================================================================
subq_decode:
                brclr   6,subq_ctladr,subq_decode_step1

subq_decode_step1:
                lda     subq_ctladr
                and     #$0F
                cmp     #$01
                beq     subq_decode_step2
                cmp     #$05
                beq     subq_decode_step3
                rts

subq_decode_step2:
                lda     subq_index
                cmp     #$A0
                bcs     subq_decode_step6
                beq     subq_decode_step9
                cmp     #$A1
                beq     subq_decode_step11
                lda     subq_amin
                sta     leadout_min
                lda     subq_asec
                sta     leadout_sec
                lda     subq_aframe
                sta     leadout_frame
                rts

subq_decode_step3:
                lda     subq_index
                cmp     #$B0
                beq     subq_decode_step12
                cmp     #$C0
                beq     subq_decode_step4
                and     #$F0
                cmp     #$B0
                beq     subq_decode_step5
                rts

subq_decode_step4:
                lda     subq_sec
                sta     id_byte1

subq_decode_step5:
                bset    7,subq_flags
                rts

subq_decode_step6:
                brset   6,subq_ctladr,subq_decode_step7
                bset    4,disc_flags
                bra     subq_decode_step8

subq_decode_step7:
                bset    1,read_flags

subq_decode_step8:
                lda     subq_index
                jsr     toc_index
                lda     subq_amin
                sta     toc_table,x
                lda     subq_asec
                sta     toc_entry_hi,x
                rts

subq_decode_step9:
                bclr    2,sector_flags
                lda     subq_asec
                sta     id_byte0
                beq     subq_decode_step10
                bset    2,sector_flags

subq_decode_step10:
                lda     subq_amin
                sta     toc_first_track
                cmp     #$01
                beq     subq_decode_ret1
                jsr     toc_index
                decx
                clra

subq_decode_loop1:
                sta     toc_table,x
                decx
                bpl     subq_decode_loop1

subq_decode_ret1:
                rts

subq_decode_step11:
                lda     subq_amin
                sta     toc_last_track
                cmp     #$99
                beq     subq_decode_ret2
                jsr     bcd_inc
                jsr     toc_index
                clra

subq_decode_loop2:
                sta     toc_table,x
                incx
                cpx     #$C6
                bne     subq_decode_loop2

subq_decode_ret2:
                rts

subq_decode_step12:
                bset    7,subq_flags
                lda     subq_phase
                cmp     subq_phase2
                bne     subq_decode_step13
                bset    6,subq_flags
                rts

subq_decode_step13:
                lda     subq_phase2
                jsr     bcd_inc
                sta     subq_phase2
                jsr     toc_table_clear
                bset    5,subq_flags
                bclr    4,subq_flags
                bclr    3,subq_flags
                rts

subq_read_tail2:
                lda     subq_phase
                cmp     subq_phase2
                bne     subq_decode_ret3
                clrx
                lda     #$FF

subq_decode_loop3:
                cmp     toc_table,x
                beq     subq_decode_ret3
                incx
                cpx     #$CB
                bne     subq_decode_loop3
                lda     seq_step
                cmp     #$0A
                beq     subq_decode_step14
                cmp     #$0C
                bne     subq_decode_ret3

subq_decode_step14:
                brclr   1,read_flags,subq_decode_step15
                brset   0,disc_flags,subq_decode_step16
                lda     timer_75
                bne     subq_decode_ret3

subq_decode_step15:
                lda     #$01
                sta     timer_75

subq_decode_step16:
                lda     leadout_min
                jsr     bcd_to_bin
                bclr    6,servo_flags
                cmp     #$16
                bcc     subq_decode_step17
                bset    6,servo_flags

subq_decode_step17:
                bset    7,drive_flags
                bclr    1,op_flags
                bclr    2,op_flags
                clr     timer_speed
                lda     #$03
                jsr     op_complete
                brset   0,audio_flags,subq_decode_step18
                jsr     subq_phase_clear
                jsr     drive_reset_state
                rts

subq_decode_step18:
                brset   1,audio_flags,subq_decode_step19
                bclr    0,audio_flags
                jmp     audio_state_check

subq_decode_step19:
                bclr    1,audio_flags
                bclr    0,audio_flags
                lda     #$02
                sta     drive_state
                jmp     audio_apply

subq_decode_ret3:
                rts

;==========================================================================
;  Reset the session counters
;  --------------------------
;  subq_phase_reset puts the phase back to 1 and drops the TOC-valid flag;
;  subq_phase_clear also clears the four subq_flags bits that track progress
;  through the lead-in.  Setsession and ReadTOC both start here.
;==========================================================================
subq_phase_reset:
                bclr    7,subq_flags
                lda     #$01
                sta     subq_phase

;==========================================================================
;  Forget the lead-in progress
;  ---------------------------
;  Sets subq_phase2 back to 1 and clears subq_flags bits 3, 4, 5 and 6 - the
;  four bits that record how far through a session's lead-in the Sub Q reader
;  has got.
;
;  Setsession and ReadTOC both call it, because both have to re-read a lead-in
;  they have already seen once.  subq_phase_reset additionally drops the
;  TOC-valid flag; this one leaves the TOC in place.
;==========================================================================
subq_phase_clear:
                lda     #$01
                sta     subq_phase2
                bclr    5,subq_flags
                bclr    4,subq_flags
                bclr    6,subq_flags
                bclr    3,subq_flags
                rts

;==========================================================================
;  Build the TOC from the lead-in
;  ------------------------------
;  Sub Q frames in the lead-in carry the table of contents a field at a time:
;  subq_ctladr holds CONTROL in its high nibble and ADR in its low one, and
;  an ADR of 1 means the frame's track and time fields describe one TOC
;  entry.  Track number $AA marks the lead-out.
;
;  Entries land in toc_table, two bytes each, indexed by toc_index, and the
;  first and last track numbers end up in toc_first_track and
;  toc_last_track, which first_track and last_track then return in place of
;  their $01 and $99 defaults.
;==========================================================================
toc_read:
                lda     subq_ctladr
                and     #$0F
                cmp     #$01
                bne     toc_read_loop1
                lda     subq_tno
                bne     toc_read_step1
                lda     subq_min
                sta     subq_amin
                lda     subq_sec
                sta     subq_asec
                lda     subq_frame
                sta     subq_aframe

toc_read_step1:
                lda     recovery_code
                beq     toc_read_loop1
                bclr    6,status
                brclr   5,drive_state,toc_read_step2
                bset    6,status

toc_read_step2:
                bclr    5,status
                bclr    7,status
                brset   5,seek_flags,toc_read_loop1
                brset   6,seek_flags,toc_read_loop1
                lda     seq_step
                cmp     #$0A
                beq     toc_read_step3
                cmp     #$0C
                beq     toc_read_step3
                rts

toc_read_step3:
                brset   0,servo_flags,toc_read_step4

toc_read_loop1:
                rts

toc_read_step4:
                lda     subq_tno
                bne     toc_read_step6
                brclr   7,subq_flags,toc_read_step5
                lda     subq_phase2
                cmp     #$01
                bne     toc_read_step6

toc_read_step5:
                brset   2,read_flags,toc_read_loop1
                brset   6,auth_flags,toc_read_loop1
                bra     toc_read_step7

toc_read_step6:
                brclr   2,seek_flags,toc_read_step8
                jmp     toc_read_step22

toc_read_step7:
                jmp     toc_read_step13

toc_read_step8:
                lda     recovery_code
                cmp     #$0D
                bcs     toc_read_step9
                jmp     toc_read_tail1

toc_read_step9:
                lda     track_lo
                cmp     subq_tno
                bne     toc_read_step10
                jsr     track_time_calc
                lda     msf_res_min
                sta     read_min
                lda     msf_res_sec
                sta     read_sec
                lda     msf_res_frame
                sta     read_frame
                bset    2,seek_flags
                jmp     toc_read_step22

toc_read_step10:
                lda     track_lo
                jsr     toc_entry_get
                sta     read_min
                sta     track_min
                stx     read_sec
                stx     track_sec
                clra
                sta     read_frame
                sta     track_frame
                jsr     seek_execute

toc_read_loop2:
                jsr     msf_to_sectors

seek_start_check_tail1:
                lda     recovery_code
                cmp     #$02
                bcc     toc_read_step12
                lda     sector_hi
                cmp     #$03
                bcs     toc_read_step12
                lda     leadout_min
                jsr     bcd_to_bin
                tax
                lda     read_min
                jsr     bcd_to_bin
                sta     servo_arg0
                txa
                sub     servo_arg0
                cmp     #$03
                bcs     toc_read_step11
                lda     sector_hi
                sub     #$02
                sta     sector_hi

toc_read_loop3:
                inc     recovery_code
                jmp     toc_read_tail2
                db      $81

toc_read_step11:
                lda     sector_hi
                cmp     #$05
                bcs     toc_read_step12
                sub     #$03
                sta     sector_hi
                bra     toc_read_loop3

toc_read_step12:
                brclr   2,seek_flags,toc_read_step14
                lda     #$0C
                sta     recovery_code
                jmp     seek_execute_tail1

toc_read_step13:
                bset    3,seek_flags
                lda     #$32
                jmp     seek_execute_loop3

toc_read_loop4:
                jmp     toc_read_tail1

toc_read_step14:
                lda     recovery_code
                cmp     #$04
                bcc     toc_read_step15
                lda     #$04
                sta     recovery_code

toc_read_step15:
                jsr     track_bound_cmp
                lda     recovery_code
                and     #$01
                beq     toc_read_step16
                brset   3,seek_flags,toc_read_step18
                bra     toc_read_step17

toc_read_step16:
                brclr   3,seek_flags,toc_read_step18

toc_read_step17:
                inc     recovery_code
                lda     recovery_code
                cmp     #$0C
                beq     toc_read_loop4

toc_read_step18:
                brclr   1,seek_flags,toc_read_step21
                brclr   3,seek_flags,toc_read_step19
                lda     subq_index
                sta     pos_frame

toc_read_step19:
                lda     recovery_code
                cmp     #$0B
                bne     toc_read_step21
                lda     track_lo
                cmp     subq_tno
                bcc     toc_read_step21
                lda     pos_frame
                sta     track_hi
                lda     #$01
                sta     recovery_code
                lda     track_hi
                cmp     #$01
                beq     toc_read_step20
                lda     #$03
                sta     recovery_code

toc_read_step20:
                lda     track_hi
                sta     pos_index
                rts

toc_read_step21:
                lda     recovery_code
                sub     #$04
                tax
                lda     tbl_subq_masks,x
                clr     sector_hi
                sta     sector_lo
                jmp     seek_execute_tail1

;==========================================================================
;  Sub Q field masks
;  -----------------
;  $80 $80 $40 $20 $0A $03 $02 $01 $01 - the masks and divisors subq_decode
;  uses to pull the Q channel's fields apart.  Constants in ROM rather than
;  shifts, which is cheaper on a core with no barrel shifter.
;==========================================================================
tbl_subq_masks:
                db      $80,$80,$40,$20,$0A,$03,$02,$01

toc_read_step22:
                brclr   0,disc_present,toc_read_step24
                brset   0,op_flags,toc_read_step24
                brclr   0,drive_mode,toc_read_step23
                brclr   6,subq_ctladr,toc_read_step24

toc_read_step23:
                jmp     toc_read_tail3

toc_read_step24:
                jsr     seek_execute
                lda     recovery_code
                cmp     #$0D
                bcc     toc_read_tail1
                lda     seek_dist_min
                bne     toc_read_step25
                lda     seek_dist_sec
                bne     toc_read_step25
                brclr   3,seek_flags,toc_read_step25
                lda     seek_dist_frame
                cmp     #$31
                bcc     toc_read_step25
                cmp     #$02
                bcc     toc_read_tail1
                bclr    3,seek_flags
                lda     #$01
                sta     seek_tmp
                jmp     seek_execute_tail2

toc_read_step25:
                jmp     toc_read_loop2
                db      $81

toc_read_tail1:
                brclr   0,seek_flags,toc_read_step26
                jsr     track_bound_cmp

toc_read_step26:
                brclr   3,seek_flags,toc_read_step27
                brclr   2,seek_flags,toc_read_step33
                lda     seek_dist_min
                bne     toc_read_step32
                lda     seek_dist_sec
                bne     toc_read_step32

toc_read_step27:
                brclr   7,drive_mode,toc_read_step28
                bset    3,PORTC

toc_read_step28:
                lda     recovery_code
                cmp     #$0E
                bcc     toc_read_step30
                brclr   3,seek_flags,toc_read_step29
                lda     seek_dist_frame
                cmp     #$03
                bcc     toc_read_step33

toc_read_step29:
                brset   1,audio_flags,toc_read_step34
                lda     pos_tno
                cmp     #$AA
                beq     toc_read_step35
                lda     #$0E
                sta     recovery_code
                jsr     dec_ctrl_update

toc_read_step30:
                brset   3,seek_flags,toc_read_ret
                clr     recovery_code
                lda     #$04
                sta     drive_state
                lda     #$0B
                sta     timer_76
                bset    5,servo_flags
                bclr    6,status
                brset   0,disc_present,toc_read_step31
                bset    7,status
                bclr    5,status
                rts

toc_read_step31:
                bset    5,status
                bclr    7,status
                rts

toc_read_step32:
                bra     toc_read_step37

toc_read_step33:
                lda     #$0D
                sta     recovery_code
                bset    2,seek_flags

toc_read_ret:
                rts

toc_read_step34:
                bclr    6,status
                bclr    7,status
                bclr    5,status
                lda     #$01
                jsr     op_complete
                lda     #$05
                jsr     op_complete
                lda     #$04
                jsr     op_complete

toc_read_step35:
                lda     #$0C
                sta     drive_state
                brset   2,seek_flags,toc_read_step36
                lda     subq_amin
                sta     read_min
                lda     subq_asec
                sta     read_sec
                lda     subq_aframe
                sta     read_frame
                lda     subq_min
                sta     pos_tmin
                lda     subq_sec
                sta     pos_tsec
                bset    2,seek_flags

toc_read_step36:
                lda     #$7D
                sta     timer_70

toc_read_step37:
                lda     #$01
                sta     recovery_code
                jmp     dec_ctrl_set20

;==========================================================================
;  Dead:  a seek-time estimate
;  ---------------------------
;  Converts the target minute with bcd_to_bin, looks the result up in
;  tbl_seek_time, divides by $08CA, and compares the quotient against the
;  current position to decide a direction and a step count - then jumps into
;  the live seek code at $1B49, or back to $18C8 if it is already there.
;
;  The live firmware does this with tbl_jump_fwd and tbl_jump_back instead,
;  which replace the divide with a table lookup.  This is the arithmetic the
;  tables were built to avoid.  Unreachable.
;==========================================================================
dead_seek_estimate:
                lda     read_min
                jsr     bcd_to_bin
                tax
                jsr     seek_time_lookup
                sta     arg_b1
                lda     #$08
                sta     servo_tmp
                lda     #$CA
                sta     arg_b0
                jsr     divide
                lda     arg_b0
                sta     servo_arg1
                lda     seek_dist_frame
                jsr     bcd_to_bin
                clrx

dead_seek_estimate_loop:
                incx
                sub     servo_arg1
                bcc     dead_seek_estimate_loop
                decx
                brclr   3,seek_flags,dead_seek_estimate_step1
                cpx     #$01
                bcs     dead_seek_estimate_step3
                brset   3,seek_flags,dead_seek_estimate_step2

dead_seek_estimate_step1:
                incx

dead_seek_estimate_step2:
                stx     sector_lo
                clr     sector_hi
                jmp     seek_execute_tail1

dead_seek_estimate_step3:
                ldx     seek_dist_frame
                jmp     toc_read_tail1

;==========================================================================
;  Time within the track
;  ---------------------
;  Subtracts the track's start time from the absolute time to get the
;  in-track time.  Uses msf_sub, so it relies on the caller having
;  established that the track start is not later than the current position.
;==========================================================================
track_time_calc:
                lda     subq_amin
                sta     servo_arg0
                lda     subq_asec
                sta     servo_arg1
                lda     subq_aframe
                sta     servo_tmp
                lda     subq_min
                sta     arg_b0
                lda     subq_sec
                sta     arg_b1
                lda     subq_frame
                sta     arg_b2
                clc
                lda     subq_index
                beq     track_time_calc_step
                jmp     msf_sub

track_time_calc_step:
                jmp     msf_add

;==========================================================================
;  Is the position inside the track?
;  ---------------------------------
;  Compares a position against a track's start and the next track's start.
;  Used by the track-number seeks, where the target is a track rather than a
;  time.
;==========================================================================
track_bound_cmp:
                lda     subq_tno
                cmp     track_lo
                bne     set_bound_flag
                lda     subq_index
                cmp     track_hi

;==========================================================================
;  Record which way to move
;  ------------------------
;  Called by seek_execute right after msf_cmp, and the reason the MSF
;  arithmetic never needs signed values: it records the direction in
;  seek_flags bit 3 so the subtraction that follows can always be the larger
;  minus the smaller.
;==========================================================================
set_bound_flag:
                bcc     set_bound_flag_step
                bset    3,seek_flags
                rts

set_bound_flag_step:
                bclr    3,seek_flags
                rts

;==========================================================================
;  Unreachable: load a position byte and jump into the seek path
;  -------------------------------------------------------------
;  Five bytes - `lda $0220` then `bra` into dead_seek_estimate's successor.
;  Nothing reaches it.
;==========================================================================
dead_pos_load:
                lda     last_min
                bra     dead_pos_load_tail

;==========================================================================
;  MSF to a sector count
;  ---------------------
;  The one place the firmware leaves BCD.  Converts the seek distance to
;  binary and accumulates a sector count, adding the per-unit figure from
;  seek_time_lookup twice per minute and stepping X up or down according to
;  seek_flags bit 3 - the direction set_bound_flag recorded.
;
;  The result is what jump_calc turns into track jumps.
;==========================================================================
msf_to_sectors:
                lda     subq_amin

dead_pos_load_tail:
                clr     sector_hi
                clr     sector_lo
                jsr     bcd_to_bin
                tax
                lda     seek_dist_min
                beq     msf_to_sectors_step3
                jsr     bcd_to_bin
                sta     servo_arg0

msf_to_sectors_loop1:
                jsr     seek_time_lookup
                jsr     accum_add
                jsr     accum_add
                brclr   3,seek_flags,msf_to_sectors_step1
                incx
                bra     msf_to_sectors_step2

msf_to_sectors_step1:
                decx

msf_to_sectors_step2:
                dec     servo_arg0
                bne     msf_to_sectors_loop1

msf_to_sectors_step3:
                lda     seek_dist_sec
                beq     msf_to_sectors_step4
                jsr     bcd_to_bin
                sta     arg_index
                jsr     seek_time_lookup
                sta     arg_b0
                clr     servo_tmp
                lda     #$1E
                sta     arg_b1
                jsr     divide
                lda     arg_b0

msf_to_sectors_loop2:
                jsr     accum_add
                dec     arg_index
                bne     msf_to_sectors_loop2

msf_to_sectors_step4:
                lda     seek_dist_frame
                lsra
                lsra
                lsra
                lsra
                and     #$0F
                lsra
                brset   3,seek_flags,accum_add
                inca

;==========================================================================
;  Add into the sector accumulator
;  -------------------------------
;  Adds A into the 16-bit sector_hi/sector_lo pair with the carry propagated by
;  hand.  Called twice per minute by msf_to_sectors, which is how 60 seconds
;  becomes 4500 sectors without a multiply.
;==========================================================================
accum_add:
                sta     arg_tmp
                clc
                adc     sector_lo
                sta     sector_lo
                bcc     accum_add_step
                inc     sector_hi

accum_add_step:
                lda     arg_tmp
                rts

;==========================================================================
;  How long to allow
;  -----------------
;  Turns the seek distance into an index into tbl_seek_time and returns the
;  timeout for a seek of that length.  A longer seek is allowed longer before
;  it is called a failure.
;==========================================================================
seek_time_lookup:
                cpx     #$47
                bcc     seek_time_lookup_step
                lda     tbl_seek_time,x
                rts

seek_time_lookup_step:
                lda     #$1E
                rts

;==========================================================================
;  Seek time table
;  ---------------
;  Sixteen bytes, decreasing from $F3 to $A9, indexed by how far the sled has
;  to travel.  They are used as negative counts - the values run from -13 to
;  -87 - so a longer seek gets a longer settling time before the firmware
;  decides the seek has failed.
;==========================================================================
tbl_seek_time:
                db      $F3,$EB,$E3,$DD,$D6,$D1,$CC,$C7
                db      $C2,$BE,$BA,$B6,$B3,$AF,$AC,$A9
                db      $A6,$A4,$A1,$9F,$9C,$9A,$98,$96
                db      $94,$92,$90,$8E,$8D,$8B,$8A,$88
                db      $87,$85,$84,$82,$81,$80,$7F,$7D
                db      $7C,$7B,$7A,$79,$78,$77,$76,$75
                db      $74,$73,$72,$71,$70,$70,$6F,$6E
                db      $6D,$6C,$6C,$6B,$6A,$69,$69,$68
                db      $67,$67,$66,$65,$65,$64,$64,$63
                db      $62,$62,$61,$61,$60

;==========================================================================
;  Work out how far to seek
;  ------------------------
;  Measures the distance from where the drive is - the absolute time from the
;  Sub Q channel - to where it was asked to go, and leaves the answer in
;  seek_dist_min, seek_dist_sec and seek_dist_frame.
;
;  The ordering step is the part worth reading.  msf_cmp is called first, and
;  if the target is behind the current position the two operand blocks are
;  swapped before msf_sub runs.  So the subtraction is always the larger minus
;  the smaller and the result is always positive; which way the sled has to
;  move is recorded separately by set_bound_flag, not carried in the sign.
;
;  That is why none of the MSF arithmetic has to handle negative values.
;==========================================================================
seek_execute:
                lda     subq_amin
                sta     servo_arg0
                lda     subq_asec
                sta     servo_arg1
                lda     subq_aframe
                sta     servo_tmp
                lda     read_min
                sta     arg_b0
                lda     read_sec
                sta     arg_b1
                lda     read_frame
                sta     arg_b2
                ldx     #$03
                jsr     msf_cmp
                jsr     set_bound_flag
                bcc     seek_execute_step1
                lda     read_min
                sta     servo_arg0
                lda     read_sec
                sta     servo_arg1
                lda     read_frame
                sta     servo_tmp
                lda     subq_amin
                sta     arg_b0
                lda     subq_asec
                sta     arg_b1
                lda     subq_aframe
                sta     arg_b2

seek_execute_step1:
                clc
                jsr     msf_sub
                lda     msf_res_min
                sta     seek_dist_min
                lda     msf_res_sec
                sta     seek_dist_sec
                lda     msf_res_frame
                sta     seek_dist_frame
                rts

toc_read_tail2:
                lda     #$3C
                ldx     #$40
                stx     servo_arg0
                ldx     #$80
                stx     servo_arg1
                jsr     servo_send24
                lda     #$3E
                clrx
                stx     servo_arg0
                ldx     #$08
                stx     servo_arg1
                jsr     servo_send24
                bset    4,seek_flags
                bset    6,seek_flags
                lda     sector_hi
                sta     sector_lo
                lsr     sector_lo
                lsr     sector_lo
                lda     #$17
                jsr     servo_send
                jsr     sled_volt_9
                lda     #$32
                jsr     servo_send
                lda     #$22
                brset   3,seek_flags,seek_execute_step2
                inca

seek_execute_step2:
                jsr     servo_send
                lda     #$32
                sta     timer_62
                lda     #$E8
                brclr   3,seek_flags,seek_execute_step3
                lda     #$EA

seek_execute_step3:
                clr     servo_arg0
                clr     servo_arg1
                jsr     servo_send24
                jsr     jump_calc
                sta     timer_68
                lda     #$08
                jsr     servo_send
                lda     #$B0
                ldx     #$10
                stx     servo_arg0
                clr     servo_arg1
                jsr     servo_send24
                bset    7,seek_flags
                bclr    3,PORTC
                rts

seek_execute_loop1:
                jmp     seek_execute_step10

seek_execute_loop2:
                jmp     seek_execute_step11

seek_execute_tail1:
                lda     sector_hi
                bne     seek_execute_loop1
                lda     sector_lo
                bmi     seek_execute_loop1
                cmp     #$0A
                bcs     seek_execute_loop2

seek_execute_loop3:
                bclr    3,PORTC
                brset   4,audio_flags,seek_execute_ret
                tax
                lda     seq_step
                cmp     #$0A
                beq     seek_execute_step4
                cmp     #$0C
                beq     seek_execute_step4

seek_execute_ret:
                rts

seek_execute_step4:
                txa
                clr     seek_tmp
                lsra
                sta     arg_tmp
                lsra
                lsra
                lsra
                lsra
                and     #$0F
                sta     arg_b2
                lda     sector_lo
                lsra
                lsra
                lsra
                lsra
                lsra
                lsra
                sta     timer_66
                beq     seek_execute_step5
                bset    4,audio_flags

seek_execute_step5:
                lda     #$61
                clr     servo_arg0
                jsr     servo_send16
                lda     arg_tmp
                and     #$0F
                lsla
                lsla
                lsla
                lsla
                sta     servo_arg1
                lda     arg_b2
                sta     servo_arg0
                lda     #$70
                jsr     servo_send24
                lda     sector_hi
                cmp     #$20
                bcs     seek_execute_step6

seek_execute_step6:
                lda     #$5A
                jsr     servo_send
                bclr    3,audio_flags
                lda     #$4C

seek_execute_loop4:
                brset   3,seek_flags,seek_execute_step7
                inca

seek_execute_step7:
                sta     arg_index
                lda     #$17
                jsr     servo_send
                jsr     sled_volt_7
                lda     #$31
                jsr     servo_send
                lda     arg_index
                clr     servo_arg0
                jsr     servo_send16
                bset    5,seek_flags
                bset    4,seek_flags
                bset    0,sector_flags
                lda     #$0C
                sta     timer_62
                lda     #$9B
                brclr   7,drive_mode,seek_execute_step8
                lda     #$9F

seek_execute_step8:
                ldx     #$10
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jsr     servo_send24
                bclr    1,dec_ctrl
                brclr   7,drive_mode,seek_execute_step9
                bset    1,dec_ctrl

seek_execute_step9:
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     dec_write
                clra
                ldx     #$10
                stx     PORTE
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                ldx     #$07
                stx     PORTE
                lda     dec_ctrl
                jsr     dec_write
                ldx     #$03
                stx     PORTE
                lda     dec_mode_shadow
                jsr     dec_write
                bset    0,dec_ctrl0A
                ldx     #$0A
                stx     PORTE
                lda     dec_ctrl0A
                jsr     dec_write
                bclr    0,dec_ctrl0A
                rts

seek_execute_step10:
                lda     #$80
                jmp     seek_execute_loop3

seek_execute_step11:
                sta     seek_tmp

seek_execute_tail2:
                lda     #$54
                jsr     servo_send
                bset    3,audio_flags
                lda     #$48
                jmp     seek_execute_loop4

;==========================================================================
;  Divide
;  ------
;  A shift-and-subtract division, used by the sled position scaling and by
;  timer_task_010F to turn a measured span into a step size.  The only
;  division in the ROM.
;==========================================================================
divide:
                ldx     #$10
                clr     servo_arg0
                clr     servo_arg1

divide_loop:
                clc
                rol     arg_b0
                rol     servo_tmp
                rol     servo_arg1
                rol     servo_arg0
                lda     servo_arg1
                sub     arg_b1
                bcc     divide_step1
                lda     servo_arg0
                sub     #$01
                bcs     divide_step2
                sta     servo_arg0
                lda     servo_arg1
                sub     arg_b1

divide_step1:
                sta     servo_arg1
                bset    0,arg_b0

divide_step2:
                decx
                bne     divide_loop
                rts

;==========================================================================
;  Deferred work, once per tick
;  ----------------------------
;  Runs only when irq_tick has set tick_flag, so everything it calls is
;  paced by the timer rather than by how fast the main loop happens to turn.
;
;  The first thing it does is increment a counter, and each later stage is
;  gated on a different bit of it - bit 0, then bit 1, then bit 2 and so on.
;  So the stages run at halving frequencies: the early ones every tick, the
;  late ones every second, fourth, eighth tick.  That is the firmware's
;  whole notion of scheduling, and it is why so many of the routines below
;  are a single countdown byte each.
;==========================================================================
task_tick:
                brclr   7,tick_flag,task_tick_ret
                bclr    7,tick_flag
                inc     tick_phase
                jsr     stuck_recovery_tick
                jsr     audio_track_move
                jsr     timer_task_66
                jsr     spindle_spindown_tick
                brset   0,tick_phase,task_tick_ret
                jsr     focus_ok_check
                jsr     seek_settle
                jsr     audio_gfs_check
                jsr     timer_task_5C
                jsr     peak_level_task
                brset   1,tick_phase,task_tick_ret
                jsr     sled_stage_tick
                jsr     timer_task_010E
                jsr     timer_task_0229
                jsr     timer_task_64
                jsr     lid_task
                jsr     spindle_stop
                jsr     timer_task_010F
                brset   2,tick_phase,task_tick_ret
                jsr     servo_seq_tick
                jsr     auth_sce_timeout
                brset   3,tick_phase,task_tick_ret
                jsr     autogain_four
                jsr     auth_sce_restart_tick
                brset   4,tick_phase,task_tick_ret
                jsr     seq_step_watch
                brset   5,tick_phase,task_tick_ret
                jsr     timer_task_72
                jsr     seq_watchdog
                jsr     speed_task
                jsr     timer_task_75
                jsr     timer_task_76
                jsr     timer_task_77

task_tick_ret:
                rts

;==========================================================================
;  Countdown tasks
;  ---------------
;  From here to audio_stop, most of what task_tick calls has the same shape:
;  decrement one byte, and if it reaches zero do something and clear a flag.
;  Each owns exactly one byte, which is the only thing that tells them
;  apart, so they are named for it.
;
;  They are the firmware's timers - spin-up delays, retry windows, mute
;  ramps - and keeping them as separate routines costs nothing because each
;  is only called from one place.
;==========================================================================
timer_task_5C:
                lda     timer_subq
                beq     timer_task_5C_ret
                brclr   3,subq_flags,timer_task_5C_ret
                dec     timer_subq
                bne     timer_task_5C_ret
                bclr    3,subq_flags
                bclr    1,op_flags
                bset    2,op_flags
                lda     #$01
                sta     subq_phase
                clr     timer_speed
                lda     #$05
                jsr     send_error_seek
                jsr     set_state_starting
                jsr     drive_reset_state
                jmp     playback_reset

timer_task_5C_ret:
                rts

;==========================================================================
;  Extended-command timers
;  -----------------------
;  The two countdowns in the $0200 block, used by the $50-$57 group rather
;  than by the mechanism.
;==========================================================================
timer_task_0229:
                lda     timer_0229
                beq     timer_task_0229_ret
                deca
                sta     timer_0229
                bne     timer_task_0229_ret
                bclr    5,read_flags
                lda     #$10
                sta     timer_022A

timer_task_0229_ret:
                rts

;==========================================================================
;  Retry window
;  ------------
;  Counts down and, unless the disc has already been declared not ready,
;  reloads itself with $32 - so it keeps running until something else stops
;  it.  Both exits clear the byte, which makes the reload a one-shot rather
;  than a loop.
;==========================================================================
timer_task_64:
                lda     timer_64
                beq     timer_task_64_ret
                dec     timer_64
                bne     timer_task_64_ret
                brset   6,drive_flags,timer_task_64_step
                lda     #$32
                sta     timer_64

timer_task_64_step:
                clr     timer_64

timer_task_64_ret:
                rts

;==========================================================================
;  Unreachable: the two-entry table that keeps two dead blocks dead
;  ----------------------------------------------------------------
;  Two `jmp` entries, at dead_track_next and dead_track_check.  This table is
;  the only thing in the ROM that names either of them, and nothing reaches
;  the table, so all three are unreachable together - which is why the
;  reachability walk has to be taken to a fixed point rather than stopped
;  after one pass.
;
;  It is also why a search for routines with no callers does not find dead
;  code: these two have a caller, and it is dead.
;==========================================================================
dead_track_table:
                jmp     dead_track_table_tail
                db      $CC,$29,$A3

;==========================================================================
;  The lid switch
;  --------------
;  PORTB bit 3, polled from the tick.
;
;  Closing the lid with the drive idle calls drive_start, so inserting a disc
;  begins the start-up sequence with no command from the host at all.
;
;  Opening it does rather more: status bit 4 - shell open - is set, the state
;  goes to $01, the session phase and drive state are reset, and
;  drive_flags bit 7 is cleared so the TOC is no longer considered valid.  If
;  an operation was in flight it either leaves a deferred reply pending or
;  raises seek error 3, depending on read_flags bit 3.
;
;  So the host is told about the lid rather than having to notice, and
;  everything learned from the previous disc is discarded immediately.
;==========================================================================
lid_task:
                brset   3,PORTB,lid_task_step1
                lda     drive_state
                cmp     #$01
                beq     drive_start
                rts

lid_task_step1:
                brset   3,servo_flags,lid_task_ret
                lda     drive_state
                cmp     #$01
                bne     lid_task_step2

lid_task_ret:
                rts

lid_task_step2:
                bset    4,status
                lda     drive_state
                and     #$3C
                bne     lid_task_step3
                lda     pending_op
                cmp     #$00
                bne     lid_task_step3
                brset   6,req_flags,lid_task_step3
                bra     lid_task_step4

lid_task_step3:
                brclr   3,read_flags,lid_task_reject
                bset    6,req_flags
                clra
                sta     pending_op
                bra     lid_task_step4

lid_task_reject:
                brclr   0,disc_flags,lid_task_step4
                lda     #$03
                jsr     send_error_seek

lid_task_step4:
                lda     #$01
                sta     drive_state
                jsr     subq_phase_reset
                jsr     drive_reset_state
                bclr    3,servo_flags
                bclr    7,drive_flags
                bclr    1,op_flags
                bclr    2,op_flags
                bclr    6,drive_flags
                bclr    1,req_flags
                bclr    0,req_flags
                bclr    1,read_flags
                bclr    6,sector_flags
                bclr    2,read_flags
                bclr    3,read_flags
                bclr    4,read_flags
                clra
                sta     disc_flags
                sta     id_byte0
                sta     id_byte1
                sta     timer_63
                sta     pending_op
                jsr     playback_reset
                jsr     status_clear_active
                jsr     auth_sce_config
                rts

;==========================================================================
;  Start the drive
;  ---------------
;  Puts the state at $02 and starts the start-up sequence.  drive_restart is
;  the same thing after a failure, and drive_reset_state puts the state
;  variables back without touching the mechanism.
;==========================================================================
drive_start:
                bset    0,audio_flags
                bset    1,audio_flags
                bset    0,op_flags
                bclr    3,servo_flags
                bclr    6,auth_flags
                lda     #$02
                sta     drive_state
                jsr     status_clear_active
                jsr     toc_table_clear
                jsr     clv_config
                jsr     servo_cfg_b
                jsr     set_speed_single
                jsr     sled_home
                clra
                sta     retry_counter
                sta     toc_scratch4
                rts

;==========================================================================
;  Give up on a stuck sequence
;  ---------------------------
;  Runs at steps $0A and $0C.  Counts timer_70 down and, if the drive has not
;  made progress, sets a recovery code, clears the seek distance, and either
;  restarts through error recovery or raises a seek error and resets the
;  playback state.
;
;  Which of the two it picks turns on disc_present bit 0 and audio_flags bit
;  1 - a disc that was never found is a different failure from one that
;  stopped responding part-way.
;==========================================================================
seq_watchdog:
                brset   3,servo_flags,seq_watchdog_ret
                lda     timer_70
                beq     seq_watchdog_ret
                lda     seq_step
                cmp     #$0C
                beq     seq_watchdog_step1
                cmp     #$0A
                bne     seq_watchdog_step3

seq_watchdog_step1:
                dec     timer_70
                bne     seq_watchdog_ret
                brset   1,audio_flags,seq_watchdog_reject1
                brset   5,drive_state,seq_watchdog_step2
                brclr   3,drive_state,seq_watchdog_ret

seq_watchdog_step2:
                brset   0,disc_present,seq_watchdog_reject2
                lda     #$0E
                sta     recovery_code
                clr     seek_dist_min
                clr     seek_dist_sec
                clr     seek_dist_frame
                bclr    0,seek_flags
                bclr    3,seek_flags
                jsr     dec_ctrl_update
                jmp     toc_read_tail1

seq_watchdog_reject1:
                brset   0,disc_present,seq_watchdog_reject2
                lda     #$06
                bra     seq_watchdog_reject3

seq_watchdog_reject2:
                lda     #$02

seq_watchdog_reject3:
                jsr     send_error_seek
                jsr     set_state_starting
                jsr     drive_reset_state
                jmp     playback_reset

seq_watchdog_step3:
                lda     #$7D
                sta     timer_70

seq_watchdog_ret:
                rts

;==========================================================================
;  The TOC and GetQ timeout
;  ------------------------
;  timer_speed is loaded with $9C by cmd_getq, cmd_readtoc and
;  cmd_setsession - the three commands that wait for something to come off
;  the disc rather than out of RAM - and this counts it down.
;
;  Two paths.  With read_flags bit 2 set a Sub Q frame is awaited, and when
;  the timer expires it clears the pending reply, raises seek error 6, and
;  falls back to the first track.  Otherwise it keeps the drive at single
;  speed while waiting, and on expiry raises the same error and resets the
;  playback state.
;
;  Forcing single speed while waiting is the interesting part: a lead-in is
;  easier to read slowly, so the firmware gives up speed to get the data.
;==========================================================================
speed_task:
                lda     timer_speed
                beq     speed_task_ret1
                brset   2,read_flags,speed_task_step
                brclr   1,op_flags,speed_task_ret1
                jsr     set_speed_single
                dec     timer_speed
                bne     speed_task_ret1
                bset    2,op_flags
                lda     #$06
                jsr     send_error_seek
                jsr     set_state_starting
                jsr     drive_reset_state
                jmp     playback_reset

speed_task_step:
                lda     subq_tno
                bne     speed_task_ret1
                dec     timer_speed
                bne     speed_task_ret1
                clra
                sta     pending_op
                bclr    2,read_flags
                bclr    4,read_flags
                lda     #$06
                jsr     send_error_seek
                lda     toc_first_track
                clrx
                jsr     set_track_range

speed_task_ret1:
                rts

subq_read_tail3:
                lda     resp_buf
                and     #$0F
                cmp     cmd_param0
                bne     speed_task_ret2
                lda     resp_buf2
                cmp     cmd_param1
                bne     speed_task_ret2
                clr     timer_speed
                bclr    2,read_flags
                jsr     resp_fifo_clear
                jsr     resp_push_block
                jsr     host_int2
                lda     toc_first_track
                clrx
                jmp     set_track_range

speed_task_ret2:
                rts

;==========================================================================
;  The response FIFO
;  -----------------
;  Replies reach the host through decoder register $17, one byte at a time,
;  and the three routines around that write are all handshaking:
;
;    resp_fifo_clear   pulses bit 5 of the $0A control shadow, which empties
;                      the FIFO before a new reply is loaded
;    resp_push_block   writes eleven bytes from resp_buf
;    resp_tail_a       clears bit 1 of the $07 shadow and writes $02 to
;                      register $0B
;    resp_tail_b       pulses bit 6 of the $0A shadow
;
;  Each of the three pulses is bset, write, bclr on a shadow byte rather than
;  a read-modify-write of the register, because the decoder's control
;  registers are write-only - the shadow in RAM is the only copy of what was
;  last written.  Every control-register update in the ROM works this way.
;==========================================================================
resp_push_block:
                bclr    4,read_flags
                ldx     #$17
                stx     PORTE
                clrx

resp_push_block_loop:
                lda     resp_buf,x
                jsr     dec_write
                incx
                cpx     #$0B
                bne     resp_push_block_loop
                rts

;==========================================================================
;  One step of the disc start-up sequence
;  --------------------------------------
;  seq_step selects one of eighteen steps and seq_timer counts the ticks
;  remaining in it.  Each tick runs the step's tbl_seq_run entry; the tick on
;  which seq_timer reaches zero runs tbl_seq_done instead, which is where a
;  step does its finishing work and usually advances seq_step.
;
;  Both tables have an entry for every step, and the steps that need nothing
;  at one of the two moments point at seq_run_dispatch's own rts.
;
;  The index is (seq_step - 1) * 3, computed with mul - one of the few places
;  the CPU05's multiply earns its keep - so step 0 means the sequence is not
;  running at all.  That subtraction is easy to miss and the handler names
;  settle it: seq_step1_done sits at step 1, seq_step5_done at 5,
;  seq_step9_done at 9, seq_step17_done at 17.  Read the tables as steps 0 to
;  17 instead and every one of those names is a row out.
;
;  docs/sequence.md has the full table and what the shape of it says.
;==========================================================================
servo_seq_tick:
                lda     seq_step
                beq     seq_run_dispatch
                lda     seq_timer
                beq     servo_seq_tick_step
                lda     seq_step
                deca
                ldx     #$03
                mul
                tax
                dec     seq_timer
                bne     servo_seq_tick_tail1
                jmp     tbl_seq_done,x

servo_seq_tick_step:
                jmp     servo_seq_tick_tail2

;--- dispatch table, 18 entries ---------------------------------------
tbl_seq_done:
                jmp     seq_step1_done
                jmp     focus_search
                jmp     seq_step1_done
                jmp     focus_search
                jmp     seq_step5_done
                jmp     seq_step6_done
                jmp     seq_step7_done
                jmp     autogain_step2
                jmp     seq_step9_done
                jmp     seq_run_dispatch
                jmp     set_speed_double
                jmp     seq_run_dispatch
                jmp     set_speed_single
                jmp     seq_run_dispatch
                jmp     seq_run_dispatch
                jmp     seq_step16
                jmp     seq_step17_done
                jmp     seq_step18_done

;==========================================================================
;  The no-op step
;  --------------
;  A bare rts, used as both table entries for a step that only has to wait.
;  Four of the eighteen steps are pure delays and use it in both columns.
;==========================================================================
seq_run_dispatch:
                rts

servo_seq_tick_tail1:
                jmp     tbl_seq_run,x

;--- dispatch table, 18 entries ---------------------------------------
tbl_seq_run:
                jmp     seq_step1_run
                jmp     spindle_start
                jmp     seq_run_dispatch
                jmp     spindle_start
                jmp     seq_run_dispatch
                jmp     seq_run_dispatch
                jmp     servo_on
                jmp     autogain_step
                jmp     disc_spinup
                jmp     seq_run_dispatch
                jmp     set_mode_on_gfs_x2
                jmp     seq_run_dispatch
                jmp     set_mode_on_gfs
                jmp     seq_run_dispatch
                jmp     seq_run_dispatch
                jmp     seq_step16
                jmp     spindle_brake
                jmp     seq_run_dispatch

servo_seq_tick_tail2:
                lda     seq_step
                cmp     #$07
                beq     seq_run_dispatch_step1
                cmp     #$0A
                beq     seq_run_dispatch_step2
                cmp     #$0B
                beq     seq_run_dispatch_step4
                cmp     #$0C
                beq     seq_run_dispatch_step3
                cmp     #$0D
                beq     seq_run_dispatch_step5
                cmp     #$10
                bne     seq_run_dispatch
                jmp     seq_step16

seq_run_dispatch_step1:
                jmp     servo_on

seq_run_dispatch_step2:
                jmp     seq_run_dispatch_tail2

seq_run_dispatch_step3:
                jmp     seq_run_dispatch_tail1

seq_run_dispatch_step4:
                jmp     set_mode_on_gfs_x2

seq_run_dispatch_step5:
                jmp     set_mode_on_gfs
                db      $81

;==========================================================================
;  Step 1
;  ------
;  Waits for seq_timer to reach $0A and then sets tick_flag bit 5, which is
;  what lets the slower tick stages start running.  Its done handler arms a
;  $96-tick timer, runs the auto-gain setup, and sends $47 to get the sled
;  moving.
;==========================================================================
seq_step1_run:
                lda     seq_timer
                cmp     #$0A
                bne     seq_step1_run_ret
                bset    5,tick_flag

seq_step1_run_ret:
                rts

;==========================================================================
;  Step 1, and step 3
;  ------------------
;  Arms a $96-tick timer, runs autogain_setup_b, and sends $47 to start the
;  sled moving.  It is the done handler for both step 1 and step 3.
;==========================================================================
seq_step1_done:
                lda     #$96
                sta     seq_timer
                jsr     autogain_setup_b
                bset    6,tick_flag
                lda     #$A0
                sta     save_228
                lda     #$47
                clr     servo_arg0
                jsr     servo_send16
                inc     seq_step
                rts

;==========================================================================
;  Start the disc turning
;  ----------------------
;  Addresses register $4 with servo_shift - no latch, so nothing executes -
;  which switches SENS to XBUSY, waits $7D ticks, and only proceeds if PORTB
;  bit 7 says the auto-sequencer is idle.  Then it sends $E8, CLV KICK, and
;  arms four timers before advancing seq_step to 6.
;
;  Shifting a command out without latching it, purely to select what SENS
;  reports, is the idiom to recognise here.  It appears wherever the firmware
;  needs to read a servo status bit, and it is why servo_shift exists
;  separately from servo_send.
;==========================================================================
spindle_start:
                lda     #$40
                jsr     servo_shift
                lda     #$7D
                jsr     delay_acc
                brclr   7,PORTB,spindle_start_ret
                lda     #$E8
                clr     servo_arg0
                clr     servo_arg1
                jsr     servo_send24
                lda     #$20
                sta     timer_73
                lda     #$14
                sta     seq_timer
                lda     #$FA
                sta     timer_74
                lda     #$7D
                sta     timer_71
                lda     #$06
                sta     seq_step

spindle_start_ret:
                rts

;==========================================================================
;  Start the focus search
;  ----------------------
;  Waits for the auto-sequencer, arms seq_timer at $50, sends $02 - focus
;  search down - and advances seq_step.  The CXD2545 runs the search itself;
;  all the firmware does is start it and wait.
;==========================================================================
focus_search:
                jsr     autoseq_wait
                lda     #$50
                sta     seq_timer
                lda     #$02
                jsr     servo_send
                inc     seq_step
                rts

;==========================================================================
;  Step 5: did the disc start?
;  ---------------------------
;  The first real decision.  If sled_flags bit 2 is clear and status bit 1
;  says frame sync was never found, it gives up through seq_abort; otherwise
;  it raises a seek error and stops the audio.
;
;  So a blank or missing disc is detected here, and not by looking for one -
;  by noticing that two attempts at focus and spin-up, at steps 2 and 4,
;  produced no frame sync.
;==========================================================================
seq_step5_done:
                brset   2,sled_flags,seq_step5_done_reject
                brclr   1,status,seq_abort

seq_step5_done_reject:
                jsr     send_seek_error_04
                jmp     audio_stop

;==========================================================================
;  Give up on the disc
;  -------------------
;  The sequence's failure exit.  Clears seq_step, stops the spindle, sets
;  drive_flags bit 6 - the flag check_shell tests - and writes $41 to
;  disc_flags, leaving bits 0 and 6 set.
;
;  Every "drive not ready" the host ever sees originates here.
;==========================================================================
seq_abort:
                clr     seq_step
                jsr     clv_stop
                bset    6,drive_flags
                lda     #$41
                sta     disc_flags
                bclr    7,drive_flags
                bclr    1,op_flags
                bclr    2,op_flags
                jmp     audio_stop

;==========================================================================
;  Steps 6 and 7
;  -------------
;  Step 6 advances and starts the auto-gain setup; step 7 clears servo_flags
;  bit 6 once servo_on has brought tracking up.
;==========================================================================
seq_step6_done:
                inc     seq_step
                lda     #$20
                sta     seq_timer
                jmp     autogain_setup_a

;==========================================================================
;  Step 7 done
;  -----------
;  Clears servo_flags bit 6, which servo_on set when it brought tracking up at
;  step 6 - so this is the acknowledgement that the servos are running and the
;  sequence can go on to measure the gain at step 8.
;==========================================================================
seq_step7_done:
                bclr    6,servo_flags

;==========================================================================
;  Bring the servos up
;  -------------------
;  The step that actually starts tracking.  Picks a CLV mode, then sends $17,
;  $31 and $25 - tracking gain, a brake setting and tracking servo on - and
;  advances seq_step so the start-up sequence moves to its next stage.
;
;  op_flags bit 6 splits it in two.  On the second path it also chooses the
;  decoder's mode from disc_present: a data disc gets set_mode_cdrom and
;  dec_ctrl bit 4, an audio disc set_mode_cdda.  Double speed is selected
;  here too, but only when drive_mode bit 7 asks for it, no seek is in
;  progress, and disc_flags bit 0 says there is something to read.
;==========================================================================
servo_on:
                brset   6,op_flags,servo_on_step1
                jsr     clv_mode_pick
                lda     #$17
                jsr     servo_send
                bclr    5,seek_flags
                bset    4,seek_flags
                lda     #$40
                sta     timer_62
                inc     seq_step
                lda     #$41
                sta     seq_timer
                lda     #$31
                jsr     servo_send
                lda     #$25
                jmp     servo_send

servo_on_step1:
                brclr   0,disc_present,servo_on_step2
                bset    4,dec_ctrl
                jsr     set_mode_cdrom
                bra     servo_on_step3

servo_on_step2:
                bclr    4,dec_ctrl
                jsr     set_mode_cdda

servo_on_step3:
                lda     #$0A
                brclr   7,drive_mode,servo_on_step4
                brset   6,seek_flags,servo_on_ret
                brset   5,seek_flags,servo_on_ret
                brclr   0,disc_flags,servo_on_ret
                jsr     set_speed_double
                lda     #$0B

servo_on_step4:
                sta     seq_step
                lda     #$17
                jsr     servo_send
                lda     #$31
                jsr     servo_send
                bclr    5,seek_flags
                bset    4,seek_flags
                lda     #$40
                sta     timer_62
                jsr     clv_mode_pick
                lda     #$25
                jsr     servo_send
                bset    5,read_flags
                lda     #$3C
                sta     timer_0229
                brclr   3,servo_flags,servo_on_ret
                brclr   6,auth_flags,servo_on_ret
                jsr     clv_flags_set

servo_on_ret:
                rts

;==========================================================================
;  Gain measurement, step by step
;  ------------------------------
;  autogain_step and autogain_step2 are step 8's two handlers.  gain_flags
;  bits 0, 1, 4 and 5 are private to them and sequence the measurement:
;  request, wait, read, apply.
;
;  Both decline immediately if seek_flags bit 4 says a seek is settling, so a
;  measurement is never taken while the sled is moving.
;==========================================================================
autogain_step:
                brclr   4,seek_flags,autogain_step_step1
                rts

autogain_step_step1:
                brset   1,gain_flags,autogain_step_tail
                brset   5,gain_flags,autogain_step_step2
                bset    5,gain_flags
                lda     #$41
                sta     seq_timer
                jsr     autogain_arg_preset
                lda     servo_arg0
                ora     #$02
                sta     servo_arg0
                lda     servo_arg1
                and     #$FB
                sta     servo_arg1
                lda     #$38
                jmp     servo_send24

autogain_step_step2:
                lda     #$38
                jsr     servo_shift
                brclr   7,PORTB,autogain_step_ret1
                bset    1,gain_flags
                bclr    5,gain_flags
                bra     autogain_step_tail

autogain_step_ret1:
                rts

autogain_step_tail:
                brset   0,gain_flags,autogain_step2
                brset   4,gain_flags,autogain_step_step3
                bset    4,gain_flags
                lda     #$41
                sta     seq_timer
                jsr     autogain_arg_preset
                lda     servo_arg0
                ora     #$01
                sta     servo_arg0
                lda     servo_arg1
                and     #$FB
                sta     servo_arg1
                lda     #$38
                jmp     servo_send24

autogain_step_step3:
                lda     #$38
                jsr     servo_shift
                brclr   7,PORTB,autogain_step_ret2
                bset    0,gain_flags
                bclr    4,gain_flags
                bra     autogain_step2

autogain_step_ret2:
                rts

;==========================================================================
;  Gain measurement: second phase
;  ------------------------------
;  Step 8's done handler.  If gain_flags bit 1 is already set the measurement
;  has been through here once and it takes the other path; otherwise it sets
;  bits 1 and 5 and joins autogain_step's tail.
;
;  Bit 1 is the phase marker and bit 5 the request, so between them the two
;  routines walk request, wait, read, apply across successive ticks without a
;  state variable of their own.
;==========================================================================
autogain_step2:
                brset   1,gain_flags,autogain_step2_step
                bset    1,gain_flags
                bset    5,gain_flags
                bra     autogain_step_tail

autogain_step2_step:
                bset    0,gain_flags
                bclr    4,gain_flags
                jsr     autogain_arg_preset
                lda     servo_arg1
                and     #$FB
                sta     servo_arg1
                lda     #$38
                jsr     servo_send24
                inc     seq_step
                lda     #$FF
                sta     seq_timer
                rts

;==========================================================================
;  Spin up and settle
;  ------------------
;  Step 9's run handler.  Waits for the spindle to reach speed, sets
;  sled_flags bit 7 and gain_flags bits 2 and 7, and hands over to the
;  averaging read that step 9's done handler performs.
;==========================================================================
disc_spinup:
                brset   2,gain_flags,disc_spinup_step1
                jmp     disc_spinup_tail

disc_spinup_step1:
                brclr   3,gain_flags,disc_spinup_step2
                jmp     autogain_begin

disc_spinup_step2:
                bset    7,gain_flags
                lda     seq_timer
                cmp     #$81
                bne     disc_spinup_step3
                jsr     autogain_init
                jsr     sled_volt_6
                lda     #$0C
                jsr     servo_send
                lda     #$E0
                clr     servo_arg0
                clr     servo_arg1
                jsr     servo_send24
                lda     #$31
                jsr     servo_send
                lda     #$22
                jsr     servo_send

disc_spinup_step3:
                lda     seq_timer
                cmp     #$63
                bne     disc_spinup_step4
                lda     #$20
                jsr     servo_send

disc_spinup_step4:
                lda     seq_timer
                cmp     #$63
                bne     disc_spinup_step5
                jsr     autogain_run
                bset    7,sled_flags

disc_spinup_step5:
                lda     seq_timer
                cmp     #$5A
                bne     disc_spinup_step6
                jsr     sled_volt_9
                lda     #$31
                jsr     servo_send
                lda     #$17
                jsr     servo_send
                lda     #$25
                jsr     servo_send
                jsr     clv_mode_pick
                lda     #$08
                jsr     servo_send

disc_spinup_step6:
                lda     seq_timer
                cmp     #$3C
                bne     disc_spinup_ret
                lda     #$11
                jsr     servo_send
                jsr     autogain_arg_preset
                lda     servo_arg0
                ora     #$01
                sta     servo_arg0
                lda     #$38
                jsr     servo_send24

disc_spinup_ret:
                rts

;==========================================================================
;  Automatic gain
;  --------------
;  The CXD2545 can measure and set its own focus and tracking gain, and
;  command $38 is what starts it.  autogain_init stages the coefficients -
;  masking with $FB and oring $A0 - and sends the 24-bit command; autogain_run
;  sends it with whatever servo_variant_cfg chose for this mechanism.
;
;  SENS reports AGOK while this is running, which is why the $38 row of the
;  multiplexer table matters.
;==========================================================================
autogain_init:
                jsr     autogain_arg_preset
                lda     servo_arg1
                and     #$FB
                ora     #$A0
                sta     servo_arg1
                lda     #$38
                jmp     servo_send24

;==========================================================================
;  Drive the gain measurement
;  --------------------------
;  Step 8's run handler, and much the largest routine in the servo path.  It
;  sequences the measurement, applies the result through cal_sled_apply, and
;  on the way performs the sled sweep that entry_scale needs - which is why
;  sled_step is reached from here rather than from the sled code.
;
;  toc_scratch0 is a retry counter bounded at $10, and the toc_* scratch bytes
;  are borrowed throughout: nothing of the TOC is live this early in the
;  start-up sequence.
;==========================================================================
autogain_run:
                jsr     autogain_arg_preset
                lda     #$38
                jmp     servo_send24

disc_spinup_tail:
                lda     #$FF
                sta     seq_timer
                brclr   6,gain_flags,autogain_run_step5
                brclr   5,op_flags,autogain_run_loop
                brset   4,sled_flags,autogain_run_step2
                brset   1,sector_flags,autogain_run_loop
                brclr   4,op_flags,autogain_run_step1
                lda     toc_scratch0
                inca
                cmp     #$10
                sta     toc_scratch0
                bcs     autogain_run_loop
                jsr     entry_scale
                jsr     sled_clamp_low
                jsr     sled_clamp_high
                clra
                sta     toc_scratch0
                sta     toc_scratch1
                sta     toc_table
                sta     toc_entry_hi

autogain_run_step1:
                jmp     sled_step

autogain_run_loop:
                rts

autogain_run_step2:
                brset   7,op_flags,autogain_run_step3
                bclr    3,op_flags
                bset    7,op_flags
                bset    6,sled_flags
                jmp     autogain_run_tail2

autogain_run_step3:
                jsr     cal_sled_apply
                brclr   4,drive_flags,autogain_run_loop
                bclr    5,sled_flags
                lda     sled_level_flag
                beq     autogain_run_step4
                bset    5,sled_flags

autogain_run_step4:
                lda     sled_level
                sta     sled_pos
                jsr     sled_pos_scale
                jmp     disc_mode_apply

autogain_run_step5:
                brclr   0,servo_flags,autogain_run_ret
                lda     #$25
                jsr     servo_send
                bset    6,sled_flags
                bset    6,gain_flags
                bset    4,op_flags
                clra
                sta     toc_scratch0
                sta     toc_table
                sta     toc_entry_hi
                jmp     autogain_run_tail1

autogain_run_ret:
                rts

;==========================================================================
;  Step 9
;  ------
;  Reads the averaging registers if gain_flags bit 2 asks for it, which is how
;  the measured gain values get applied before playback starts.
;==========================================================================
seq_step9_done:
                brset   2,gain_flags,autogain_begin

;==========================================================================
;  Configure for the disc's type and start clean
;  ---------------------------------------------
;  Picks audio or data from $6A bit 0 - set_mode_cdda or set_mode_cdrom, with
;  $B7 bit 4 tracking which - then clears the servo state bits, empties the
;  TOC with toc_table_clear, answers the host, and sets the sequence selector
;  $61 to $82.
;==========================================================================
disc_mode_apply:
                brset   0,disc_present,disc_mode_apply_step1
                bclr    4,dec_ctrl
                jsr     set_mode_cdda
                bra     disc_mode_apply_step2

disc_mode_apply_step1:
                bset    4,dec_ctrl
                jsr     set_mode_cdrom

disc_mode_apply_step2:
                bclr    6,gain_flags
                bset    2,gain_flags
                bclr    7,op_flags
                bclr    3,op_flags
                bclr    7,drive_flags
                jsr     toc_table_clear
                jsr     ext_reply_tail
                lda     #$82
                sta     seq_timer
                rts

;==========================================================================
;  Start the auto-gain phase of spin-up
;  ------------------------------------
;  Sets the servo sequence selector $61 to $41, sends $11, steps the sequence
;  counter, loads the fixed auto-gain argument and sends $38, then runs
;  autogain_setup_a.  The call to fault_halt after that is the abnormal exit -
;  on the normal path fault_halt returns immediately - and what follows sets
;  the step to $0A and the timer to $5D.
;==========================================================================
autogain_begin:
                bclr    7,gain_flags
                bset    3,gain_flags
                lda     #$41
                sta     seq_timer
                lda     #$11
                jsr     servo_send
                inc     seq_step

subq_read_tail4:
                jsr     autogain_arg_preset
                lda     #$38
                jsr     servo_send24
                bset    6,op_flags
                jsr     autogain_setup_a
                jsr     fault_halt
                lda     #$0A
                sta     seq_step
                bset    1,disc_flags
                lda     #$5D
                sta     timer_75
                jmp     autogain_begin_tail

;==========================================================================
;  Switch speed
;  ------------
;  set_speed_double sends function spec $9B with DSPB set and set_speed_single
;  sends it clear, which is the CXD2545's double-speed bit per the datasheet.
;  They are steps 11 and 13 of the start-up sequence, so the speed is chosen
;  after tracking is already up.
;==========================================================================
set_speed_double:
                lda     #$9F
                ldx     #$10
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jsr     servo_send24
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     dec_write
                ldx     #$10
                stx     PORTE
                clra
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                bset    1,dec_ctrl
                ldx     #$07
                stx     PORTE
                lda     dec_ctrl
                jsr     dec_write
                ldx     #$03
                stx     PORTE
                lda     dec_mode_shadow
                jsr     dec_write
                bset    0,dec_ctrl0A
                ldx     #$0A
                stx     PORTE
                lda     dec_ctrl0A
                jsr     dec_write
                bclr    0,dec_ctrl0A
                rts

;==========================================================================
;  Single speed
;  ------------
;  Sends function spec $9B with DSPB clear.  set_speed_double sends the same
;  command with it set; the datasheet gives that bit as the double-speed
;  select.
;
;  It is step 13 of the start-up sequence, and speed_task also forces it while
;  waiting for a lead-in - a lead-in is easier to read slowly, so the firmware
;  gives up speed to get the data.
;==========================================================================
set_speed_single:
                lda     #$9B
                ldx     #$10
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jsr     servo_send24
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     dec_write
                bclr    3,PORTC
                ldx     #$10
                stx     PORTE
                clra
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                bclr    1,dec_ctrl
                ldx     #$07
                stx     PORTE
                lda     dec_ctrl
                jsr     dec_write
                ldx     #$03
                stx     PORTE
                lda     dec_mode_shadow
                jsr     dec_write
                bset    0,dec_ctrl0A
                ldx     #$0A
                stx     PORTE
                lda     dec_ctrl0A
                jsr     dec_write
                bclr    0,dec_ctrl0A
                rts

seq_run_dispatch_tail1:
                brset   7,drive_mode,set_speed_single_ret1
                brset   6,seek_flags,set_speed_single_ret1
                brset   5,seek_flags,set_speed_single_ret1
                lda     #$0D
                sta     seq_step
                lda     #$96
                sta     seq_timer
                jsr     set_speed_single

set_speed_single_ret1:
                rts

seq_run_dispatch_tail2:
                brclr   7,drive_mode,set_speed_single_ret2
                brset   6,seek_flags,set_speed_single_ret2
                brset   5,seek_flags,set_speed_single_ret2
                lda     #$0B
                sta     seq_step
                lda     #$96
                sta     seq_timer
                jsr     set_speed_double

set_speed_single_ret2:
                rts

;==========================================================================
;  Step 13's run handler:  set the decoder mode once GFS is good
;  -------------------------------------------------------------
;  Selects GFS on the SENS multiplexer by shifting $A0 out without a latch,
;  then returns immediately unless SENS reads high - so nothing below happens
;  until the servo has frame sync.
;
;  With sync established it sets the decoder's mode from the disc: dec_ctrl bit
;  4 and set_mode_cdrom when disc_present bit 0 says there is a data disc,
;  otherwise bit 4 clear and set_mode_cdda.
;
;  Reached only from tbl_seq_run as step 13's handler, whose matching done
;  entry is set_speed_single.  set_mode_on_gfs_x2 is the same routine for step
;  11, which pairs with set_speed_double; the only difference between the two
;  is that the step 11 version also raises PORTC bit 3.
;==========================================================================
set_mode_on_gfs:
                lda     #$A0
                jsr     servo_shift
                brclr   7,PORTB,set_mode_on_gfs_ret
                brclr   0,disc_present,set_mode_on_gfs_step1
                bset    4,dec_ctrl
                jsr     set_mode_cdrom
                bra     set_mode_on_gfs_step2

set_mode_on_gfs_step1:
                bclr    4,dec_ctrl
                jsr     set_mode_cdda

set_mode_on_gfs_step2:
                bset    5,read_flags
                lda     #$3C
                sta     timer_0229
                lda     #$0A
                sta     seq_step
                clr     seq_timer

set_mode_on_gfs_ret:
                rts

;==========================================================================
;  Step 11's run handler:  the same, at double speed
;  -------------------------------------------------
;  Identical to set_mode_on_gfs above except for one extra instruction, `bset
;  3,PORTC`, before the disc test.  Step 11's done entry is set_speed_double
;  where step 13's is set_speed_single, so this is the double-speed half of the
;  pair.
;==========================================================================
set_mode_on_gfs_x2:
                lda     #$A0
                jsr     servo_shift
                brclr   7,PORTB,set_mode_on_gfs_x2_ret
                bset    3,PORTC
                brclr   0,disc_present,set_mode_on_gfs_x2_step1
                bset    4,dec_ctrl
                jsr     set_mode_cdrom
                bra     set_mode_on_gfs_x2_step2

set_mode_on_gfs_x2_step1:
                bclr    4,dec_ctrl
                jsr     set_mode_cdda

set_mode_on_gfs_x2_step2:
                bset    5,read_flags
                lda     #$3C
                sta     timer_0229
                lda     #$0C
                sta     seq_step
                clr     seq_timer

set_mode_on_gfs_x2_ret:
                rts

;==========================================================================
;  Step 16
;  -------
;  Clears PORTC bit 3 and advances only if drive_flags bit 3 says an
;  operation is in progress.  It is both the run and the done handler for its
;  step, so it behaves the same whether the timer has expired or not.
;==========================================================================
seq_step16:
                bclr    3,PORTC
                brclr   3,drive_flags,seq_step16_ret
                lda     #$7D
                sta     seq_timer
                inc     seq_step

seq_step16_ret:
                rts

;==========================================================================
;  Brake the spindle
;  -----------------
;  Sends $EA, CLV BRAKE - the reverse kick - and then tests XBUSY on PORTB
;  bit 7.  If the auto-sequencer has gone idle the braking stage of the
;  start-up sequence is finished and it falls into that stage's done handler.
;==========================================================================
spindle_brake:
                lda     #$EA
                clr     servo_arg0
                clr     servo_arg1
                jsr     servo_send24
                brclr   7,PORTB,seq_step17_done
                rts

;==========================================================================
;  Step 17 done
;  ------------
;  Recomputes seq_timer from itself:
;
;      lda seq_timer / eor #$FF / sec / sbc #$82 / lsra
;
;  SBC on this core subtracts the carry as well, so with sec that is minus
;  $83, and the whole expression is ($FF - timer - $83) / 2 - which for a
;  timer below $7C is (124 - timer) / 2.  The inc that follows guarantees it
;  is never left at zero.
;
;  So the step after braking is given an interval that *shrinks* as the
;  braking step takes longer, and lengthens when the brake finished early.
;  Deriving one delay from another is unusual here; every other step loads a
;  constant.
;
;  Worth noting that the expression is only meaningful while timer is below
;  $7C - above that the subtraction wraps - but seq_step17_done is only
;  reached once XBUSY says the brake has finished, by which point it is.
;==========================================================================
seq_step17_done:
                lda     seq_timer
                eor     #$FF
                sec
                sbc     #$82
                lsra
                sta     seq_timer
                bne     seq_step17_done_step
                inc     seq_timer

seq_step17_done_step:
                jsr     servo_all_off
                inc     seq_step
                rts

;==========================================================================
;  Step 18: the sequence is finished
;  ---------------------------------
;  Clears seq_step so the engine stops, stops the spindle, drops back to
;  single speed, clears the frame-sync status bit and two audio flags, and
;  calls op_complete with code 2 so the host is told the operation has ended.
;
;  This is the only ordinary exit from the start-up sequence; seq_abort is the
;  other, and it is a failure.
;==========================================================================
seq_step18_done:
                clr     seq_step
                jsr     clv_stop
                jsr     set_speed_single
                bclr    6,read_flags
                bclr    1,status
                bclr    2,servo_flags
                lda     #$02
                jsr     op_complete
                bclr    7,audio_flags
                bclr    6,audio_flags
                clr     timer_69
                jmp     sled_home

;==========================================================================
;  Give up while starting
;  ----------------------
;  Only acts past step 8 of the start-up sequence.  Raises seek error 4 and
;  stops the audio - the failure path for a disc that focused and span up but
;  never produced a readable position.
;==========================================================================
timer_task_72:
                lda     timer_72
                beq     timer_task_72_ret
                dec     timer_72
                bne     timer_task_72_ret
                lda     seq_step
                beq     timer_task_72_ret
                cmp     #$08
                bcc     timer_task_72_ret
                jsr     send_seek_error_04
                jmp     audio_stop

timer_task_72_ret:
                rts

;==========================================================================
;  Dead:  a CD-ROM mode entry
;  --------------------------
;  Four conditions - TOC valid, servo_flags bit 6, $B1 bit 0, and the start-up
;  sequence past step 10 - then sets $B7 bit 4, calls set_mode_cdrom and
;  writes $01 to decoder register $0A.  Unreachable.
;==========================================================================
dead_mode_setup:
                brclr   7,drive_flags,dead_mode_setup_ret
                brclr   6,subq_ctladr,dead_mode_setup_ret
                brclr   0,dec_reg01,dead_mode_setup_ret
                lda     seq_step
                cmp     #$0A
                bcs     dead_mode_setup_ret
                bset    4,dec_ctrl
                jsr     set_mode_cdrom
                ldx     #$0A
                stx     PORTE
                lda     #$01
                jsr     dec_write

dead_mode_setup_ret:
                rts

;==========================================================================
;  Watch for the playing steps
;  ---------------------------
;  Tests whether seq_step has reached $0A or $0C - the two steps that mean the
;  drive is tracking - for the routines that need to know that without caring
;  how it got there.
;==========================================================================
seq_step_watch:
                lda     seq_step
                cmp     #$0A
                beq     seq_step_watch_step1
                cmp     #$0C
                bne     seq_step_watch_step2

seq_step_watch_step1:
                brset   4,seek_flags,seq_step_watch_step2

seq_step_watch_step2:
                brset   3,servo_flags,seq_step_watch_step6
                lda     seq_step
                cmp     #$06
                bcs     seq_step_watch_step6
                cmp     #$10
                bcc     seq_step_watch_step6
                brset   4,seek_flags,seq_step_watch_step5
                brset   0,servo_flags,seq_step_watch_step5
                lda     timer_71
                beq     seq_step_watch_step6
                dec     timer_71
                bne     seq_step_watch_step6
                jsr     clv_stop
                jsr     send_seek_error_04
                lda     subq_phase
                cmp     #$01
                bne     seq_step_watch_step3
                brclr   7,drive_flags,seq_step_watch_step4

seq_step_watch_step3:
                jmp     audio_stop

seq_step_watch_step4:
                jmp     seq_abort

seq_step_watch_step5:
                lda     #$7D
                sta     timer_71
                jmp     seq_step_watch_step6

seq_step_watch_step6:
                brset   3,servo_flags,seq_step_watch_ret
                lda     seq_step
                cmp     #$0A
                bcs     seq_step_watch_ret
                cmp     #$10
                bcc     seq_step_watch_ret
                brset   4,seek_flags,seq_step_watch_ret
                lda     timer_74
                beq     seq_step_watch_ret
                dec     timer_74
                bne     seq_step_watch_ret
                jsr     send_seek_error_04
                lda     subq_phase
                cmp     #$01
                bne     seq_step_watch_step7
                brclr   7,drive_flags,seq_step_watch_step8

seq_step_watch_step7:
                jmp     audio_stop

seq_step_watch_step8:
                jmp     seq_abort

seq_step_watch_ret:
                rts

;==========================================================================
;  Did focus catch?
;  ----------------
;  Addresses register $5 with servo_shift to put FOK on SENS, then reads
;  PORTB bit 7.  If focus is good it carries on; if not it counts timer_73
;  down and calls retry_count when it expires.
;
;  The recovery depends on how far the start-up sequence got.  At steps 8 and
;  9 it either bumps toc_scratch4 and resets one coefficient table or re-runs
;  servo_cfg_a; past step $11 it goes a different way again.  This is the
;  routine that decides a disc is unreadable, and it is the only caller of
;  retry_count.
;==========================================================================
focus_ok_check:
                lda     seq_step
                cmp     #$06
                bcs     focus_ok_check_loop
                lda     #$50
                jsr     servo_shift
                brset   7,PORTB,focus_ok_check_step7
                lda     timer_73
                beq     focus_ok_check_loop
                dec     timer_73
                bne     focus_ok_check_loop
                jsr     retry_count
                brset   4,drive_flags,focus_ok_check_loop
                lda     seq_step
                cmp     #$08
                beq     focus_ok_check_step1
                cmp     #$09
                bne     focus_ok_check_step3

focus_ok_check_step1:
                brclr   6,gain_flags,focus_ok_check_step2
                brset   7,op_flags,focus_ok_check_step3
                lda     toc_scratch4
                cmp     #$01
                bcc     focus_ok_check_step2
                inca
                sta     toc_scratch4
                jsr     servo_state_reset
                bra     focus_ok_check_step3

focus_ok_check_step2:
                jsr     servo_cfg_a

focus_ok_check_step3:
                lda     seq_step
                cmp     #$11
                beq     focus_ok_check_step6
                bcc     focus_ok_check_loop
                lda     #$BB
                sta     arg_index
                lda     seq_step
                cmp     #$06
                beq     focus_ok_check_step4
                cmp     #$07
                bne     focus_ok_check_step5

focus_ok_check_step4:
                lda     timer_72
                sta     arg_index

focus_ok_check_step5:
                brset   6,drive_flags,focus_ok_check_loop
                jsr     tracking_monitor
                lda     arg_index
                sta     timer_72

focus_ok_check_loop:
                rts

focus_ok_check_step6:
                lda     #$01
                sta     seq_timer
                inc     seq_step
                rts

focus_ok_check_step7:
                lda     timer_73
                cmp     #$20
                beq     focus_ok_check_loop
                inc     timer_73
                rts

;==========================================================================
;  Count a retry
;  -------------
;  Increments the retry counter and sets drive_flags bit 4 when it runs out,
;  which is what focus_ok_check tests to decide a disc is unreadable.  Its
;  only caller.
;==========================================================================
retry_count:
                bclr    4,drive_flags
                lda     #$12
                sta     timer_77
                inc     retry_counter
                lda     retry_counter
                cmp     #$0A
                bcc     retry_count_reject
                rts

retry_count_reject:
                jsr     send_seek_error_04
                brset   7,drive_flags,retry_count_step
                jsr     seq_abort
                rts

retry_count_step:
                bset    4,drive_flags
                clr     seq_step
                jsr     clv_stop
                jmp     audio_stop

;==========================================================================
;  Wait for the seek to arrive
;  ---------------------------
;  Counted down by timer_62 and stepped through by seek_flags bits 4, 5 and 6,
;  which is why those three are set together by seek_execute.
;
;  While settling it sends $13 and $31 - a tighter tracking gain - and when
;  the timer expires it goes back to $11 and $31.  Bit 5 takes a different
;  path that addresses register $4 to read XBUSY and waits for the
;  auto-sequencer, and on arrival it restores the decoder's mode from
;  disc_present, exactly as servo_on does.
;
;  This is the routine that sends a seek's second reply, so a seek that
;  never settles leaves the host waiting until seek_progress gives up.
;==========================================================================
seek_settle:
                lda     timer_62
                beq     seek_settle_ret1
                brclr   4,seek_flags,seek_settle_ret1
                dec     timer_62
                bne     seek_settle_step1
                brset   5,seek_flags,seek_settle_step4
                brset   6,seek_flags,seek_settle_step9
                bclr    4,seek_flags
                lda     #$11
                jsr     servo_send
                lda     #$31
                jmp     servo_send

seek_settle_step1:
                brset   5,seek_flags,seek_settle_step3
                brset   6,seek_flags,seek_settle_step2
                brclr   2,servo_flags,seek_settle_ret1
                lda     #$13
                jsr     servo_send
                lda     #$31
                jmp     servo_send

seek_settle_ret1:
                rts

seek_settle_step2:
                jmp     seek_settle_step11

seek_settle_step3:
                lda     #$40
                jsr     servo_shift
                lda     #$7D
                jsr     delay_acc
                brset   7,PORTB,seek_settle_step4
                rts

seek_settle_step4:
                jsr     autoseq_wait
                brset   3,audio_flags,seek_settle_step6
                brclr   0,disc_present,seek_settle_step5
                bset    4,dec_ctrl
                jsr     set_mode_cdrom
                bra     seek_settle_step6

seek_settle_step5:
                bclr    4,dec_ctrl
                jsr     set_mode_cdda

seek_settle_step6:
                jsr     clv_mode_pick
                bclr    2,servo_flags
                bclr    5,seek_flags
                lda     seek_tmp
                beq     seek_settle_step8
                dec     seek_tmp
                beq     seek_settle_step7
                jmp     seek_execute_tail2

seek_settle_step7:
                lda     #$04
                sta     timer_62
                brset   3,drive_state,seek_settle_ret2

seek_settle_step8:
                lda     #$40
                sta     timer_62

seek_settle_ret2:
                rts

seek_settle_loop:
                jmp     seek_settle_step15

seek_settle_step9:
                lda     sector_hi
                bne     seek_settle_loop
                lda     #$17
                jsr     servo_send
                lda     #$31
                jsr     servo_send
                lda     #$25
                jsr     servo_send
                jsr     clv_mode_pick
                clr     timer_68
                lda     #$40
                sta     timer_62
                bclr    6,seek_flags
                bclr    2,servo_flags
                bset    5,read_flags
                lda     #$3C
                sta     timer_0229
                brset   0,drive_state,seek_settle_step10
                brclr   1,drive_state,seek_settle_ret3

seek_settle_step10:
                jmp     drive_reset_state

seek_settle_ret3:
                rts

seek_settle_step11:
                ldx     sector_hi
                beq     seek_settle_ret4
                lda     #$C5
                jsr     servo_shift
                lda     #$7D
                jsr     delay_acc
                brset   7,seek_flags,seek_settle_step12
                brclr   7,PORTB,seek_settle_ret4
                bset    7,seek_flags
                bra     seek_settle_step13

seek_settle_step12:
                brset   7,PORTB,seek_settle_ret4
                bclr    7,seek_flags

seek_settle_step13:
                dec     sector_hi
                beq     seek_settle_tail
                lda     #$20
                sta     timer_62

seek_settle_ret4:
                rts

seek_settle_tail:
                lda     #$20
                jsr     servo_send
                lda     #$3E
                clrx
                stx     servo_arg0
                stx     servo_arg1
                jsr     servo_send24
                lda     #$3C
                clrx
                stx     servo_arg0
                ldx     #$80
                stx     servo_arg1
                jsr     servo_send24
                lda     #$17
                jsr     servo_send
                lda     #$30
                jsr     servo_send
                lda     #$22
                brclr   3,seek_flags,seek_settle_step14
                inca

seek_settle_step14:
                jsr     servo_send
                lda     #$11
                sta     timer_62
                rts

seek_settle_step15:
                bclr    4,seek_flags
                bclr    6,seek_flags
                lda     #$03
                sta     recovery_code
                clr     seq_step
                lda     #$3C
                clrx
                stx     servo_arg0
                ldx     #$80
                stx     servo_arg1
                jsr     servo_send24
                lda     #$3E
                clrx
                stx     servo_arg0
                stx     servo_arg1
                jsr     servo_send24
                jsr     clv_stop
                jmp     sled_home

;==========================================================================
;  Peak level
;  ----------
;  peak_level_read takes a reading through the averaging registers and
;  peak_level_task paces it from the tick.  The reading is what decides
;  whether a disc is marginal enough to warrant re-reading.
;==========================================================================
peak_level_task:
                brclr   3,op_flags,peak_level_task_ret
                jsr     peak_level_read
                brset   5,op_flags,peak_level_task_step
                jmp     peak_level_task_tail1

peak_level_task_step:
                jmp     peak_level_task_tail2

peak_level_task_ret:
                rts

;==========================================================================
;  Notice that the drive has stopped making progress
;  -------------------------------------------------
;  Called from task_tick, so it runs on the scheduler's divider rather than
;  the main loop.  timer_63 counts down and nothing happens until it reaches
;  zero, which makes this a periodic check with a $50-tick period.
;
;  On expiry it clears the three top status bits, reloads the timer, and then
;  tests whether the drive is somewhere it should not have stayed: servo_flags
;  bit 0 set, the start-up sequence parked at step 10 or step 12, and
;  seek_flags bit 6 clear.  Steps 10 and 12 are both seq_run_dispatch - the
;  no-op - so they are exactly the steps that do nothing on their own and can
;  only be left by something else happening.
;
;  When it finds that, it clears recovery_code and restarts with $28, or $0A
;  if audio_flags bit 1 is set.  So this is the timeout that unsticks a
;  start-up sequence waiting on an event that never came.
;==========================================================================
stuck_recovery_tick:
                lda     timer_63
                beq     stuck_recovery_tick_ret1
                dec     timer_63
                bne     stuck_recovery_tick_ret1
                brset   4,drive_state,stuck_recovery_tick_step1

stuck_recovery_tick_step1:
                jmp     stuck_recovery_tick_step2

stuck_recovery_tick_ret1:
                rts

stuck_recovery_tick_step2:
                bclr    7,status
                bclr    6,status
                bclr    5,status
                lda     #$50
                sta     timer_63
                brclr   0,servo_flags,stuck_recovery_tick_ret2
                lda     seq_step
                cmp     #$0A
                beq     stuck_recovery_tick_step3
                cmp     #$0C
                bne     stuck_recovery_tick_ret2

stuck_recovery_tick_step3:
                brset   6,seek_flags,stuck_recovery_tick_ret2
                clr     recovery_code
                lda     #$28
                brset   1,audio_flags,stuck_recovery_tick_step4
                jsr     dec_ctrl_update
                lda     #$0A

stuck_recovery_tick_step4:
                jmp     seek_execute_loop3

stuck_recovery_tick_ret2:
                rts

stuck_recovery_tick_tail:
                clr     timer_63
                lda     #$04
                sta     drive_state
                lda     #$A0
                ldx     #$40
                stx     servo_arg0
                jsr     servo_send16
                brclr   1,audio_flags,stuck_recovery_tick_step5
                jmp     drive_state_0C

stuck_recovery_tick_step5:
                jsr     dec_ctrl_update
                rts

;==========================================================================
;  Track-to-track moves while playing
;  ----------------------------------
;  Puts GFS on SENS, then acts only at seq_step $0A or $0C.  audio_flags bits
;  5, 6 and 7 are private to this routine - no other code touches them - and
;  they sequence the move: start the jump, wait, confirm.
;==========================================================================
audio_track_move:
                brset   3,servo_flags,audio_track_move_loop2
                lda     #$A0
                jsr     servo_shift
                lda     seq_step
                cmp     #$0A
                beq     audio_track_move_step1
                cmp     #$0C
                beq     audio_track_move_step1
                rts

audio_track_move_step1:
                brset   5,audio_flags,audio_track_move_step4
                brset   6,audio_flags,audio_track_move_step6
                brclr   7,audio_flags,audio_track_move_step2
                jmp     audio_track_move_step7

audio_track_move_step2:
                brset   7,PORTB,audio_track_move_loop1
                lda     timer_022A
                beq     audio_track_move_step3
                deca
                beq     audio_track_move_step3
                sta     timer_022A
                bra     audio_track_move_loop2

audio_track_move_loop1:
                lda     #$10
                sta     timer_022A
                bra     audio_track_move_loop2

audio_track_move_step3:
                brset   5,read_flags,audio_track_move_loop2
                brset   4,seek_flags,audio_track_move_loop2
                lda     #$13
                jsr     servo_send
                lda     #$31
                jsr     servo_send
                jsr     sled_volt_0
                lda     #$26
                jsr     servo_send
                bset    5,audio_flags
                bclr    2,servo_flags
                lda     #$64
                sta     timer_69

audio_track_move_loop2:
                rts

audio_track_move_step4:
                brclr   7,PORTB,audio_track_move_step5
                bclr    5,audio_flags
                clr     timer_69
                lda     #$11
                jsr     servo_send
                lda     #$31
                jsr     servo_send
                jsr     sled_volt_9
                lda     #$25
                jsr     servo_send
                bra     audio_track_move_loop1

audio_track_move_step5:
                dec     timer_69
                bne     audio_track_move_loop2
                jsr     sled_volt_0
                lda     #$22
                jsr     servo_send
                bset    6,audio_flags
                bclr    5,audio_flags
                bclr    2,servo_flags
                lda     #$C8
                sta     timer_69
                rts

audio_track_move_step6:
                dec     timer_69
                bne     audio_track_move_loop2
                lda     #$17
                jsr     servo_send
                lda     #$31
                jsr     servo_send
                jsr     sled_volt_9
                lda     #$25
                jsr     servo_send
                bclr    6,audio_flags
                lda     #$C8
                sta     timer_69
                bset    7,audio_flags
                rts

audio_track_move_step7:
                brset   7,PORTB,audio_track_move_step8
                dec     timer_69
                bne     audio_track_move_loop2

audio_track_move_step8:
                clr     timer_69
                bclr    7,audio_flags
                jmp     audio_track_move_loop1
                db      $81

;==========================================================================
;  Sled move voltage
;  -----------------
;  Four presets that differ in exactly one nibble.  Each sends the three-byte
;  servo command $AA, $4n, $37 - register 3 - with n being 0, 6, 7 or 9.
;
;  They are four routines rather than one with a parameter because each is
;  called by name from a different place; sled_volt_0 is the one that spells
;  the command out in full, and the other three fall into send_sled_volt for
;  the last two bytes.
;==========================================================================
sled_volt_0:
                lda     #$37
                ldx     #$40
                stx     servo_arg0
                ldx     #$AA
                stx     servo_arg1
                jmp     servo_send24

;==========================================================================
;  The authentication verdict
;  --------------------------
;  The only writer of disc_flags bits 0, 6 and 7, and so the place the region
;  check is actually decided.
;
;  It will not start until disc_flags bit 1 is set, which avrg_read does - so
;  the firmware waits until the disc is spinning and readable before judging
;  it.  Then timer_75 counts down and there are three ways out:
;
;    auth_flags bit 2 set first   bit 7 clear          matched
;    the timer expires first      bit 7 SET            did not authenticate
;    not ready, or op_flags 2     bit 6 set            a different failure
;
;  All three converge on setting bit 0 and clearing bit 1, then call
;  auth_disable to switch the state machine off - so the check happens once
;  per disc, on a deadline, and then stops.
;
;  cmd_readn and cmd_reads are the only routines that act on bit 7, and
;  resp_push_status_x reports it to the host through GetID.  The one bypass is
;  unlock_flags bit 7, which command $56 sets.
;
;  docs/region.md follows the whole chain.
;==========================================================================
timer_task_75:
                brset   0,disc_flags,timer_task_75_ret
                brset   2,op_flags,timer_task_75_step2
                brset   6,drive_flags,timer_task_75_step2
                brclr   1,disc_flags,timer_task_75_ret
                lda     timer_75
                beq     timer_task_75_ret
                dec     timer_75
                beq     timer_task_75_step3
                brclr   2,auth_flags,timer_task_75_ret
                bclr    7,disc_flags
                bclr    6,disc_flags
                bclr    4,disc_flags

timer_task_75_loop:
                bclr    1,disc_flags
                bset    0,disc_flags
                brclr   2,read_flags,timer_task_75_step1
                jsr     drive_restart

timer_task_75_step1:
                jsr     auth_sce_config
                lda     pending_op
                cmp     #$06
                bne     timer_task_75_ret
                lda     #$00
                sta     pending_op
                bset    7,req_flags
                bset    6,req_flags

timer_task_75_ret:
                rts

timer_task_75_step2:
                bclr    7,disc_flags
                bset    6,disc_flags
                bclr    4,disc_flags
                bra     timer_task_75_loop

timer_task_75_step3:
                bset    7,disc_flags
                bclr    6,disc_flags
                bra     timer_task_75_loop

;==========================================================================
;  Restart after a failure
;  -----------------------
;  Clears the two read_flags bits that steer Sub Q frames to the TOC reader,
;  both audio flags and op_flags bit 1, puts the state back to $02, and
;  re-applies the audio settings.
;
;  So it forgets what the drive was doing but keeps the disc spinning, which
;  is the difference between this and drive_start.
;==========================================================================
drive_restart:
                bclr    2,read_flags
                bclr    3,read_flags
                bclr    1,audio_flags
                bclr    0,audio_flags
                bclr    1,op_flags
                lda     #$02
                sta     drive_state
                jmp     audio_apply

;==========================================================================
;  Hold off while settled
;  ----------------------
;  Counts down except in state $14, so a settled drive keeps the timer
;  suspended rather than letting it expire.
;==========================================================================
timer_task_76:
                lda     timer_76
                beq     timer_task_76_step
                lda     drive_state
                cmp     #$14
                beq     timer_task_76_step
                dec     timer_76
                bne     timer_task_76_ret

timer_task_76_step:
                bclr    5,servo_flags
                clr     timer_76

timer_task_76_ret:
                rts

;==========================================================================
;  Clear a transient flag
;  ----------------------
;  Counts down and clears audio_flags bit 4 when it reaches zero, or
;  immediately if it was already zero.
;==========================================================================
timer_task_66:
                lda     timer_66
                beq     timer_task_66_step
                dec     timer_66
                bne     timer_task_66_ret

timer_task_66_step:
                bclr    4,audio_flags

timer_task_66_ret:
                rts

;==========================================================================
;  Bring the spindle down in two stages
;  ------------------------------------
;  From task_tick, while $4B bit 6 is set.  It counts $0228 down and acts twice
;  on the way: at $9F it sends $E8, and at zero it clears the flag and sends
;  $E0, the stop.
;
;  Letting the disc coast through one CLV mode before stopping it is gentler
;  than braking from speed, and the two thresholds out of one counter is how
;  that is sequenced without a second timer.
;==========================================================================
spindle_spindown_tick:
                brclr   6,tick_flag,spindle_spindown_tick_ret
                lda     save_228
                deca
                sta     save_228
                beq     spindle_spindown_tick_step2
                cmp     #$9F
                beq     spindle_spindown_tick_step1

spindle_spindown_tick_ret:
                rts

spindle_spindown_tick_step1:
                lda     #$E8
                clr     servo_arg0
                clr     servo_arg1
                jmp     servo_send24

spindle_spindown_tick_step2:
                bclr    6,tick_flag
                lda     #$E0
                clr     servo_arg0
                clr     servo_arg1
                jmp     servo_send24

;==========================================================================
;  Stop the disc
;  -------------
;  Counts timer_68 down and sends $E0, CLV STOP, when it reaches zero.  The
;  delay is there because the stop has to come after the brake has had time
;  to work.
;==========================================================================
spindle_stop:
                lda     timer_68
                beq     spindle_stop_ret
                dec     timer_68
                bne     spindle_stop_ret
                lda     #$E0
                clr     servo_arg0
                clr     servo_arg1
                jsr     servo_send24

spindle_stop_ret:
                rts

;==========================================================================
;  Sled span timer
;  ---------------
;  On expiry it divides the measured span to get a step size, through divide,
;  and sets op_flags bit 5.  One of the two timers in the $0100 block.
;==========================================================================
timer_task_010F:
                brset   5,op_flags,timer_task_010F_ret
                lda     timer_010F
                deca
                sta     timer_010F
                bne     timer_task_010F_ret
                lda     toc_table
                sta     arg_b0
                lda     toc_entry_hi
                sta     servo_tmp
                lda     toc_scratch1
                sta     arg_b1
                jsr     divide
                lda     arg_b0
                lda     #$FF
                sta     ext_param_buf
                clra
                sta     toc_scratch1
                sta     toc_table
                sta     toc_entry_hi
                bset    5,op_flags

timer_task_010F_ret:
                rts

;==========================================================================
;  Dead:  a servo start with a timeout
;  -----------------------------------
;  Sends CLVS ($EE), $20, waits 100 ticks, runs autogain_setup_b, sends $13
;  and $31, calls dead_servo_wait, then a focus value, clv_mode_pick and $25.
;
;  The shape matches start-up steps 6 and 7, which do the same bring-up with
;  the same commands - so this is the single routine those steps were split
;  out of.  Unreachable.
;==========================================================================
dead_servo_start:
                lda     #$EE
                clr     servo_arg0
                clr     servo_arg1
                jsr     servo_send24
                lda     #$20
                jsr     servo_send
                ldx     #$64
                jsr     wait_ticks
                jsr     autogain_setup_b
                lda     #$13
                jsr     servo_send
                lda     #$31
                jsr     servo_send
                jsr     dead_servo_sens_wait
                lda     arg_index
                add     #$30
                jsr     servo_send
                jsr     clv_mode_pick
                lda     #$25
                jsr     servo_send
                rts

;==========================================================================
;  Unreachable: the SENS wait inside dead_servo_start
;  --------------------------------------------------
;  Called from the first half of dead_servo_start, which is itself unreachable.
;  Clears $40 bit 4, loads $20 into both $88 and $8A with their low halves
;  zeroed, sends $01E9 offset by $30, and then spends two counters against
;  SENS: $88/$89 on every pass, bounding the whole wait, and $8A/$8B only
;  while the line is asserted, bounding how long the condition may persist.
;  Sets $40 bit 4 on the way out.
;
;  The live sens_wait family does the same thing as a called routine with the
;  limits passed in; here the limits are written into the code.
;==========================================================================
dead_servo_sens_wait:
                bclr    4,drive_flags
                lda     #$20
                sta     servo_arg0
                sta     servo_tmp
                clra
                sta     servo_arg1
                sta     arg_b0
                lda     dead_focus_arg
                add     #$30
                jsr     servo_send

dead_servo_sens_wait_loop:
                brclr   7,PORTB,dead_servo_sens_wait_step2
                lda     arg_b0
                bne     dead_servo_sens_wait_step1
                dec     arg_b0
                lda     servo_tmp
                beq     dead_servo_sens_wait_step4
                dec     servo_tmp
                bra     dead_servo_sens_wait_step2

dead_servo_sens_wait_step1:
                dec     arg_b0

dead_servo_sens_wait_step2:
                lda     servo_arg1
                bne     dead_servo_sens_wait_step3
                dec     servo_arg1
                lda     servo_arg0
                beq     dead_servo_sens_wait_ret
                dec     servo_arg0
                bra     dead_servo_sens_wait_loop

dead_servo_sens_wait_step3:
                dec     servo_arg1
                bra     dead_servo_sens_wait_loop

dead_servo_sens_wait_step4:
                bset    4,drive_flags

dead_servo_sens_wait_ret:
                rts

;==========================================================================
;  Countdown task
;  --------------
;  One byte decremented per tick, acting when it reaches zero.  The plainest
;  member of the family, and the clearest illustration of why they are all
;  separate routines: there is nothing here but the byte, so sharing the code
;  would cost a parameter to save nothing.
;==========================================================================
timer_task_77:
                lda     timer_77
                beq     timer_task_77_ret
                dec     timer_77
                bne     timer_task_77_ret
                clr     retry_counter

timer_task_77_ret:
                rts

;==========================================================================
;  Four measurements
;  -----------------
;  Runs the measurement four times and leaves the results in the cal_* bytes
;  for cal_magnitude to reduce.  Averaging by repetition rather than by
;  arithmetic.
;==========================================================================
autogain_four:
                brclr   5,tick_flag,autogain_four_ret
                brset   4,tick_flag,autogain_four_ret
                brset   3,tick_flag,autogain_four_step1
                lda     #$38
                ldx     #$08
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jsr     servo_send24
                bset    3,tick_flag
                bra     autogain_four_ret

autogain_four_step1:
                brset   2,tick_flag,autogain_four_step2
                lda     #$38
                ldx     #$80
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jsr     servo_send24
                bset    2,tick_flag
                bra     autogain_four_ret

autogain_four_step2:
                brset   1,tick_flag,autogain_four_step3
                lda     #$38
                ldx     #$20
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jsr     servo_send24
                bset    1,tick_flag
                bra     autogain_four_ret

autogain_four_step3:
                brset   0,tick_flag,autogain_four_step4
                lda     #$38
                clrx
                stx     servo_arg0
                ldx     #$10
                stx     servo_arg1
                jsr     servo_send24
                bset    0,tick_flag
                bra     autogain_four_ret

autogain_four_step4:
                jsr     autogain_setup_b
                bset    4,tick_flag

autogain_four_ret:
                rts

;==========================================================================
;  Sled retry timer
;  ----------------
;  Counts down and acts on sled_flags bit 1, which sled_step_back sets.  The
;  one timer in the family that belongs to the sled rather than to the disc.
;==========================================================================
timer_task_010E:
                brclr   1,sector_flags,timer_task_010E_ret
                lda     timer_010E
                deca
                sta     timer_010E
                bne     timer_task_010E_ret
                bclr    1,sector_flags

timer_task_010E_ret:
                rts

;==========================================================================
;  Abandon a check that has stalled
;  --------------------------------
;  From task_tick.  While $44 bit 0 is set it counts $022D down, and at zero
;  clears the bit and jumps into auth_sce_check.  Without this a disc that
;  stops part way through would leave the check armed for ever.
;==========================================================================
auth_sce_timeout:
                brclr   0,auth_flags,auth_sce_timeout_ret
                lda     auth_sce_deadline
                beq     auth_sce_timeout_ret
                deca
                sta     auth_sce_deadline
                bne     auth_sce_timeout_ret
                bclr    0,auth_flags
                jmp     sled_pos_level_minus_step2

auth_sce_timeout_ret:
                rts

;==========================================================================
;  Re-arm the check when asked
;  ---------------------------
;  From task_tick: if $44 bit 3 is set, call auth_sce_init.  The bit is how the
;  rest of the firmware requests a fresh check without having to know anything
;  about the machine's state.
;==========================================================================
auth_sce_restart_tick:
                brclr   3,auth_flags,auth_sce_restart_tick_ret
                jsr     auth_sce_init

auth_sce_restart_tick_ret:
                rts

;==========================================================================
;  Route by audio state
;  --------------------
;  A short dispatcher that picks between audio_apply and two other tails
;  depending on drive_state and the two audio_flags bits.  Called by the
;  handlers that have to leave the audio path consistent without knowing what
;  state they are in.
;==========================================================================
audio_state_check:
                lda     drive_state
                cmp     #$14
                beq     audio_state_check_tail1
                brset   1,audio_flags,audio_apply
                brset   0,audio_flags,audio_state_check_tail2

;==========================================================================
;  Start playing from the first track
;  ----------------------------------
;  Called from audio_apply.  Starts the drive if drive_state bit 0 says it is
;  not running, then clears audio_flags bit 2 if the saved track number in
;  misc_79 has caught up with the one Sub Q is reporting - the test that says
;  a pending track change has completed.
;
;  Then it sends $A0 $40 (sixteen bits, so with the latch - selecting GFS and
;  setting the mode), sets audio_flags bit 0, and hands toc_first_track with a
;  zero index to set_track_range, which opens the playable range to the whole
;  disc from its first track.
;==========================================================================
play_from_first_track:
                brclr   0,drive_state,play_from_first_track_step1
                jsr     drive_start

play_from_first_track_step1:
                brclr   2,audio_flags,play_from_first_track_step2
                lda     misc_79
                cmp     subq_tno
                bne     play_from_first_track_step2
                bclr    2,audio_flags

play_from_first_track_step2:
                lda     #$A0
                ldx     #$40
                stx     servo_arg0
                jsr     servo_send16
                bset    0,audio_flags
                lda     toc_first_track
                clrx
                jsr     set_track_range
                rts

audio_state_check_tail1:
                bset    7,status
                bclr    6,status
                bclr    5,status
                bclr    1,audio_flags
                jmp     stuck_recovery_tick_tail

audio_state_check_tail2:
                lda     #$A0
                ldx     #$40
                stx     servo_arg0
                jsr     servo_send16
                rts

;==========================================================================
;  Settle the audio state
;  ----------------------
;  Reconciles audio_flags with drive_state after something has changed one of
;  them.  In state $14 it clears the three top status bits - play, seek and
;  read - and takes a different exit entirely; otherwise it toggles the mute
;  flag, and if the drive is in state $04 with mute now set it moves to $0C.
;
;  This is the routine that makes $04 and $0C two states rather than one: the
;  difference is whether the audio path is muted.
;==========================================================================
audio_apply:
                lda     drive_state
                cmp     #$14
                beq     audio_apply_step4
                brset   0,audio_flags,audio_apply_step1
                jsr     play_from_first_track

audio_apply_step1:
                brclr   1,audio_flags,audio_apply_step2
                bclr    1,audio_flags
                bra     audio_apply_step3

audio_apply_step2:
                bset    1,audio_flags

audio_apply_step3:
                brclr   1,audio_flags,audio_apply_ret
                lda     drive_state
                cmp     #$04
                bne     audio_apply_ret
                jsr     drive_state_0C

audio_apply_ret:
                rts

audio_apply_step4:
                bclr    7,status
                bclr    6,status
                bclr    5,status
                bset    1,audio_flags
                jmp     stuck_recovery_tick_tail

;==========================================================================
;  Stop the audio path
;  -------------------
;  Clears the play and mute flags and leaves the drive muted, without touching
;  the spindle or the servos.
;
;  Called from the failure paths and from the lead-out handler - anywhere
;  playback has to end but the disc should keep turning.
;==========================================================================
audio_stop:
                brset   0,drive_state,audio_stop_step
                jsr     set_state_starting
                brclr   0,audio_flags,audio_stop_loop
                jsr     drive_reset_state

audio_stop_loop:
                jmp     playback_reset

audio_stop_step:
                jsr     set_state_starting
                jsr     drive_start
                bra     audio_stop_loop

;==========================================================================
;  Reset the playback state
;  ------------------------
;  Clears the play flags, the position, and the pending reply, without
;  touching the mechanism.  Called from every failure path that wants to leave
;  the drive spinning but forget what it was doing.
;==========================================================================
playback_reset:
                jsr     subq_phase_clear
                bclr    0,audio_flags
                bclr    1,audio_flags
                bclr    3,servo_flags
                bclr    6,auth_flags
                clra
                sta     read_min
                sta     read_sec
                sta     read_frame
                sta     track_min
                sta     track_sec
                sta     track_frame
                sta     retry_counter
                rts

;==========================================================================
;  Back to spinning up
;  -------------------
;  Puts drive_state at $02.  Called from the failure paths, so whatever went
;  wrong leaves the drive in a state the preconditions treat as "still coming
;  up" rather than as idle.
;==========================================================================
set_state_starting:
                lda     #$02
                sta     drive_state

;==========================================================================
;  Clear the activity bits
;  -----------------------
;  Clears status bits 5, 6 and 7 - read, seek and play - leaving the error and
;  motor bits alone.  The counterpart of the AND #$F2 that clears the error
;  bits.
;==========================================================================
status_clear_active:
                bclr    5,status
                bclr    6,status
                bclr    7,status
                rts

dead_track_table_tail:
                brclr   0,audio_flags,status_clear_active_step
                lda     pos_tno
                jsr     bcd_inc
                clrx
                jmp     set_track_range

status_clear_active_step:
                lda     #$01
                rts

;==========================================================================
;  Dead:  the lead-out test that went with it
;  ------------------------------------------
;  Tests gain_flags bit 5 and read_flags bit 1, then checks the four position
;  bytes at $0211-$0214 for $AA (the lead-out marker) and for all-zero, and
;  branches to dead_track_range.  Part of the same superseded cluster as
;  dead_track_next.
;==========================================================================
dead_track_check:
                brclr   5,drive_state,dead_track_check_step1
                brset   1,seek_flags,dead_track_check_step2

dead_track_check_step1:
                brclr   2,drive_state,dead_track_range
                lda     pos_tno
                cmp     #$AA
                beq     dead_track_check_step3
                lda     pos_tmin
                bne     dead_track_check_step2
                lda     pos_tsec
                bne     dead_track_check_step2
                lda     pos_index
                bne     dead_track_check_step2
                lda     pos_tno
                bne     dead_track_check_step2
                bra     dead_track_range

dead_track_check_step2:
                lda     pos_tno

dead_track_check_step3:
                clrx

;==========================================================================
;  Set the track bounds
;  --------------------
;  Stores the first and last track an operation may touch into track_lo and
;  track_hi, and moves the drive to state $20.
;==========================================================================
set_track_range:
                sta     track_lo
                bclr    1,seek_flags
                cpx     #$00
                beq     set_track_range_step
                stx     track_hi
                bset    1,seek_flags

set_track_range_step:
                bclr    1,seek_flags
                lda     #$20
                sta     drive_state
                jsr     track_seek_setup
                rts

;==========================================================================
;  Dead:  the range setter itself
;  ------------------------------
;  Compares $01C6 against servo_flags, and either reuses $01C6 or runs the
;  current value through $42D5 before falling into the live set_track_range;
;  the other path bcd_incs $01F9.  Unreachable - see dead_track_next.
;==========================================================================
dead_track_range:
                brclr   0,audio_flags,dead_track_range_step3
                lda     toc_first_track
                cmp     subq_tno
                bne     dead_track_range_step1
                lda     toc_first_track
                bra     dead_track_range_step2

dead_track_range_step1:
                lda     subq_tno
                jsr     dead_bcd_dec

dead_track_range_step2:
                clrx
                bra     set_track_range

dead_track_range_step3:
                lda     track_lo
                jsr     bcd_inc
                sta     track_lo
                rts

;==========================================================================
;  Approaching the lead-out
;  ------------------------
;  Compares the position against the lead-out time and stops playback before
;  running into it.  Forward calls it, which is why fast-forward does not run
;  off the end of the disc.
;==========================================================================
leadout_check:
                clra
                sta     arg_index
                lda     pos_tno
                cmp     #$AA
                bne     leadout_check_tail
                rts

;==========================================================================
;  Attenuate and settle
;  --------------------
;  Sends audio control $A1 with a $40 coefficient, drops the drive into state
;  $14, and arms timer_63.  Backward calls it, and so does the end of a
;  successful play, which is why $14 reads as "running, settled".
;
;  arg_index is used as a one-shot counter here: it is set to $FF, and the
;  inca that follows only reaches zero on the first pass, so seek_flags bit 3
;  is cleared exactly once.
;==========================================================================
audio_attenuate:
                lda     #$FF
                sta     arg_index

leadout_check_tail:
                clra
                brset   2,drive_state,audio_attenuate_step
                brclr   3,drive_state,audio_attenuate_ret

audio_attenuate_step:
                lda     #$A1
                ldx     #$40
                stx     servo_arg0
                jsr     servo_send16
                bclr    2,audio_flags
                lda     #$14
                sta     drive_state
                lda     #$01
                sta     timer_63
                lda     arg_index
                bset    3,seek_flags
                inca
                bne     audio_attenuate_ret
                bclr    3,seek_flags

audio_attenuate_ret:
                rts

;==========================================================================
;  Initialise the decoder
;  ----------------------
;  Walks almost the whole register file, which is what makes it recognisable.
;  Called from reset and from the handlers that have to put the decoder back
;  to a known state - Init, Play, Stop and ReadTOC.
;==========================================================================
dec_init:
                lda     #$08
                sta     dec_mode_shadow
                ldx     #$03
                stx     PORTE
                jsr     dec_write
                ldx     #$00
                stx     PORTE
                lda     #$28
                jsr     dec_write
                ldx     #$01
                stx     PORTE
                lda     #$40
                jsr     dec_write
                ldx     #$02
                stx     PORTE
                lda     #$02
                jsr     dec_write
                ldx     #$0A
                stx     PORTE
                lda     #$70
                sta     dec_ctrl0A
                jsr     dec_write
                clra
                sta     dec_ctrl0A
                ldx     #$0B
                stx     PORTE
                lda     #$FF
                jsr     dec_write
                ldx     #$09
                stx     PORTE
                lda     #$DE
                sta     dec_b8
                jsr     dec_write
                clra
                sta     level_a3
                sta     level_a4
                sta     level_a5
                ldx     #$10
                stx     PORTE
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                ldx     #$04
                stx     PORTE
                lda     #$23
                sta     level_a0
                jsr     dec_write
                inc     PORTE
                lda     #$09
                sta     level_a1
                jsr     dec_write
                inc     PORTE
                clra
                sta     level_a2
                jsr     dec_write
                ldx     #$0C
                stx     PORTE
                lda     level_a8
                jsr     dec_write
                inc     PORTE
                lda     #$40
                sta     level_a9
                jsr     dec_write
                rts

;==========================================================================
;  Decoder status, host commands and sector acceptance
;  ---------------------------------------------------
;  The fourth call of the main loop, and the busiest.  Three jobs in order:
;
;    - read the decoder's status registers and acknowledge the on-chip
;      interrupt by setting INTSTAT bit 2
;    - run dec_status_07, which dispatches whatever the decoder is reporting
;    - if dec_reg11 bit 7 says a command has arrived, run host_command_exec
;
;  Then it decides whether to accept the sector just decoded, and the
;  conditions are the same ones sector_gate applies - including the XA file
;  and channel comparison against filter_file and filter_chan, which is
;  written out twice in the ROM rather than shared.
;
;  option_flags bit 6 appears here and nowhere else useful: when clear, a
;  stalled read is retried through seek_retry; when set, it is not.  It reads
;  like a configuration bit, but nothing in this image ever writes it, so
;  whatever sets it is outside the firmware.
;==========================================================================
task_decoder:
                jsr     dec_read_status
                bset    2,INTSTAT
                jsr     dec_status_07
                brclr   7,dec_reg11,task_decoder_step1
                jsr     host_command_exec

task_decoder_step1:
                brclr   6,subq_ctladr,task_decoder_step3
                brclr   0,disc_present,task_decoder_step3
                brclr   0,req_flags,task_decoder_step2
                brset   1,req_flags,task_decoder_step2
                lda     option_flags
                and     #$40
                bne     task_decoder_step2
                bset    1,req_flags
                jsr     seek_retry

task_decoder_step2:
                bclr    0,req_flags
                brset   0,read_flags,task_decoder_step4

task_decoder_step3:
                bra     task_decoder_step10

task_decoder_step4:
                brset   3,req_flags,task_decoder_step5
                brclr   3,sector_flags,task_decoder_step10

task_decoder_step5:
                brset   4,drive_state,task_decoder_step10
                brset   2,drive_state,task_decoder_step6
                brclr   3,drive_state,task_decoder_step10

task_decoder_step6:
                brset   5,subq_flags,task_decoder_step10
                lda     recovery_code
                bne     task_decoder_step10
                brclr   2,sector_flags,task_decoder_step8
                brclr   1,dec_reg00,task_decoder_step8
                brclr   3,drive_mode,task_decoder_step7
                lda     subhdr_file
                cmp     filter_file
                bne     task_decoder_step8
                lda     subhdr_chan
                cmp     filter_chan
                bne     task_decoder_step8

task_decoder_step7:
                brclr   6,drive_mode,task_decoder_step8
                lda     option_flags
                and     #$40
                beq     task_decoder_step8
                lda     option_flags
                and     #$04
                beq     task_decoder_step8
                lda     subhdr_coding
                and     #$55
                ldx     #$1B
                stx     PORTE
                jsr     dec_write
                lda     level_aa
                ora     #$80
                ldx     #$19
                stx     PORTE
                jsr     dec_write
                bra     task_decoder_step10

task_decoder_step8:
                brclr   3,drive_mode,task_decoder_step9
                lda     option_flags
                and     #$44
                cmp     #$44
                beq     task_decoder_step10

task_decoder_step9:
                jsr     dec_wait_ready
                bra     task_decoder_step11

task_decoder_step10:
                bclr    0,read_flags

task_decoder_step11:
                brclr   0,sled_flags,task_decoder_step12
                jsr     dec_restart

task_decoder_step12:
                jsr     seek_start_check
                rts

;==========================================================================
;  The decoder's interrupt dispatcher
;  ----------------------------------
;  Register $07 reads back something quite different from what is written to
;  it: writing sets the control and mute bits, reading gives an interrupt
;  status.  This is the dispatcher for the read side - one handler per bit,
;  tested from 7 down to 0:
;
;      7  dec_filter_set
;      6  mode_from_ctladr
;      5  ret_nop1            recognised, does nothing
;      4  ret_nop2            recognised, does nothing
;      3  sector_gate
;      2  sector_read_header
;      0  warm_reset
;
;  The interrupt is acknowledged by writing the status back to register $0B
;  with bit 1 masked off, and at the end register $09 is written with $DE.
;
;  Bits 5 and 4 are the interesting part.  Each has a jsr to a bare rts, so
;  the author knew what those two conditions were and chose to ignore them,
;  rather than simply not testing for them.  Two empty slots in an otherwise
;  full dispatcher usually means the hardware reports something this firmware
;  has no use for.
;==========================================================================
dec_status_07:
                ldx     #$07
                stx     PORTE
                jsr     dec_read
                sta     dec_reg07
                beq     dec_status_07_step7
                and     #$FD
                ldx     #$0B
                stx     PORTE
                jsr     dec_write
                brclr   7,dec_reg07,dec_status_07_step1
                jsr     dec_filter_set

dec_status_07_step1:
                brclr   6,dec_reg07,dec_status_07_step2
                jsr     mode_from_ctladr

dec_status_07_step2:
                brclr   5,dec_reg07,dec_status_07_step3
                jsr     ret_nop1

dec_status_07_step3:
                brclr   4,dec_reg07,dec_status_07_step4
                jsr     ret_nop2

dec_status_07_step4:
                brclr   3,dec_reg07,dec_status_07_step5
                jsr     sector_gate

dec_status_07_step5:
                brclr   2,dec_reg07,dec_status_07_step6
                jsr     sector_read_header

dec_status_07_step6:
                brclr   0,dec_reg07,dec_status_07_step7
                jsr     warm_reset

dec_status_07_step7:
                lda     dec_reg07
                and     #$02
                sta     dec_reg07
                ldx     #$09
                stx     PORTE
                lda     #$DE
                sta     dec_b8
                jsr     dec_write
                rts

;==========================================================================
;  Load the XA filter registers
;  ----------------------------
;  Writes $23, $5D and $00 into decoder registers $04, $05 and $06, keeping a
;  copy of each.  Note the inc PORTE between writes: the address latch is
;  simply stepped on rather than reloaded, which works because the three
;  registers are consecutive.
;==========================================================================
dec_filter_set:
                ldx     #$04
                stx     PORTE
                lda     #$23
                sta     level_a0
                jsr     dec_write
                inc     PORTE
                lda     #$5D
                sta     level_a1
                jsr     dec_write
                inc     PORTE
                clra
                sta     level_a2
                jsr     dec_write
                rts

;==========================================================================
;  Audio or data?
;  --------------
;  Bit 6 of the Q channel's CONTROL nibble is the data/audio bit, and this
;  turns it into the flag the rest of the firmware tests.  One bit from the
;  disc deciding how everything downstream behaves.
;==========================================================================
mode_from_ctladr:
                brset   6,subq_ctladr,mode_from_ctladr_ret
                jsr     set_mode_cdda

mode_from_ctladr_ret:
                rts

;==========================================================================
;  Deliberately empty
;  ------------------
;  A bare rts.  ret_nop1 and ret_nop2 are the handlers for bits 5 and 4 of the
;  decoder's interrupt status - conditions the author knew about and chose to
;  ignore.  See dec_status_07.
;==========================================================================
ret_nop1:
                rts

;==========================================================================
;  Deliberately empty
;  ------------------
;  A bare rts, and the handler for bit 4 of the decoder's interrupt status.
;  ret_nop1 is the same thing for bit 3.
;
;  dec_status_07 tests both bits and calls these, rather than not testing
;  them - so the author knew what the two conditions were and chose to ignore
;  them.  Two empty slots in an otherwise full dispatcher usually mean the
;  hardware reports something the firmware has no use for.
;==========================================================================
ret_nop2:
                rts

;==========================================================================
;  Should this sector be kept?
;  ---------------------------
;  The XA filter, and the routine that confirms what Setfilter's two bytes
;  are for.  When drive_mode bit 3 is set it compares the sector's subheader
;  against them:
;
;      subhdr_file  against filter_file
;      subhdr_chan  against filter_chan
;
;  and drops the sector unless both match.  Setfilter writes those two bytes,
;  GetParam reads them back, and this is the only place they are used - which
;  settles all three.
;
;  Four other conditions have to hold first: read_flags bit 0 and
;  sector_flags bit 3 both set, subq_flags bit 5 clear, and recovery_code
;  zero.  A sector arriving during error recovery is discarded whatever its
;  subheader says.
;==========================================================================
sector_gate:
                bclr    3,dec_reg11
                brclr   0,read_flags,sector_gate_ret
                brclr   3,sector_flags,sector_gate_ret
                brset   5,subq_flags,sector_gate_ret
                lda     recovery_code
                bne     sector_gate_ret
                brclr   3,drive_mode,sector_gate_step
                lda     subhdr_file
                cmp     filter_file
                bne     sector_gate_ret
                lda     subhdr_chan
                cmp     filter_chan
                bne     sector_gate_ret

sector_gate_step:
                jsr     dec_wait_ready

sector_gate_ret:
                rts

;==========================================================================
;  Read a sector header
;  --------------------
;  Decoder registers $03 and $04 do not need the address latch moved between
;  reads - four reads in a row off $03 return four different bytes, so the
;  register either auto-increments or pops a FIFO.
;
;  Four bytes off $03 is a CD-ROM sector header, minute, second, frame and
;  mode, and the first three are each put through bcd_valid, which is what
;  you would do to a BCD timecode and to nothing else.  Register $04 then
;  gives the Mode 2 subheader: file, channel, submode and coding info.
;
;  subhdr_coding masked with $55 goes to decoder register $1B, which fits the
;  XA-ADPCM coding-info bits - mono/stereo, sample rate and bit depth sit in
;  alternating positions.
;==========================================================================
sector_read_header:
                bclr    3,sector_flags
                brclr   6,subq_ctladr,sector_read_header_ret
                brclr   1,status,sector_read_header_ret
                brclr   2,servo_flags,sector_read_header_ret
                brset   2,op_flags,sector_read_header_step1
                brclr   7,drive_flags,sector_read_header_ret
                brset   5,seek_flags,sector_read_header_ret
                bra     sector_read_header_step1

sector_read_header_ret:
                rts

sector_read_header_step1:
                ldx     #$05
                stx     PORTE
                jsr     dec_read
                sta     level_aa
                ldx     #$03
                stx     PORTE
                jsr     dec_read
                sta     hdr_min
                jsr     dec_read
                sta     hdr_sec
                jsr     dec_read
                sta     hdr_frame
                jsr     dec_read
                sta     hdr_mode
                ldx     #$00
                stx     PORTE
                jsr     dec_read
                sta     dec_reg00
                jsr     sector_mode_check
                brclr   4,drive_flags,sector_read_header_step2
                jmp     sector_read_header_step6

sector_read_header_step2:
                ldx     #$02
                stx     PORTE
                jsr     dec_read
                sta     dec_reg02
                lda     dec_reg02
                bne     sector_read_header_step6
                lda     hdr_min
                jsr     bcd_valid
                bcc     sector_read_header_step6
                lda     hdr_sec
                jsr     bcd_valid
                bcc     sector_read_header_step6
                lda     hdr_frame
                jsr     bcd_valid
                bcc     sector_read_header_step6
                jsr     sector_msf_check
                brclr   4,drive_flags,sector_read_header_step6
                jsr     sector_msf_check2
                brclr   4,drive_flags,sector_read_header_step6
                ldx     #$04
                stx     PORTE
                clrx

sector_read_header_loop:
                jsr     dec_read
                sta     subhdr_file,x
                incx
                txa
                cmp     #$04
                bne     sector_read_header_loop
                ldx     #$07
                stx     PORTE
                jsr     dec_read
                sta     level_ac
                brclr   2,level_ac,sector_read_header_step3
                bra     sector_read_header_step6

sector_read_header_step3:
                brset   6,read_flags,sector_read_header_step5
                brclr   7,subq_flags,sector_read_header_step4
                brclr   6,subq_flags,sector_read_header_step5

sector_read_header_step4:
                jsr     sector_seek_cmp2

sector_read_header_step5:
                bset    3,sector_flags
                bclr    3,req_flags
                bset    0,read_flags
                jsr     sector_header_save
                brset   0,op_flags,sector_read_header_step9
                jsr     error_recovery
                rts

sector_read_header_step6:
                brset   4,drive_state,sector_read_header_step9
                lda     recovery_code
                bne     sector_read_header_step9
                brset   2,req_flags,sector_read_header_step8
                brclr   2,sector_flags,sector_read_header_step7
                lda     option_flags
                and     #$40
                bne     sector_read_header_step8

sector_read_header_step7:
                bset    0,req_flags
                bclr    3,req_flags
                bclr    0,read_flags
                rts

sector_read_header_step8:
                bclr    0,req_flags
                bset    3,req_flags
                bset    0,read_flags
                rts

sector_read_header_step9:
                nop
                rts

;==========================================================================
;  Check the sector mode
;  ---------------------
;  Reads the mode byte from the header and decides whether the sector is the
;  kind the current drive_mode asked for.  Mode 2 Form 2 sectors have no
;  error correction, so this is also what decides whether the data is trusted.
;==========================================================================
sector_mode_check:
                bset    4,drive_flags
                brset   5,dec_reg00,sector_mode_check_ret
                brset   1,dec_reg00,sector_mode_check_step1

sector_mode_check_loop:
                brclr   3,dec_reg00,sector_mode_check_ret
                brclr   2,dec_reg00,sector_mode_check_ret
                bra     sector_mode_check_step4

sector_mode_check_step1:
                brclr   2,sector_flags,sector_mode_check_step3
                brset   0,dec_reg00,sector_mode_check_step2
                bra     sector_mode_check_loop

sector_mode_check_step2:
                brset   7,dec_reg00,sector_mode_check_step3
                brset   3,dec_reg00,sector_mode_check_step4
                rts

sector_mode_check_step3:
                brset   6,dec_reg00,sector_mode_check_ret

sector_mode_check_step4:
                bclr    4,drive_flags

sector_mode_check_ret:
                rts

;==========================================================================
;  Is this the sector we asked for?
;  --------------------------------
;  Compares the header's minute, second and frame against read_min, read_sec
;  and read_frame.  sector_msf_check2 is the same test against the other
;  position block, used when a seek is settling rather than a read running.
;==========================================================================
sector_msf_check:
                bclr    4,drive_flags
                lda     hdr_min
                sta     servo_arg0
                lda     hdr_sec
                sta     servo_arg1
                lda     hdr_frame
                sta     servo_tmp
                lda     last_hdr_min
                sta     arg_b0
                lda     last_hdr_sec
                sta     arg_b1
                lda     last_hdr_frame
                sta     arg_b2
                ldx     #$03
                jsr     msf_cmp
                bcs     sector_msf_check_step
                jsr     msf_sub
                lda     msf_res_min
                bne     sector_msf_check_step
                lda     msf_res_sec
                bne     sector_msf_check_step
                lda     msf_res_frame
                cmp     #$01
                bne     sector_msf_check_step
                bset    4,drive_flags

sector_msf_check_step:
                ldx     #$02

sector_msf_check_loop:
                lda     hdr_min,x
                sta     last_hdr_min,x
                decx
                bpl     sector_msf_check_loop
                rts

;==========================================================================
;  Compare a sector against the settling position
;  ----------------------------------------------
;  The same minute-second-frame comparison sector_msf_check performs, but
;  against the position block used while a seek is settling rather than the
;  one a read is working through.
;
;  Two routines rather than one with a parameter because each has a single
;  caller, and passing a block base would cost more than the duplication.
;==========================================================================
sector_msf_check2:
                bclr    4,drive_flags
                lda     hdr_min
                sta     servo_arg0
                lda     hdr_sec
                sta     servo_arg1
                lda     hdr_frame
                sta     servo_tmp
                lda     subq_amin
                sta     arg_b0
                lda     subq_asec
                sta     arg_b1
                lda     subq_aframe
                sta     arg_b2
                ldx     #$03
                jsr     msf_cmp
                bcc     sector_msf_check2_step1
                lda     subq_amin
                sta     servo_arg0
                lda     subq_asec
                sta     servo_arg1
                lda     subq_aframe
                sta     servo_tmp
                lda     hdr_min
                sta     arg_b0
                lda     hdr_sec
                sta     arg_b1
                lda     hdr_frame
                sta     arg_b2

sector_msf_check2_step1:
                clc
                jsr     msf_sub
                lda     msf_res_min
                bne     sector_msf_check2_ret
                lda     msf_res_sec
                beq     sector_msf_check2_step2
                cmp     #$01
                bne     sector_msf_check2_ret
                lda     msf_res_frame
                bne     sector_msf_check2_ret

sector_msf_check2_step2:
                bset    4,drive_flags

sector_msf_check2_ret:
                rts

;==========================================================================
;  Keep the sector header
;  ----------------------
;  Copies the four header bytes and the position into the last_* block, which
;  is what GetlocL returns.  Only runs when subq_flags says the Sub Q
;  position agrees, so GetlocL cannot report a header from a sector the drive
;  has since moved away from.
;==========================================================================
sector_header_save:
                ldx     #$03

sector_header_save_loop1:
                lda     hdr_min,x
                sta     last_min,x
                decx
                bpl     sector_header_save_loop1
                brclr   2,sector_flags,sector_header_save_step
                lda     hdr_mode
                cmp     #$02
                bne     sector_header_save_step
                ldx     #$03

sector_header_save_loop2:
                lda     subhdr_file,x
                sta     save_224,x
                decx
                bpl     sector_header_save_loop2
                rts

sector_header_save_step:
                clra
                sta     save_224
                sta     save_225
                sta     option_flags
                sta     save_227
                rts

host_command_exec_tail1:
                rts

;==========================================================================
;  Host command interface
;  ----------------------
;  The one place host commands are accepted.  Everything arrives through the
;  decoder, which bridges the PlayStation CPU's bus to this one:
;
;    register $11   bits 0-2 busy, bit 4 = a parameter byte is waiting
;    register $13   the command byte
;    register $12   the parameter FIFO, read until bit 4 of $11 clears
;
;  Commands are numbered $01 to $1E.  $00, $17, $18 and anything from $1F up
;  are handed to cmd_extended.  $1C (Reset) is special-cased here: it
;  acknowledges and then jumps to reset, restarting the controller.
;
;  Valid commands are checked against tbl_cmd_argcount - Test is exempt, and
;  Play accepts nought or one - then dispatched through two parallel tables
;  indexed by (cmd_code - 1) * 3.  tbl_cmd_check is *called*, and a set carry
;  rejects the command with error index 7 - $80 to the host - and
;  ;  tbl_cmd_handler is then *jumped* to,
;  so handlers return to the dispatcher's caller, not to here.
;
;  send_error is passed a bit *index*, not the code the host sees - see the
;  tbl_error_code block.  $05 is the wrong parameter count, $06 an unknown
;  command, $07 a command refused by its own check.
;==========================================================================
host_command_exec:
                ldx     #$11
                stx     PORTE
                jsr     dec_read
                sta     dec_reg11
                and     #$07
                bne     host_command_exec_tail1
                ldx     #$13
                stx     PORTE
                jsr     dec_read               ; the command byte
                sta     cmd_code
                beq     host_command_exec_reject1
                cmp     #$1C
                bne     host_command_exec_step1
                jsr     cmd_complete           ; $1C Reset: acknowledge, then restart the controller
                jmp     reset

host_command_exec_step1:
                cmp     #$17
                beq     host_command_exec_reject1
                cmp     #$18
                beq     host_command_exec_reject1
                cmp     #$1F
                bcc     host_command_exec_reject1 ; $1F and up are not commands
                clra
                sta     arg_b0

host_command_exec_loop1:
                ldx     #$11
                stx     PORTE
                jsr     dec_read
                sta     dec_reg11
                brclr   4,dec_reg11,host_command_exec_step2
                ldx     #$12
                stx     PORTE
                jsr     dec_read
                ldx     arg_b0
                sta     cmd_param0,x
                inc     arg_b0
                bra     host_command_exec_loop1

host_command_exec_reject1:
                jmp     host_command_exec_tail2

host_command_exec_step2:
                lda     arg_b0
                sta     servo_arg0
                ldx     cmd_code
                decx
                lda     cmd_code
                cmp     #$19
                beq     host_command_exec_loop2
                cmp     #$03
                beq     host_command_exec_reject2
                lda     tbl_cmd_argcount,x
                cmp     servo_arg0
                bne     host_command_exec_reject3

host_command_exec_loop2:
                lda     tbl_cmd_operation,x
                sta     pending_op
                lda     cmd_code
                lsla
                add     cmd_code
                sub     #$03
                tax
                jsr     tbl_cmd_check,x
                bcs     host_command_exec_reject4
                jmp     tbl_cmd_handler,x

host_command_exec_reject2:
                lda     servo_arg0
                cmp     #$02
                bcs     host_command_exec_loop2

host_command_exec_reject3:
                lda     #$05
                bra     host_command_exec_reject5

host_command_exec_reject4:
                lda     #$07

host_command_exec_reject5:
                jmp     send_error

;==========================================================================
;  Which commands answer twice
;  ---------------------------
;  One byte per command, indexed like the other command tables, stored in
;  pending_op when the command is accepted.  Zero for most of them; non-zero
;  marks a command whose work outlives its acknowledge:
;
;      MotorOn  1      Stop        2      Pause   1
;      Init     1      Setsession  3      SeekL   4
;      SeekP    5      GetQ        7      ReadTOC 1
;
;  Those nine are the commands that reply a second time through one of the
;  deferred pushers.  send_error clears pending_op, so a command that fails
;  does not leave a second reply pending behind it.
;==========================================================================
tbl_cmd_operation:
                db      $00,$00,$00,$00,$00,$00,$01,$02
                db      $01,$01,$00,$00,$00,$00,$00,$00
                db      $00,$03,$00,$00,$04,$05,$00,$00
                db      $00,$00,$00,$00,$07,$01

;==========================================================================
;  Expected parameter counts
;  -------------------------
;  One byte per command.  Agrees with the published host command set in all
;  thirty slots; $17's $07 is the one nonsense entry and never matters because
;  that number is rejected earlier.  docs/commands.md has the table.
;==========================================================================
tbl_cmd_argcount:
                db      $00,$03,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$02,$01,$00,$00
                db      $00,$01,$00,$01,$00,$00,$07,$00
                db      $00,$00,$00,$00,$02,$00

;--- dispatch table, 60 entries ---------------------------------------
tbl_cmd_check:
                jmp     check_always_ok
                jmp     check_ready
                jmp     check_ready
                jmp     check_playing
                jmp     check_playing
                jmp     check_ready
                jmp     check_shell
                jmp     check_shell
                jmp     check_shell
                jmp     check_always_ok
                jmp     check_ready
                jmp     check_ready
                jmp     check_shell
                jmp     check_always_ok
                jmp     check_always_ok
                jmp     check_playing_data
                jmp     check_playing
                jmp     check_session
                jmp     check_shell
                jmp     check_shell
                jmp     check_ready
                jmp     check_ready
                jmp     check_reject
                jmp     check_reject
                jmp     check_always_ok
                jmp     check_always_ok
                jmp     check_ready
                jmp     check_always_ok
                jmp     check_playing
                jmp     check_always_ok
tbl_cmd_handler:
                jmp     cmd_getstat
                jmp     cmd_setloc
                jmp     cmd_play
                jmp     cmd_forward
                jmp     cmd_backward
                jmp     cmd_readn
                jmp     cmd_motoron
                jmp     cmd_stop
                jmp     cmd_pause
                jmp     cmd_init
                jmp     cmd_mute
                jmp     cmd_demute
                jmp     cmd_setfilter
                jmp     cmd_setmode
                jmp     cmd_getparam
                jmp     cmd_getlocl
                jmp     cmd_getlocp
                jmp     cmd_setsession
                jmp     cmd_gettn
                jmp     cmd_gettd
                jmp     cmd_seekl
                jmp     cmd_seekp
                jmp     cmd_unused
                jmp     cmd_unused
                jmp     cmd_test
                jmp     cmd_getid
                jmp     cmd_reads
                jmp     cmd_reset
                jmp     cmd_getq
                jmp     cmd_readtoc

;==========================================================================
;  Command preconditions
;  ---------------------
;  The thirty entries of tbl_cmd_check all land in this one block, and it is
;  built as a fall-through cascade rather than seven separate routines.  Each
;  check tests the drive states it will accept and falls *into* check_shell,
;  which tests drive_flags bit 6 and then falls into check_always_ok:
;
;      check_playing       states $14, $20
;      check_playing_data  state $04, or req_flags bits 0-1
;      check_ready         states $04, $14, or req_flags bits 0-1
;      check_session       states $02, $0C, $20
;      check_shell         fails if the disc is not ready
;      check_always_ok     clc / rts
;      check_reject        sec / rts
;
;  So a passing check costs one or two compares and two instructions, and
;  nothing is duplicated.  A compiler would not lay it out this way; the
;  shared tail is exactly the kind of thing a person writing assembly does.
;
;  Carry is the answer: clear accepts, set makes host_command_exec reply
;  with error index 7 and never reach the handler.
;==========================================================================
check_playing:
                lda     drive_state
                cmp     #$14
                beq     check_shell
                cmp     #$20
                beq     check_shell

;==========================================================================
;  Precondition: playing and decoding
;  ----------------------------------
;  GetlocL's check, and the strictest of the five.  It accepts state $04, or
;  either of req_flags bits 0 and 1, and otherwise falls through to
;  check_session's tail rather than to check_shell - the one member of the
;  cascade that skips a step.
;
;  GetlocL returns a sector header, so it needs sectors actually being
;  decoded, not merely a disc spinning.  GetlocP has the looser check_playing
;  because Sub Q arrives whether sectors are being decoded or not.
;==========================================================================
check_playing_data:
                brset   0,req_flags,check_shell
                brset   1,req_flags,check_shell
                lda     drive_state
                cmp     #$04
                beq     check_shell
                bra     check_playing_data_tail

;==========================================================================
;  Precondition: a disc spinning
;  -----------------------------
;  The commonest of the five, used by eight commands.  Accepts states $04 and
;  $14, or either of req_flags bits 0 and 1, then falls into check_shell.
;
;  It does not accept $20 - a read or seek already in progress - so a second
;  read cannot start on top of the first.
;==========================================================================
check_ready:
                lda     drive_state
                cmp     #$14
                beq     check_shell
                brset   0,req_flags,check_shell
                brset   1,req_flags,check_shell
                lda     drive_state
                cmp     #$04
                beq     check_shell

;==========================================================================
;  Precondition: a session is set
;  ------------------------------
;  Setsession's own check.  Accepts states $02, $0C and $20 - spinning up,
;  running after recovery, or seeking - which between them are the states in
;  which a session change makes sense.
;
;  Its tail is also where check_playing_data lands, so the two share the $0C
;  test.
;==========================================================================
check_session:
                lda     drive_state
                cmp     #$02
                beq     check_shell
                cmp     #$20
                beq     check_shell

check_playing_data_tail:
                lda     drive_state
                cmp     #$0C
                beq     check_shell

;==========================================================================
;  The cascade's failure exit
;  --------------------------
;  sec / rts.  Two separate things arrive here.  The command table sends $17
;  and $18 - the two numbers with no function - straight to it, and those are
;  also refused earlier by host_command_exec, so they are rejected twice over.
;
;  But it is reached in ordinary operation too: check_shell's one instruction
;  is `brset 6,drive_flags,check_reject`, a backward branch into this block,
;  and since every other check in the cascade falls into check_shell, this is
;  the single point every "drive not ready" rejection passes through.
;
;  (An earlier note here called it unreachable, on the strength of the $17/$18
;  path alone.  That was wrong - it missed check_shell's branch.)
;==========================================================================
check_reject:
                sec
                rts

;==========================================================================
;  Precondition: the disc is ready
;  -------------------------------
;  One instruction: fail if drive_flags bit 6 is set, otherwise fall into
;  check_always_ok.
;
;  Every other check in the cascade falls into this one, so it is the common
;  condition under all of them - and seq_abort is the only thing that sets
;  that bit, which makes "not ready" mean precisely "the start-up sequence
;  gave up".
;==========================================================================
check_shell:
                brset   6,drive_flags,check_reject

;==========================================================================
;  Precondition: none
;  ------------------
;  clc / rts, the end of the cascade.  Six commands use it directly - the ones
;  that can run from any state at all, including Init and Reset, which have to
;  work when everything else is refused.
;==========================================================================
check_always_ok:
                clc
                rts

;==========================================================================
;  Getstat  ($01)
;  --------------
;  Reads the lid switch on PORTB bit 3 and clears the shell-open bit of
;  status to match, then answers.  The shortest handler there is, and the one
;  that identifies the status byte layout.
;==========================================================================
cmd_getstat:
                jsr     cmd_complete
                brset   3,PORTB,cmd_getstat_ret
                bclr    4,status

cmd_getstat_ret:
                rts

;==========================================================================
;  Setloc  ($02)
;  -------------
;  Validates all three parameters before storing them: minutes and seconds
;  must be valid BCD, seconds below $60 and frames below $75.  Any failure
;  answers error index 4 ($10, invalid parameter) and the target is
;  left alone.
;
;  target_plus2 later takes this position and adds two frames to get the
;  address actually read, which is the usual CD-ROM read-ahead.
;==========================================================================
cmd_setloc:
                lda     cmd_param1
                cmp     #$60
                bcc     cmd_setloc_reject
                ldx     #$01
                stx     arg_index

cmd_setloc_loop:
                ldx     arg_index
                lda     cmd_param0,x
                jsr     bcd_valid
                bcc     cmd_setloc_reject
                dec     arg_index
                bpl     cmd_setloc_loop
                lda     cmd_param2
                cmp     #$75
                bcc     cmd_setloc_reject
                jsr     bcd_valid
                bcc     cmd_setloc_reject
                lda     cmd_param0
                sta     loc_min
                lda     cmd_param1
                sta     loc_sec
                lda     cmd_param2
                sta     loc_frame
                bset    6,sector_flags
                jmp     cmd_complete

cmd_setloc_reject:
                lda     #$04
                jmp     send_error

;==========================================================================
;  Is A a valid BCD byte?    carry set = yes
;  ---------------------------------------
;  Worth reading carefully, because the carry convention here is the opposite
;  of the 6502's: on this core cmp sets the carry on a *borrow*, when A < M.
;
;  So "cmp #$0A / bcc" branches only when the low nibble is $A-$F, which is
;  the invalid case, and the routine falls through to test the high nibble
;  the same way.  Carry comes back set when both nibbles are digits.  Every
;  caller branches on carry clear to its error path.
;==========================================================================
bcd_valid:
                tax
                and     #$0F
                cmp     #$0A
                bcc     bcd_valid_step         ; taken only when the low nibble is $A-$F, the invalid case
                txa
                and     #$F0
                cmp     #$A0

bcd_valid_step:
                txa
                rts

;==========================================================================
;  Play  ($03)
;  -----------
;  Starts audio playback.  Rejected with error index 7 only in one case -
;  state $14 with sector_flags bit 0 set - which is a read already running.
;
;  With a parameter it plays a track number (that path leaves through
;  track_seek_setup); with none it plays from the Setloc target if one has
;  been set, and from wherever the drive is if not.  Starting from a target
;  copies it into both track_* and read_*, arms seek_flags bit 2, and moves
;  to state $20.
;==========================================================================
cmd_play:
                brclr   5,req_flags,cmd_play_step1
                lda     drive_state
                cmp     #$14
                bne     cmd_play_step1
                brclr   0,sector_flags,cmd_play_step1
                lda     #$07
                jmp     send_error

cmd_play_step1:
                bclr    2,audio_flags
                bclr    2,req_flags
                lda     servo_arg0
                beq     cmd_play_loop
                jmp     cmd_play_step4

cmd_play_loop:
                brclr   1,audio_flags,cmd_play_step2
                lda     #$04
                sta     drive_state

cmd_play_step2:
                jsr     audio_state_check
                brclr   6,sector_flags,cmd_play_step3
                lda     loc_min
                sta     track_min
                sta     read_min
                lda     loc_sec
                sta     track_sec
                sta     read_sec
                lda     loc_frame
                sta     track_frame
                sta     read_frame
                bset    2,seek_flags
                lda     #$01
                sta     recovery_code
                lda     #$7D
                sta     timer_70
                lda     #$20
                sta     drive_state
                jsr     dec_ctrl_set20

cmd_play_step3:
                bclr    0,disc_present
                bset    0,op_flags
                jsr     set_mode_cdda
                bclr    6,sector_flags
                jmp     cmd_complete

cmd_play_step4:
                jsr     audio_state_check
                lda     cmd_param0
                bne     cmd_play_step5
                jmp     cmd_play_loop

cmd_play_step5:
                cmp     toc_first_track
                bcc     cmd_play_step6
                lda     toc_first_track

cmd_play_step6:
                cmp     toc_last_track
                bcs     cmd_play_step7
                lda     toc_last_track

cmd_play_step7:
                clrx
                jsr     set_track_range
                bclr    0,disc_present
                bset    0,op_flags
                jsr     set_mode_cdda
                bclr    6,sector_flags
                jmp     cmd_complete

;==========================================================================
;  Forward  ($04)  and  Backward  ($05)
;  ------------------------------------
;  Fast-forward and rewind while playing.  Both accept only states $04, $0C
;  and $14 - the three running-playback states - and both refuse once
;  servo_flags bit 5 says the lead-out has been reached or recovery_code is
;  non-zero.
;
;  The difference is one call: Forward uses leadout_check, Backward
;  audio_attenuate.
;==========================================================================
cmd_forward:
                brset   5,servo_flags,cmd_forward_reject
                lda     recovery_code
                bne     cmd_forward_reject
                lda     drive_state
                cmp     #$04
                beq     cmd_forward_step
                cmp     #$0C
                beq     cmd_forward_step
                cmp     #$14
                beq     cmd_forward_step
                bra     cmd_forward_reject

cmd_forward_step:
                bclr    6,sector_flags
                jsr     leadout_check
                jmp     cmd_complete

cmd_forward_reject:
                lda     #$07
                jmp     send_error

;==========================================================================
;  Backward  ($05)
;  ---------------
;  Rewind while playing.  Accepts only states $04, $0C and $14 - the three
;  running states - and refuses once servo_flags bit 5 says the lead-out has
;  been reached or recovery_code is non-zero.
;
;  Identical to Forward except for one call: Forward uses leadout_check to
;  avoid running off the end of the disc, Backward uses audio_attenuate, which
;  also drops the drive into state $14.
;==========================================================================
cmd_backward:
                brset   5,servo_flags,cmd_backward_reject
                lda     recovery_code
                bne     cmd_backward_reject
                lda     drive_state
                cmp     #$04
                beq     cmd_backward_step
                cmp     #$0C
                beq     cmd_backward_step
                cmp     #$14
                beq     cmd_backward_step
                bra     cmd_backward_reject

cmd_backward_step:
                bclr    6,sector_flags
                jsr     audio_attenuate
                jmp     cmd_complete

cmd_backward_reject:
                lda     #$07
                jmp     send_error

;==========================================================================
;  ReadN  ($06)  and  ReadS  ($1B)
;  -------------------------------
;  The two read commands, and they differ by exactly one bit: ReadN clears
;  disc_flags bit 2 of req_flags, ReadS sets it.  Everything after that is
;  shared code, which is why cmd_readn simply falls towards cmd_reads' tail.
;
;  Both start with the same three tests, and the middle one is worth
;  noticing:
;
;      brclr 0,disc_flags,reject     ; nothing to read from
;      brset 7,unlock_flags,ok       ; skip the next test entirely
;      brset 7,disc_flags,reject     ; the disc did not authenticate
;
;  So bit 7 of unlock_flags - the bit command $56 sets after the host has
;  sent all five text fragments - is what lets a read past the
;  authentication result.  That is the only place the $50-$57 group has any
;  effect on the read path.
;
;  Sectors themselves arrive through task_decoder, not here: this just
;  starts the operation and answers with an acknowledge.
;==========================================================================
cmd_readn:
                brclr   0,disc_flags,cmd_reads_reject
                brset   7,unlock_flags,cmd_readn_step
                brset   7,disc_flags,cmd_reads_reject

cmd_readn_step:
                bclr    2,req_flags
                bra     cmd_readn_tail

;==========================================================================
;  ReadS  ($1B)
;  ------------
;  Sets sector_flags bit 2 where ReadN clears it, and is otherwise the same
;  code - cmd_readn falls towards this routine's tail.
;
;  Both begin with the same three tests, the middle of which is the
;  authentication bypass: unlock_flags bit 7 skips the disc_flags bit 7 check.
;  See the cmd_readn block, and docs/region.md.
;==========================================================================
cmd_reads:
                brclr   0,disc_flags,cmd_reads_reject
                brset   7,unlock_flags,cmd_reads_step1
                brset   7,disc_flags,cmd_reads_reject

cmd_reads_step1:
                bset    2,req_flags

cmd_readn_tail:
                bclr    2,audio_flags
                jsr     audio_state_check
                brclr   6,sector_flags,cmd_reads_step2
                lda     loc_min
                sta     track_min
                lda     loc_sec
                sta     track_sec
                lda     loc_frame
                sta     track_frame
                lda     loc_min
                sta     read_min
                lda     loc_sec
                sta     read_sec
                lda     loc_frame
                sta     read_frame
                bset    2,seek_flags
                lda     #$01
                sta     recovery_code
                lda     #$7D
                sta     timer_70
                lda     #$20
                sta     drive_state

cmd_reads_step2:
                bset    0,disc_present
                bclr    0,op_flags
                jsr     set_mode_cdrom
                bclr    6,sector_flags
                jmp     cmd_complete

cmd_reads_reject:
                lda     #$06
                jmp     send_error

;==========================================================================
;  MotorOn  ($07)
;  --------------
;  Spins the disc up.  Refuses with error index 7 if status bit 1 says
;  the motor is on, and does nothing if the drive is not idle or
;  drive_flags bit 6 says the disc is not ready.
;==========================================================================
cmd_motoron:
                brset   1,status,cmd_motoron_reject2
                lda     drive_state
                cmp     #$01
                beq     cmd_motoron_reject1
                brset   6,drive_flags,cmd_motoron_reject1
                bclr    1,audio_flags
                jsr     audio_apply
                bset    0,op_flags
                bclr    2,audio_flags
                jmp     cmd_complete

cmd_motoron_reject1:
                lda     #$07
                bra     cmd_motoron_reject3

cmd_motoron_reject2:
                lda     #$05

cmd_motoron_reject3:
                jmp     send_error

;==========================================================================
;  Stop  ($08)
;  -----------
;  Stops the disc and returns to idle.  Answers twice - once immediately and
;  once when the spindle has actually stopped - which is why it leaves a
;  deferred push behind rather than ending in cmd_complete.
;==========================================================================
cmd_stop:
                lda     #$01
                cmp     drive_state
                beq     cmd_pause_tail
                lda     drive_state
                cmp     #$02
                beq     cmd_stop_step
                bclr    2,audio_flags
                jsr     audio_stop
                jsr     dec_ctrl_set20

cmd_stop_loop:
                clra
                sta     loc_min
                sta     loc_sec
                sta     loc_frame
                bclr    6,sector_flags
                jmp     cmd_complete

cmd_stop_step:
                bset    6,req_flags
                lda     #$00
                sta     pending_op
                bra     cmd_stop_loop

;==========================================================================
;  Pause  ($09)
;  ------------
;  Stops reading but leaves the disc spinning, so the next Read resumes
;  without a spin-up.  Like Stop it answers twice.
;==========================================================================
cmd_pause:
                lda     drive_state
                cmp     #$01
                beq     cmd_pause_tail
                cmp     #$04
                beq     cmd_pause_step1
                cmp     #$20
                beq     cmd_pause_tail
                cmp     #$14
                bne     cmd_pause_step2

cmd_pause_step1:
                bclr    1,audio_flags
                jsr     audio_apply
                bset    0,op_flags

cmd_pause_loop:
                jmp     cmd_complete

cmd_pause_step2:
                bset    6,req_flags
                lda     #$00
                sta     pending_op
                bra     cmd_pause_loop

cmd_pause_tail:
                lda     #$07
                jmp     send_error

;==========================================================================
;  Init  ($0A)
;  -----------
;  The full reset: re-initialises the decoder, clears the Setloc target, sets
;  drive_mode back to $20, clears the three error bytes, and clears status
;  bits 0, 2 and 3 with AND #$F2 - exactly the error, seek-error and
;  ID-error bits.
;
;  If the drive is already idle, or the disc is not ready, it skips the
;  spin-up and just does the clearing.
;==========================================================================
cmd_init:
                jsr     dec_init
                bset    4,dec_ctrl
                lda     #$01
                cmp     drive_state
                beq     cmd_init_step
                brset   6,drive_flags,cmd_init_step
                bclr    1,audio_flags
                bclr    0,audio_flags
                lda     #$02
                sta     drive_state
                jsr     audio_apply
                bset    0,op_flags
                bclr    2,audio_flags
                jsr     dec_ctrl_set20

cmd_init_loop:
                clra
                sta     loc_min
                sta     loc_sec
                sta     loc_frame
                bclr    6,sector_flags
                lda     #$20
                sta     drive_mode
                lda     status
                and     #$F2
                sta     status
                clra
                sta     err_id
                sta     err_seek
                sta     err_code
                jmp     cmd_complete

cmd_init_step:
                bset    6,req_flags
                lda     #$00
                sta     pending_op
                bra     cmd_init_loop

;==========================================================================
;  Mute  ($0B)  and  Demute  ($0C)
;  -------------------------------
;  Two lines each.  The work is in audio_mute and audio_demute, which set
;  the CXD2545's attenuation and then re-send the audio control word.
;==========================================================================
cmd_mute:
                jsr     audio_mute
                jmp     cmd_complete

;==========================================================================
;  Mute and unmute
;  ---------------
;  Both work on dec_ctrl, the shadow of decoder register $07: mute ors in
;  $E0, demute ands with $1F, and the shared tail writes the shadow back.  So
;  bits 5, 6 and 7 of that register are the mute controls - three bits, which
;  fits left, right and a master.
;
;  They also keep drive_flags bit 1 in step, which is what dec_ctrl_update
;  reads when it has to rebuild the register from scratch.
;==========================================================================
audio_mute:
                bset    1,drive_flags
                lda     dec_ctrl
                ora     #$E0
                sta     dec_ctrl

audio_demute_tail:
                ldx     #$07
                stx     PORTE
                lda     dec_ctrl
                jmp     dec_write

;==========================================================================
;  Demute  ($0C)
;  -------------
;  Unmutes and acknowledges.  The work is in audio_demute, which ands the
;  decoder's control shadow with $1F to clear the three mute bits and writes
;  it back.
;
;  Paired with Mute ($0B); neither checks anything, because both pass
;  check_ready first.
;==========================================================================
cmd_demute:
                jsr     audio_demute
                jmp     cmd_complete

;==========================================================================
;  Unmute
;  ------
;  Clears drive_flags bit 1 and ands the decoder's control shadow with $1F to
;  clear the three mute bits, then falls into audio_mute's tail to write the
;  shadow back.
;
;  The shadow exists because decoder register $07 is write-only on the write
;  side - there is nothing to read back, so RAM holds the only copy of what
;  was last written.
;==========================================================================
audio_demute:
                bclr    1,drive_flags
                lda     dec_ctrl
                and     #$1F
                sta     dec_ctrl
                bra     audio_demute_tail

;==========================================================================
;  Setfilter  ($0D)
;  ----------------
;  Stores the two parameters as the XA file and channel to accept.  Nothing
;  here filters anything: the bytes are handed to the decoder later, and
;  GetParam reads them straight back, which is what identifies them.
;
;  Refused while the drive is idle.
;==========================================================================
cmd_setfilter:
                lda     drive_state
                cmp     #$01
                beq     cmd_setfilter_reject
                lda     cmd_param0
                sta     filter_file
                lda     cmd_param1
                sta     filter_chan
                jmp     cmd_complete

cmd_setfilter_reject:
                jmp     cmd_pause_tail

;==========================================================================
;  Setmode  ($0E)
;  --------------
;  One store.  drive_mode is the host's mode byte - double speed, XA-ADPCM,
;  sector size, and so on - and the routines that act on it read it when
;  they next need it rather than being told here.
;==========================================================================
cmd_setmode:
                lda     cmd_param0
                sta     drive_mode
                jmp     cmd_complete

;==========================================================================
;  GetParam  ($0F)
;  ---------------
;  Answers with status, drive_mode, an error byte, and the Setfilter file and
;  channel.
;
;  The error byte is selected and then thrown away.  Status bits 3, 2 and 0
;  pick err_id, err_seek or err_code into the third response byte, and then
;  the routine falls into
;
;      lda dec_out0 / and #$F2 / sta dec_out0
;      clra / sta dec_out2
;
;  which zeroes it unconditionally.  So every GetParam reports error 0 no
;  matter what, and the selection above it is dead work.  The AND #$F2 on
;  the status byte it has already copied does the same thing to the copy that
;  Init does to the original.
;==========================================================================
cmd_getparam:
                jsr     resp_fifo_clear
                lda     status
                sta     dec_out0
                lda     drive_mode
                sta     dec_out1
                lda     status
                and     #$0D
                bne     cmd_getparam_step1
                clra
                sta     dec_out2
                bra     cmd_getparam_step4

cmd_getparam_step1:
                brclr   3,status,cmd_getparam_step2
                lda     err_id
                sta     dec_out2

cmd_getparam_step2:
                brclr   2,status,cmd_getparam_step3
                lda     err_seek
                sta     dec_out2

cmd_getparam_step3:
                brclr   0,status,cmd_getparam_step4
                lda     err_code
                sta     dec_out2

cmd_getparam_step4:
                lda     dec_out0
                and     #$F2
                sta     dec_out0
                clra
                sta     dec_out2
                lda     filter_file
                sta     dec_out3
                lda     filter_chan
                sta     dec_out4
                ldx     #$17
                stx     PORTE
                clrx

cmd_getparam_loop:
                lda     dec_out0,x
                jsr     dec_write
                incx
                txa
                cmp     #$05
                bne     cmd_getparam_loop
                jmp     cmd_complete_step

;==========================================================================
;  GetlocP  ($11)
;  --------------
;  Returns the position from the Sub Q channel instead: track, index and both
;  the in-track and absolute times, nine bytes in all.  Unlike GetlocL this
;  works while playing audio, because Sub Q keeps arriving whether sectors
;  are being decoded or not.
;==========================================================================
cmd_getlocp:
                jsr     resp_fifo_clear
                ldx     #$04

cmd_getlocp_loop1:
                lda     pos_tno,x
                sta     dec_out0,x
                decx
                bpl     cmd_getlocp_loop1
                lda     pos_min
                sta     dec_out5
                lda     pos_sec
                sta     dec_out6
                lda     pos_frame
                sta     dec_out7
                ldx     #$17
                stx     PORTE
                clrx

cmd_getlocp_loop2:
                lda     dec_out0,x
                jsr     dec_write
                incx
                txa
                cmp     #$08
                bne     cmd_getlocp_loop2
                jmp     cmd_complete_step

;==========================================================================
;  GetlocL  ($10)
;  --------------
;  Returns the eight bytes at last_min as they stand - the position and
;  header of the last sector read.  Refused with error index 7 when
;  disc_present bit 0 is clear.
;==========================================================================
cmd_getlocl:
                brclr   0,disc_present,cmd_getlocl_reject
                jsr     resp_fifo_clear
                ldx     #$07

cmd_getlocl_loop1:
                lda     last_min,x
                sta     dec_out0,x
                decx
                bpl     cmd_getlocl_loop1
                ldx     #$17
                stx     PORTE
                clrx

cmd_getlocl_loop2:
                lda     dec_out0,x
                jsr     dec_write
                incx
                txa
                cmp     #$08
                bne     cmd_getlocl_loop2
                jmp     cmd_complete_step

cmd_getlocl_reject:
                lda     #$07
                jmp     send_error

;==========================================================================
;  Setsession  ($12)
;  -----------------
;  Selects a session on a multi-session disc.  Session 0 is refused with
;  error index 4; anything else is stored as the Sub Q phase, the TOC
;  is thrown away, and the drive goes back to state $02 to re-read the
;  lead-in of that session.
;
;  It answers *before* changing state, and then returns - so the host gets
;  its acknowledge immediately and the re-read happens behind it.
;==========================================================================
cmd_setsession:
                lda     cmd_param0
                beq     cmd_setsession_reject
                sta     subq_phase
                lda     #$01
                sta     subq_phase2
                bclr    6,subq_flags
                bclr    5,subq_flags
                bclr    4,subq_flags
                bclr    2,audio_flags
                bset    0,audio_flags
                bset    1,audio_flags
                bset    0,drive_flags
                bclr    7,drive_flags
                bclr    1,op_flags
                bclr    2,op_flags
                jsr     toc_table_clear
                jsr     cmd_complete
                lda     #$02
                sta     drive_state
                lda     #$9C
                sta     timer_speed
                rts

cmd_setsession_reject:
                lda     #$04
                jmp     send_error

;==========================================================================
;  GetTN  ($13)
;  ------------
;  Returns the first and last track numbers.  Refused with index 7 unless
;  drive_flags bit 7 says a TOC has been read, which is the flag toc_read
;  sets once it has seen the lead-in.
;==========================================================================
cmd_gettn:
                brclr   7,drive_flags,cmd_gettn_reject
                jsr     resp_fifo_clear
                lda     toc_first_track
                sta     dec_out1
                lda     toc_last_track
                sta     dec_out2
                lda     status
                and     #$F2
                sta     status
                sta     dec_out0
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                lda     dec_out1
                jsr     dec_write
                lda     dec_out2
                jsr     dec_write
                jmp     cmd_complete_step

cmd_gettn_reject:
                lda     #$07
                jmp     send_error

;==========================================================================
;  GetTD  ($14)
;  ------------
;  Returns one TOC entry's start time.  Track $00 is special and returns the
;  lead-out time from leadout_min and leadout_sec - which is what identifies
;  those two bytes.
;
;  Any other track is checked three ways before use: valid BCD, not below
;  toc_first_track, not above toc_last_track.  The middle test is
;  "cmp toc_first_track / bcs reject", and it reads correctly only with this
;  core's borrow convention in mind - carry set means the parameter is below
;  the first track.
;==========================================================================
cmd_gettd:
                brclr   7,drive_flags,cmd_gettd_reject2
                jsr     resp_fifo_clear
                lda     cmd_param0
                beq     cmd_gettd_step
                jsr     bcd_valid
                bcc     cmd_gettd_reject1
                cmp     toc_first_track
                bcs     cmd_gettd_reject1
                cmp     toc_last_track
                bhi     cmd_gettd_reject1
                jsr     toc_entry_get

cmd_gettd_loop:
                sta     dec_out1
                stx     dec_out2
                lda     status
                and     #$F2
                sta     status
                sta     dec_out0
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                lda     dec_out1
                jsr     dec_write
                lda     dec_out2
                jsr     dec_write
                jmp     cmd_complete_step

cmd_gettd_step:
                lda     leadout_min
                ldx     leadout_sec
                bra     cmd_gettd_loop

cmd_gettd_reject1:
                lda     #$04
                bra     cmd_gettd_reject3

cmd_gettd_reject2:
                lda     #$07

cmd_gettd_reject3:
                jmp     send_error

;==========================================================================
;  SeekP  ($16)
;  ------------
;  Seek to the Setloc target and settle on the **Sub Q** position rather than
;  on a sector header, which is what makes it the seek that works on an audio
;  disc.
;
;  Otherwise identical to SeekL: the same copy of the target into read_* and
;  track_*, state $20, seek_flags bit 2, timer_70 at $7D, and an acknowledge
;  that is only the first of two.
;==========================================================================
cmd_seekp:
                bclr    1,audio_flags
                jsr     audio_apply
                lda     loc_min
                sta     read_min
                lda     loc_sec
                sta     read_sec
                lda     loc_frame
                sta     read_frame
                lda     #$20
                sta     drive_state
                bclr    0,disc_present
                bset    2,seek_flags
                lda     #$7D
                sta     timer_70
                bset    0,op_flags
                bclr    2,audio_flags
                lda     #$01
                sta     recovery_code
                jmp     cmd_complete

;==========================================================================
;  SeekL  ($15)  and  SeekP  ($16)
;  -------------------------------
;  Seek to the Setloc target and stop there.  SeekL settles on the sector
;  header read from the data stream, SeekP on the Sub Q position, so SeekP
;  works on an audio disc where there are no headers to read.
;
;  Both copy the target into read_* and track_*, go to state $20, arm
;  seek_flags bit 2, start timer_70 at $7D, and set recovery_code to 1.  The
;  acknowledge here is the first of two: seek_settle sends the second when
;  the mechanism has actually arrived.
;==========================================================================
cmd_seekl:
                bclr    1,audio_flags
                jsr     audio_apply
                lda     loc_min
                sta     read_min
                sta     track_min
                lda     loc_sec
                sta     read_sec
                sta     track_sec
                lda     loc_frame
                sta     read_frame
                sta     track_frame
                lda     #$20
                sta     drive_state
                bset    0,disc_present
                bset    2,seek_flags
                lda     #$7D
                sta     timer_70
                bclr    0,op_flags
                bclr    2,audio_flags
                lda     #$01
                sta     recovery_code
                jmp     cmd_complete

;==========================================================================
;  The two commands with no function  ($17, $18)
;  ---------------------------------------------
;  A bare rts.  Both numbers are refused by host_command_exec before the
;  dispatch tables are consulted, and refused again by check_reject if they
;  ever got that far, so this is never reached.
;
;  It is worth keeping sight of: these are exactly the two slots the
;  published host command set leaves blank, and finding them empty here is
;  the single clearest confirmation that this table is that command set.
;==========================================================================
cmd_unused:
                rts

;==========================================================================
;  Test  ($19)
;  -----------
;  A family of sub-commands rather than one command, switched on the high
;  nibble of the parameter: $0X through $7X each have their own handler, and
;  $8X is reached from cmd_extended.  The low nibble selects within a family.
;
;  This is the only command whose parameter count is not checked, because the
;  count depends on which sub-command it is.
;==========================================================================
cmd_test:
                lda     cmd_param0
                and     #$F0
                beq     cmd_test_tail8
                cmp     #$10
                beq     cmd_test_tail1
                cmp     #$20
                beq     cmd_test_tail2
                cmp     #$30
                beq     cmd_test_tail3
                cmp     #$40
                beq     cmd_test_tail4
                cmp     #$50
                beq     cmd_test_tail5
                cmp     #$60
                beq     cmd_test_tail6
                cmp     #$70
                beq     cmd_test_tail7

;==========================================================================
;  Reply with error index 4
;  ------------------------
;  Loads 4 and falls into send_error, so the host sees $10 - invalid
;  parameter.  Setloc and GetTD are its callers, both for a parameter that
;  failed validation.
;==========================================================================
send_error_04:
                lda     #$04
                jmp     send_error

;==========================================================================
;  Pick the spindle servo mode
;  ---------------------------
;  Chooses between CLVS, CLVA and the double-speed variants from
;  servo_flags bits 3 and 4 and drive_mode, and sets the state to $04 on the
;  way.  The two mode bits it sets are the ones clv_mode_pick later reads.
;==========================================================================
spindle_mode:
                lda     #$05

;--- dispatch table, 9 entries ---------------------------------------
tbl_test_family:
                jmp     send_error
cmd_test_tail1:
                jmp     test_servo_raw
cmd_test_tail2:
                jmp     test_dispatch
cmd_test_tail3:
                jmp     test_family_bad
cmd_test_tail4:
                jmp     test_family_bad
cmd_test_tail5:
                jmp     test_family_5x
cmd_test_tail6:
                jmp     test_family_6x
cmd_test_tail7:
                jmp     test_family_7x
                jmp     test_family_8x

cmd_test_tail8:
                lda     servo_arg0
                cmp     #$01
                bne     spindle_mode
                lda     cmd_param0
                cmp     #$00
                beq     spindle_mode_step1
                deca
                beq     spindle_mode_step3
                deca
                beq     spindle_mode_step4
                deca
                beq     spindle_mode_step5
                deca
                beq     spindle_mode_step7
                deca
                beq     spindle_mode_step11
                bra     send_error_04

spindle_mode_step1:
                brset   1,status,spindle_mode_step2
                bset    3,servo_flags
                bset    4,servo_flags
                bclr    1,audio_flags
                bset    0,audio_flags
                lda     #$04
                sta     drive_state
                jsr     tracking_monitor

spindle_mode_step2:
                jmp     cmd_complete

spindle_mode_step3:
                bset    3,servo_flags
                bclr    4,servo_flags
                lda     #$E6
                clr     servo_arg0
                clr     servo_arg1
                jsr     servo_send24
                jmp     cmd_complete

spindle_mode_step4:
                bset    3,servo_flags
                bset    4,servo_flags
                lda     #$EE
                clr     servo_arg0
                clr     servo_arg1
                jsr     servo_send24
                jmp     cmd_complete

spindle_mode_step5:
                brclr   1,status,spindle_mode_step6
                jsr     audio_stop

spindle_mode_step6:
                jmp     cmd_complete

spindle_mode_step7:
                bset    3,servo_flags
                bset    6,auth_flags
                bclr    4,servo_flags
                bclr    7,auth_flags
                brset   6,PORTB,spindle_mode_step8
                bset    7,auth_flags

spindle_mode_step8:
                bclr    1,audio_flags
                bset    0,audio_flags
                lda     #$04
                sta     drive_state
                brset   1,status,spindle_mode_step9
                jsr     tracking_monitor
                bra     spindle_mode_step10

spindle_mode_step9:
                jsr     auth_sce_config
                jsr     clv_flags_set

spindle_mode_step10:
                jmp     cmd_complete

spindle_mode_step11:
                bclr    6,auth_flags
                bclr    7,auth_flags
                lda     auth_attempts
                sta     dec_out0
                lda     auth_sce_state
                cmp     #$03
                bcs     spindle_mode_step12
                cmp     #$06
                bcc     spindle_mode_step12
                lda     auth_attempts
                deca
                sta     dec_out0

spindle_mode_step12:
                lda     auth_sce_frame
                sta     dec_out1
                bclr    3,servo_flags
                jsr     auth_sce_config
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                lda     dec_out1
                jsr     dec_write
                jmp     cmd_complete_step

;==========================================================================
;  Test: send a raw servo command
;  ------------------------------
;  Despite its address putting it among the servo routines, this is a Test
;  sub-command: it takes the host's parameter, bounds it at $1B, and uses the
;  low nibble to index a ten-byte table of servo commands - $03, $02, $28,
;  $2C, $22, $23, $E8, $EA, $25, $21 - which it sends directly.
;
;  Nibble $0 is the exception and means "off": it raises PORTD bit 7 and sends
;  $00, $20 and $E0 instead.  A factory diagnostic, and the only path by which
;  the host can drive the servo chip itself.
;==========================================================================
test_servo_raw:
                lda     servo_arg0
                cmp     #$01
                bne     test_servo_raw_reject1
                lda     cmd_param0
                cmp     #$1B
                bcc     test_servo_raw_reject2
                and     #$0F
                beq     test_servo_raw_step
                deca
                tax
                lda     tbl_test_servo_cmd,x
                bclr    7,PORTD

test_servo_raw_loop:
                jsr     servo_send
                jmp     cmd_complete

test_servo_raw_step:
                bset    7,PORTD
                lda     #$00
                jsr     servo_send
                lda     #$20
                jsr     servo_send
                lda     #$E0
                bra     test_servo_raw_loop

test_servo_raw_reject1:
                jmp     spindle_mode

test_servo_raw_reject2:
                jmp     send_error_04

;==========================================================================
;  Test's servo commands
;  ---------------------
;  The ten commands test_servo_raw lets the host send: $03, $02, $28, $2C,
;  $22, $23, $E8, $EA, $25, $21 - focus and tracking on and off, two track
;  jumps, two sled moves, kick and brake.  A factory test set.
;==========================================================================
tbl_test_servo_cmd:
                db      $03,$02,$28,$2C,$22,$23,$E8,$EA
                db      $25,$21

;==========================================================================
;  Test sub-command dispatch
;  -------------------------
;  Checks that the staged argument is 1, bounds the parameter's low nibble at
;  6, multiplies by three and jumps through tbl_test_sub - the same hand-built
;  three-byte table style as everywhere else.
;
;  test_family_5x through test_family_8x are the other high-nibble families,
;  and test_family_bad is where an out-of-range one goes.
;==========================================================================
test_dispatch:
                lda     servo_arg0
                cmp     #$01
                bne     tbl_test_sub2
                lda     cmd_param0
                and     #$0F
                cmp     #$06
                bcc     test_dispatch_reject
                sta     cmd_param0
                lsla
                add     cmd_param0
                tax
                jmp     tbl_test_sub,x

;--- dispatch table, 8 entries ---------------------------------------
tbl_test_sub2:
                jmp     spindle_mode
test_dispatch_reject:
                jmp     send_error_04
tbl_test_sub:
                jmp     test_sub0
                jmp     test_status
                jmp     test_sub2
                jmp     test_sub3
                jmp     test_sub4
                jmp     test_sub5

;==========================================================================
;  Test $20: build date and version
;  --------------------------------
;  Four bytes straight out of the ROM: fw_date as three BCD bytes yy mm dd,
;  then fw_version.  This image reports 97-01-10 and $C2.
;
;  They sit in a four-byte gap between the main loop's bra and the next
;  routine, so they are the one piece of data in the ROM that is neither a
;  table nor a string - just four bytes parked where there was room.
;
;  Every one of the fifteen images has them, and they order the whole set:
;
;      424666    94-09-19   $C0
;      424660    94-11-18   $C0
;      424684    95-07-24   $C1
;      sc430916  95-07-24   $C1
;      sc430920  95-07-24   $D1   <- development unit
;      sc430924  96-08-15   $C2
;      sc430925  96-09-12   $C2
;      sc430929  97-01-10   $C2
;      sc430930  97-01-10   $C2
;      sc430934  97-08-14   $C2
;      sc430938  98-06-10   $C3
;      sc430939  98-06-10   $C3
;      sc430940  98-06-10   $C3
;      sc430943  99-02-01   $C3
;      sc430944  99-02-01   $C3
;
;  Three things fall out of that.  The three pairs that the instruction-stream
;  diffing called code-identical - 929/930, 939/940, 943/944 - share a date
;  exactly, which is independent confirmation they are one firmware built for
;  two regions.  The version byte tracks the generations found from the vector
;  tables.  And sc430920 shares its date with two retail images but reports
;  $D1 instead of $C1: the high nibble marks it as a development unit, which
;  agrees with it being the only image carrying no region string at all.
;==========================================================================
test_sub0:
                jsr     resp_fifo_clear
                lda     fw_year
                sta     dec_out0
                lda     fw_month
                sta     dec_out1
                lda     fw_day
                sta     dec_out2
                lda     fw_version
                sta     dec_out3
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                lda     dec_out1
                jsr     dec_write
                lda     dec_out2
                jsr     dec_write
                lda     dec_out3
                jsr     dec_write
                jmp     cmd_complete_step

;==========================================================================
;  Test: report the switches
;  -------------------------
;  Builds one byte from PORTB: bit 0 from the limit switch, bit 1 from the
;  lid.  Note the two tests have opposite senses - brset for the limit, brclr
;  for the lid - so the switches are wired the opposite way round from each
;  other, which is worth knowing for anything that reads them directly.
;==========================================================================
test_status:
                jsr     resp_fifo_clear
                clra
                sta     dec_out0
                brset   2,PORTB,test_status_step1
                lda     dec_out0
                ora     #$01
                sta     dec_out0

test_status_step1:
                brclr   3,PORTB,test_status_step2
                lda     dec_out0
                ora     #$02
                sta     dec_out0

test_status_step2:
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                jmp     cmd_complete_step

;==========================================================================
;  Test: return the region note
;  ----------------------------
;  Pushes the seven bytes of str_for_uc - "for U/C" - into the response FIFO
;  and acknowledges.
;
;  This and the three below it are a factory identification set: the drive is
;  asked what it is and answers with strings held in ROM.
;==========================================================================
test_sub2:
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                clrx

test_sub2_loop:
                lda     str_for_uc,x
                jsr     dec_write
                incx
                cpx     #$0A
                bne     test_sub2_loop
                jmp     cmd_complete_step

;==========================================================================
;  Test: name the servo chip
;  -------------------------
;  Returns the eight bytes of str_servo_chip - "CXD2545Q".
;
;  So the firmware names its own servo processor in plain text.  Both chips in
;  this drive were identified for this project from pin behaviour and a
;  datasheet, and the ROM turns out to say so outright.
;==========================================================================
test_sub3:
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                clrx

test_sub3_loop:
                lda     str_servo_chip,x
                jsr     dec_write
                incx
                cpx     #$08
                bne     test_sub3_loop
                jmp     cmd_complete_step

;==========================================================================
;  Test: name the servo chip again
;  -------------------------------
;  Returns str_servo_chip2, a second and identical copy of "CXD2545Q".
;
;  The duplication is real: test_sub3 and test_sub4 address separate copies of
;  the same eight bytes rather than sharing one.  Each sub-command owning its
;  own string is cheaper to write than to share, and eight bytes was not worth
;  economising on.
;==========================================================================
test_sub4:
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                clrx

test_sub4_loop:
                lda     str_servo_chip2,x
                jsr     dec_write
                incx
                cpx     #$08
                bne     test_sub4_loop
                jmp     cmd_complete_step

;==========================================================================
;  Test: name the decoder
;  ----------------------
;  Returns the eight bytes of str_decoder_chip - "CXD1815Q" - which identifies
;  the CD-ROM decoder the same way test_sub3 identifies the servo chip.
;
;  Together these two strings confirm both halves of the drive's hardware from
;  the firmware itself.
;==========================================================================
test_sub5:
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                clrx

test_sub5_loop:
                lda     str_decoder_chip,x
                jsr     dec_write
                incx
                cpx     #$08
                bne     test_sub5_loop
                jmp     cmd_complete_step

;==========================================================================
;  "for U/C"  -  the one region-specific string
;  --------------------------------------------
;  Seven bytes, returned by test_sub2.  Unlike the "Licensed by" table above
;  it, this string really does change with the region:
;
;      sc430925   "for Japan"
;      sc430929   "for Europe"      sc430930   "for U/C"
;      sc430939   "for Europe"      sc430940   "for U/C"
;      sc430943   "for Europe"      sc430944   "for U/C"
;
;  Those are exactly the three code-identical pairs the instruction-stream
;  diffing found, and this string is the whole difference between each pair.
;  "for Europe" is three bytes longer than "for U/C", so it shifts every
;  address above it - which is why two images with identical instruction
;  streams differ in a third of their bytes.
;
;  The gen-1 images, 424660 and 424666, carry none of these strings at all.
;==========================================================================
str_for_uc:
                db      $66,$6F,$72,$20,$45,$75,$72,$6F
                db      $70,$65

;==========================================================================
;  The ROM names its own chips
;  ---------------------------
;  Four strings sit together here, returned by the $6X Test family:
;
;      "for U/C"     the region note, the shorter sibling of str_area_note
;      "CXD2545Q"    twice over
;      "CXD1815Q"
;
;  So the firmware identifies its own hardware in plain text.  That is worth
;  more than it looks: the servo chip and the decoder were identified for this
;  project from pin behaviour and a datasheet, and the ROM turns out to name
;  both of them outright.  Nothing about the register maps in docs/servo.md
;  and docs/decoder.md depended on these strings, which makes them an
;  independent check on the whole hardware identification.
;
;  "CXD2545Q" appearing twice is probably one string per Test sub-command
;  rather than an oversight - the two copies are addressed separately.
;==========================================================================
str_servo_chip:
                db      $43,$58,$44,$32,$39,$34,$30,$51

str_servo_chip2:
                db      $43,$58,$44,$32,$39,$34,$30,$51

str_decoder_chip:
                db      $43,$58,$44,$32,$39,$34,$30,$51

;==========================================================================
;  Test: unknown family
;  --------------------
;  Where an out-of-range high nibble goes, and where families $3X and $4X go
;  too - their table entries both point here.  See tbl_test_family.
;==========================================================================
test_family_bad:
                jmp     send_error_04

;==========================================================================
;  Test family $5X
;  ---------------
;  Accepts only $50 exactly and rejects everything else in the family, so the
;  "family" has one member.  The low nibble is not used as an index here, which
;  is why it does not go through tbl_test_sub.
;==========================================================================
test_family_5x:
                lda     cmd_param0
                cmp     #$50
                bne     test_family_5x_step1
                jmp     test_family_5x_step2

test_family_5x_step1:
                cmp     #$51
                bne     test_family_5x_reject1
                jmp     test_family_5x_step7

test_family_5x_reject1:
                jmp     send_error_04

test_family_5x_step2:
                lda     servo_arg0
                cmp     #$01
                beq     test_family_5x_reject2
                lda     servo_arg0
                cmp     #$02
                beq     test_family_5x_step4
                cmp     #$03
                beq     test_family_5x_step5
                cmp     #$04
                beq     test_family_5x_step3
                lda     cmd_param4
                sta     servo_tmp
                lda     cmd_param3
                sta     servo_arg1
                lda     cmd_param2
                sta     servo_arg0
                lda     cmd_param1
                jsr     servo_send32
                bra     test_family_5x_step6

test_family_5x_step3:
                lda     cmd_param3
                sta     servo_arg1
                lda     cmd_param2
                sta     servo_arg0
                lda     cmd_param1
                jsr     servo_send24
                bra     test_family_5x_step6

test_family_5x_step4:
                lda     cmd_param1
                jsr     servo_send
                bra     test_family_5x_step6

test_family_5x_step5:
                lda     cmd_param2
                sta     servo_arg0
                lda     cmd_param1
                jsr     servo_send16

test_family_5x_step6:
                jmp     cmd_complete

test_family_5x_reject2:
                jmp     spindle_mode

test_family_5x_step7:
                lda     cmd_param1
                ldx     cmd_param2
                stx     servo_arg0
                ldx     cmd_param3
                stx     servo_arg1
                jsr     servo_send24
                jsr     avrg_decode
                lda     status
                sta     dec_out0
                lda     servo_arg0
                sta     dec_out1
                lda     servo_arg1
                sta     dec_out2
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                clrx

test_family_5x_loop:
                lda     dec_out0,x
                jsr     dec_write
                incx
                cpx     #$03
                bcs     test_family_5x_loop
                jmp     cmd_complete_step

;==========================================================================
;  Dead:  two PORTA direction helpers
;  ----------------------------------
;  Both are the same five instructions - sei, select the direction bank with
;  SYSCTL bit 0, write X to PORTA's DDR, clear the bank, cli - differing only
;  in the value: $06 here, $00 in dead_porta_dir0 below.
;
;  The live code writes PORTA's direction inline wherever it needs to (see
;  dec_write and aux_write), so these were factored out and then not used.
;  Both unreachable.
;==========================================================================
dead_porta_dir6:
                sei
                bset    0,SYSCTL
                ldx     #$06
                stx     PORTA
                bclr    0,SYSCTL
                cli
                rts

;==========================================================================
;  Unreachable: set the whole PORTA direction register to inputs
;  -------------------------------------------------------------
;  The counterpart of dead_porta_dir6: interrupts off, bank the direction
;  register in with $3E bit 0, write $00 so every PORTA pin is an input, bank
;  back, interrupts on.  The pair turned the data bus around for the PORTA
;  serial bus master, which had four callers up to sc430924, one in sc430925,
;  and none from sc430929 on - though the code stayed in the ROM for two more
;  revisions after the last call to it went.
;==========================================================================
dead_porta_dir0:
                sei
                bset    0,SYSCTL
                ldx     #$00
                stx     PORTA
                bclr    0,SYSCTL
                cli
                rts

;==========================================================================
;  Test family $6X
;  ---------------
;  Accepts only $60 - low nibble zero - and answers anything else with error
;  index 4.  The sub-command itself is reached through test_family_6x's own
;  tail, and it is the family that returns the identification strings.
;==========================================================================
test_family_6x:
                lda     cmd_param0
                and     #$0F
                beq     test_family_6x_step1
                jmp     send_error_04

test_family_6x_step1:
                lda     servo_arg0
                cmp     #$03
                bne     test_family_6x_reject
                ldx     cmd_param1
                lda     cmd_param2
                and     #$03
                beq     test_family_6x_step2
                deca
                beq     test_family_6x_step3
                lda     resp_buf,x
                bra     test_family_6x_step4

test_family_6x_step2:
                lda     ,x
                bra     test_family_6x_step4

test_family_6x_step3:
                lda     toc_table,x

test_family_6x_step4:
                sta     dec_out0
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                jmp     cmd_complete_step

test_family_6x_reject:
                jmp     spindle_mode

;==========================================================================
;  Test family $7X
;  ---------------
;  Contains the five decoder accesses decmap.py cannot resolve, because the
;  register number is computed rather than loaded as a constant.
;==========================================================================
test_family_7x:
                lda     cmd_param0
                cmp     #$70
                bne     test_family_7x_step1
                jmp     send_error_04

test_family_7x_step1:
                cmp     #$71
                bne     test_family_7x_step2
                bra     test_family_7x_reject2

test_family_7x_step2:
                cmp     #$72
                bne     test_family_7x_step3
                bra     test_family_7x_reject3

test_family_7x_step3:
                cmp     #$73
                bne     test_family_7x_step4
                jmp     test_family_7x_reject4

test_family_7x_step4:
                cmp     #$74
                bne     test_family_7x_step5
                jmp     test_family_7x_reject5

test_family_7x_step5:
                cmp     #$75
                bne     test_family_7x_step6
                jmp     test_family_7x_reject6

test_family_7x_step6:
                cmp     #$76
                bne     test_family_7x_reject1
                jmp     test_family_7x_reject7

test_family_7x_reject1:
                jmp     send_error_04

test_family_7x_reject2:
                lda     servo_arg0
                cmp     #$02
                beq     test_family_7x_step7
                jmp     spindle_mode

test_family_7x_step7:
                ldx     cmd_param1
                stx     PORTE
                jsr     dec_read
                sta     dec_out0
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                jmp     cmd_complete_step

test_family_7x_reject3:
                lda     servo_arg0
                cmp     #$03
                beq     test_family_7x_step8
                jmp     spindle_mode

test_family_7x_step8:
                ldx     cmd_param1
                stx     PORTE
                lda     cmd_param2
                jsr     dec_write
                jmp     cmd_complete

test_family_7x_reject4:
                lda     servo_arg0
                cmp     #$03
                beq     test_family_7x_loop1
                jmp     spindle_mode

test_family_7x_loop1:
                clrx
                txa
                add     cmd_param1
                sta     PORTE
                jsr     dec_read
                sta     dec_out0,x
                incx
                cpx     cmd_param2
                bne     test_family_7x_loop1
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                clrx

test_family_7x_loop2:
                lda     dec_out0,x
                jsr     dec_write
                incx
                cpx     cmd_param2
                bne     test_family_7x_loop2
                jmp     cmd_complete_step

test_family_7x_reject5:
                lda     servo_arg0
                sub     #$03
                cmp     cmd_param2
                beq     test_family_7x_loop3
                jmp     spindle_mode

test_family_7x_loop3:
                clrx
                txa
                add     cmd_param1
                sta     PORTE
                lda     cmd_param3,x
                jsr     dec_write
                incx
                cpx     cmd_param2
                bne     test_family_7x_loop3
                jmp     cmd_complete

test_family_7x_reject6:
                lda     servo_arg0
                cmp     #$01
                beq     test_family_7x_step9
                jmp     spindle_mode

test_family_7x_step9:
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     dec_write
                ldx     #$0A
                stx     PORTE
                jsr     dec_read
                sta     dec_out0
                incx
                stx     PORTE
                jsr     dec_read
                sta     dec_out1
                incx
                stx     PORTE
                jsr     dec_read
                sta     dec_out2
                incx
                stx     PORTE
                jsr     dec_read
                sta     dec_out3
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                clrx

test_family_7x_loop4:
                lda     dec_out0,x
                jsr     dec_write
                incx
                cpx     #$04
                bcs     test_family_7x_loop4
                jmp     cmd_complete_step

test_family_7x_reject7:
                lda     servo_arg0
                cmp     #$05
                beq     test_family_7x_step10
                jmp     spindle_mode

test_family_7x_step10:
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     dec_write
                ldx     #$0C
                stx     PORTE
                lda     cmd_param1
                jsr     dec_write
                incx
                stx     PORTE
                lda     cmd_param2
                jsr     dec_write
                incx
                stx     PORTE
                lda     cmd_param3
                jsr     dec_write
                incx
                stx     PORTE
                lda     cmd_param4
                jsr     dec_write
                jmp     cmd_complete

;==========================================================================
;  Test family $8X
;  ---------------
;  Rejects the case where the staged argument is 2 and otherwise jumps
;  straight into spindle_mode, so this "Test family" is really a way for the
;  host to set the spindle servo mode by hand.
;
;  Reached from cmd_extended rather than from test_dispatch, because $8X is
;  outside the range the Test dispatcher bounds-checks.
;==========================================================================
test_family_8x:
                lda     servo_arg0
                cmp     #$02
                beq     test_family_8x_reject
                jmp     spindle_mode

test_family_8x_reject:
                lda     cmd_param0
                cmp     #$80
                beq     test_family_8x_step
                jmp     send_error_04

test_family_8x_step:
                lda     cmd_param1
                sta     resp_f8
                jmp     cmd_complete

;==========================================================================
;  GetID  ($1A)
;  ------------
;  Answers with the disc's identity, which is where the region check becomes
;  visible to the host: resp_build_id puts the four bytes auth_compare
;  collected into the response, after status and two bytes of flags.
;
;  So the host does not run the check itself - it reads out what this
;  controller already decided.
;==========================================================================
cmd_getid:
                lda     drive_state
                cmp     #$01
                beq     cmd_getid_reject
                brclr   0,disc_flags,cmd_getid_reject
                brset   6,drive_flags,cmd_getid_step
                brclr   7,drive_flags,cmd_getid_reject

cmd_getid_step:
                bset    7,req_flags
                bset    6,req_flags
                lda     #$00
                sta     pending_op
                jmp     cmd_complete

cmd_getid_reject:
                lda     #$07
                jmp     send_error

;==========================================================================
;  Reset  ($1C)
;  ------------
;  Acknowledges and then jumps to reset, so the controller restarts with the
;  host's reply already in the decoder's FIFO.  host_command_exec also
;  special-cases this number before the dispatch tables, so it works even
;  when the drive is in a state that would refuse everything else.
;==========================================================================
cmd_reset:
                jsr     cmd_complete
                jmp     reset

;==========================================================================
;  GetQ  ($1D)
;  -----------
;  Asks for a raw Sub Q frame.  Refused while idle or spinning up, or when
;  the disc is not ready; otherwise it sets read_flags bits 2 and 4 and lets
;  subq_read deliver the frame later, so the acknowledge here does not carry
;  the data.
;
;  This is the command whose two parameters disagree with the published
;  argument count, and the table is right: it does take two.
;==========================================================================
cmd_getq:
                lda     drive_state
                cmp     #$01
                beq     cmd_getq_reject
                cmp     #$02
                beq     cmd_getq_reject
                brset   6,drive_flags,cmd_getq_reject
                bset    2,read_flags
                bset    4,read_flags
                lda     #$9C
                sta     timer_speed
                jmp     cmd_complete

cmd_getq_reject:
                lda     #$07
                jmp     send_error

;==========================================================================
;  ReadTOC  ($1E)
;  --------------
;  Re-reads the lead-in to rebuild the TOC.  Re-initialises the decoder,
;  drops back to state $02, and sets read_flags bits 2 and 3 so that
;  subq_read feeds frames to toc_read instead of treating them as a position.
;
;  The disc_flags line is worth noticing: "and #$10" keeps bit 4 and clears
;  everything else, so the authentication result and the
;  something-to-read-from bit are both discarded and will be re-established
;  from the new lead-in.
;==========================================================================
cmd_readtoc:
                bset    2,sled_flags
                jsr     dec_init
                bset    4,dec_ctrl
                lda     #$01
                cmp     drive_state
                beq     cmd_readtoc_step2
                lda     seq_step
                beq     cmd_readtoc_step1
                cmp     #$0A
                bcs     cmd_readtoc_step3

cmd_readtoc_step1:
                brset   6,drive_flags,cmd_readtoc_step2
                bra     cmd_readtoc_step4

cmd_readtoc_step2:
                jmp     cmd_readtoc_loop2

cmd_readtoc_step3:
                jmp     cmd_readtoc_step5

cmd_readtoc_step4:
                bclr    1,audio_flags
                bclr    0,audio_flags
                lda     #$02
                sta     drive_state
                jsr     audio_apply
                bset    0,op_flags
                bclr    2,audio_flags
                jsr     dec_ctrl_set20
                bset    2,read_flags
                bset    3,read_flags
                lda     disc_flags
                and     #$10
                sta     disc_flags

cmd_readtoc_loop1:
                bclr    6,sector_flags
                lda     #$20
                sta     drive_mode
                lda     status
                and     #$F2
                sta     status
                clra
                sta     err_id
                sta     err_seek
                sta     err_code
                lda     #$5D
                sta     timer_75
                jmp     cmd_complete

cmd_readtoc_loop2:
                bset    6,req_flags
                lda     #$00
                sta     pending_op
                jmp     cmd_readtoc_loop1

cmd_readtoc_step5:
                bra     cmd_readtoc_loop2

host_command_exec_tail2:
                lda     cmd_code
                and     #$F0
                cmp     #$50
                beq     cmd_readtoc_step6

cmd_readtoc_loop3:
                lda     #$06
                jmp     send_error

cmd_readtoc_step6:
                clra
                sta     arg_b0

cmd_readtoc_loop4:
                ldx     #$11
                stx     PORTE
                jsr     dec_read
                sta     dec_reg11
                brclr   4,dec_reg11,cmd_readtoc_step7
                ldx     #$12
                stx     PORTE
                jsr     dec_read
                ldx     arg_b0
                sta     ext_param_buf,x
                inc     arg_b0
                bra     cmd_readtoc_loop4

cmd_readtoc_step7:
                lda     cmd_code
                and     #$0F
                sta     servo_arg0
                lsla
                add     servo_arg0
                tax
                jsr     tbl_cmd_5x,x
                jsr     ext_reply_tail
                bra     cmd_readtoc_loop3

;--- dispatch table, 8 entries ---------------------------------------
tbl_cmd_5x:
                jmp     unlock_begin
                jmp     unlock_licensed_by
                jmp     unlock_sony
                jmp     unlock_computer
                jmp     unlock_entertainment
                jmp     unlock_of_area
                jmp     unlock_commit
                jmp     unlock_clear

;==========================================================================
;  The unlock strings
;  ------------------
;  "Licensed by" "Sony" "Computer" "Entertainment" "of America" stored end to
;  end with no separators, each handler knowing its own offset and length.
;  The five lengths - 11, 4, 8, 13, 10 - match the handlers exactly.
;
;  str_area_note follows with "for North America", which nothing compares
;  against; it is there to be read, not matched.  The equivalent string in
;  sc430943 is "for Europe", and those three bytes of difference in length
;  shift every address above it - which is why that image and sc430944 differ
;  in a third of their bytes while being the same firmware.
;
;  str_region is separate, at $4C9E, and is what the authentication machine
;  compares against.
;==========================================================================
str_licensed:
                db      $4C,$69,$63,$65,$6E,$73,$65,$64
                db      $20,$62,$79

;==========================================================================
;  "Sony"
;  ------
;  Four bytes, the second fragment of the unlock sequence.  unlock_sony
;  requires the host to send exactly four parameter bytes and compares them
;  against these.
;
;  The five fragments are stored end to end with no separators or lengths -
;  each handler knows its own offset and count - which is why the lengths are
;  constants in the code rather than data.
;==========================================================================
str_sony:
                db      $53,$6F,$6E,$79

;==========================================================================
;  "Computer"
;  ----------
;  Eight bytes, the third fragment of the unlock sequence.  unlock_computer
;  requires exactly eight parameter bytes and compares them against these.
;
;  Stored immediately after str_sony with no separator or length, so the eight
;  is a constant in the handler rather than data here.
;==========================================================================
str_computer:
                db      $43,$6F,$6D,$70,$75,$74,$65,$72

;==========================================================================
;  "Entertainment"
;  ---------------
;  Thirteen bytes, the fourth and longest fragment.  Like the others it has no
;  stored length - unlock_entertainment carries the 13 as an immediate.
;==========================================================================
str_entertainment:
                db      $45,$6E,$74,$65,$72,$74,$61,$69
                db      $6E,$6D,$65,$6E,$74,$6F,$66,$20
                db      $41,$6D,$65,$72,$69,$63,$61,$09
                db      $09

;==========================================================================
;  The region table, and three labels nothing reads
;  ------------------------------------------------
;  The five unlock fragments are the start of a longer block, and the rest of
;  it is the other two regions' fifth fragments, each introduced by a label
;  naming the region it belongs to:
;
;      $3950  "Licensed by" "Sony" "Computer" "Entertainment" "of America"
;      $397E  09 09
;      $3980  ";for North America area"   then  "(Europe)"   at $3997
;      $399F  09 09
;      $39A1  ";for Europe area"          then  "Inc."       at $39B1
;      $39B5  09 09 09
;      $39B8  ";for Japan area"
;
;  So the three ";for ... area" strings are labels for the three variants of
;  fragment 5, and the separators are tab characters.  In this image only
;  "of America" is referenced; "(Europe)" and "Inc." are the PAL and Japanese
;  fragments, live in those images and dead here, and none of the three labels
;  is read by anything in any image.
;
;  A semicolon starting each label, tabs between the groups, and the whole
;  thing sitting in the middle of a string table is hard to read as anything
;  but assembler source that was assembled as data rather than treated as
;  comment - the author labelling the three alternatives for whoever next had
;  to pick one, in a form the assembler took literally.  That is an inference
;  about how the bytes got there and not something they prove; what they do
;  establish is the layout above, and that the labels are never read.
;==========================================================================
str_note_america:
                db      $3B,$66,$6F,$72,$20,$4E,$6F,$72
                db      $74,$68,$20,$41,$6D,$65,$72,$69
                db      $63,$61,$20,$61,$72,$65,$61

;==========================================================================
;  "of America" - fragment 5, and the region-specific one
;  ------------------------------------------------------
;  Ten bytes, the fifth and last fragment the host has to send.  Matching it
;  sets unlock_flags bit 5, which is the bit unlock_commit requires.
;
;  Unlike the four before it, this fragment changes with the region.  Each
;  image's unlock_of_area carries its own address and its own length, and there
;  are three variants across the family:
;
;      "of America"  10   sc430920  sc430930  sc430940  sc430944   NTSC:U/C
;      "(Europe)"     8   424684    sc430929  sc430939  sc430943   PAL
;      "Inc."         4   sc430916  sc430924  sc430925  sc430934   NTSC:J
;                         sc430938
;
;  Which are the three legal entities - Sony Computer Entertainment of America,
;  (Europe), and Inc. - so the five fragments together spell out the full
;  "Licensed by Sony Computer Entertainment <region>" string that the matching
;  disc carries.
;
;  All three variants are present in every image; only the one matching the
;  region is referenced.  See str_note_america for how they are laid out.
;==========================================================================
str_of_area:
                db      $28,$45,$75,$72,$6F,$70,$65,$29
                db      $09,$09

str_note_europe:
                db      $3B,$66,$6F,$72,$20,$45,$75,$72
                db      $6F,$70,$65,$20,$61,$72,$65,$61

str_of_japan:
                db      $49,$6E,$63,$2E,$09,$09,$09

str_note_japan:
                db      $3B,$66,$6F,$72,$20,$4A,$61,$70
                db      $61,$6E,$20,$61,$72,$65,$61

;==========================================================================
;  Commands $50-$57
;  ----------------
;  cmd_extended sends anything with a high nibble of $5 through tbl_cmd_5x.
;  Five of these handlers check the bytes the host sent against a fragment of
;  str_licensed and insist on an exact length:
;
;      $51   11   "Licensed by"
;      $52    4   "Sony"
;      $53    8   "Computer"
;      $54   13   "Entertainment"
;      $55   10   "of America"
;
;  The fragments are stored end to end with no separators, so each handler
;  carries its own offset and length.  $50 starts the sequence, $56 commits
;  it when bit 5 of unlock_flags is set, $57 clears it, and unlock_flags is
;  the only state involved.
;==========================================================================
unlock_begin:
                lda     arg_b0
                bne     unlock_begin_ret
                bset    0,unlock_flags

unlock_begin_ret:
                rts

;==========================================================================
;  The unlock ratchet
;  ------------------
;  Commands $50 to $57 have to be walked in order, and unlock_flags is the
;  ratchet.  Each handler requires the previous step's bit before setting its
;  own, and any failure jumps to unlock_clear, which zeroes the byte and sends
;  the host back to the start.
;
;      $50  unlock_begin          parameter 0              -> bit 0
;      $51  unlock_licensed_by    11 bytes "Licensed by"   -> bit 1
;      $52  unlock_sony            4 bytes "Sony"          -> bit 2
;      $53  unlock_computer        8 bytes "Computer"      -> bit 3
;      $54  unlock_entertainment  13 bytes "Entertainment" -> bit 4
;      $55  unlock_of_area        10 bytes "of America"    -> bit 5
;      $56  unlock_commit         parameter 0, needs bit 5 -> bit 7
;      $57  unlock_clear          start again
;
;  Each text step checks the length *exactly* - the parameter count must equal
;  the fragment's length - and then compares byte for byte against the string
;  in ROM.  So the host has to send back the fragments the ROM already
;  contains, which makes this a handshake rather than a password: anything
;  able to read the ROM can read the answer.
;==========================================================================
unlock_licensed_by:
                lda     arg_b0
                cmp     #$0B
                bne     unlock_licensed_by_reject
                clrx

unlock_licensed_by_loop:
                lda     str_licensed,x
                cmp     ext_param_buf,x
                bne     unlock_licensed_by_reject
                incx
                cpx     #$0B
                bne     unlock_licensed_by_loop
                brclr   0,unlock_flags,unlock_licensed_by_reject
                bset    1,unlock_flags
                rts

unlock_licensed_by_reject:
                jmp     unlock_clear

;==========================================================================
;  Unlock step $52
;  ---------------
;  Requires four parameter bytes matching str_sony, and unlock_flags bit 1
;  from the previous step, before setting bit 2.  Any failure clears the whole
;  byte.
;==========================================================================
unlock_sony:
                lda     arg_b0
                cmp     #$04
                bne     unlock_sony_reject
                clrx

unlock_sony_loop:
                lda     str_sony,x
                cmp     ext_param_buf,x
                bne     unlock_sony_reject
                incx
                cpx     #$04
                bne     unlock_sony_loop
                brclr   0,unlock_flags,unlock_sony_reject
                brclr   1,unlock_flags,unlock_sony_reject
                bset    2,unlock_flags
                rts

unlock_sony_reject:
                jmp     unlock_clear

;==========================================================================
;  Unlock step $53
;  ---------------
;  Requires eight parameter bytes matching str_computer, and unlock_flags bit
;  2 from the previous step, before setting bit 3.  Any failure jumps to
;  unlock_clear and the host starts again from $50.
;==========================================================================
unlock_computer:
                lda     arg_b0
                cmp     #$08
                bne     unlock_computer_reject
                clrx

unlock_computer_loop:
                lda     str_computer,x
                cmp     ext_param_buf,x
                bne     unlock_computer_reject
                incx
                cpx     #$08
                bne     unlock_computer_loop
                brclr   0,unlock_flags,unlock_computer_reject
                brclr   1,unlock_flags,unlock_computer_reject
                brclr   2,unlock_flags,unlock_computer_reject
                bset    3,unlock_flags
                rts

unlock_computer_reject:
                jmp     unlock_clear

;==========================================================================
;  Unlock step $54
;  ---------------
;  Requires thirteen parameter bytes matching str_entertainment, and bit 3,
;  before setting bit 4.  The longest of the five comparisons, and the only
;  one whose length exceeds the eight-byte parameter buffer the ordinary
;  commands use - so this group reads its parameters from ext_param_buf
;  instead.
;==========================================================================
unlock_entertainment:
                lda     arg_b0
                cmp     #$0D
                bne     unlock_entertainment_reject
                clrx

unlock_entertainment_loop:
                lda     str_entertainment,x
                cmp     ext_param_buf,x
                bne     unlock_entertainment_reject
                incx
                cpx     #$0D
                bne     unlock_entertainment_loop
                brclr   0,unlock_flags,unlock_entertainment_reject
                brclr   1,unlock_flags,unlock_entertainment_reject
                brclr   2,unlock_flags,unlock_entertainment_reject
                brclr   3,unlock_flags,unlock_entertainment_reject
                bset    4,unlock_flags
                rts

unlock_entertainment_reject:
                jmp     unlock_clear

;==========================================================================
;  Unlock step $55
;  ---------------
;  Requires ten parameter bytes matching str_of_area, and bit 4, before
;  setting bit 5 - the last of the text steps, and the bit unlock_commit
;  tests.
;==========================================================================
unlock_of_area:
                lda     arg_b0
                cmp     #$08
                bne     unlock_of_area_reject
                clrx

unlock_of_area_loop:
                lda     str_of_area,x
                cmp     ext_param_buf,x
                bne     unlock_of_area_reject
                incx
                cpx     #$08
                bne     unlock_of_area_loop
                brclr   0,unlock_flags,unlock_of_area_reject
                brclr   1,unlock_flags,unlock_of_area_reject
                brclr   2,unlock_flags,unlock_of_area_reject
                brclr   3,unlock_flags,unlock_of_area_reject
                brclr   4,unlock_flags,unlock_of_area_reject
                bset    5,unlock_flags
                rts

unlock_of_area_reject:
                jmp     unlock_clear

;==========================================================================
;  Finish the sequence
;  -------------------
;  Requires bit 5, sets bit 7, and then ands the byte with $80 - collapsing
;  the ratchet to bit 7 alone.
;
;  That bit is the one cmd_readn and cmd_reads test to skip the authentication
;  result, and this is the only place in the ROM that sets it.
;==========================================================================
unlock_commit:
                lda     arg_b0
                bne     unlock_clear
                brset   5,unlock_flags,unlock_commit_step
                bra     unlock_clear

unlock_commit_step:
                bset    7,unlock_flags
                lda     unlock_flags
                and     #$80
                sta     unlock_flags
                rts

;==========================================================================
;  Reset the ratchet
;  -----------------
;  One clra and a store.  Reached from every failed step as well as from
;  command $57, so a wrong byte anywhere costs the host the whole sequence.
;==========================================================================
unlock_clear:
                clra
                sta     unlock_flags
                rts

;==========================================================================
;  Reply from an extended command
;  ------------------------------
;  The shared ending for the $50-$57 group: push the status byte and raise an
;  acknowledge.  Separate from cmd_complete because the group does not set
;  pending_op.
;==========================================================================
ext_reply_tail:
                clra
                ldx     #$0F

ext_reply_tail_loop:
                sta     ext_param_buf,x
                decx
                bne     ext_reply_tail_loop
                sta     ext_param_buf
                rts

;==========================================================================
;  Acknowledge a command
;  ---------------------
;  The ordinary ending for a handler: push the status byte as a one-byte
;  response and raise host interrupt 3.  Handlers that answer twice do not
;  come through here for their second reply.
;==========================================================================
cmd_complete:
                bsr     resp_fifo_clear
                lda     status
                and     #$F2
                sta     status
                sta     dec_out0
                ldx     #$17
                stx     PORTE
                jsr     dec_write

cmd_complete_step:
                jsr     resp_tail_a
                jsr     resp_tail_b
                jmp     host_int3

;==========================================================================
;  Finish a reply, first half
;  --------------------------
;  Clears bit 1 of the $07 shadow and writes $02 to decoder register $0B.
;
;  One of three handshakes around the response FIFO, and like the other two it
;  works on a shadow byte because the decoder's control registers cannot be
;  read back.  send_error calls all three in order.
;==========================================================================
resp_tail_a:
                lda     dec_reg07
                and     #$FD
                sta     dec_reg07
                lda     #$02
                ldx     #$0B
                stx     PORTE
                jmp     dec_write

;==========================================================================
;  Finish a reply, second half
;  ---------------------------
;  Pulses bit 6 of the $0A shadow - bset, write the whole byte, bclr - so the
;  bit is high for exactly one write, which is what marks a reply complete.
;
;  The same pulse shape as resp_fifo_clear's on bit 5, and for the same
;  reason: there is no read-modify-write available on a write-only register.
;==========================================================================
resp_tail_b:
                bset    6,dec_ctrl0A
                ldx     #$0A
                stx     PORTE
                lda     dec_ctrl0A
                jsr     dec_write
                bclr    6,dec_ctrl0A
                rts

;==========================================================================
;  Empty the response FIFO
;  -----------------------
;  Pulses bit 5 of the $0A shadow, which discards anything still queued, so a
;  new reply starts from an empty FIFO.
;
;  Called at the start of every routine that builds a response - if it were
;  not, a reply abandoned part-way would prefix the next one.
;==========================================================================
resp_fifo_clear:
                bset    5,dec_ctrl0A
                ldx     #$0A
                stx     PORTE
                lda     dec_ctrl0A
                jsr     dec_write
                bclr    5,dec_ctrl0A
                rts

;==========================================================================
;  Reply with an error
;  -------------------
;  Takes an error *index* in A, translates it through tbl_error_code, stores
;  the result in err_code, sets status bit 0 and clears bits 1-3 with
;  AND #$F2 ORA #$01, then pushes status and the code as a two-byte response
;  and raises host interrupt 5.
;
;  tbl_error_code is just $01 $02 $04 $08 $10 $20 $40 $80, so the translation
;  is "one shifted left by the index" done as a lookup, and the numbers the
;  firmware passes around are bit positions:
;
;      index 4  ->  $10   invalid parameter
;      index 5  ->  $20   wrong number of parameters
;      index 6  ->  $40   invalid command
;      index 7  ->  $80   drive not ready
;
;  Those four are exactly the documented host error codes, which is what
;  identifies both the table and the indices.
;==========================================================================
send_error:
                ldx     #$00
                stx     pending_op
                tax
                lda     tbl_error_code,x
                sta     err_code
                sta     dec_out1
                lda     status
                and     #$F2
                ora     #$01
                sta     status
                sta     dec_out0
                jsr     resp_error_extra
                jsr     resp_tail_a
                jsr     resp_tail_b
                jmp     host_int5

;==========================================================================
;  Record a seek error
;  -------------------
;  The same translation, but into err_seek with status bit 2, and it does not
;  reply - it sets req_flags bit 4 and returns, leaving the reply to one of
;  the deferred pushers.  A failed seek has to answer on its own schedule,
;  because the host is still waiting on the acknowledge the seek already
;  sent.
;==========================================================================
send_error_seek:
                ldx     #$00
                stx     pending_op
                tax
                lda     tbl_error_code,x
                sta     err_seek
                lda     status
                and     #$F2
                sta     status
                bset    2,status
                bset    4,req_flags
                rts

;==========================================================================
;  Error code table
;  ----------------
;  $01 $02 $04 $08 $10 $20 $40 $80 - one shifted left by the index, done as
;  eight bytes of ROM rather than a shift loop.  send_error and
;  send_error_seek are its only users.
;
;  It is what makes the error numbers in this source readable as indices:
;  what the host finally sees is the bit, and the four the firmware actually
;  uses - $10, $20, $40, $80 - match the published error codes for invalid
;  parameter, wrong parameter count, invalid command and drive not ready.
;==========================================================================
tbl_error_code:
                db      $01,$02,$04,$08,$10,$20,$40,$80

;==========================================================================
;  Push a two-byte error reply
;  ---------------------------
;  Empties the response FIFO and writes dec_out0 and dec_out1 - the status
;  byte and the error code - into decoder register $17.
;
;  send_error is its only caller, which is why the byte count is fixed at two
;  rather than taken as a parameter.
;==========================================================================
resp_error_extra:
                jsr     resp_fifo_clear
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                lda     dec_out1
                jmp     dec_write

;==========================================================================
;  Decoder reset request
;  ---------------------
;  Bit 0 of the decoder's interrupt status brings the firmware here: the
;  decoder is asking to be re-initialised.  Distinct from reset, which
;  restarts the controller.
;==========================================================================
warm_reset:
                jsr     clv_stop
                jmp     reset

;==========================================================================
;  Can a seek start?
;  -----------------
;  Refuses while the drive is idle or still spinning up.  Separate from the
;  command preconditions because the internal seeks - the ones the start-up
;  sequence and error recovery start - do not go through a command check.
;==========================================================================
seek_start_check:
                lda     drive_state
                cmp     #$01
                beq     seek_start_check_step2
                cmp     #$02
                beq     seek_start_check_step2
                brset   6,subq_ctladr,seek_start_check_step2
                brclr   0,disc_present,seek_start_check_step1
                brclr   0,drive_mode,seek_start_check_step2

seek_start_check_step1:
                jmp     set_mode_cdda

seek_start_check_step2:
                jsr     set_mode_cdrom
                rts

toc_read_tail3:
                lda     recovery_code
                cmp     #$0D
                bcc     seek_start_check_ret
                jsr     seek_progress
                lda     seek_dist_min
                bne     seek_start_check_step3
                lda     seek_dist_sec
                bne     seek_start_check_step3
                jmp     seek_start_check_tail2

seek_start_check_step3:
                jsr     msf_to_sectors
                jmp     seek_start_check_tail1

error_recovery_tail:
                brclr   7,drive_mode,seek_start_check_step4
                bset    3,PORTC

seek_start_check_step4:
                lda     #$0D
                sta     recovery_code

seek_start_check_ret:
                rts

;==========================================================================
;  Recover from a read failure
;  ---------------------------
;  Resets the servo coefficients, puts the drive into state $04 or $0C, and
;  restarts the read.  recovery_code says what went wrong and is non-zero for
;  as long as recovery is in progress, which is why so many routines refuse to
;  act while it is set.
;==========================================================================
error_recovery:
                lda     recovery_code
                beq     error_recovery_ret1
                lda     recovery_code
                cmp     #$0D
                bcs     error_recovery_ret1
                brset   5,seek_flags,error_recovery_ret1
                brset   6,seek_flags,error_recovery_ret1
                lda     seq_step
                cmp     #$0A
                beq     error_recovery_step1
                cmp     #$0C
                beq     error_recovery_step1
                rts

error_recovery_step1:
                brclr   0,servo_flags,error_recovery_ret1
                jsr     sector_seek_cmp1
                brset   3,seek_flags,error_recovery_step2
                lda     seek_dist_min
                ora     seek_dist_sec
                ora     seek_dist_frame
                beq     error_recovery_step2
                lda     #$01
                sta     seek_tmp
                jmp     seek_execute_tail2

error_recovery_ret1:
                rts

error_recovery_step2:
                brclr   3,seek_flags,error_recovery_step5
                brset   2,seek_flags,error_recovery_step3
                jmp     error_recovery_step9

error_recovery_step3:
                lda     seek_dist_min
                bne     error_recovery_step4
                lda     seek_dist_sec
                bne     error_recovery_step4
                bra     error_recovery_step5

error_recovery_step4:
                jmp     error_recovery_step13

error_recovery_step5:
                lda     recovery_code
                cmp     #$0E
                bcc     error_recovery_step7
                brclr   3,seek_flags,error_recovery_step6
                lda     seek_dist_frame
                cmp     #$03
                bcc     error_recovery_step10

error_recovery_step6:
                brset   1,audio_flags,error_recovery_step11
                lda     #$0E
                sta     recovery_code
                jsr     dec_ctrl_update

error_recovery_step7:
                brset   3,seek_flags,error_recovery_ret2
                lda     seek_dist_frame
                cmp     #$01
                bcc     error_recovery_ret2
                clr     recovery_code
                lda     #$04
                sta     drive_state
                bclr    1,req_flags
                bset    0,read_flags
                bclr    6,status
                brset   0,disc_present,error_recovery_step8
                bset    7,status
                bclr    5,status
                rts

error_recovery_step8:
                bset    5,status
                bclr    7,status
                rts

error_recovery_step9:
                lda     #$0C
                sta     recovery_code

error_recovery_step10:
                bset    2,seek_flags

error_recovery_ret2:
                rts

error_recovery_step11:
                bclr    6,status
                bclr    7,status
                bclr    5,status
                lda     #$01
                jsr     op_complete
                lda     #$04
                jsr     op_complete
                lda     #$0C
                sta     drive_state
                brset   2,seek_flags,error_recovery_step12
                lda     last_min
                sta     track_min
                lda     last_sec
                sta     track_sec
                lda     last_frame
                sta     track_frame
                lda     pos_min
                sta     read_min
                lda     pos_sec
                sta     read_sec
                lda     pos_frame
                sta     read_frame
                bset    2,seek_flags

error_recovery_step12:
                lda     #$7D
                sta     timer_70

error_recovery_step13:
                lda     #$01
                sta     recovery_code
                bset    3,drive_flags
                jmp     dec_ctrl_set20

seek_start_check_tail2:
                lda     track_min
                jsr     bcd_to_bin
                tax
                jsr     seek_time_lookup
                sta     arg_b1
                lda     #$08
                sta     servo_tmp
                lda     #$CA
                sta     arg_b0
                jsr     divide
                lda     seek_dist_frame
                jsr     bcd_to_bin
                ldx     arg_b0
                stx     servo_arg1
                clrx

error_recovery_loop:
                incx
                sub     servo_arg1
                bcc     error_recovery_loop
                decx
                brclr   3,seek_flags,error_recovery_step14
                cpx     #$01
                bcs     error_recovery_step16
                brset   3,seek_flags,error_recovery_step15

error_recovery_step14:
                incx

error_recovery_step15:
                clra
                sta     sector_hi
                stx     sector_lo
                jmp     seek_execute_tail1

error_recovery_step16:
                jmp     error_recovery_tail

;==========================================================================
;  Are we there yet?
;  -----------------
;  Measures the Sub Q position against seek_tgt_* and decides what to do from
;  read_flags bits 6 and 7, which sector_seek_cmp2 set: before the target it
;  adds, past it subtracts, and with neither bit set it just records the
;  current position.
;
;  The result goes into the same seek_dist_* bytes seek_execute uses, so the
;  settle logic does not care which of the two measured it.
;==========================================================================
seek_progress:
                brclr   6,read_flags,seek_progress_step2
                lda     subq_amin
                sta     servo_arg0
                lda     subq_asec
                sta     servo_arg1
                lda     subq_aframe
                sta     servo_tmp
                lda     seek_tgt_min
                sta     arg_b0
                lda     seek_tgt_sec
                sta     arg_b1
                lda     seek_tgt_frame
                sta     arg_b2
                ldx     #$03
                clc
                brset   7,read_flags,seek_progress_step1
                jsr     msf_add
                bra     seek_progress_step2

seek_progress_step1:
                jsr     msf_sub
                lda     msf_res_min
                sta     seek_dist_min
                lda     msf_res_sec
                sta     seek_dist_sec
                lda     msf_res_frame
                sta     seek_dist_frame
                bra     seek_progress_step3

seek_progress_step2:
                lda     subq_amin
                sta     seek_dist_min
                lda     subq_asec
                sta     seek_dist_sec
                lda     subq_aframe
                sta     seek_dist_frame

seek_progress_step3:
                lda     seek_dist_min
                sta     servo_arg0
                lda     seek_dist_sec
                sta     servo_arg1
                lda     seek_dist_frame
                sta     servo_tmp
                lda     track_min
                sta     arg_b0
                lda     track_sec
                sta     arg_b1
                lda     track_frame
                sta     arg_b2
                ldx     #$03
                jsr     msf_cmp
                jsr     set_bound_flag
                bcc     seek_progress_step4
                lda     track_min
                sta     servo_arg0
                lda     track_sec
                sta     servo_arg1
                lda     track_frame
                sta     servo_tmp
                lda     seek_dist_min
                sta     arg_b0
                lda     seek_dist_sec
                sta     arg_b1
                lda     seek_dist_frame
                sta     arg_b2

seek_progress_step4:
                clc
                jsr     msf_sub
                lda     msf_res_min
                sta     seek_dist_min
                lda     msf_res_sec
                sta     seek_dist_sec
                lda     msf_res_frame
                sta     seek_dist_frame
                rts

;==========================================================================
;  Compare against the seek target
;  -------------------------------
;  Two routines that work out whether the sector just read is before, at or
;  after the seek target, and set read_flags bits 6 and 7 accordingly.
;  seek_progress reads those two bits to decide whether to keep going, settle,
;  or declare the seek failed.
;==========================================================================
sector_seek_cmp1:
                lda     hdr_min
                sta     servo_arg0
                lda     hdr_sec
                sta     servo_arg1
                lda     hdr_frame
                sta     servo_tmp
                lda     track_min
                sta     arg_b0
                lda     track_sec
                sta     arg_b1
                lda     track_frame
                sta     arg_b2
                ldx     #$03
                jsr     msf_cmp
                jsr     set_bound_flag
                bcc     sector_seek_cmp1_step
                lda     track_min
                sta     servo_arg0
                lda     track_sec
                sta     servo_arg1
                lda     track_frame
                sta     servo_tmp
                lda     last_min
                sta     arg_b0
                lda     last_sec
                sta     arg_b1
                lda     last_frame
                sta     arg_b2

sector_seek_cmp1_step:
                clc
                jsr     msf_sub
                lda     msf_res_min
                sta     seek_dist_min
                lda     msf_res_sec
                sta     seek_dist_sec
                lda     msf_res_frame
                sta     seek_dist_frame
                rts

;==========================================================================
;  Decide where the sector sits relative to the target
;  ---------------------------------------------------
;  Sets read_flags bits 6 and 7 according to whether the sector just read is
;  before, at, or past the seek target.
;
;  It is the only writer of those two bits and seek_progress the only reader,
;  so between them they carry the seek's verdict from the sector path to the
;  settling logic.
;==========================================================================
sector_seek_cmp2:
                lda     hdr_min
                sta     servo_arg0
                lda     hdr_sec
                sta     servo_arg1
                lda     hdr_frame
                sta     servo_tmp
                lda     subq_amin
                sta     arg_b0
                lda     subq_asec
                sta     arg_b1
                lda     subq_aframe
                sta     arg_b2
                ldx     #$03
                jsr     msf_cmp
                bclr    7,read_flags
                bcc     sector_seek_cmp2_step
                bset    7,read_flags
                lda     subq_amin
                sta     servo_arg0
                lda     subq_asec
                sta     servo_arg1
                lda     subq_aframe
                sta     servo_tmp
                lda     hdr_min
                sta     arg_b0
                lda     hdr_sec
                sta     arg_b1
                lda     hdr_frame
                sta     arg_b2

sector_seek_cmp2_step:
                clc
                jsr     msf_sub
                lda     msf_res_min
                bne     sector_seek_cmp2_ret
                lda     msf_res_sec
                bne     sector_seek_cmp2_ret
                lda     msf_res_min
                sta     seek_tgt_min
                lda     msf_res_sec
                sta     seek_tgt_sec
                lda     msf_res_frame
                sta     seek_tgt_frame
                bset    6,read_flags

sector_seek_cmp2_ret:
                rts

;==========================================================================
;  Retry a seek
;  ------------
;  Puts the drive back to state $20 and starts the seek again.  Called when
;  seek_progress has decided the sled overshot or stalled.
;==========================================================================
seek_retry:
                brclr   2,drive_state,seek_retry_ret
                lda     #$0C
                sta     recovery_code
                bset    2,seek_flags
                lda     #$20
                sta     drive_state
                lda     #$7D
                sta     timer_70
                clra
                sta     servo_arg0
                sta     servo_arg1
                lda     #$01
                sta     servo_tmp
                lda     last_min
                sta     arg_b0
                lda     last_sec
                sta     arg_b1
                lda     last_frame
                sta     arg_b2
                clc
                jsr     msf_add
                lda     msf_res_min
                sta     track_min
                lda     msf_res_sec
                sta     track_sec
                lda     msf_res_frame
                sta     track_frame
                lda     msf_res_min
                sta     read_min
                lda     msf_res_sec
                sta     read_sec
                lda     msf_res_frame
                sta     read_frame

seek_retry_ret:
                rts

;==========================================================================
;  Work out the signal level
;  -------------------------
;  Combines the peak and average readings into the level the firmware judges
;  disc quality by.  Called from dec_wait_ready, so it runs once per sector
;  handed to the host.
;==========================================================================
level_calc:
                clra
                sta     level_acc
                lda     level_aa
                lsla
                lsla
                sta     level_acc2
                bclr    4,level_a9
                brclr   6,level_aa,level_calc_step1
                bset    4,level_a9

level_calc_step1:
                brset   4,drive_mode,level_calc_step4
                brset   5,drive_mode,level_calc_step3
                clra
                sta     level_a8
                lda     #$08
                sta     level_a9
                brset   1,dec_reg00,level_calc_step2
                lda     level_acc
                add     #$04
                sta     level_acc
                bra     level_calc_step5

level_calc_step2:
                brclr   2,sector_flags,level_calc_step7
                lda     level_acc
                add     #$0C
                sta     level_acc
                bra     level_calc_step5

level_calc_step3:
                lda     #$24
                sta     level_a8
                lda     #$09
                sta     level_a9
                bra     level_calc_step5

level_calc_step4:
                brclr   2,sector_flags,level_calc_step7
                brclr   0,dec_reg00,level_calc_step7
                lda     level_acc
                add     #$0C
                sta     level_acc
                lda     #$18
                sta     level_a8
                lda     #$09
                sta     level_a9

level_calc_step5:
                ldx     #$0E
                stx     PORTE
                lda     level_acc
                jsr     dec_write
                inc     PORTE
                lda     level_acc2
                jsr     dec_write
                bclr    7,level_a9
                brset   3,sector_flags,level_calc_step6
                bset    7,level_a9

level_calc_step6:
                bset    6,level_a9
                ldx     #$0C
                stx     PORTE
                lda     level_a8
                jsr     dec_write
                inc     PORTE
                lda     level_a9
                jsr     dec_write
                bset    3,dec_reg11
                rts

level_calc_step7:
                bset    3,status
                bset    2,err_id
                rts

;==========================================================================
;  Hand a sector to the host
;  -------------------------
;  Polls register $11 until the decoder is idle, runs level_calc, then pushes
;  either one byte of status or two - status with bit 2 set plus a $04 - and
;  raises interrupt 1, data ready.
;
;  Which of the two it sends turns on req_flags bit 3, so the extra byte is a
;  request made by whoever set that bit rather than anything about the sector.
;==========================================================================
dec_wait_ready:
                ldx     #$11
                stx     PORTE
                jsr     dec_read
                sta     dec_reg11
                and     #$07
                bne     dec_wait_ready_ret
                jsr     level_calc
                jsr     resp_fifo_clear
                lda     status
                sta     dec_out0
                brclr   3,req_flags,dec_wait_ready_step1
                bclr    3,req_flags
                lda     dec_out0
                and     #$F2
                ora     #$04
                sta     dec_out0
                lda     #$04
                sta     dec_out1
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                lda     dec_out1
                jsr     dec_write
                bra     dec_wait_ready_step2

dec_wait_ready_step1:
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write

dec_wait_ready_step2:
                bclr    0,read_flags
                jsr     host_int1

dec_wait_ready_ret:
                rts

;==========================================================================
;  Restart the decoder
;  -------------------
;  Re-applies the $20 control value and, if sled_flags bit 1 says the decoder
;  was left in a bad state, runs the full dec_init.  The cheap recovery, tried
;  before anything more drastic.
;==========================================================================
dec_restart:
                jsr     dec_ctrl_set20
                brclr   1,sled_flags,dec_restart_step
                bclr    1,sled_flags
                jsr     dec_init

dec_restart_step:
                bclr    0,sled_flags
                rts

;==========================================================================
;  CD-ROM or audio mode
;  --------------------
;  set_mode_cdrom sends $89 and set_mode_cdda sends $81 - the same mode
;  command with D19, the CD-ROM bit, set or clear.  Which one runs is decided
;  from disc_present in servo_on and seek_settle, so the servo chip's idea of
;  the disc type follows what the Q channel said it was.
;==========================================================================
set_mode_cdrom:
                brclr   4,dec_ctrl,set_mode_cdrom_ret
                lda     #$89
                ldx     #$04
                stx     servo_arg0
                ldx     #$08
                stx     servo_arg1
                jsr     servo_send24
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     dec_write
                ldx     #$10
                stx     PORTE
                clra
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                lda     #$0D
                sta     dec_mode_shadow
                bclr    4,dec_ctrl
                ldx     #$07
                stx     PORTE
                lda     dec_ctrl
                jsr     dec_write
                ldx     #$03
                stx     PORTE
                lda     dec_mode_shadow
                jsr     dec_write

set_mode_cdrom_ret:
                rts

;==========================================================================
;  Audio-CD mode
;  -------------
;  Sends $81 - the CXD2545's mode command with D19, the CD-ROM bit, clear.
;  set_mode_cdrom sends $89, the same command with it set.
;
;  Three routines choose between the pair from disc_present: servo_on,
;  seek_settle and audio_ctrl_b.  So the servo chip's idea of the disc type is
;  re-established at every point the drive might have changed what it is
;  doing.
;==========================================================================
set_mode_cdda:
                brset   4,dec_ctrl,set_mode_cdda_ret
                lda     #$81
                ldx     #$04
                stx     servo_arg0
                ldx     #$08
                stx     servo_arg1
                jsr     servo_send24
                lda     #$0F
                sta     dec_mode_shadow
                bset    4,dec_ctrl
                lda     #$08
                ldx     #$03
                stx     PORTE
                jsr     dec_write
                ldx     #$10
                stx     PORTE
                clra
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                inc     PORTE
                jsr     dec_write
                ldx     #$07
                stx     PORTE
                lda     dec_ctrl
                jsr     dec_write
                ldx     #$03
                stx     PORTE
                lda     dec_mode_shadow
                jsr     dec_write

set_mode_cdda_ret:
                rts

;==========================================================================
;  Host interrupt types
;  --------------------
;  Five entry points, one per response type, each setting a three-bit code in
;  host_int_code before the shared tail writes it to decoder register $16.
;  The decoder raises the host's interrupt line and the PlayStation reads the
;  code to learn what kind of response is waiting:
;
;      1  data ready        4  data end
;      2  command complete  5  error
;      3  acknowledge
;
;  cmd_complete raises 3 and send_error raises 5, which is what identified
;  them: those are exactly the documented acknowledge and error responses.
;==========================================================================
host_int1:
                bset    0,host_int_code
                bclr    1,host_int_code
                bclr    2,host_int_code
                jmp     host_int_raise

;==========================================================================
;  Interrupt type 2: second response
;  ---------------------------------
;  Sets host_int_code to 2 - clear bit 0, set bit 1, clear bit 2 - and goes to
;  host_int_raise, which writes it to decoder register $16.
;
;  Raised only by resp_push_status_x, the deferred pusher that carries a
;  command's second reply, which is how the host is told an operation it
;  already acknowledged has now produced its answer.
;
;  Building the constant 2 out of three bit operations, on a byte nothing ever
;  reads except the write that follows, is the oddest idiom in the ROM.  All
;  four of host_int2 to host_int5 do it.
;==========================================================================
host_int2:
                bclr    0,host_int_code
                bset    1,host_int_code
                bclr    2,host_int_code
                jmp     host_int_raise

;==========================================================================
;  Interrupt type 3: acknowledge
;  -----------------------------
;  Sets host_int_code to 3 and raises it.  cmd_complete is its only caller, so
;  every ordinary command acknowledgement in the firmware comes through this
;  one routine - which is what makes the type-3 identification certain.
;==========================================================================
host_int3:
                bset    0,host_int_code
                bset    1,host_int_code
                bclr    2,host_int_code
                jmp     host_int_raise

;==========================================================================
;  Interrupt type 4: data end
;  --------------------------
;  Sets host_int_code to 4 and raises it.  Called by req_resp_status and
;  resp_push_status - both deferred paths - so type 4 is what tells the host
;  an operation it already acknowledged has now finished.
;==========================================================================
host_int4:
                bclr    0,host_int_code
                bclr    1,host_int_code
                bset    2,host_int_code
                jmp     host_int_raise

;==========================================================================
;  Interrupt type 5: error
;  -----------------------
;  Sets host_int_code to 5 and raises it.  Its callers are exactly the two
;  error paths, send_error and resp_push_status_err, which pins the meaning as
;  firmly as host_int3's single caller does.
;==========================================================================
host_int5:
                bset    0,host_int_code
                bclr    1,host_int_code
                bset    2,host_int_code
                jmp     host_int_raise

;==========================================================================
;  Raise a host interrupt
;  ----------------------
;  The decoder's register $16 carries a 3-bit type code to the PlayStation
;  side.  This masks host_int_code to $07, writes it, and clears the byte
;  again.
;
;  host_int2 to host_int5 each set and clear the three bits of host_int_code
;  individually and then come here.  Building a constant with three bset/bclr
;  pairs instead of "lda #$03" is
;  the oddest idiom in the ROM.  It costs more bytes and more cycles and the
;  byte is write-only, so nothing reads the intermediate state.  There is no
;  functional reason for it; it just looks like the author treating a flag
;  byte as a flag byte out of habit.
;
;  Which code means what, read off the callers - and they line up exactly
;  with the five interrupt types the host side documents:
;
;    1  data ready        dec_wait_ready, and the Sub Q path
;    2  second response   resp_push_status_x, the deferred reply
;    3  acknowledge       cmd_complete, and nothing else
;    4  data end          req_resp_status, resp_push_status
;    5  error             send_error, resp_push_status_err
;
;  Type 3 having exactly one caller and type 5 exactly the two error paths is
;  what makes the mapping safe to rely on.
;==========================================================================
host_int_raise:
                lda     host_int_code
                and     #$07
                ldx     #$16
                stx     PORTE
                jsr     dec_write
                clr     host_int_code
                rts

;==========================================================================
;  Read one decoder register
;  -------------------------
;  PORTE must already hold the register number.  Drops XCS and XRD, waits
;  one cycle for the decoder to drive the bus, samples PORTA, then releases
;  both strobes.  PORTA is left as an input, which is its resting state.
;==========================================================================
dec_read:
                bclr    4,PORTD
                bclr    6,PORTD
                nop
                lda     PORTA                  ; one cycle for the decoder to drive the bus
                bset    6,PORTD
                bset    4,PORTD
                rts

;==========================================================================
;  Write one decoder register
;  --------------------------
;  The mirror of dec_read, with the extra work of turning PORTA around:
;  SYSCTL bit 0 banks the data-direction registers over the ports, so the
;  sequence is bank in, set PORTA to all-outputs, bank out, drive the data,
;  pulse XCS and XWR, then bank back in to restore PORTA as an input.
;
;  Both banked windows are bracketed with sei/cli - while the DDRs are
;  banked in, a write meant for a port would land on a direction register,
;  and the tick interrupt can reach the ports.
;
;  82 callers, against dec_read's 23 - this bus is written far more than it
;  is read.
;==========================================================================
dec_write:
                stx     servo_arg0
                sei
                bset    0,SYSCTL               ; bank the direction registers in
                ldx     #$FF
                stx     PORTA                  ; PORTA all outputs
                bclr    0,SYSCTL
                cli
                sta     PORTA                  ; drive the data
                bclr    4,PORTD
                bclr    5,PORTD
                nop
                bset    5,PORTD
                bset    4,PORTD
                sei
                bset    0,SYSCTL
                ldx     #$00                   ; and back to inputs
                stx     PORTA
                bclr    0,SYSCTL
                cli
                ldx     servo_arg0
                rts

;==========================================================================
;  Read the status registers
;  -------------------------
;  Reads registers $01 and $11 into their shadows in one go, because almost
;  everything that wants one wants the other.
;==========================================================================
dec_read_status:
                ldx     #$01
                stx     PORTE
                jsr     dec_read
                sta     dec_reg01
                ldx     #$11
                stx     PORTE
                jsr     dec_read
                sta     dec_reg11
                rts

;==========================================================================
;  BCD arithmetic on a core with no decimal mode
;  ---------------------------------------------
;  The 68HC05 has no decimal-adjust instruction, but it does set the half-carry
;  on a carry out of bit 3, and that is enough.  The whole family is built on
;  bhcc and bhcs:
;
;      bcd_adj_add   add 6 if the low nibble carried; if it did not, add 6
;                    anyway, and take it back off unless that produced a
;                    half-carry - which is the test for a nibble in $A-$F
;      bcd_adj_sub   subtract 6 if the nibble borrowed
;      bcd_adjust    the same, plus the $99 overflow check and a nega/sub
;                    $60/nega to correct the high nibble
;
;  The nega / sub #$60 / nega is the neat part: there is no "subtract from"
;  instruction, so it negates, subtracts, and negates back to get $60 minus
;  the value.
;==========================================================================
bcd_adjust:
                bcs     bcd_adjust_step
                cmp     #$99
                bls     bcd_adj_add

bcd_adjust_step:
                nega
                sub     #$60
                nega
                bsr     bcd_adj_add
                sec
                rts

;==========================================================================
;  BCD nibble correction after an add
;  ----------------------------------
;  The harder of the two directions.  If the half-carry is set the low nibble
;  carried and a plain add of 6 fixes it; if it is clear the nibble may still
;  be in $A-$F, which the flags do not say, so the routine adds 6 anyway and
;  takes it back off unless *that* produced a half-carry.
;
;  An add-and-undo to test a nibble is what a core with no decimal-adjust
;  instruction leaves you with.  bcd_adj_sub needs only the first half,
;  because a borrow out of bit 3 is unambiguous.
;==========================================================================
bcd_adj_add:
                bhcc    bcd_adj_add_step
                add     #$06
                rts

bcd_adj_add_step:
                add     #$06
                bhcs    bcd_adj_add_ret
                sub     #$06

bcd_adj_add_ret:
                rts

;==========================================================================
;  BCD subtract:  A = A - [X]
;  --------------------------
;  There is no decimal mode on this core, so the subtraction is done as
;  ~(~A + [X]), which is A - [X] with the carry coming out as a borrow, and
;  then corrected by $60 if it crossed a decade.  bcd_sbc is the same with a
;  borrow coming in, for the second and third digits of an MSF value.
;==========================================================================
bcd_sub:
                eor     #$FF
                add     ,x                     ; ~A + [X] is A - [X], with the carry coming out as a borrow
                eor     #$FF
                bcc     bcd_adj_sub
                bsr     bcd_adj_sub
                sub     #$60                   ; decimal correction across a decade
                sec
                rts

;==========================================================================
;  BCD nibble correction after a subtract
;  --------------------------------------
;  Two instructions: if the half-carry says the low nibble borrowed, take 6 off
;  to put it back in range.
;
;  The 68HC05 has no decimal-adjust instruction, but a borrow out of bit 3
;  sets the half-carry, and that is all a BCD correction needs.  bcd_adj_add
;  is the harder direction, because detecting a nibble already in $A-$F takes
;  an add-and-undo.
;==========================================================================
bcd_adj_sub:
                bhcc    bcd_adj_sub_ret
                sub     #$06

bcd_adj_sub_ret:
                rts

;==========================================================================
;  BCD subtract with borrow
;  ------------------------
;  eor #$FF / adc ,X / eor #$FF is A - [X] - borrow, using the identity that
;  subtracting is adding the complement, with the borrow arriving in the carry
;  and leaving in it.  Then the decimal correction, and sub #$60 if the result
;  went below zero.
;
;  bcd_adj_sbc is the nibble half of the same thing.
;==========================================================================
bcd_sbc:
                eor     #$FF
                adc     ,x
                eor     #$FF
                bcc     bcd_adj_sbc
                bsr     bcd_adj_sbc
                sub     #$60
                sec
                rts

;==========================================================================
;  BCD nibble correction after a subtract with borrow
;  --------------------------------------------------
;  Identical to bcd_adj_sub, and kept separate only because bcd_sbc needs a
;  target it can bsr to and then fall past - the two have different callers and
;  one of them uses the trick of calling its own tail.
;==========================================================================
bcd_adj_sbc:
                bhcc    bcd_adj_sbc_ret
                sub     #$06

bcd_adj_sbc_ret:
                rts

;==========================================================================
;  Clear the TOC
;  -------------
;  Zeroes toc_table and the track counts and drops drive_flags bit 7, so
;  GetTN and GetTD go back to refusing until a lead-in has been read again.
;==========================================================================
toc_table_clear:
                clra
                sta     disc_present
                clrx

toc_table_clear_loop:
                lda     #$FF
                sta     toc_table,x
                incx
                txa
                cmp     #$CB
                bcs     toc_table_clear_loop
                rts

;==========================================================================
;  Read a byte off the Sub Q line
;  ------------------------------
;  spi_read_byte uses the hardware SPI: read the status, write a dummy byte to
;  start a transfer, wait for the flag, take the result.  spi_read_bitbang
;  does the same by hand, for the one caller that needs a field which is not
;  byte-aligned - it clears SPE, clocks PORTC bit 2 itself, samples bit 0, and
;  turns the SPI back on afterwards.
;
;  The direction register agrees with that reading: PORTC is set to $3C, so
;  bits 2-5 are outputs and bit 0 an input, and every read of PORTC in the ROM
;  is of bit 0 while every write is to bits 2-5.
;==========================================================================
spi_read_byte:
                lda     SPSR
                clra
                sta     SPDR

spi_read_byte_loop:
                brclr   7,SPSR,spi_read_byte_loop
                lda     SPDR
                rts

;==========================================================================
;  Read the Sub Q line by hand
;  ---------------------------
;  Clears SPE, clocks PORTC bit 2 itself, and turns the SPI back on
;  afterwards.  See spi_read_byte.
;==========================================================================
spi_read_bitbang:
                clra
                clc
                brclr   0,PORTC,spi_read_bitbang_step1
                sec

spi_read_bitbang_step1:
                rora
                ldx     #$07

spi_read_bitbang_loop:
                bclr    2,PORTC
                clc
                brclr   0,PORTC,spi_read_bitbang_step2
                sec

spi_read_bitbang_step2:
                rora
                bset    2,PORTC
                decx
                bne     spi_read_bitbang_loop
                sta     servo_arg0
                bset    2,PORTC
                lda     #$71
                sta     SPCR
                lda     servo_arg0
                rts

;==========================================================================
;  Dead:  three named delays
;  -------------------------
;  Three two-instruction entries - ldx #$01, ldx #$06, ldx #$FF - each
;  branching into wait_ticks.  Named constants for one tick, six ticks and
;  255, which the live callers set up themselves instead.  All three
;  unreachable.
;==========================================================================
dead_wait1:
                ldx     #$01
                bra     wait_ticks

;==========================================================================
;  Unreachable: wait six ticks
;  ---------------------------
;  `ldx #$06` and a branch into wait_ticks.  One of three fixed-argument
;  entries sitting in a row - 1, 6 and 255 ticks - of which only the middle
;  one and wait_255 are dead here; wait_255 is live in six other images.
;==========================================================================
dead_wait6:
                ldx     #$06
                bra     wait_ticks

;==========================================================================
;  Spin for 255 ticks
;  ------------------
;  `ldx #$FF` then into wait_ticks.  In sc430930 this routine exists but
;  nothing calls it (dead_wait255 in src/sc430930/deadcode.txt); here it is
;  live, which is a good illustration of why a block being dead in one image
;  says nothing about the next.
;==========================================================================
wait_255:
                ldx     #$FF
                bra     wait_ticks

;==========================================================================
;  Spin for a while
;  ----------------
;  Busy-waits on the tick counter.  Only used during start-up, where there is
;  nothing else to do and no host waiting.
;==========================================================================
wait_ticks:
                bclr    7,tick_flag

wait_ticks_loop:
                brclr   7,tick_flag,wait_ticks_loop
                bclr    7,tick_flag
                decx
                bne     wait_ticks_loop
                rts

;==========================================================================
;  Wait for the auto-sequencer
;  ---------------------------
;  The CXD2545 runs focus search and track jumps by itself and reports
;  progress on XBUSY.  This addresses register $4 to put XBUSY on SENS and
;  spins until PORTB bit 7 goes idle.
;
;  One of the few places the firmware really does block, and it can afford to
;  because the auto-sequence is bounded by the servo chip's own timing.
;==========================================================================
autoseq_wait:
                lda     #$40
                clr     servo_arg0
                jsr     servo_send16
                lda     #$02

autoseq_wait_loop:
                jsr     delay_acc
                bne     autoseq_wait_loop
                rts

;==========================================================================
;  Servo configuration stages
;  --------------------------
;  Two steps of the start-up sequence that configure the servo rather than
;  move anything.  servo_cfg_a runs the auto-gain setup and, depending on
;  gain_flags, re-reads the averaging registers and presets the sled;
;  servo_cfg_b resets three of the coefficient tables and continues into the
;  sequence's next step.
;
;  Both clear op_flags bit 6 and set bit 5, which is how the sequence knows
;  configuration has been done.
;==========================================================================
servo_cfg_a:
                jsr     autogain_setup_a
                bclr    6,op_flags
                bset    5,op_flags
                bclr    3,op_flags
                brclr   7,gain_flags,servo_cfg_a_step
                jsr     trvsc_clear
                jsr     autogain_begin

servo_cfg_a_step:
                brclr   6,gain_flags,servo_cfg_a_ret
                jsr     sled_pos_preset
                jsr     disc_mode_apply

servo_cfg_a_ret:
                rts

;==========================================================================
;  Reset the servo coefficients
;  ----------------------------
;  Clears op_flags bit 6 and sets bit 5 to mark configuration done, then
;  rewrites three of the four coefficient tables and continues into the
;  fourth's tail rather than returning.
;
;  servo_cfg_a is the other configuration stage; it runs the gain setup
;  instead, and the two are called from different steps of the start-up
;  sequence.
;==========================================================================
servo_cfg_b:
                bclr    6,op_flags
                bset    5,op_flags
                jsr     gain_restore_trvsc
                jsr     servo_state_reset
                jsr     gain_restore_focus
                jmp     gain_restore_tracking

;==========================================================================
;  CLV configuration
;  -----------------
;  clv_config writes the spindle servo's coefficients; clv_mode_pick reads
;  servo_flags bits 3 and 4 and returns the matching $EX command in A for
;  servo_on to send.  Keeping the choice and the sending apart is what lets
;  servo_on use it on both of its paths.
;==========================================================================
clv_config:
                lda     #$D7
                clrx
                stx     servo_arg0
                stx     servo_arg1
                jsr     servo_send24
                lda     #$C6
                clr     servo_arg0
                jmp     servo_send16

;==========================================================================
;  Stop the spindle now
;  --------------------
;  $E0 with a zero argument - the CLV family's stop - sent unconditionally.
;  Separate from spindle_stop, which wraps the same command in a countdown; a
;  caller that wants the spindle stopped this instant comes here.
;==========================================================================
clv_stop:
                lda     #$E0
                clr     servo_arg0
                clr     servo_arg1
                jsr     servo_send24

;==========================================================================
;  Shut the servos down
;  --------------------
;  Raises PORTD bit 7, clears timer_68 and sends $00 and $20 - focus off and
;  tracking off.  The hard stop, used on the way to idle and before a reset.
;==========================================================================
servo_all_off:
                bset    7,PORTD
                clr     timer_68
                lda     #$00
                jsr     servo_send
                lda     #$20
                jmp     servo_send

;==========================================================================
;  Arm an auto-gain measurement
;  ----------------------------
;  Calls $499B to stage the measurement, returns early if gain_flags bit 3
;  says one is already running, clears bit 2 of servo_arg1 and sends $38.
;
;  $38 is the CXD2545's LEVEL / AUTO GAIN select (datasheet section 3-9's
;  command table for $38XX), so the argument byte chooses which of the level
;  comparators and auto-gain sources are enabled.  Reading the table's bit
;  order, the eight bits the firmware sends land on VCLM, VCLC, FLM, FLC0,
;  RFLM, RFLC, AGF and AGT, which would put the bit this routine clears on
;  RFLC - but that mapping assumes the 16-bit send puts the argument in D15-D8,
;  which I have not confirmed against a second use, so treat the specific bit
;  names as probable rather than settled.
;
;  Called from avrg_read and servo_cfg_a.
;==========================================================================
autogain_setup_a:
                jsr     autogain_arg_preset
                brset   3,gain_flags,autogain_setup_a_step
                lda     servo_arg1
                and     #$FB
                sta     servo_arg1

autogain_setup_a_step:
                lda     #$38
                jmp     servo_send24

;==========================================================================
;  The same, with the argument's top bit set
;  -----------------------------------------
;  Identical to autogain_setup_a except for three instructions: after clearing
;  bit 2 of servo_arg1 it also sets bit 7 (`lda servo_arg1 / ora #$80 / sta
;  servo_arg1`) before sending $38, and its early-exit path sets drive_flags
;  bit 3 on the way out.
;
;  So the two routines select two different auto-gain configurations from the
;  same command, and this one additionally records that it took the early exit.
;  Called from autogain_four and from seq_step1_done.
;==========================================================================
autogain_setup_b:
                jsr     autogain_arg_preset
                brset   3,gain_flags,autogain_setup_b_step
                lda     servo_arg1
                and     #$FB
                sta     servo_arg1

autogain_setup_b_step:
                lda     servo_arg1
                ora     #$80
                sta     servo_arg1
                lda     #$38
                jmp     servo_send24

;==========================================================================
;  Set the decoder control word
;  ----------------------------
;  dec_ctrl_set20 writes $20 into the control shadow and sends it;
;  dec_ctrl_update rebuilds the whole byte from drive_flags bit 1 and the
;  current mode and sends that.  The second exists because the register is
;  write-only, so after anything that might have changed the intent the only
;  safe move is to reconstruct the byte.
;==========================================================================
dec_ctrl_set20:
                bset    3,drive_flags
                lda     dec_ctrl
                ora     #$20
                sta     dec_ctrl

dec_ctrl_update_tail:
                ldx     #$07
                stx     PORTE
                lda     dec_ctrl
                jmp     dec_write

;==========================================================================
;  Rebuild the decoder control word
;  --------------------------------
;  Reconstructs the byte from drive_flags bit 1 and the current mode, because
;  the register is write-only and there is nothing to read back.  See
;  dec_ctrl_set20.
;==========================================================================
dec_ctrl_update:
                brset   1,drive_flags,dec_ctrl_set20
                brclr   6,subq_ctladr,dec_ctrl_update_step
                brclr   0,disc_present,dec_ctrl_set20

dec_ctrl_update_step:
                bclr    3,drive_flags
                lda     dec_ctrl
                and     #$DF
                sta     dec_ctrl
                bra     dec_ctrl_update_tail

;==========================================================================
;  Seek to a track number
;  ----------------------
;  Looks the track's start time out of the TOC and turns it into a position
;  seek.  This is the path Play takes when it is given a track number instead
;  of relying on Setloc.
;==========================================================================
track_seek_setup:
                brset   1,seek_flags,track_seek_setup_step1
                lda     #$01
                sta     track_hi

track_seek_setup_step1:
                lda     track_lo
                jsr     track_valid
                bcc     track_seek_setup_step2
                lda     toc_last_track
                sta     track_lo

track_seek_setup_step2:
                lda     track_lo
                sta     pos_tno
                lda     track_hi
                sta     pos_index
                clra
                sta     pos_tmin
                sta     pos_tsec
                bset    0,seek_flags
                bclr    2,seek_flags

drive_state_0C_tail:
                lda     #$7D
                sta     timer_70
                clra
                sta     timer_63
                lda     #$01
                sta     recovery_code
                clra
                cmp     seq_step
                bne     track_seek_setup_step3
                jsr     tracking_monitor

track_seek_setup_step3:
                jmp     dec_ctrl_set20

;==========================================================================
;  Move to state $0C
;  -----------------
;  The one writer of state $0C that is not error recovery.  Called from
;  audio_apply when the drive is running in state $04 and the audio path has
;  just been muted, which is the whole difference between the two states.
;==========================================================================
drive_state_0C:
                bset    2,seek_flags
                bclr    0,seek_flags
                bclr    1,seek_flags
                lda     #$0C
                sta     drive_state
                bra     drive_state_0C_tail

;==========================================================================
;  Keep tracking healthy
;  ---------------------
;  Called from sled_home when the drive is settled.  Clears PORTD bit 7 and
;  watches the tracking state, nudging the sled when the track is drifting
;  away from where the position counter says it should be.
;==========================================================================
tracking_monitor:
                brset   3,servo_flags,tracking_monitor_step
                lda     drive_state
                cmp     #$01
                beq     tracking_monitor_ret
                brset   0,drive_flags,tracking_monitor_ret

tracking_monitor_step:
                lda     #$BB
                sta     timer_72
                jsr     autoseq_wait
                jsr     clv_stop
                lda     #$2B
                sta     seq_timer
                bclr    7,PORTD
                lda     #$01
                sta     seq_step
                lda     #$02
                jmp     servo_send

tracking_monitor_ret:
                rts

;==========================================================================
;  Put the drive variables back
;  ----------------------------
;  Waits for the auto-sequencer, clears recovery_code and the whole of
;  seek_flags, re-applies the decoder control word, and then branches on how
;  far the start-up sequence had got - steps below 6, 8, 9 and the rest each
;  need different amounts undoing.
;
;  It declines entirely if seek_flags bit 6 is set, because a seek in its
;  final phase must not have its state cleared underneath it.
;==========================================================================
drive_reset_state:
                brset   6,seek_flags,drive_reset_state_step4
                jsr     autoseq_wait
                clra
                sta     recovery_code
                sta     seek_tmp
                sta     seek_flags
                jsr     dec_ctrl_set20
                lda     seq_step
                cmp     #$06
                bcs     drive_reset_state_step3
                cmp     #$08
                beq     drive_reset_state_step1
                cmp     #$09
                bne     drive_reset_state_step2

drive_reset_state_step1:
                jsr     servo_cfg_a

drive_reset_state_step2:
                lda     seq_step
                cmp     #$10
                bcc     drive_reset_state_ret
                lda     #$10
                sta     seq_step

drive_reset_state_ret:
                rts

drive_reset_state_step3:
                jmp     seq_step18_done

drive_reset_state_step4:
                clra
                sta     sector_hi
                jmp     seek_settle_tail

;==========================================================================
;  Look up a TOC entry
;  -------------------
;  Returns a track's two stored bytes in A and X, indexed by track number.
;  toc_index does the indexing - two bytes per entry, biased by the first
;  track - and track_valid is expected to have checked the number first.
;==========================================================================
toc_entry_get:
                jsr     toc_index
                lda     toc_entry_hi,x
                sta     bcd_tmp
                lda     toc_table,x
                sta     bcd_savex
                lda     bcd_savex
                ldx     bcd_tmp
                rts

;==========================================================================
;  Index into the TOC
;  ------------------
;  Two bytes per entry, biased by the first track number, so entry 0 is
;  whatever toc_first_track says rather than track 1.
;==========================================================================
toc_index:
                jsr     bcd_to_bin
                deca
                lsla
                tax
                rts

;==========================================================================
;  Pick the CLV mode
;  -----------------
;  Reads servo_flags bits 3 and 4 and returns the matching $EX command in A.
;  See clv_config.
;==========================================================================
clv_mode_pick:
                lda     #$E6
                brclr   3,servo_flags,clv_mode_pick_step
                brclr   4,servo_flags,clv_mode_pick_step
                lda     #$EE

clv_mode_pick_step:
                clr     servo_arg0
                clr     servo_arg1
                jmp     servo_send24

;==========================================================================
;  Send a 32-bit servo command
;  ---------------------------
;  Four bytes where servo_send24 sends three: the command in $8B and three
;  payload bytes from $8A, $89, $88, shifted out most-significant first and
;  then latched.  The 938+ servo part takes the wider coefficient write, which
;  is what all the coef_*_write routines use it for.
;
;  Note the ordering: A is parked in $8B first, so the caller passes the
;  command in A exactly as it would to servo_send24, and only the payload
;  width changes.
;==========================================================================
servo_send32:
                sta     arg_b0
                lda     servo_tmp
                bsr     servo_shift
                lda     servo_arg1
                bsr     servo_shift
                lda     servo_arg0
                bsr     servo_shift
                lda     arg_b0
                bra     servo_send

;==========================================================================
;  Send a 16- or 24-bit servo command
;  ----------------------------------
;  The CXD2545 takes the register number in the top nibble of the command
;  word, and these send the accumulator *last*, so A is always the byte
;  carrying it:
;
;      servo_send      A
;      servo_send16    servo_arg0, A
;      servo_send24    servo_arg1, servo_arg0, A
;
;  What settles the order is SENS.  The pin reports a different signal
;  depending on which register was addressed last, and all fifteen reads of
;  it in the ROM follow a command whose register makes the signal meaningful
;  - $38 then AGOK, $40 then XBUSY, $A0 then GFS, $50 then FOK.  If the
;  register nibble were in the other byte none of that would line up.
;==========================================================================
servo_send24:
                sta     servo_tmp
                lda     servo_arg1
                bsr     servo_shift
                lda     servo_arg0
                bsr     servo_shift
                lda     servo_tmp
                bra     servo_send

;==========================================================================
;  Send a 16-bit servo command
;  ---------------------------
;  Sends servo_arg0 and then A, so A always carries the byte with the register
;  nibble in it - see the servo_send24 block for why the order is certain.
;
;  The commonest of the three senders: every mode, audio control and function
;  spec command in the ROM goes through it.
;==========================================================================
servo_send16:
                sta     servo_tmp
                lda     servo_arg0
                bsr     servo_shift
                lda     servo_tmp

;==========================================================================
;  Send an 8-bit servo command with the latch
;  ------------------------------------------
;  A, then the XLAT pulse.  servo_shift sends without latching, which is how
;  SENS is steered.  See the block at $420F.
;==========================================================================
servo_send:
                bsr     servo_shift
                bclr    2,PORTD
                nop
                nop
                nop
                bset    2,PORTD
                rts

;==========================================================================
;  Shift eight bits to the CXD2545
;  -------------------------------
;  lsra puts bit 0 of A into the carry first, so commands go out least
;  significant bit first.  CLOK is taken low, DATA set up, then CLOK high to
;  clock it in.  servo_send adds the XLAT pulse that latches a complete
;  command.
;
;  The register number lives in the top nibble of the command word, and the
;  multi-byte senders transmit that byte last - see docs/servo.md.
;==========================================================================
servo_shift:
                ldx     #$07                   ; bit 0 of A goes out first

servo_shift_loop:
                bclr    3,PORTD
                lsra
                bcc     servo_shift_step1
                bset    1,PORTD
                bra     servo_shift_step2

servo_shift_step1:
                bclr    1,PORTD

servo_shift_step2:
                bset    3,PORTD
                decx
                bpl     servo_shift_loop
                rts

;==========================================================================
;  MSF subtract
;  ------------
;  $88-$8A minus $8B-$8D into $01FD-$01FF, least significant byte first, so
;  frames, then seconds, then minutes.
;
;  The borrow constants look wrong and are not: BCD here is two digits, so
;  everything is modulo 100.  Adding 75 frames is subtracting 25, and adding
;  60 seconds is subtracting 40 - which is exactly the -$25 and -$40 the code
;  uses.  msf_add is the same shape, comparing against $75 and $60 directly.
;==========================================================================
msf_sub:
                lda     servo_tmp
                ldx     #$8D
                jsr     bcd_sbc
                bcc     msf_sub_step1
                ldx     #$25                   ; a frame borrow is +75, which modulo 100 is -25
                stx     arg_b2
                ldx     #$8D
                jsr     bcd_sub
                sec

msf_sub_step1:
                sta     msf_res_frame
                bra     msf_sub_step2
                db      $98

msf_sub_step2:
                lda     servo_arg1
                ldx     #$8C
                jsr     bcd_sbc
                bcc     msf_sub_step3
                ldx     #$40                   ; a second borrow is +60, which modulo 100 is -40
                stx     arg_b1
                ldx     #$8C
                jsr     bcd_sub
                sec

msf_sub_step3:
                sta     msf_res_sec
                lda     servo_arg0
                ldx     #$8B
                jsr     bcd_sbc
                sta     msf_res_min
                rts

;==========================================================================
;  MSF add
;  -------
;  The counterpart to msf_sub, and easier to read: it compares each digit
;  against its limit directly, $75 for frames and $60 for seconds, rather
;  than relying on the modulo-100 trick the subtraction uses.
;==========================================================================
msf_add:
                lda     servo_tmp
                adc     arg_b2
                jsr     bcd_adjust
                bcs     msf_add_step1
                cmp     #$75                   ; frames roll over at 75
                bcs     msf_add_step2

msf_add_step1:
                ldx     #$75
                stx     servo_tmp
                ldx     #$8A
                jsr     bcd_sub
                sec
                sta     msf_res_frame
                bra     msf_add_step3

msf_add_step2:
                clc
                sta     msf_res_frame
                bra     msf_add_step3
                db      $98

msf_add_step3:
                lda     servo_arg1
                adc     arg_b1
                jsr     bcd_adjust
                bcs     msf_add_step4
                cmp     #$60                   ; seconds roll over at 60
                bcs     msf_add_step5

msf_add_step4:
                ldx     #$60
                stx     arg_b1
                ldx     #$8C
                jsr     bcd_sub
                sec
                sta     msf_res_sec
                bra     msf_add_step6

msf_add_step5:
                clc
                sta     msf_res_sec

msf_add_step6:
                lda     servo_arg0
                adc     arg_b0
                jsr     bcd_adjust
                sta     msf_res_min
                rts

;==========================================================================
;  Increment in BCD
;  ----------------
;  sec / adc #$00 adds one by way of the carry, then adjusts.  Adding nothing
;  plus a carry is cheaper than loading 1.
;==========================================================================
bcd_inc:
                sec
                adc     #$00
                jsr     bcd_adjust
                rts

;==========================================================================
;  Unreachable: subtract one in BCD
;  --------------------------------
;  `ldx #$01` into bcd_sub - a decrement that keeps the result a valid packed
;  BCD pair, which a plain `deca` would not: $10 would become $0F rather than
;  $09.  Live code calls bcd_sub directly with the amount it wants.
;==========================================================================
dead_bcd_dec:
                ldx     #$01
                jsr     bcd_sub
                rts

;==========================================================================
;  BCD to binary
;  -------------
;  Splits the byte, multiplies the high nibble by 10 with mul, and adds the
;  low one.  Nine instructions and no loop, which is what mul is there for.
;
;  It saves and restores X around the multiply because mul destroys it, and
;  bcd_savex is the only reason that byte exists.
;==========================================================================
bcd_to_bin:
                stx     bcd_savex
                tax
                and     #$0F
                sta     bcd_tmp
                txa
                lsra
                lsra
                lsra
                lsra
                ldx     #$0A
                mul
                add     bcd_tmp
                ldx     bcd_savex
                rts

;==========================================================================
;  Unreachable: convert a 16-bit value to BCD
;  ------------------------------------------
;  The wider sibling of bin_to_bcd, which is itself dead.  Subtracts 200 and
;  100 to get the hundreds, then four rounds of subtract-10-and-rotate for the
;  tens and units, assembling the result across A and X.  The closing
;  `ora #$F0 / eor $01FB` turns it into the packed form the caller wanted.
;  Gen 2 only.
;==========================================================================
dead_bin_to_bcd16:
                stx     bcd_savex
                clrx
                cmp     #$63
                bls     dead_bin_to_bcd16_step1
                sub     #$C8
                bcc     dead_bin_to_bcd16_step1
                add     #$64

dead_bin_to_bcd16_step1:
                lsra
                rorx
                lsra
                rorx
                lsra
                rorx
                sub     #$0A
                bcc     dead_bin_to_bcd16_step2
                add     #$0A

dead_bin_to_bcd16_step2:
                rolx
                rola
                sub     #$0A
                bcc     dead_bin_to_bcd16_step3
                add     #$0A

dead_bin_to_bcd16_step3:
                rolx
                rola
                sub     #$0A
                bcc     dead_bin_to_bcd16_step4
                add     #$0A

dead_bin_to_bcd16_step4:
                rolx
                rola
                sub     #$0A
                bcc     dead_bin_to_bcd16_step5
                add     #$0A

dead_bin_to_bcd16_step5:
                rolx
                lslx
                lslx
                lslx
                lslx
                stx     bcd_tmp
                ora     #$F0
                eor     bcd_tmp
                ldx     bcd_savex
                rts

;==========================================================================
;  Compare two MSF values
;  ----------------------
;  Compares minutes, then seconds, then frames, stopping at the first
;  difference so the carry and zero flags describe the whole comparison.  The
;  two operands are the arg_a and arg_b halves of the $88-$8D block.
;
;  Remember the borrow convention when reading the callers: carry set means
;  the first value is the smaller.
;==========================================================================
msf_cmp:
                lda     servo_arg0
                cmp     arg_b0
                bne     msf_cmp_ret
                lda     servo_arg1
                cmp     arg_b1
                bne     msf_cmp_ret
                lda     servo_tmp
                cmp     arg_b2

msf_cmp_ret:
                rts

;==========================================================================
;  First and last track
;  --------------------
;  Return toc_first_track and toc_last_track, or the defaults $01 and $99 if
;  drive_flags bit 7 says no TOC has been read.  The $99 is BCD for 99, the
;  highest track number a CD can carry.
;==========================================================================
first_track:
                lda     #$01
                brclr   7,drive_flags,first_track_ret
                lda     toc_first_track

first_track_ret:
                rts

;==========================================================================
;  Last track number
;  -----------------
;  Returns toc_last_track, or $99 if drive_flags bit 7 says no TOC has been
;  read - BCD for 99, the highest track number a CD can carry, so an
;  uninitialised answer is the widest possible rather than an error.
;
;  first_track is the same with a default of $01.
;==========================================================================
last_track:
                lda     #$99
                brclr   7,drive_flags,last_track_ret
                lda     toc_last_track

last_track_ret:
                rts

;==========================================================================
;  Dead:  three position accessors
;  -------------------------------
;  dead_end_pos returns either $01FA or $0212 depending on subq_flags bit 5;
;  dead_end_track does the same for $01F9 and $0211 and jumps to last_track if
;  the value is $AA; dead_sens_delay is a twelve-iteration software delay
;  followed by a SENS read into the carry.
;
;  The live code reads these pairs at each site rather than through an
;  accessor.  All three unreachable.
;==========================================================================
dead_end_pos:
                lda     track_hi
                brset   5,drive_state,dead_end_pos_ret
                lda     pos_index

dead_end_pos_ret:
                rts
                db      $C6,$01,$F9,$0A,$6D,$0A,$C6,$02
                db      $11,$A1,$AA,$26,$03,$CC,$43,$AB
                db      $81

;==========================================================================
;  Unreachable: a short delay that reports SENS
;  --------------------------------------------
;  Counts twelve down to zero, then samples PORTB bit 7 and returns the answer
;  in the carry - clear for low, set for high.  Returning a condition in the
;  carry rather than in A is how most of this firmware's predicates work, so
;  the caller would have branched on it directly.
;==========================================================================
dead_sens_delay:
                lda     #$0C

dead_sens_delay_loop:
                deca
                bne     dead_sens_delay_loop
                brset   7,PORTB,dead_sens_delay_step
                clc
                rts

dead_sens_delay_step:
                sec
                rts

;==========================================================================
;  Is this a real track?
;  ---------------------
;  Checks a track number against toc_first_track and toc_last_track.  Called
;  before any TOC lookup, which is what stops a bad track number indexing
;  past the end of toc_table.
;==========================================================================
track_valid:
                sta     servo_arg0
                jsr     first_track
                cmp     servo_arg0
                bhi     track_valid_step
                jsr     last_track
                cmp     servo_arg0
                bcs     track_valid_step
                clc
                lda     servo_arg0
                rts

track_valid_step:
                sec
                lda     servo_arg0
                rts

;==========================================================================
;  Record seek error index 4
;  -------------------------
;  The same index into the seek path instead: it sets status bit 2 and leaves
;  the reply to a deferred pusher rather than answering now.  Used by the
;  start-up sequence's failure steps, where the host is still waiting on an
;  earlier acknowledge.
;==========================================================================
send_seek_error_04:
                lda     #$04
                jmp     send_error_seek

;==========================================================================
;  Turn a distance into track jumps
;  --------------------------------
;  The sled moves in tracks, not in time, so a seek distance has to become a
;  jump count.  jump_calc does the conversion and jump_calc_fwd and
;  jump_calc_back issue the jumps in their direction.
;
;  The conversion is approximate by design - a CD's track pitch is constant
;  but the number of sectors per revolution is not - so a seek always
;  finishes by reading the position back and correcting, which is what
;  seek_progress is for.
;==========================================================================
jump_calc:
                brclr   3,seek_flags,jump_calc_step1
                jsr     jump_calc_fwd
                bra     jump_calc_step2

jump_calc_step1:
                jsr     jump_calc_back

jump_calc_step2:
                brset   6,servo_flags,jump_calc_step3
                brset   7,drive_mode,jump_calc_ret

jump_calc_step3:
                lsra
                lsra
                lsra
                sta     servo_arg0
                bne     jump_calc_ret
                lda     #$01

jump_calc_ret:
                rts

;==========================================================================
;  Look up a forward jump count
;  ----------------------------
;  Takes the high nibble of seek_dist_min and the high nibble of subq_amin,
;  forms 9 * current + distance with three shifts and two adds - no multiply,
;  because 9x is x*8 + x - and indexes tbl_jump_fwd.
;
;  Only the tens of minutes are used.  A seek is never expected to land from
;  this figure alone: it gets the sled roughly to the right radius, and
;  seek_progress reads the position back and corrects.
;==========================================================================
jump_calc_fwd:
                lda     seek_dist_min
                lsra
                lsra
                lsra
                lsra
                and     #$0F
                sta     servo_arg0
                lda     subq_amin
                lsra
                lsra
                lsra
                lsra
                and     #$0F
                sta     servo_arg1
                lsla
                lsla
                lsla
                add     servo_arg1
                add     servo_arg0
                tax
                lda     tbl_jump_fwd,x
                rts

;==========================================================================
;  Seek distance to jump count:  9 x 9
;  -----------------------------------
;  Eighty-one bytes, indexed by jump_calc_fwd as
;
;      9 * high_nibble(current minute) + high_nibble(distance in minutes)
;
;  so it is a two-dimensional table: rows are where the head is now, in tens
;  of minutes, and columns how far it has to go.
;
;      min 00-09   0F 20 2D 39 3F 44 49 4E 50
;      min 10-19   0A 0F 14 19 20 25 2B 32 00
;      min 20-29   08 0A 0F 14 19 1C 25 00 00
;      min 30-39   05 08 0A 0F 14 19 00 00 00
;      min 40-49   03 05 08 0A 0F 00 00 00 00
;      min 50-59   01 03 05 08 00 00 00 00 00
;      min 60-69   01 02 03 00 00 00 00 00 00
;      min 70-79   01 01 00 00 00 00 00 00 00
;      min 80-89   01 00 00 00 00 00 00 00 00
;
;  Two things in that shape confirm what it is.  It is **triangular**: the
;  zeros fill exactly the combinations that cannot happen, because you cannot
;  seek fifty minutes forward from minute forty of a seventy-four minute disc.
;  And the values fall down each column while rising along each row - a CD is
;  recorded at constant linear velocity, so a minute of playing time near the
;  centre spans many more tracks than a minute near the edge, and a seek of a
;  given duration therefore needs fewer jumps the further out you start.
;
;  So the table is the disc's geometry, tabulated.  Computing it would need a
;  square root; eighty-one bytes of ROM does not.
;==========================================================================
tbl_jump_fwd:
                db      $0F,$20,$2D,$39,$3F,$44,$49,$4E
                db      $50,$0A,$0F,$14,$19,$20,$25,$2B
                db      $32,$00,$08,$0A,$0F,$14,$19,$1C
                db      $25,$00,$00,$05,$08,$0A,$0F,$14
                db      $19,$00,$00,$00,$03,$05,$08,$0A
                db      $0F,$00,$00,$00,$00,$01,$03,$05
                db      $08,$00,$00,$00,$00,$00,$01,$02
                db      $03,$00,$00,$00,$00,$00,$00,$01
                db      $01,$00,$00,$00,$00,$00,$00,$00
                db      $01,$00,$00,$00,$00,$00,$00,$00
                db      $00

;==========================================================================
;  Look up a backward jump count
;  -----------------------------
;  Identical to jump_calc_fwd but for the row origin - read_min instead of
;  subq_amin - and the table it reads.
;==========================================================================
jump_calc_back:
                lda     seek_dist_min
                lsra
                lsra
                lsra
                lsra
                and     #$0F
                sta     servo_arg0
                lda     read_min
                lsra
                lsra
                lsra
                lsra
                and     #$0F
                sta     servo_arg1
                lsla
                lsla
                lsla
                add     servo_arg1
                add     servo_arg0
                tax
                lda     tbl_jump_back,x
                rts

;==========================================================================
;  Seek distance to jump count, backward
;  -------------------------------------
;  The same 9 x 9 layout and the same triangular shape, indexed the same way
;  except that jump_calc_back takes the row from read_min - the target - rather
;  than from the current position, which is the right origin when moving
;  inward.
;
;  Its values are larger throughout, so a backward seek of the same duration
;  is given more steps than a forward one.
;==========================================================================
tbl_jump_back:
                db      $1E,$2D,$50,$55,$5F,$64,$81,$96
                db      $96,$1B,$1E,$3C,$3F,$43,$48,$50
                db      $51,$00,$19,$1B,$1E,$2D,$32,$39
                db      $43,$00,$00,$12,$19,$1B,$1E,$2D
                db      $32,$00,$00,$00,$0C,$12,$19,$1B
                db      $1E,$00,$00,$00,$00,$05,$0C,$12
                db      $19,$00,$00,$00,$00,$00,$04,$05
                db      $08,$00,$00,$00,$00,$00,$00,$01
                db      $04,$00,$00,$00,$00,$00,$00,$00
                db      $01,$00,$00,$00,$00,$00,$00,$00
                db      $00

;==========================================================================
;  Sweep the sled and record where it stopped
;  ------------------------------------------
;  One step of the sled calibration sweep.  sled_flags bit 6 says which way
;  it is going: outward until sled_limit_check objects, then inward until
;  sled_limit_fwd does.
;
;  At each end it records entry_index - how many steps it managed - into
;  cal_0 or cal_1, picks the matching entry out of entry_tbl_a or
;  entry_tbl_b, and reverses.  Those two counts are what entry_scale and
;  entry_offset later turn into a position-to-step conversion.
;==========================================================================
sled_step:
                brclr   6,sled_flags,sled_step_step2
                jsr     sled_step_fwd
                bcs     sled_step_step1
                jsr     sled_limit_check
                bcs     sled_step_loop

sled_step_step1:
                bset    4,sector_flags
                bset    3,sled_flags
                bclr    6,sled_flags
                bclr    4,op_flags
                lda     entry_index
                sta     cal_0
                tax
                decx
                lda     entry_tbl_pos,x
                sta     toc_scratch2
                clra
                sta     entry_index
                rts

sled_step_loop:
                jmp     sled_pos_scale

sled_step_step2:
                jsr     sled_step_back
                bcs     sled_step_step3
                jsr     sled_limit_fwd
                bcc     sled_step_loop

sled_step_step3:
                bset    4,sector_flags
                bset    4,sled_flags
                bset    6,sled_flags
                bclr    4,op_flags
                lda     entry_index
                sta     cal_1
                tax
                decx
                lda     entry_tbl_neg,x
                sta     toc_scratch3
                clra
                sta     entry_index
                rts

;==========================================================================
;  One sled step
;  -------------
;  sled_step_fwd and sled_step_back each move the sled one step in their
;  direction and answer in the carry.  Both go through send_sled_volt, so the
;  step size is whatever voltage was last set.
;==========================================================================
sled_step_fwd:
                lda     sled_pos
                brclr   5,sled_flags,sled_step_fwd_step1
                add     #$06
                bra     sled_step_fwd_step2

sled_step_fwd_step1:
                add     #$0C

sled_step_fwd_step2:
                bcc     sled_step_fwd_step4
                brset   5,sled_flags,sled_step_fwd_step3
                bset    3,sled_flags
                bclr    6,sled_flags
                bclr    4,op_flags
                sec
                lda     sled_pos
                bra     sled_step_fwd_step4

sled_step_fwd_step3:
                bset    4,op_flags
                bclr    5,sled_flags
                clc
                clra

sled_step_fwd_step4:
                sta     sled_pos
                rts

;==========================================================================
;  One sled step inward
;  --------------------
;  Takes 6 off the sled position, or leaves it alone if sled_flags bit 5 says
;  the inner end has already been reached.  Six step units is the sweep's
;  granularity, and sled_step_fwd adds the same amount outward.
;==========================================================================
sled_step_back:
                lda     sled_pos
                brset   5,sled_flags,sled_step_back_step1
                sub     #$06
                bra     sled_step_back_step2

sled_step_back_step1:
                sub     #$0C

sled_step_back_step2:
                bcc     sled_step_back_step4
                brclr   5,sled_flags,sled_step_back_step3
                bset    4,sled_flags
                bset    6,sled_flags
                bclr    4,op_flags
                sec
                lda     sled_pos
                bra     sled_step_back_step4

sled_step_back_step3:
                bset    1,sector_flags
                bset    4,op_flags
                bset    5,sled_flags
                lda     #$01
                sta     timer_010E
                clra
                sta     toc_table
                sta     toc_entry_hi
                sta     toc_scratch1
                sub     #$0C
                clc

sled_step_back_step4:
                sta     sled_pos
                rts

;==========================================================================
;  The two limit tests, and their opposite senses
;  ----------------------------------------------
;  Both compare sled_pos against a bound and answer in the carry, and the two
;  are built the other way round from each other:
;
;      sled_limit_check   sec, then cmp #$F0   carry SET   = room left
;      sled_limit_fwd     clc, then cmp #$38   carry CLEAR = room left
;
;  So one returns "may continue" as a set carry and the other as a clear one,
;  and the callers in sled_step branch accordingly - bcs for the first, bcc
;  for the second.  Reading either in isolation is a good way to get the
;  direction backwards.
;
;  sled_flags bit 5 short-circuits both: it is the "which end are we at"
;  latch, and when it disagrees with the direction being tested the position
;  is not consulted at all.  The travel is $38 to $F0 in step units.
;==========================================================================
sled_limit_check:
                sec
                brset   5,sled_flags,sled_limit_check_ret
                lda     sled_pos
                cmp     #$A9

sled_limit_check_ret:
                rts

;==========================================================================
;  The inner limit test
;  --------------------
;  clc, then compare sled_pos against $38, so **carry clear** means there is
;  room left - the opposite sense from sled_limit_check, which uses sec and
;  $F0 and returns carry *set* for the same meaning.
;
;  sled_step branches bcc on this one and bcs on the other.  Reading either in
;  isolation is the easiest way to get the sled's direction backwards.
;==========================================================================
sled_limit_fwd:
                clc
                brclr   5,sled_flags,sled_limit_fwd_ret
                lda     sled_pos
                cmp     #$57

sled_limit_fwd_ret:
                rts

;==========================================================================
;  Clamp a position up to the first track
;  --------------------------------------
;  Compares the staged position against toc_table - the first TOC entry - and
;  raises it if it is lower.  So a seek computed from a miscounted sled
;  position cannot ask for a sector inside the lead-in.
;
;  sled_clamp_high is the other end of the same guard.  Both work on
;  ext_param_buf, which is where the position is staged between the
;  calculation and its use.
;==========================================================================
sled_clamp_low:
                lda     toc_table
                cmp     ext_param_buf
                bcc     sled_clamp_low_ret
                sta     ext_param_buf

sled_clamp_low_ret:
                rts

;==========================================================================
;  Bound a position against the TOC
;  --------------------------------
;  Adds $0A to the staged position and compares it against the first TOC
;  entry, clamping it if it would run past.  Named for what it does rather
;  than for the sled; it is in this group because sled_step is its caller,
;  but the bound it enforces is a disc address, not a step count.
;==========================================================================
sled_clamp_high:
                lda     ext_param_buf
                add     #$0A
                cmp     toc_table
                bcc     sled_clamp_high_ret
                bclr    4,op_flags
                brclr   6,sled_flags,sled_clamp_high_step1
                bset    3,sled_flags
                bclr    6,sled_flags
                lda     entry_index
                sta     cal_0
                bra     sled_clamp_high_step2

sled_clamp_high_step1:
                bset    4,sled_flags
                bset    6,sled_flags
                lda     entry_index
                sta     cal_1

sled_clamp_high_step2:
                clra
                sta     entry_index

sled_clamp_high_ret:
                rts

;==========================================================================
;  Scale the sled position
;  -----------------------
;  Applies the calibrated scale from entry_scale to the raw step count, using
;  divide.  The opposite direction from entry_scale's own use, and the reason
;  divide exists at all.
;==========================================================================
sled_pos_scale:
                lda     sled_pos
                lsla
                sta     servo_arg1
                lda     sled_pos_hi
                rola
                and     #$01
                brclr   5,sled_flags,sled_pos_scale_step
                ora     #$02

sled_pos_scale_step:
                ora     #$F4
                sta     servo_arg0
                lda     #$34
                jmp     servo_send24

sled_pos_preset_tail:
                lda     #$3A
                ldx     #$40
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jmp     servo_send24

;==========================================================================
;  Clear the focus bias
;  --------------------
;  Sends the focus bias command with a zero coefficient, which is how the
;  firmware cancels a bias it set during calibration.
;==========================================================================
focus_bias_off:
                lda     #$3A
                clrx
                stx     servo_arg0
                stx     servo_arg1
                jmp     servo_send24

;==========================================================================
;  Restore the auto-gain coefficients to their defaults
;  ----------------------------------------------------
;  Four routines that each clear one (n, n+4) pair of gain_flags and then put
;  one servo parameter back to the value the CXD2545 datasheet gives as its
;  reset default.  The $34 command is the coefficient RAM write: 24 bits, with
;  the payload's D15 clear, D14-D8 the coefficient address and D7-D0 the data
;  (datasheet section 3-14).
;
;      bits 3,7   gain_restore_trvsc     falls into trvsc_clear
;      bits 2,6   servo_state_reset      no coefficient - see below
;      bits 1,5   gain_restore_focus     K13 FOCUS AUTO GAIN    = $30
;      bits 0,4   gain_restore_tracking  K23 TRACKING AUTO GAIN = $30
;                                        K07 SLED AUTO GAIN     = $30
;
;  All three values are the datasheet's own defaults for those addresses
;  (section 3-19), which is what identifies these as a restore rather than a
;  tuning: the firmware is undoing its own adjustments.
;
;  So gain_flags is four two-bit fields, one per servo parameter, recording
;  that the parameter has been moved off its default - and these are the
;  routines that move it back and clear the record.
;
;  trvsc_clear is the odd one out.  Its payload is $F000, which has D15 set,
;  so it is not a coefficient write at all but the $3 register's SELECT
;  family: D15-D10 = 111100 selects TRVSC and the remaining ten bits are the
;  data, here zero.  It zeroes the tracking offset-cancel value.
;==========================================================================
gain_restore_trvsc:
                bclr    3,gain_flags
                bclr    7,gain_flags
                jmp     trvsc_clear

;==========================================================================
;  The broad reset, with no coefficient
;  ------------------------------------
;  The one member of the group above that writes no servo parameter.  Instead
;  it clears its gain_flags pair and then puts the mechanism back to a known
;  position: two sector flags, four sled flags, three op flags, the two TOC
;  scratch bytes to $FF, focus bias off, the entry index to zero, and finally
;  sled_pos_zero.
;
;  That places gain_flags bits 2 and 6 with focus bias and sled position
;  rather than with a filter coefficient.  Called from servo_cfg_b and from
;  error recovery, and it is what makes the sled's position believable again
;  after something has gone wrong with it.
;==========================================================================
servo_state_reset:
                bclr    2,gain_flags
                bclr    6,gain_flags
                bclr    1,sector_flags
                bclr    4,sector_flags
                lda     #$FF
                sta     toc_scratch2
                sta     toc_scratch3
                bclr    4,op_flags
                bclr    3,sled_flags
                bclr    4,sled_flags
                bclr    5,sled_flags
                bset    6,sled_flags
                bset    5,op_flags
                bclr    7,op_flags
                bclr    7,sled_flags
                jsr     focus_bias_off
                clra
                sta     entry_index
                jmp     servo_state_reset_tail

;==========================================================================
;  Reset the tracking coefficient
;  ------------------------------
;  Clears two gain_flags bits and sends register $34 with $13 $30 - one
;  24-bit command, one coefficient.
;==========================================================================
gain_restore_focus:
                bclr    1,gain_flags
                bclr    5,gain_flags
                lda     #$34
                ldx     #$13
                stx     servo_arg0
                ldx     #$30
                stx     servo_arg1
                jmp     servo_send24

gain_restore_tracking:
                bclr    0,gain_flags
                bclr    4,gain_flags
                lda     #$34
                ldx     #$23
                stx     servo_arg0
                ldx     #$30
                stx     servo_arg1
                jsr     servo_send24
                lda     #$34
                ldx     #$07
                stx     servo_arg0
                ldx     #$30
                stx     servo_arg1
                jmp     servo_send24

;==========================================================================
;  Zero the tracking coefficient
;  -----------------------------
;  The same register $34 with $F0 $00, which is the value that disables the
;  filter rather than tuning it.  servo_cfg_a uses it when the gain is about
;  to be measured, so the measurement is not biased by the previous setting.
;==========================================================================
trvsc_clear:
                lda     #$34
                ldx     #$F0
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jmp     servo_send24

servo_state_reset_tail:
                bclr    5,sled_flags
                clrx
                stx     sled_pos_hi
                stx     sled_pos
                bra     trvsc_clear_tail

;==========================================================================
;  Preset the sled position counter
;  --------------------------------
;  Clears the end-of-travel latch and sets the position to $10 without moving
;  anything, so an operation that knows where the sled is does not have to
;  home first to establish it.
;==========================================================================
sled_pos_preset:
                bclr    5,sled_flags
                clrx
                stx     sled_pos_hi
                ldx     #$10
                stx     sled_pos

trvsc_clear_tail:
                jsr     sled_pos_scale
                jmp     sled_pos_preset_tail

autogain_run_tail1:
                lda     #$3C
                sta     timer_010F
                bclr    5,op_flags
                bset    3,op_flags
                rts

;==========================================================================
;  Read the RF peak level
;  ----------------------
;  Turns the SPI off by writing $31 to SPCR, raises PORTC bit 2, sends audio
;  control $81 with a $20 argument to switch SQSO over to the PCM peak output,
;  and reads the byte back by hand through spi_read_bitbang.
;
;  That switch is the reason spi_read_bitbang exists.  The datasheet says SQSO
;  carries either Sub Q or the PCM peak and level depending on the command last
;  sent, so this is the one path that needs the line for something other than
;  Sub Q - and the hardware SPI is committed to the Sub Q framing.
;==========================================================================
peak_level_read:
                lda     #$31
                sta     SPCR
                bset    2,PORTC
                lda     #$81
                ldx     #$24
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jsr     servo_send24
                jsr     spi_read_bitbang
                sta     peak_value
                jsr     spi_read_byte
                sta     servo_arg0
                and     #$07
                sta     peak_field_a
                lda     servo_arg0
                and     #$38
                ldx     #$03

peak_level_read_loop1:
                lsra
                decx
                bne     peak_level_read_loop1
                sta     peak_field_b
                lda     #$31
                sta     SPCR
                bset    2,PORTC
                lda     #$02

peak_level_read_loop2:
                bclr    2,PORTC
                bset    2,PORTC
                deca
                bne     peak_level_read_loop2
                bset    2,PORTC
                lda     #$71
                sta     SPCR
                rts

peak_level_task_tail1:
                lda     peak_value
                cmp     toc_table
                bcc     peak_level_read_ret1
                sta     toc_table

peak_level_read_ret1:
                rts

peak_level_task_tail2:
                lda     toc_scratch1
                inca
                sta     toc_scratch1
                lda     peak_value
                add     toc_table
                sta     toc_table
                bcc     peak_level_read_ret2
                lda     toc_entry_hi
                inca
                sta     toc_entry_hi

peak_level_read_ret2:
                rts

;==========================================================================
;  Turn sled steps into a position
;  -------------------------------
;  entry_scale and entry_offset convert between the sled's step count and a
;  disc position, using the two sweep counts sled_step left in cal_0 and cal_1
;  as the scale and the origin.
;
;  So the conversion is calibrated per mechanism at start-up rather than being
;  a constant - which is the point of the sweep.
;==========================================================================
entry_scale:
                lda     toc_table
                sta     arg_b0
                lda     toc_entry_hi
                sta     servo_tmp
                lda     toc_scratch1
                sta     arg_b1
                jsr     divide
                lda     arg_b0
                sta     toc_table
                lda     toc_table
                ldx     entry_index
                brset   5,sled_flags,entry_scale_step1
                sta     entry_tbl_pos,x
                bra     entry_scale_step2

entry_scale_step1:
                sta     entry_tbl_neg,x

entry_scale_step2:
                incx
                stx     entry_index
                rts

autogain_run_tail2:
                jsr     cal_scan_b
                sta     cal_2
                jsr     cal_scan_a
                sta     cal_3
                jsr     entry_offset
                sta     ext_buf4
                sta     servo_tmp
                sta     servo_arg0
                lda     cal_2
                sta     servo_arg1
                jsr     signed_add
                cmp     #$FF
                beq     entry_scale_step3
                lda     cal_3
                sta     servo_arg1
                lda     servo_tmp
                sta     servo_arg0
                jsr     signed_sub
                cmp     #$FF
                beq     entry_scale_step3
                jsr     signed_combine
                jsr     cal_mean_45
                bra     entry_scale_step4

entry_scale_step3:
                jsr     cal_mean_23

entry_scale_step4:
                sta     cal_6
                rts

;==========================================================================
;  The origin of the sled conversion
;  ---------------------------------
;  Returns the offset half of the step-to-position conversion, from the sweep
;  count sled_step left in cal_1; entry_scale returns the scale, from cal_0.
;
;  Keeping the two apart lets the callers that only need to shift a position
;  avoid the multiply.
;==========================================================================
entry_offset:
                jsr     cal_magnitude
                brset   4,sector_flags,entry_offset_step
                add     #$0A
                rts

entry_offset_step:
                lda     toc_scratch2
                cmp     toc_scratch3
                bcs     entry_offset_ret
                lda     toc_scratch3

entry_offset_ret:
                rts

;==========================================================================
;  Search the signed calibration pair
;  ----------------------------------
;  entry_tbl_pos at $0110 and entry_tbl_neg at $0130 are two 32-byte tables
;  built at run time by entry_scale - the two halves of one signed curve.
;
;  The index arrives in servo_arg1 with bit 7 as the sign and bits 0-6 as the
;  magnitude.  This routine masks the sign off, tests it, and searches
;  entry_tbl_neg when it is set and entry_tbl_pos when it is clear; signed_sub
;  does the same with the two swapped.  The search walks *down* from the index
;  looking for the first entry that is not below servo_arg0, then returns where
;  it stopped with the sign bit put back - so the result is itself a signed
;  index into the same pair.
;==========================================================================
signed_add:
                lda     servo_arg1
                and     #$7F
                tax
                lda     servo_arg1
                and     #$80
                beq     signed_add_loop2

signed_add_loop1:
                lda     entry_tbl_neg,x
                cmp     servo_arg0
                bcc     signed_add_step1
                decx
                bpl     signed_add_loop1
                bra     signed_add_step2

signed_add_step1:
                txa
                ora     #$80
                tax
                bra     signed_add_step3

signed_add_step2:
                clrx

signed_add_loop2:
                lda     entry_tbl_pos,x
                cmp     servo_arg0
                bcc     signed_add_step3
                incx
                cpx     cal_0
                bcs     signed_add_loop2
                ldx     #$FF

signed_add_step3:
                stx     cal_4
                lda     cal_4
                rts

;==========================================================================
;  Sign-and-magnitude subtract
;  ---------------------------
;  Separates bit 7 from bits 0-6 on both operands, compares the magnitudes,
;  and builds the result's sign from which was larger - the long way round,
;  because the servo coefficients are sign-and-magnitude rather than two's
;  complement and the core has no help for that format.
;
;  signed_add is the other direction.  Working in the chip's format rather
;  than converting at each boundary is why these exist at all.
;==========================================================================
signed_sub:
                lda     servo_arg1
                and     #$7F
                tax
                lda     servo_arg1
                and     #$80
                bne     signed_sub_loop2

signed_sub_loop1:
                lda     entry_tbl_pos,x
                cmp     servo_arg0
                bcc     signed_sub_step2
                decx
                bpl     signed_sub_loop1
                clrx

signed_sub_loop2:
                lda     entry_tbl_neg,x
                cmp     servo_arg0
                bcc     signed_sub_step1
                incx
                cpx     cal_1
                bcs     signed_sub_loop2
                ldx     #$FF

signed_sub_step1:
                txa
                ora     #$80
                tax

signed_sub_step2:
                stx     cal_5
                lda     cal_5
                rts

;==========================================================================
;  Average the cal_4 / cal_5 measurement pair
;  ------------------------------------------
;  One of three near-identical routines entry_scale uses to reduce a pair of
;  calibration readings to a single signed number.  Each reading carries its
;  sign in bit 7 and its magnitude in bits 0-6, so the routine tests the two
;  sign bits, picks the branch for the four sign combinations, masks the
;  magnitudes, adds them and shifts right once for the mean - then puts the
;  sign back with ora #$80.
;
;  This one reads cal_4 and cal_5 and returns an 8-bit result in A.
;  cal_mean_23 is the same arithmetic on cal_2 and cal_3.
;==========================================================================
cal_mean_45:
                bclr    4,drive_flags
                lda     cal_4
                and     #$80
                bne     cal_mean_45_step1
                lda     cal_5
                and     #$80
                beq     cal_mean_45_step5
                bra     cal_mean_45_step2

cal_mean_45_step1:
                lda     cal_5
                and     #$80
                bne     cal_mean_45_step6

cal_mean_45_step2:
                lda     cal_5
                and     #$7F
                inca
                sta     servo_arg0
                lda     cal_4
                and     #$7F
                sta     servo_arg1
                cmp     servo_arg0
                bcs     cal_mean_45_step3
                sub     servo_arg0
                bra     cal_mean_45_step4

cal_mean_45_step3:
                lda     servo_arg0
                sub     servo_arg1
                bset    4,drive_flags

cal_mean_45_step4:
                lsra
                bra     cal_mean_45_step7

cal_mean_45_step5:
                lda     cal_4
                add     cal_5
                lsra
                bra     cal_mean_45_step7

cal_mean_45_step6:
                bset    4,drive_flags
                lda     cal_5
                and     #$7F
                sta     servo_arg0
                lda     cal_4
                and     #$7F
                add     servo_arg0
                lsra

cal_mean_45_step7:
                brclr   4,drive_flags,cal_mean_45_ret
                ora     #$80

cal_mean_45_ret:
                rts

;==========================================================================
;  Combine two sign-and-magnitude bytes
;  ------------------------------------
;  $0235 and $0236 each carry their sign in bit 7 and their size in the low
;  seven bits, so adding them means four cases rather than one `add`.  The
;  routine tests both signs, then either adds the magnitudes or subtracts the
;  smaller from the larger and takes the sign of the winner.
;
;  This is not two's complement: the hardware this feeds wants the sign
;  separate, and converting twice would cost more than handling the cases.
;==========================================================================
signed_combine:
                bclr    4,drive_flags
                lda     cal_4
                and     #$80
                bne     signed_combine_step1
                lda     cal_5
                and     #$80
                beq     signed_combine_step4
                bra     signed_combine_step2

signed_combine_step1:
                lda     cal_5
                and     #$80
                bne     signed_combine_step5

signed_combine_step2:
                lda     cal_5
                and     #$7F
                inca
                ldx     #$0C
                mul
                sta     servo_arg0
                lda     cal_4
                and     #$7F
                ldx     #$0C
                mul
                sta     servo_arg1
                cmp     servo_arg0
                bcs     signed_combine_step3
                sub     servo_arg0
                lsra
                bra     signed_combine_step6

signed_combine_step3:
                lda     servo_arg0
                sub     servo_arg1
                bset    4,drive_flags
                lsra
                nega
                bra     signed_combine_step6

signed_combine_step4:
                lda     cal_4
                ldx     #$0C
                mul
                sta     servo_arg0
                lda     cal_5
                ldx     #$0C
                mul
                add     servo_arg0
                rora
                bra     signed_combine_step6

signed_combine_step5:
                bset    4,drive_flags
                lda     cal_5
                and     #$7F
                ldx     #$0C
                mul
                sta     servo_arg0
                lda     cal_4
                and     #$7F
                ldx     #$0C
                mul
                add     servo_arg0
                rora
                nega

signed_combine_step6:
                sta     sled_level
                clra
                sta     sled_level_flag
                brclr   4,drive_flags,signed_combine_ret
                lda     #$01
                sta     sled_level_flag

signed_combine_ret:
                rts

;==========================================================================
;  Average the cal_2 / cal_3 pair
;  ------------------------------
;  The same arithmetic as cal_mean_45 - sign bits tested, magnitudes masked,
;  added, halved with lsra, sign restored with ora #$80 - but on cal_2 and
;  cal_3, and using cal_0 and cal_1 as the indices it looks up along the way.
;==========================================================================
cal_mean_23:
                bclr    4,drive_flags
                lda     cal_2
                and     #$80
                bne     cal_mean_23_step1
                lda     cal_3
                and     #$80
                beq     cal_mean_23_step5
                bra     cal_mean_23_step2

cal_mean_23_step1:
                lda     cal_3
                and     #$80
                bne     cal_mean_23_step6

cal_mean_23_step2:
                lda     cal_3
                and     #$7F
                inca
                sta     servo_arg0
                lda     cal_2
                and     #$7F
                sta     servo_arg1
                cmp     servo_arg0
                bcs     cal_mean_23_step3
                sub     servo_arg0
                bra     cal_mean_23_step4

cal_mean_23_step3:
                lda     servo_arg0
                sub     servo_arg1
                bset    4,drive_flags

cal_mean_23_step4:
                lsra
                bra     cal_mean_23_step7

cal_mean_23_step5:
                lda     cal_2
                add     cal_3
                lsra
                bra     cal_mean_23_step7

cal_mean_23_step6:
                bset    4,drive_flags
                lda     cal_3
                and     #$7F
                sta     servo_arg0
                lda     cal_2
                and     #$7F
                add     servo_arg0
                lsra

cal_mean_23_step7:
                brclr   4,drive_flags,cal_mean_23_ret
                ora     #$80

cal_mean_23_ret:
                rts

;==========================================================================
;  Reduce a measurement
;  --------------------
;  Takes the magnitude of a sign-and-magnitude value and scales it into the
;  range the servo register accepts.
;==========================================================================
cal_magnitude:
                lda     cal_2
                and     #$7F
                tax
                lda     cal_2
                and     #$80
                bne     cal_magnitude_step
                lda     entry_tbl_pos,x
                bra     cal_magnitude_ret

cal_magnitude_step:
                lda     entry_tbl_neg,x

cal_magnitude_ret:
                rts

;==========================================================================
;  Scan a coefficient for its best setting
;  ---------------------------------------
;  Starts from cal_1 - 1 with a $FF marker in servo_arg0 and steps the
;  coefficient down, taking a reading through avrg_read at each step and
;  keeping whichever setting measured best.
;
;  Slow, because every step waits for an averaging measurement to complete, so
;  it only runs during start-up where nothing is waiting on it.  cal_scan_a
;  scans the other coefficient.
;==========================================================================
cal_scan_b:
                ldx     cal_1
                decx
                lda     #$FF
                sta     servo_arg0

cal_scan_b_loop1:
                lda     entry_tbl_neg,x
                cmp     servo_arg0
                beq     cal_scan_b_step1
                bcc     cal_scan_b_step2

cal_scan_b_step1:
                sta     servo_arg0
                txa
                ora     #$80
                sta     servo_arg1

cal_scan_b_step2:
                decx
                bpl     cal_scan_b_loop1
                clrx

cal_scan_b_loop2:
                lda     entry_tbl_pos,x
                cmp     servo_arg0
                beq     cal_scan_b_step3
                bcc     cal_scan_b_step4

cal_scan_b_step3:
                sta     servo_arg0
                stx     servo_arg1

cal_scan_b_step4:
                incx
                cpx     cal_0
                bcs     cal_scan_b_loop2
                lda     servo_arg1
                rts

;==========================================================================
;  Scan for a calibration point
;  ----------------------------
;  cal_scan_a and cal_scan_b step a coefficient through its range, reading the
;  result back through avrg_read each time, and keep whichever setting
;  measured best.  The slow path, used only at start-up.
;==========================================================================
cal_scan_a:
                ldx     cal_0
                decx
                lda     #$FF
                sta     servo_arg0

cal_scan_a_loop1:
                lda     entry_tbl_pos,x
                cmp     servo_arg0
                beq     cal_scan_a_step1
                bcc     cal_scan_a_step2

cal_scan_a_step1:
                sta     servo_arg0
                stx     servo_arg1

cal_scan_a_step2:
                decx
                bpl     cal_scan_a_loop1
                clrx

cal_scan_a_loop2:
                lda     entry_tbl_neg,x
                cmp     servo_arg0
                beq     cal_scan_a_step3
                bcc     cal_scan_a_step4

cal_scan_a_step3:
                sta     servo_arg0
                txa
                ora     #$80
                sta     servo_arg1

cal_scan_a_step4:
                incx
                cpx     cal_1
                bcs     cal_scan_a_loop2
                lda     servo_arg1
                rts

;==========================================================================
;  Apply the sled calibration
;  --------------------------
;  Turns the two sweep counts into the scale and offset that entry_scale and
;  entry_offset use.  The one calibration result that outlives start-up,
;  because every later seek depends on it.
;==========================================================================
cal_sled_apply:
                jsr     sled_step
                bclr    4,drive_flags
                lda     cal_6
                and     #$7F
                sta     servo_arg0
                lda     cal_6
                and     #$80
                bne     cal_sled_apply_step1
                brset   5,sled_flags,cal_sled_apply_ret
                lda     servo_arg0
                ldx     #$0C
                mul
                sta     servo_arg0
                lda     sled_pos
                cmp     servo_arg0
                bcs     cal_sled_apply_ret
                bra     cal_sled_apply_step2

cal_sled_apply_step1:
                brclr   5,sled_flags,cal_sled_apply_step2
                lda     servo_arg0
                inca
                ldx     #$0C
                mul
                nega
                sta     servo_arg0
                lda     sled_pos
                cmp     servo_arg0
                bcs     cal_sled_apply_ret

cal_sled_apply_step2:
                bset    4,drive_flags

cal_sled_apply_ret:
                rts

;==========================================================================
;  The rest of the servo set-up
;  ----------------------------
;  The commands that did not fit servo_init_coeffs or clv_config, sent once
;  from reset.  Grouped by nothing more than being left over, which is why the
;  name says so.
;==========================================================================
servo_misc_init:
                lda     #$3F
                clrx
                stx     servo_arg0
                ldx     #$08
                stx     servo_arg1
                jmp     servo_send24

;==========================================================================
;  Load the fixed auto-gain argument
;  --------------------------------
;  Puts $14 and $0E into $88/$89 and returns, leaving the caller to send them.
;  Eight routines in the auto-gain path want the same pair, so it is kept in
;  one place; that it only loads, and does not send, is what lets each caller
;  choose its own command byte.
;==========================================================================
autogain_arg_preset:
                ldx     #$14
                stx     servo_arg0
                ldx     #$0E
                stx     servo_arg1
                rts

;==========================================================================
;  Write servo coefficient $98, scaled from A
;  ------------------------------------------
;  The only one of the family that takes an argument: A is shifted left four
;  times, so the caller passes a value in the low nibble and it lands in the
;  high nibble of the coefficient.  That is the shape of a gain field, and it
;  saves every caller from doing the shift.
;==========================================================================
coef_98_write:
                sta     arg_tmp
                lda     #$34
                ldx     #$98
                stx     servo_arg0
                ldx     arg_tmp
                lslx
                lslx
                lslx
                lslx
                stx     servo_arg1
                clrx
                stx     servo_tmp
                jmp     servo_send32

;==========================================================================
;  Trampoline into auth_sce_check
;  ------------------------------
;  A single jmp, for the same reason as auth_sce_restart.
;==========================================================================
auth_sce_check_jump:
                jmp     auth_sce_check_jump_tail

;==========================================================================
;  Unreachable: read a servo register back into $0230/$0231
;  --------------------------------------------------------
;  Sends command $39 with payload $83 through servo_send24, calls the
;  bit-banged reader, and stores the two bytes it gets to $0230 and $0231.
;  Live code stores a readback to $0102-$0104 instead, so this is the older
;  destination.
;
;  It sits immediately after str_region's "...of America", which is what hid
;  it: the block reads as a continuation of the string table unless you notice
;  that auth_compare's index stops at $04 and so never reaches this far.
;==========================================================================
dead_servo_readback:
                lda     #$81
                ldx     #$20
                stx     servo_arg0
                clrx
                stx     servo_arg1
                jsr     servo_send24
                lda     #$31
                sta     SPCR
                bset    2,PORTC
                jsr     spi_read_bitbang
                jsr     spi_read_byte
                jsr     spi_read_byte
                sta     servo_arg0
                jsr     spi_read_byte
                sta     servo_arg1
                ldx     servo_arg0
                lda     servo_arg1
                and     #$0F
                beq     dead_servo_readback_step
                ldx     #$FF

dead_servo_readback_step:
                stx     arg_index
                lda     #$81
                clrx
                stx     servo_arg0
                stx     servo_arg1
                jsr     servo_send24
                lda     arg_index
                rts

;==========================================================================
;  Finish an operation
;  -------------------
;  Clears pending_op and the operation flags and requests the deferred reply
;  that tells the host the operation has finished.
;==========================================================================
op_complete:
                cmp     pending_op
                bne     op_complete_ret
                lda     #$00
                sta     pending_op
                bset    6,req_flags
                bclr    7,req_flags

op_complete_ret:
                rts

;==========================================================================
;  Deferred replies
;  ----------------
;  The last three calls of the main loop, and the firmware's answer to a
;  problem it cannot solve any other way: a reply can only be loaded when the
;  decoder's FIFO is free, and the routine that wants to reply has no way to
;  wait.
;
;  So each of these three has the same shape.  Test a req_flags bit; if it is
;  clear there is nothing to send.  Read decoder register $11 and test bits
;  0-2; if the decoder is busy, return and try again on the next turn of the
;  main loop.  Otherwise clear the flag, push the bytes, and raise the
;  interrupt.
;
;      resp_push_status_x    req_flags bit 6, interrupt 2
;      resp_push_status      req_flags bit 5, interrupt 4
;      resp_push_status_err  req_flags bit 4, interrupt 5
;
;  Nothing blocks and nothing is lost: a routine that wants to answer sets a
;  bit and carries on, and the reply goes out on whichever pass of the loop
;  the decoder is ready for it.  This is what lets Stop, Pause and the seeks
;  answer twice.
;==========================================================================
resp_push_status_x:
                brclr   6,req_flags,resp_push_status_x_ret
                ldx     #$11
                stx     PORTE
                jsr     dec_read
                and     #$07
                bne     resp_push_status_x_ret
                bclr    2,sled_flags
                bclr    6,req_flags
                jsr     resp_fifo_clear
                brset   7,req_flags,resp_push_status_x_step1
                lda     status
                ldx     #$17
                stx     PORTE
                jsr     dec_write
                jmp     host_int2

resp_push_status_x_ret:
                rts

resp_push_status_x_step1:
                bclr    7,req_flags
                brset   7,disc_flags,resp_push_status_x_step2
                brset   6,disc_flags,resp_push_status_x_step2
                lda     status
                sta     dec_out0
                clra
                sta     dec_out1
                jsr     resp_build_id
                jmp     host_int2

resp_push_status_x_step2:
                lda     status
                and     #$F2
                sta     status
                bset    3,status
                lda     status
                sta     dec_out0
                lda     disc_flags
                and     #$FE
                sta     err_id
                sta     dec_out1
                jsr     resp_build_id
                jmp     host_int5

;==========================================================================
;  Build the GetID reply
;  ---------------------
;  Puts the four bytes auth_compare collected into the response, after status
;  and two bytes of flags - so GetID reports the region verdict this
;  controller already reached.  See cmd_getid and docs/region.md.
;==========================================================================
resp_build_id:
                lda     id_byte0
                sta     dec_out2
                lda     id_byte1
                sta     dec_out3
                lda     auth_rx
                sta     dec_out4
                lda     auth_rx1
                sta     dec_out5
                lda     auth_rx2
                sta     dec_out6
                lda     auth_rx3
                sta     dec_out7
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                lda     dec_out1
                jsr     dec_write
                lda     dec_out2
                jsr     dec_write
                lda     dec_out3
                jsr     dec_write
                lda     dec_out4
                jsr     dec_write
                lda     dec_out5
                jsr     dec_write
                lda     dec_out6
                jsr     dec_write
                lda     dec_out7
                jsr     dec_write
                rts

;==========================================================================
;  Request a deferred status reply
;  -------------------------------
;  Sets the req_flags bit and raises interrupt 4.  See the resp_push_status_x
;  block for how the deferred replies work.
;==========================================================================
req_resp_status:
                bset    5,req_flags
                rts

;==========================================================================
;  Deferred status reply
;  ---------------------
;  req_flags bit 5, interrupt 4.  Tests its flag, checks decoder register $11
;  bits 0-2 for a busy decoder, and if the decoder is ready pushes the single
;  status byte and raises data-end.
;
;  If the decoder is busy it simply returns, and the main loop tries again on
;  its next turn - see the resp_push_status_x block for why all three pushers
;  are built this way.
;==========================================================================
resp_push_status:
                brclr   5,req_flags,resp_push_status_ret
                ldx     #$11
                stx     PORTE
                jsr     dec_read
                sta     dec_reg11
                and     #$07
                bne     resp_push_status_ret
                bclr    5,req_flags
                jsr     resp_fifo_clear
                lda     status
                sta     dec_out0
                ldx     #$17
                stx     PORTE
                lda     dec_out0
                jsr     dec_write
                jmp     host_int4

resp_push_status_ret:
                rts

;==========================================================================
;  Deferred error reply
;  --------------------
;  Worth reading next to cmd_getparam.  Both select one of err_id, err_seek
;  and err_code according to status bits 3, 2 and 0 - the same three tests in
;  the same order.
;
;  Here the selected byte is pushed.  In cmd_getparam it is zeroed again
;  before it ever reaches the FIFO.  So the mechanism works, and works in
;  this path; the GetParam path has a defect rather than a different design.
;==========================================================================
resp_push_status_err:
                brclr   4,req_flags,resp_push_status_err_ret
                ldx     #$11
                stx     PORTE
                jsr     dec_read
                sta     dec_reg11
                and     #$07
                bne     resp_push_status_err_ret
                bclr    4,req_flags
                bclr    2,sled_flags
                lda     status
                and     #$0D
                beq     resp_push_status_err_ret
                brclr   3,status,resp_push_status_err_step1
                lda     err_id
                sta     dec_out1

resp_push_status_err_step1:
                brclr   2,status,resp_push_status_err_step2
                lda     err_seek
                sta     dec_out1

resp_push_status_err_step2:
                brclr   0,status,resp_push_status_err_step3
                lda     err_code
                sta     dec_out1

resp_push_status_err_step3:
                jsr     resp_fifo_clear
                lda     status
                sta     dec_out0
                ldx     #$17
                stx     PORTE
                jsr     dec_write
                lda     dec_out1
                ldx     #$17
                stx     PORTE
                jsr     dec_write
                jmp     host_int5

resp_push_status_err_ret:
                rts

;==========================================================================
;  Delay by A
;  ----------
;  A counted delay, with auth_flags bit 1 toggled around it so the
;  authentication machine is not stepped while the delay runs.  That is the
;  one place the delay has a side effect, and the reason it is not just a
;  loop.
;==========================================================================
delay_acc:
                nop
                deca
                bne     delay_acc
                rts

;==========================================================================
;  Unused interrupt vectors
;  ------------------------
;  A bare rti, pointed at by five of the eight vectors.  Only the timer vector
;  does any work, so every other source - including the 16-bit timer the main
;  firmware never uses - lands here and returns.
;==========================================================================
irq_ignore:
                rti

;==========================================================================
;  Turn a reading into a value
;  ---------------------------
;  Takes the eight bits sens_read_8 collected and splits them into the
;  magnitude and the two 3-bit fields the caller expects.
;==========================================================================
avrg_decode:
                lda     servo_arg0
                and     #$20
                bne     avrg_decode_step1
                lda     servo_arg0
                and     #$02
                bne     avrg_decode_step3
                lda     servo_arg0
                and     #$0C
                beq     avrg_decode_step3
                jmp     avrg_decode_step2

avrg_decode_step1:
                jsr     sens_read_8
                sta     servo_arg0
                jsr     sens_read_8
                sta     servo_arg1
                rts

avrg_decode_step2:
                clrx
                jsr     sens_read_byte
                sta     servo_arg0
                jsr     sens_read_8
                sta     servo_arg1
                rts

avrg_decode_step3:
                clr     servo_arg0
                jsr     sens_read_8
                sta     servo_arg1
                rts

;==========================================================================
;  Clock eight bits off SENS
;  -------------------------
;  PORTC bit 5 is the clock: lower it, read PORTB bit 7 into the carry with
;  brclr, rotate it into A, raise it again, eight times.  The same hand-rolled
;  shift as spi_read_bitbang, for the same reason - the hardware SPI is wired
;  to the Sub Q line, not to SENS.
;==========================================================================
sens_read_8:
                ldx     #$07

;==========================================================================
;  Clock a byte off SENS
;  ---------------------
;  The $39 servo command selects one of the CXD2545's internal averaging
;  registers and its value comes back serially on SENS rather than as a
;  single level.  PORTC bit 5 is the clock: lower it, read PORTB bit 7 into
;  the carry, rotate it into A, raise it again, eight times.
;
;  This is the same trick as spi_read_bitbang - a line the hardware SPI
;  normally handles, driven by hand because the transfer does not fit what
;  the SPI can do.
;==========================================================================
sens_read_byte:
                clra

sens_read_byte_loop:
                bclr    5,PORTC
                clc
                brclr   7,PORTB,sens_read_byte_step
                sec

sens_read_byte_step:
                rola
                bset    5,PORTC
                decx
                bpl     sens_read_byte_loop
                rts

;==========================================================================
;  Timer interrupt
;  ---------------
;  The only live interrupt source.  Sets tick_flag for task_tick to find,
;  acknowledges the tick, and - if the authentication machine is enabled -
;  runs one state of it before returning.
;
;  auth_dispatch is called from here rather than from the main loop because
;  it is sampling a serial line and needs an even cadence.
;==========================================================================
irq_tick:
                bset    7,tick_flag
                bset    2,TICKSTAT
                rti                            ; only if the authentication machine is enabled

;==========================================================================
;  Feed the machine one byte per Sub Q frame
;  -----------------------------------------
;  subq_read calls this once a frame.  Gated on $44 bits 1 and 2 - the pair
;  that says the check is running and has not finished - it spends the $022F
;  budget a frame at a time and dispatches to whichever state is current,
;  reaching it through auth_sce_dispatch and the $78 * 3 index.
;==========================================================================
auth_sce_tick:
                brclr   1,auth_flags,auth_sce_tick_ret
                brset   2,auth_flags,auth_sce_tick_ret
                lda     auth_sce_budget
                beq     auth_sce_tick_step
                deca

auth_sce_tick_step:
                sta     auth_sce_budget
                jsr     auth_sce_check_jump
                sta     arg_index
                lda     auth_sce_state
                lsla
                add     auth_sce_state
                tax
                lda     arg_index
                jsr     tbl_auth_state,x
                jmp     sled_pos_level_minus_step2

auth_sce_tick_ret:
                rts

;--- dispatch table, 8 entries ---------------------------------------
tbl_auth_state:
                jmp     auth_sce_reset
                jmp     auth_sce_idle
                jmp     auth_sce_s
                jmp     auth_sce_c
                jmp     auth_sce_e
                jmp     auth_sce_region
                jmp     auth_sce_advance
                jmp     auth_sce_task

;==========================================================================
;  Give up and start the string over
;  ---------------------------------
;  State 0, and every failure path's destination.  Zeroes $01D0-$01D3 - the
;  four characters recognised so far, which are also the last four bytes of
;  the GetID response - clears the attempt counter, and sets the step back to
;  1.  A character that does not match sends the machine here, so a disc has
;  to deliver the four in a row to get anywhere.
;==========================================================================
auth_sce_reset:
                clra
                sta     auth_rx
                sta     auth_rx1
                sta     auth_rx2
                sta     auth_rx3
                sta     auth_sce_attempts
                sta     auth_sce_state
                lda     #$01
                sta     auth_sce_state
                lda     #$05
                sta     auth_sce_budget
                rts

;==========================================================================
;  Trampoline back to the restart path
;  -----------------------------------
;  A single jmp, so it can be a branch target from inside auth_sce_s where a
;  jmp of its own would not fit the instruction budget.
;==========================================================================
auth_sce_restart:
                jmp     auth_sce_task_tail

;==========================================================================
;  Wait for the stream to start
;  ----------------------------
;  State 1.  Holds until $022F says a transfer is live, and clears the four
;  characters again on the way through, so a run that stops half way cannot
;  leave two valid characters behind for the next one to finish.
;==========================================================================
auth_sce_idle:
                cmp     #$00
                bne     auth_sce_idle_step
                lda     auth_sce_budget
                bne     auth_sce_idle_ret
                clra
                sta     auth_rx
                sta     auth_rx1
                sta     auth_rx2
                sta     auth_rx3
                jmp     auth_sce_task_step3

auth_sce_idle_step:
                jmp     auth_sce_reset

auth_sce_idle_ret:
                rts

;==========================================================================
;  Match 'S'
;  ---------
;  State 2, and the first of the four character states.  `cmp #$53` is the
;  letter - there is no string to point at.  A match stores it to $01D0 and
;  advances; anything else goes back to auth_sce_reset.
;
;  This state also carries the patience: $022E counts attempts and gives up at
;  $0F, so a disc that never produces an 'S' is abandoned rather than retried
;  for ever.
;==========================================================================
auth_sce_s:
                cmp     #$00
                bne     auth_sce_s_step
                lda     auth_sce_attempts
                inca
                sta     auth_sce_attempts
                cmp     #$0F
                bcs     auth_sce_s_ret
                jsr     auth_sce_restart

auth_sce_s_loop:
                jmp     auth_sce_reset

auth_sce_s_step:
                cmp     #$53
                bne     auth_sce_s_loop
                sta     auth_rx
                lda     auth_sce_budget
                cmp     #$03
                beq     auth_sce_s_loop
                lda     auth_attempts
                inca
                sta     auth_attempts
                jmp     auth_sce_task_step3

auth_sce_s_ret:
                rts

;==========================================================================
;  Match 'C'
;  ---------
;  State 3.  `cmp #$43`, stored to $01D1.  Same shape as auth_sce_s without
;  the attempt counter, since by here a run is already under way.
;==========================================================================
auth_sce_c:
                cmp     #$00
                bne     auth_sce_c_step
                lda     auth_sce_budget
                bne     auth_sce_c_ret

auth_sce_c_loop:
                jmp     auth_sce_reset

auth_sce_c_step:
                cmp     #$43
                bne     auth_sce_c_loop
                sta     auth_rx1
                lda     auth_sce_budget
                cmp     #$03
                beq     auth_sce_c_loop
                jmp     auth_sce_task_step3

auth_sce_c_ret:
                rts

;==========================================================================
;  Match 'E'
;  ---------
;  State 4.  `cmp #$45`, stored to $01D2.
;==========================================================================
auth_sce_e:
                cmp     #$00
                bne     auth_sce_e_step
                lda     auth_sce_budget
                bne     auth_sce_e_ret

auth_sce_e_loop:
                jmp     auth_sce_reset

auth_sce_e_step:
                cmp     #$45
                bne     auth_sce_e_loop
                sta     auth_rx2
                lda     auth_sce_budget
                cmp     #$03
                beq     auth_sce_e_loop
                jmp     auth_sce_task_step3

auth_sce_e_ret:
                rts

;==========================================================================
;  Match the region letter
;  -----------------------
;  State 5, and the only state whose immediate differs between images: $49 for
;  'I', $45 for 'E', $41 for 'A', agreeing with each model's region.  Stored to
;  $01D3, the last of the four.
;
;  This is where a disc from the wrong region stops - and because the letter is
;  an operand rather than a table entry, the region of a ROM is this one byte.
;==========================================================================
auth_sce_region:
                cmp     #$00
                bne     auth_sce_region_step
                lda     auth_sce_budget
                bne     auth_sce_region_ret

auth_sce_region_loop:
                jmp     auth_sce_reset

auth_sce_region_step:
                cmp     #$45
                bne     auth_sce_region_loop
                sta     auth_rx3
                lda     auth_sce_budget
                cmp     #$03
                beq     auth_sce_region_loop
                jmp     auth_sce_task_step3

auth_sce_region_ret:
                rts

;==========================================================================
;  Step the frame counter between characters
;  -----------------------------------------
;  State 6.  Counts the frame in $01D9 and hands control to auth_sce_task.
;  The characters do not arrive together; one Sub Q frame carries one, so the
;  machine has to survive the gaps between them.
;==========================================================================
auth_sce_advance:
                cmp     #$00
                bne     auth_sce_advance_step
                lda     auth_sce_frame
                inca
                sta     auth_sce_frame
                jmp     auth_sce_task

auth_sce_advance_step:
                jmp     auth_sce_reset
                db      $81

;==========================================================================
;  The 938+ licensed-disc check, state 7
;  -------------------------------------
;  From sc430938 the check no longer compares against a stored string: it
;  recognises "SCEI"/"SCEE"/"SCEA" one character at a time, a state per
;  character, so the string itself never appears in the ROM.  See
;  docs/region.md for the whole picture, including which slot of
;  tbl_auth_state each state occupies and what the older firmware did there.
;
;  This state is the one that runs once the four characters are in.  It checks
;  $01D8 for the terminator, hands off to auth_sce_config, and arms the $022F
;  retry budget.
;==========================================================================
auth_sce_task:
                brset   4,auth_flags,auth_sce_task_step1
                bset    2,auth_flags
                clra
                sta     auth_sce_state
                rts

auth_sce_task_step1:
                lda     auth_attempts
                cmp     #$FF
                beq     auth_sce_task_step2
                jsr     auth_sce_reset
                lda     #$04
                sta     auth_sce_budget
                rts

auth_sce_task_step2:
                jmp     auth_sce_config

auth_sce_task_step3:
                lda     auth_sce_state
                inca
                sta     auth_sce_state
                lda     #$04
                sta     auth_sce_budget
                rts

auth_sce_task_tail:
                bset    0,auth_flags
                lda     #$02
                sta     auth_sce_deadline
                jsr     coef_92_write
                jmp     coef_9C_write

autogain_begin_tail:
                bclr    2,auth_flags
                bclr    4,auth_flags
                bra     auth_sce_init

;==========================================================================
;  Mark the CLV state as changed
;  -----------------------------
;  Two bit operations on $44 and nothing else: clear bit 2, set bit 4.  servo_on
;  and spindle_mode both run it, so it reads as the note the rest of the
;  firmware leaves itself that the spindle mode has moved.
;==========================================================================
clv_flags_set:
                bclr    2,auth_flags
                bset    4,auth_flags

;==========================================================================
;  Set the check up from scratch
;  -----------------------------
;  Issues $40 on the servo's serial bus, waits, reads SENS, then clears the
;  whole working set: $78, $01D0-$01D3, $01D8, $01D9.  Finishes by writing
;  coefficient $3C with 20 80 and calling coef_94_write, so the servo is put
;  into the state the check expects rather than whatever the last operation
;  left behind.
;==========================================================================
auth_sce_init:
                lda     #$40
                jsr     servo_shift
                lda     #$7D
                jsr     delay_acc
                brset   7,PORTB,auth_sce_init_step
                bset    3,auth_flags
                rts

auth_sce_init_step:
                bset    1,auth_flags
                bclr    3,auth_flags
                clra
                sta     auth_sce_state
                sta     auth_rx
                sta     auth_rx1
                sta     auth_rx2
                sta     auth_rx3
                sta     auth_attempts
                sta     auth_sce_frame
                lda     #$3C
                ldx     #$20
                stx     servo_arg0
                ldx     #$80
                stx     servo_arg1
                jsr     servo_send24
                jsr     coef_94_write
                lda     #$0C
                jsr     coef_98_write
                jmp     auth_sce_task_tail

;==========================================================================
;  Configure the servo for a verified disc
;  ---------------------------------------
;  Runs once the four characters are in.  Clears $44 bits 0 and 1, writes
;  coefficient $3C with 00 80, then coef_91_write, coef_9C_write and
;  auth_sce_check, and answers the host through ext_reply_tail.
;==========================================================================
auth_sce_config:
                bclr    1,auth_flags
                bclr    0,auth_flags
                lda     #$3C
                clrx
                stx     servo_arg0
                ldx     #$80
                stx     servo_arg1
                jsr     servo_send24
                jsr     coef_91_write
                jsr     coef_9C_write
                jsr     sled_pos_from_level
                jmp     ext_reply_tail

;==========================================================================
;  Write servo coefficient $92
;  ---------------------------
;  Sets the address byte to $92 and falls into the shared tail that coef_91
;  uses, so the two differ only in which coefficient they name.
;==========================================================================
coef_92_write:
                ldx     #$92
                stx     servo_arg0
                bra     coef_92_write_tail

;==========================================================================
;  Write servo coefficient $91
;  ---------------------------
;  Command $34 is the coefficient RAM write: the first payload byte is the
;  coefficient's address and the rest is its value.  This one sets $91 to
;  zero.  auth_sce_config issues it as part of settling the servo once a disc
;  has been recognised.
;==========================================================================
coef_91_write:
                ldx     #$91
                stx     servo_arg0

coef_92_write_tail:
                clrx
                stx     servo_arg1
                stx     servo_tmp
                lda     #$34
                jmp     servo_send32

;==========================================================================
;  Write servo coefficient $94
;  ---------------------------
;  $94 to $4A, sent as a 32-bit command $34.  auth_sce_init issues it while
;  putting the servo into a known state.
;==========================================================================
coef_94_write:
                lda     #$34
                ldx     #$94
                stx     servo_arg0
                ldx     #$4A
                stx     servo_arg1
                clrx
                stx     servo_tmp
                jmp     servo_send32

;==========================================================================
;  Write servo coefficient $9C, with one bit from state
;  ---------------------------------------------------
;  $9C normally, $9D when $44 bit 7 is set - `ora #$01` on the address byte,
;  not the value.  So the flag picks which of two adjacent coefficients is
;  written, and the value, $10, is the same either way.
;==========================================================================
coef_9C_write:
                lda     #$9C
                brclr   7,auth_flags,coef_9C_write_step
                ora     #$01

coef_9C_write_step:
                sta     servo_arg0
                ldx     #$10
                stx     servo_arg1
                clrx
                stx     servo_tmp
                lda     #$34
                jmp     servo_send32

;==========================================================================
;  Step the sled in four stages off one timer
;  ------------------------------------------
;  From task_tick, gated on $44 bits 1 and 4.  It compares the timer $75
;  against $17, $2E, $45 and $5C - the same step added four times, kept in $88
;  so the comparison and the increment share it - and each band jumps
;  somewhere different.
;
;  Each destination polls PORTB bit 0 and then calls sled_pos_from_level or
;  sled_pos_level_minus, finishing by setting or clearing PORTC bit 4.  So one
;  counter drives a four-phase move without a state variable.
;==========================================================================
sled_stage_tick:
                brclr   1,auth_flags,sled_stage_tick_ret
                brset   4,auth_flags,sled_stage_tick_ret
                lda     #$17
                sta     servo_arg0
                cmp     timer_75
                bcs     sled_stage_tick_step1
                jmp     sled_stage_tick_step5

sled_stage_tick_step1:
                add     servo_arg0
                cmp     timer_75
                bcs     sled_stage_tick_step2
                jmp     sled_stage_tick_step4

sled_stage_tick_step2:
                add     servo_arg0
                cmp     timer_75
                bcs     sled_stage_tick_step3
                jmp     sled_stage_tick_step8

sled_stage_tick_step3:
                add     servo_arg0
                cmp     timer_75
                bcs     sled_stage_tick_ret
                jmp     sled_stage_tick_step7

sled_stage_tick_ret:
                rts

sled_stage_tick_step4:
                brclr   0,PORTB,sled_stage_tick_step6
                jsr     sled_pos_from_level
                bra     sled_stage_tick_step6

sled_stage_tick_step5:
                brclr   0,PORTB,sled_stage_tick_step6
                jsr     sled_pos_level_minus

sled_stage_tick_step6:
                bset    4,PORTC
                rts

sled_stage_tick_step7:
                brclr   0,PORTB,sled_stage_tick_step9
                jsr     sled_pos_from_level
                bra     sled_stage_tick_step9

sled_stage_tick_step8:
                brclr   0,PORTB,sled_stage_tick_step9
                jsr     sled_pos_level_minus

sled_stage_tick_step9:
                bclr    4,PORTC
                rts

;==========================================================================
;  Set the sled position from the measured level
;  ---------------------------------------------
;  Clears $48 bit 5, and if $AE is non-zero sets it again and passes $AF
;  through $01CF into sled_pos_scale.  The flag records whether there was a
;  reading to use at all, which is not the same question as what the reading
;  was.
;==========================================================================
sled_pos_from_level:
                bclr    5,sled_flags
                lda     sled_level_flag
                beq     sled_pos_from_level_step
                bset    5,sled_flags

sled_pos_from_level_step:
                lda     sled_level
                sta     sled_pos
                jmp     sled_pos_scale

;==========================================================================
;  Set the sled position from the level, less $14
;  ----------------------------------------------
;  As sled_pos_from_level but subtracting $14 from $AF first and giving up if
;  that borrows - so a level below the offset produces no move rather than
;  wrapping to a large one.  The auth_sce_check path runs inside this routine.
;==========================================================================
sled_pos_level_minus:
                lda     sled_level
                sub     #$14
                bcc     sled_pos_level_minus_step1
                bset    5,sled_flags

sled_pos_level_minus_step1:
                sta     sled_pos
                jmp     sled_pos_scale

sled_pos_level_minus_step2:
                brset   0,auth_flags,sled_pos_level_minus_ret1
                jsr     mix_frame_nibbles
                tax
                and     #$F0
                bne     sled_pos_level_minus_step3
                jsr     sum_scratch
                tax
                and     #$F0
                bne     sled_pos_level_minus_step3
                ldx     #$11

sled_pos_level_minus_step3:
                txa
                ora     #$01
                and     #$F1
                sta     servo_arg1
                sta     cal_1
                and     #$01
                beq     sled_pos_level_minus_step4
                lda     #$80

sled_pos_level_minus_step4:
                tax
                stx     servo_tmp
                ldx     #$91
                stx     servo_arg0
                lda     #$34
                jsr     servo_send32

sled_pos_level_minus_ret1:
                rts

auth_sce_check_jump_tail:
                bset    4,drive_flags
                lda     cal_1
                lsra
                sta     cal_1
                bcs     sled_pos_level_minus_step5
                bclr    4,drive_flags

sled_pos_level_minus_step5:
                clra
                sta     ext_param_buf
                sta     cal_0
                ldx     #$07

sled_pos_level_minus_loop:
                lda     cal_1
                lsra
                sta     cal_1
                bcc     sled_pos_level_minus_step6
                lda     resp_buf2,x
                ora     ext_param_buf
                sta     ext_param_buf
                bra     sled_pos_level_minus_step7

sled_pos_level_minus_step6:
                lda     resp_buf2,x
                ora     cal_0
                sta     cal_0

sled_pos_level_minus_step7:
                decx
                bne     sled_pos_level_minus_loop
                lda     ext_param_buf
                cmp     cal_0
                bne     sled_pos_level_minus_step8
                clra
                sta     ext_param_buf
                sta     cal_0

sled_pos_level_minus_step8:
                lda     ext_param_buf
                beq     sled_pos_level_minus_ret2
                brset   4,drive_flags,sled_pos_level_minus_ret2
                eor     #$FF

sled_pos_level_minus_ret2:
                rts

;==========================================================================
;  Multiply the frame counter's two nibbles together
;  -------------------------------------------------
;  Splits $60 into nibbles, multiplies them with MUL, and adds $60 back.  A
;  nonlinear function of the frame counter, cheap on a part with a hardware
;  multiply.  auth_sce_check requires the top nibble of the result to be zero
;  before it will go on.
;==========================================================================
mix_frame_nibbles:
                lda     tick_phase
                and     #$0F
                tax
                lda     tick_phase
                lsra
                lsra
                lsra
                lsra
                mul
                add     tick_phase
                rts

;==========================================================================
;  Add up sixteen bytes of scratch RAM
;  -----------------------------------
;  `adc $60,X` down from $0F, so it sums $60-$6F with the carry included at
;  each step.  The other quantity auth_sce_check tests the top nibble of.
;==========================================================================
sum_scratch:
                ldx     #$0F

sum_scratch_loop:
                adc     tick_phase,x
                decx
                bpl     sum_scratch_loop
                rts

;==========================================================================
;  Shut the drive down and stop
;  ----------------------------
;  This routine does not return.  SENS clear takes the early `rts`; otherwise
;  it walks a shutdown - sled commands $22 and $25, then CLV $EE, tracking off
;  with $20, brake with $EA, stop with $E0, focus off with $00 - and ends on
;  `bra` to itself, hanging the controller deliberately.
;
;  Both SENS waits inside it are unbounded (`brclr5 $01,*` and `brset5 $01,*`),
;  so a SENS line that never moves stops the machine there instead.  Either
;  way the drive ends up quiet and the controller stops, which is what you
;  want from a last resort.
;
;  It sits at the very end of the main ROM, just before the tail padding, and
;  only sc430943 and sc430944 have it.
;==========================================================================
fault_halt:
                brclr   5,PORTB,fault_halt_step
                rts

fault_halt_step:
                lda     #$22
                jsr     servo_send
                jsr     wait_255
                lda     #$25
                jsr     servo_send

fault_halt_loop1:
                brclr   5,PORTB,fault_halt_loop1
                lda     #$EE
                clrx
                stx     servo_arg0
                stx     servo_arg1
                jsr     servo_send24
                lda     #$20
                jsr     servo_send

fault_halt_loop2:
                brset   5,PORTB,fault_halt_loop2
                lda     #$EA
                clrx
                stx     servo_arg0
                stx     servo_arg1
                jsr     servo_send24
                jsr     wait_255
                jsr     wait_255
                lda     #$E0
                clrx
                stx     servo_arg0
                stx     servo_arg1
                jsr     servo_send24
                lda     #$00
                jsr     servo_send

fault_halt_loop3:
                bra     fault_halt_loop3
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00
