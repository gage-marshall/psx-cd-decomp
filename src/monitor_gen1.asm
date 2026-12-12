                org     $FE00


;==========================================================================
;  Receive one bit cell at a time
;  ------------------------------
;  The line idles high, so the brset at the top spins while PORTA bit 0 is set
;  and falls through on the low edge that starts a byte.  bit_delay_3 - a
;  shorter entry into the delay chain - then steps about half a cell in, so
;  every later sample lands near the middle of its cell.
;
;  Two idioms carry the loop, and both are worth reading slowly.
;
;  The pair
;
;      bcs    rx_bit_step
;      brset  0,PORTA,rx_bit_step
;
;  both branch to the instruction that follows them, so neither changes where
;  control goes.  What they are for is the carry.  brset copies the tested bit
;  into carry as a side effect, so the second line *is* the sample; the bcs
;  above it skips that line when carry is already set, which makes the pair
;  read as "sample the pin into carry, unless carry is already set".
;
;  And rora does double duty: it shifts the sampled bit into the top of A and
;  shifts A's bottom bit out into carry.  Since sec seeded a 1 before the loop,
;  that 1 walks down A one place per pass and eventually falls into carry,
;  where bcc sees it and stops.  So the marker bit is both the terminator and
;  the thing that makes the pair above skip its sample on the first pass - one
;  bit doing the work a counter would otherwise do.
;==========================================================================
rx_bit:
                brset   0,PORTA,rx_bit
                bsr     bit_delay_3
                clra
                sec

rx_bit_loop:
                bcs     rx_bit_step
                brset   0,PORTA,rx_bit_step

rx_bit_step:
                bsr     bit_delay
                nop
                rora
                bcc     rx_bit_loop
                brclr   0,PORTA,rx_bit_ret

rx_bit_ret:
                rts

;==========================================================================
;  Transmit, with the two bit paths cycle-matched
;  ----------------------------------------------
;  rora shifts the next bit out of A into carry; carry clear branches back to
;  drive the line low, carry set falls through to drive it high.  The same
;  marker trick as rx_bit ends it: bne stops once A has emptied.
;
;  The interesting instruction is the brn in the low path.  Branch-never does
;  nothing at all except take three cycles, and it is there so that both paths
;  cost the same before reaching the delay:
;
;      low:   nop (2)  bclr (5)  brn (3)  = 10 cycles
;      high:  clc (2)  bset (5)  bne (3)  = 10 cycles
;
;  Without it a zero bit would be shorter than a one bit by the width of the
;  clc, and the host would see the frame skew.  There is no timer involved
;  anywhere in this UART - the bit width is this arithmetic and the chain
;  below, and nothing else.
;==========================================================================
tx_byte:
                sec

tx_byte_loop1:
                nop
                bclr    1,PORTA

tx_byte_loop2:
                brn     tx_byte_loop2

tx_byte_loop3:
                bsr     bit_delay
                rora
                bcc     tx_byte_loop1
                clc
                bset    1,PORTA
                bne     tx_byte_loop3

;==========================================================================
;  The delay chain
;  ---------------
;  Four nested bsr with no bodies, ending in one shared rts.  Entering deeper
;  costs less, so the four entry points give four different delays out of one
;  piece of code and no counter at all: each level adds the cost of a bsr plus
;  its rts.
;
;  bit_delay is a whole cell and bit_delay_3 is used for the half-cell step
;  into the middle of the first one.  The innermost level, bit_delay_1, is a
;  bsr to the instruction immediately after it, which is the rts - the
;  smallest unit the chain can add.
;==========================================================================
bit_delay:
                bsr     bit_delay_3

; 2 caller(s)
bit_delay_3:
                bsr     bit_delay_2

; 1 caller(s)
bit_delay_2:
                bsr     bit_delay_1

; 1 caller(s)
bit_delay_1:
                bsr     bit_delay_0

; 1 caller(s)
bit_delay_0:
                rts

;==========================================================================
;  Receive a byte with the interrupt line parked
;  ---------------------------------------------
;  rx_bit with PORTA bit 6 pulled low around it, and a hang on the way out if
;  the stop bit did not arrive.  Bit 6 is presumably the handshake back to the
;  host; nothing else in either ROM touches it, so that is an inference from
;  where it sits rather than something the bytes establish.
;==========================================================================
rx_byte:
                bclr    6,PORTA
                bsr     rx_bit

rx_byte_loop:
                bcc     rx_byte_loop
                bset    6,PORTA
                rts

;==========================================================================
;  Dump memory to the host
;  -----------------------
;  dec on the stub's opcode turns $C7 (sta) into $C6 (lda), so the three bytes
;  mon_init planted read memory instead of writing it.  Then: fetch through the
;  stub, send, delay, step the address, repeat until the address wraps.
;
;  The stub exists because the 68HC05 cannot address memory through a 16-bit
;  pointer held in RAM.  Building a three-byte instruction whose operand you
;  can increment is the way round that, and this ROM uses it three ways - read
;  here, write at boot_download, and exclusive-OR at test_checksum - by
;  nudging one opcode byte.
;==========================================================================
dump_loop:
                dec     stub_op

dump_loop_loop:
                jsr     stub_op
                bsr     tx_byte
                bsr     bit_delay
                bsr     addr_next
                bne     dump_loop_loop
                rts

;==========================================================================
;  Serial download, then run it
;  ----------------------------
;  Sets the port directions, reads 256 bytes into $40-$13F, and jumps to $40.
;  The write here goes through `sta $40,x` rather than the stub, so the
;  destination is fixed and only the dump path needs the pointer.
;==========================================================================
boot_download:
                lda     #$C2
                sta     PORTA
                bset    0,SYSCTL
                clr     SPCR
                sta     PORTA
                sta     SYSCTL
                brclr   3,PORTA,dump_loop
                rsp
                clrx

boot_download_loop:
                bsr     rx_byte
                sta     ram_40,x
                incx
                bne     boot_download_loop
                bclr    7,PORTD

run_ram:
                jmp     ram_40

;==========================================================================
;  Step the stub's operand
;  -----------------------
;  Low byte first, and when the high byte would reach $50 it is forced to $FE
;  instead.  So the walk covers $xx00-$4FFF and then $FE00-$FFFF: exactly the
;  two ranges this part decodes, skipping the hole between them.  That is what
;  makes test_checksum's fold cover the whole ROM and nothing else.
;==========================================================================
addr_next:
                inc     stub_lo
                bne     addr_next_ret
                lda     stub_hi
                inca
                cmp     #$50
                bne     addr_next_step
                lda     #$FE

addr_next_step:
                sta     stub_hi

addr_next_ret:
                rts

;==========================================================================
;  Bring up the pins and plant the stub
;  ------------------------------------
;  PORTF, then the direction-register bank for PORTB, then four bytes copied
;  from stub_tpl into $E0.  stub_reload just below is the same copy without the
;  port setup, which test_checksum jumps back into to undo its own nudge.
;==========================================================================
mon_init:
                ldx     #$AE
                stx     $20
                bset    0,SYSCTL
                lda     #$F0
                sta     SPCR
                bclr    0,SYSCTL
                lda     PORTA
                sta     SPDR

stub_reload:
                ldx     #$03

stub_reload_loop:
                lda     stub_tpl,x
                sta     stub_op,x
                decx
                bpl     stub_reload_loop
                rts

;==========================================================================
;  The stub template
;  -----------------
;  `sta $1000` followed by `rts`: four bytes, copied into RAM at $E0 and then
;  modified in place.  $C7 is sta, $C6 is lda, $C8 is eor, so a single dec or
;  inc on the first byte picks which of the three the stub performs.
;==========================================================================
stub_tpl:
                db      $C7,$10,$00,$81

;==========================================================================
;  Reset
;  -----
;  The bootstrap reset vector at $FFEE points here.  PORTA bit 5 is read before
;  anything else is touched: low runs whatever is already sitting in RAM, high
;  goes on to initialise and self-test.
;
;  Nothing here returns.  The tests below end in swi and are resumed by its
;  handler, so the bra at the end of this routine is only reached if that
;  mechanism fails.
;==========================================================================
mon_reset:
                brclr   5,PORTA,run_ram
                bsr     mon_init
                bsr     selftest
                bclr    7,PORTD

mon_reset_loop:
                bra     mon_reset_loop

;==========================================================================
;  The self-test, and how it reports
;  ---------------------------------
;  A run of independent tests laid out one after another, each ending in swi.
;  The swi vector points at swi_verdict, which is three instructions:
;
;      bne  *              ; the test failed - hang here
;      inc  test_count     ; it passed - count it
;      rti                 ; and resume at the instruction after the swi
;
;  So a test reports by leaving Z set for pass and clear for fail, and because
;  rti resumes after the swi - and the next test starts there - passing simply
;  runs on into the next one.  A failure stops the machine with test_count
;  holding the number of tests that had already passed, which is how you find
;  out which one failed on a board with nothing to display on.
;
;  test_count is PORTE rather than a RAM byte, so that count is on the pins
;  and can be read with a meter.
;
;  PORTA bit 4 is checked first: set, and the tests are skipped entirely in
;  favour of waiting for a download.
;==========================================================================
selftest:
                brset   4,PORTA,boot_download
                bsr     clear_scratch
                brclr   3,PORTA,test_ports
                ldx     #$84
                stx     $20

selftest_loop1:
                brclr   6,SYSCTL,selftest_loop1
                bset    2,SYSCTL
                lda     #$50
                sta     PORTE
                sta     SPCR
                sta     SPDR
                coma
                sta     SPDR

selftest_loop2:
                brclr   6,SPSR,selftest_loop2

selftest_loop3:
                brclr   7,SPSR,selftest_loop3
                cmp     SPDR
                swi
                db      $20,$EA

;==========================================================================
;  Zero the bytes the tests use
;  ----------------------------
;  $21-$34, walked downwards.  `stx ,x` stores the index to the address the
;  index names, so the value written to each byte is its own address - which
;  makes a later read-back distinguish "wrote the right place" from "wrote
;  somewhere".
;==========================================================================
clear_scratch:
                ldx     #$34

clear_scratch_loop:
                stx     ,x
                decx
                cpx     #$21
                bpl     clear_scratch_loop
                rts

;==========================================================================
;  Test: the ports
;  ---------------
;  Walks the ports a bit at a time through port_probe and port_write, driving
;  each line high, reading it back, then driving it low and reading again, so
;  both directions of every bit are exercised.
;
;  The six bytes after the swi are not reached: a bra at the end of the
;  sequence jumps over them.  They disassemble as `ldx #$F8 / stx PORTE`,
;  which looks like a seventh step that was taken out by branching past it
;  rather than deleting it.
;==========================================================================
test_ports:
                bset    7,$10
                ldx     #$54
                stx     INTMASK
                lda     #$FF
                sta     PORTD
                sta     PORTE
                comx
                stx     SYSCTL
                lsra
                sta     INTSTAT
                bclr    0,SYSCTL
                ldx     #$48
                stx     $11
                bset    3,INTSTAT
                clrx
                bsr     port_probe
                bsr     port_write
                ldx     #$02
                bsr     port_probe
                bsr     port_write
                incx
                bsr     port_probe
                coma
                sta     ,x
                incx
                bsr     port_probe
                swi
                db      $AE,$F8,$BF,$04,$20,$2C

; 4 caller(s)
port_probe:
                lda     #$FF
                bsr     port_write
                sta     ,x
                bsr     port_compare
                cpx     #$03
                beq     port_probe_step1
                coma
                bra     port_probe_step2

port_probe_step1:
                lda     #$01

port_probe_step2:
                sta     ,x

; 1 caller(s)
port_compare:
                cmp     PORTA
                bne     test_fail
                cmp     PORTB
                bne     test_fail
                brset   7,INTSTAT,port_compare_step
                ora     #$80

port_compare_step:
                cmp     PORTC
                bne     test_fail
                clra
                rts

;==========================================================================
;  Write through the direction bank
;  --------------------------------
;  Sets SYSCTL bit 0, stores, clears it again.  That bit swaps the port
;  registers for their direction registers, which is the same mechanism the
;  main firmware uses in dec_write - so this writes a direction, not data.
;==========================================================================
port_write:
                bset    0,SYSCTL
                sta     ,x
                bclr    0,SYSCTL
                rts

;==========================================================================
;  Failure
;  -------
;  A branch to itself.  Every test that fails outside the swi mechanism ends
;  here, and the pass count on PORTE is the diagnosis.
;==========================================================================
test_fail:
                bra     test_fail

;==========================================================================
;  Test: RAM, both pages
;  ---------------------
;  Every value is written and read back at $40,x and at $0140,x before the
;  index advances, so the two pages are checked against each other as well as
;  against themselves - a wiring fault that aliased the pages would pass a
;  single-page test and fail this one.
;==========================================================================
test_ram:
                db      $AE,$06,$BF,$3E,$5F,$E7,$40,$E1
                db      $40,$26,$F3,$D7,$01,$40,$D1,$01
                db      $40,$26,$EB,$4A,$26,$EF,$5C,$26
                db      $EC,$83

;==========================================================================
;  Test: the 16-bit timer
;  ----------------------
;  Reads the counter high-then-low, which is the order that latches the pair,
;  sets the output compare ten counts ahead, and then waits - checking as it
;  goes that the running counter still matches the value it computed, and
;  stopping when the compare flag comes up.
;==========================================================================
test_timer:
                db      $15,$3E,$B6,$13,$B6,$18,$B7,$E5
                db      $B7,$16,$B6,$19,$B7,$17,$AE,$40
                db      $BF,$12,$AB,$0A,$B7,$E6,$4F,$B9
                db      $E5,$B7,$E5,$B1,$18,$26,$0B,$B6
                db      $E6,$B1,$19,$26,$05,$FF,$0D,$13
                db      $E9,$4F,$83

;==========================================================================
;  Test: the periodic timer
;  ------------------------
;  Loads a period, pulses the line eight times, and requires both status bits
;  to have come up by the end.
;==========================================================================
test_tick:
                db      $A6,$50,$B7,$1C,$AE,$08,$BF,$1E
                db      $BF,$1F,$A6,$FF,$B7,$1D,$AD,$39
                db      $0F,$1D,$A6,$5A,$26,$F8,$0D,$1D
                db      $A0,$83

;==========================================================================
;  Test: fold the whole ROM
;  ------------------------
;  inc on the stub's opcode makes it $C8 - eor - so the same three bytes that
;  dump_loop reads through now exclusive-OR into A instead.  Walk the address
;  with addr_next and the fold covers $1000-$4FFF and $FE00-$FFFF.
;
;  That is the third use of one three-byte stub, and the reason it is worth
;  the trouble of self-modifying code: read, write and fold from the same four
;  bytes of RAM.
;==========================================================================
test_checksum:
                db      $04,$0C,$10,$CD,$FE,$81,$3C,$E0
                db      $4F,$BD,$E0,$97,$CD,$FE,$61,$9F
                db      $26,$F7,$43,$83

;==========================================================================
;  Test: the interrupt sources
;  ---------------------------
;  Each source has its own bootstrap vector pointing at its own acknowledge
;  stub, and every stub falls through into `lsl irq_log`.  So irq_log is a
;  shift register with one bit per interrupt taken, and this test waits for
;  bit 5 of it - five interrupts - before moving on.
;
;  Testing interrupts without a counter, a flag word, or any shared state: the
;  vector table does the demultiplexing and a single shift records the result.
;==========================================================================
test_irq:
                db      $A6,$10,$AE,$0E,$08,$09,$FD,$CD
                db      $FF,$23,$AD,$0F,$4F,$CD,$FF,$23
                db      $09,$09,$FD,$9A,$9B,$0B,$E4,$FD
                db      $CC,$FE,$CD

;==========================================================================
;  One low pulse
;  -------------
;  bclr then bset on PORTD bit 4.  Used by test_tick and test_irq to provoke
;  the thing they are waiting for.
;==========================================================================
pulse:
                db      $19,$03,$18,$03,$81

;==========================================================================
;  The verdict stub
;  ----------------
;  Three instructions, and the whole of the test harness.  See selftest for
;  how it is used: Z clear hangs, Z set counts the pass on PORTE and resumes
;  the next test.
;==========================================================================
swi_verdict:
                bne     swi_verdict
                inc     PORTE
                rti

;==========================================================================
;  Interrupt acknowledge stubs
;  ---------------------------
;  Five of them, one per source, each clearing its own flag and setting the
;  one that re-arms it - then all of them running on into the shift at the
;  bottom.  They are laid out so that each is entered at its own bootstrap
;  vector and falls through everything below it, which means a stub low in the
;  list acknowledges every source above it as well.
;
;  Whether that is deliberate or an accident of the layout I cannot tell from
;  the bytes.  It would be harmless if only one source is ever enabled at a
;  time, which is how test_irq drives them.
;==========================================================================
irq_ack_1:
                bclr    6,$11
                bset    3,$11

irq_ack_2:
                bclr    6,TICKCTL
                bset    2,TICKSTAT

irq_ack_3:
                clr     TCR

irq_ack_4:
                bclr    4,INTMASK
                bset    0,INTSTAT

irq_ack_5:
                bclr    6,INTMASK
                bset    2,INTSTAT
                lsl     irq_log
                rti
