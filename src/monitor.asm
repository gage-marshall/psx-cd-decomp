;===========================================================================
;  Boot ROM and debug monitor                                  $FE00-$FFCF
;---------------------------------------------------------------------------
;  A 464-byte module that is byte-for-byte identical in all twelve SC4309xx
;  firmwares, from SCPH-5000 through the PS one.  It is completely isolated
;  from the main firmware: nothing at $1000-$4FFF calls into it, it calls
;  nothing there, and the scratch it uses - $E0-$E5, plus the two stack-frame
;  bytes that the "go" command rewrites - is touched by no other code.  Only the build stamp and vector table below it differ per
;  image; those live in the per-image file.
;
;  It is reached through the part's BOOTSTRAP MODE: a second vector table at
;  $FFE0-$FFEF shadows the normal one at $FFF0-$FFFF, so bootstrap reset
;  enters at mon_reset and bootstrap swi enters at cmd_loop.  Normal-mode
;  reset still goes to the firmware at $1000 and never sees any of this.
;
;  No datasheet for this Sony-masked part has turned up, so that is inferred
;  rather than documented - but the inference is forced.  The $FFE0 table
;  holds eight pointers in the same order as the real vectors, its last two
;  entries are a reset-like entry point (mon_reset) and the command loop,
;  mon_reset is reachable from nowhere else in either ROM, the swi below is
;  pointless unless it vectors to cmd_loop, and the rti that ends the "go"
;  command only works if that swi left a frame behind.
;
;  Two pins on PORTB pick what bootstrap mode does:
;
;      MODE1 MODE0   action
;        1     0     serial download: 512 bytes into RAM, then run it
;        1     1     interactive hex monitor over the same serial link
;        0     0     run whatever is already in RAM, no serial setup
;        0     1     peripheral self-test, loops forever
;
;  The serial link is bit-banged on PORTF: idle high, one start bit, eight
;  data bits LSB first, one stop bit.  Timing comes from the nested bsr
;  chain at bit_delay.
;
;  Two 68HC05 details make this code far easier to read:
;
;    * brset/brclr copy the bit they test into the carry flag.  The receive
;      and transmit loops rely on that to move bits between a port pin and
;      the accumulator without any masking.
;
;    * mul computes X:A = X * A.  With X = $10 that splits a byte: the high
;      nibble lands in X and the low nibble, shifted up, in A.  See
;      split_nibble.
;===========================================================================

; --- scratch, all of it private to this module ----------------------------
stub            equ     $E0             ; 4-byte subroutine built in RAM
addr_hi         equ     $E1             ;   its operand: the current address,
addr_lo         equ     $E2             ;   also the monitor's address pointer
tmp             equ     $E4             ; byte being assembled or printed
held            equ     $E5             ; first byte of a two-byte entry

frame_pch       equ     $FE             ; saved PC in the stack frame that
frame_pcl       equ     $FF             ;   swi pushed; cmd_go rewrites it

                org     MON_BASE

;===========================================================================
;  Serial download                                       MODE1=1, MODE0=0
;---------------------------------------------------------------------------
;  Takes exactly 512 bytes - the whole of RAM - and jumps into them.  There
;  is no header, length or checksum: the host simply sends 512 bytes and the
;  first one lands at $0040.  rx_byte_rts pulls the RTS line low before each
;  byte, so a host that can watch it never overruns the receiver.
;
;  This is how these parts are read out: download a dumper into RAM, let it
;  run, and have it print the mask ROM back over the same link.
;===========================================================================
boot_download:
                rsp                     ; the host may have jumped here
                clrx
.low:
                jsr     rx_byte_rts
                sta     RAM_BASE,x      ; $0040 + X, wrapping into page 1,
                incx                    ;   so this fills $0040-$013F
                bne     .low
.high:
                jsr     rx_byte_rts
                sta     RAM_PAGE1+$40,x ; $0140-$023F
                incx
                bne     .high
                bclr    PF_DONE,PORTF   ; tell the host the load is complete
run_ram:
                jmp     RAM_BASE        ; and run it

;===========================================================================
;  Bring up the serial port
;---------------------------------------------------------------------------
;  Falls through into install_stub on purpose, so one call both opens the
;  link and leaves the RAM helper ready for the monitor.
;===========================================================================
serial_init:
                lda     #$FF
                sta     PORTF           ; all lines high before they drive:
                                        ;   TXD idle, RTS deasserted
                lda     #$81
                sta     SYSCTL          ; bit 0 -> the direction registers
                lda     #$0D            ; %00001101: TXD, RTS and DONE out,
                sta     PORTF           ;   RXD in, rest in
                bclr    SC_DDR,SYSCTL   ; back to the data registers
                                        ; falls into install_stub

;===========================================================================
;  Build the memory-access helper in RAM
;---------------------------------------------------------------------------
;  Copies four bytes to $00E0, giving
;
;        E0:  C7 hh ll     sta  $hhll
;        E3:  81           rts
;
;  so "jsr stub" stores A at the address held in addr_hi:addr_lo.  The
;  opcode byte is then edited in place to change the operation - the only
;  self-modifying code in the firmware:
;
;        $C6  lda   (dec stub)   read  the byte, used by show_line
;        $C7  sta               write the byte, used by cmd_store
;        $C8  eor   (inc stub)   fold  the byte, used by the ROM walk
;
;  Copying backwards means index 0 is never used, which lets the table sit
;  one byte early and share the rts below with install_stub itself.
;===========================================================================
install_stub:
                ldx     #$04
.copy:
                lda     stub_image,x
                sta     stub-1,x
                decx
                bne     .copy
stub_image:                             ; index 0 of the table is this rts
                rts
                db      $C7             ; sta extended
                db      $10,$00         ;   operand, pointed at $1000
                db      $81             ; rts

;===========================================================================
;  Bootstrap reset                                     vector at $FFEE
;===========================================================================
mon_reset:
                brclr   PB_MODE1,PORTB,.no_serial
                bsr     serial_init     ; MODE1 = 1: both serial modes
                bsr     .pick_serial
                bra     *               ; never reached; both paths above
                                        ;   leave through a jmp
.pick_serial:
                brclr   PB_MODE0,PORTB,boot_download
                jmp     monitor_start
.no_serial:
                brclr   PB_MODE0,PORTB,run_ram  ; run what is already in RAM
                                        ; else fall into the self-test

;===========================================================================
;  Peripheral self-test                                MODE1=0, MODE0=1
;---------------------------------------------------------------------------
;  Exercises each on-chip block in turn and loops forever.  Nothing reports
;  a result; it is meant to be watched on a scope or logic analyser at the
;  pins, which is why so much of it just toggles things.
;
;  This routine is what pins down most of the register map - it is the only
;  code that touches the 16-bit timer at all.
;===========================================================================
selftest:
                ldx     #$05            ; drive ports $01-$05 high
                lda     #$FF
.fill:
                sta     ,x
                decx
                bne     .fill

                lda     #$81
                sta     SYSCTL          ; direction registers
                lda     #$FF
                sta     INTMASK
                sta     PORTC
                sta     PORTD
                sta     PORTE
                sta     PORTF           ; everything an output
                bclr    SC_DDR,SYSCTL

selftest_loop:
; --- 16-bit timer: set a compare 10 counts ahead and wait for the flag ----
                lda     TSR             ; read status first, as the block
                                        ;   requires before touching compare
                lda     CNTH            ; reading high latches the pair
                sta     tmp
                sta     OCRH
                lda     CNTL
                sta     OCRL
                ldx     #$40
                stx     TCR             ; enable
.compare:
                add     #$0A            ; compare = counter + 10
                sta     held
                clra
                adc     tmp             ; carry into the high byte
                sta     tmp
                cmp     CNTH            ; has the counter already passed it?
                bne     .tick
                lda     held
                cmp     CNTL
                bne     .tick
                stx     ,x              ; (scribble: X is $40, so this writes
                                        ;  $40 to $0040 - a RAM poke whose
                                        ;  purpose is unclear)
                brclr   TS_OCF,TSR,.compare
                clra

; --- periodic tick: start it and wait for its flag ------------------------
.tick:
                lda     #$40
                sta     TICKCTL
                ldx     #$08
                stx     TICKHI
                stx     TICKLO
                com     TICKSTAT
.wait_tick:
                brclr   TK_FLAG,TICKSTAT,.wait_tick

                ldx     #$48
                stx     $11
.wait_11:
                brclr   7,$11,.wait_11  ; $11 is an unidentified peripheral
                                        ;   with a busy flag in bit 7

; --- ports: read them all back, then invert three of them -----------------
                ldx     #$05
.readback:
                lda     ,x
                decx
                bne     .readback
                com     PORTD
                com     PORTE
                com     PORTF

; --- RAM: write and verify every byte with every value --------------------
                clrx
                lda     #$FF
.ram:
                sta     RAM_BASE,x      ; $0040-$013F
                cmp     RAM_BASE,x
                sta     RAM_PAGE1+$40,x ; $0140-$023F
                cmp     RAM_PAGE1+$40,x
                deca
                bne     .ram            ; 255 values at this offset
                incx
                bne     .ram            ; then the next offset

; --- ROM: fold bytes together through the RAM stub ------------------------
;  install_stub points the operand at $1000 and "inc stub" turns the sta
;  into an eor, so each call folds one ROM byte into A.  addr_next walks the
;  pointer, skipping the hole between $4FFF and $FE00.
;
;  The loop ends when the running total passes back through zero.  Note
;  that this is a transient crossing, not a stored checksum being proved:
;  every image XORs to $FF overall, with $FFDA as the byte chosen to make
;  that true.  Why the walk stops where it does is not clear.
                jsr     install_stub
                inc     stub            ; sta -> eor
                clra
.rom:
                jsr     stub            ; A ^= [addr]
                tax
                jsr     addr_next
                txa
                bne     .rom
                coma

; --- SPI: send $55 and read it back ---------------------------------------
                lda     #$50            ; enable, master
                sta     SPCR
                lda     SPSR            ; reading status clears the flag
                lda     #$55
                sta     SPDR            ; writing data starts the transfer
.wait_spi:
                brset   SP_SPIF,SPSR,.wait_spi
                lda     SPSR
                lda     SPDR
                lda     SPSR
                sta     SPCR

                bset    3,$11
                bset    TK_ACK,TICKSTAT ; acknowledge the tick
                jmp     selftest_loop

;===========================================================================
;  Interactive monitor                                 MODE1=1, MODE0=1
;---------------------------------------------------------------------------
;  The swi is the whole trick.  In bootstrap mode its vector points at
;  cmd_loop, so this both enters the command loop and leaves a complete
;  interrupt frame on the stack:
;
;        $00FF PCL   $00FE PCH   $00FD X   $00FC A   $00FB CCR
;
;  The "go" command overwrites PCH/PCL in that frame and executes rti, which
;  lands on the user's address with A, X and the flags restored.  The PC the
;  swi actually saved is never used.
;
;  Falling off the end of this into rx_byte is harmless: control leaves
;  through the vector before reaching it.
;===========================================================================
monitor_start:
                rsp
                swi

;===========================================================================
;  Receive one byte                              -> A, carry = stop bit
;---------------------------------------------------------------------------
;  Waits for the start bit, delays into the middle of the cell, then samples
;  eight times.  A marker bit seeded by the sec counts the loop: it is
;  rotated right ahead of the data and the loop ends when it falls out into
;  the carry, so there is no counter to keep.
;
;  Each brset puts the RXD pin straight into the carry, which rora then
;  shifts into the top of A - LSB first, as the wire sends it.
;
;  On return the carry holds the stop bit: set means a good frame.
;===========================================================================
rx_byte:
                brset   PF_RXD,PORTF,rx_byte    ; wait for the line to fall
                bsr     bit_delay+2             ; shorter delay: line up on
                                                ;   the middle of bit 0
                clra
                sec                             ; seed the marker
.bit:
                bcs     .shift                  ; marker still passing: the
                                                ;   first turn plants it and
                                                ;   samples nothing
                brset   PF_RXD,PORTF,.shift     ; sample RXD into carry
.shift:
                bsr     bit_delay               ; one bit cell
                nop
                rora                            ; carry -> bit 7 of A
                bcc     .bit                    ; until the marker drops out
                brclr   PF_RXD,PORTF,.done      ; carry := stop bit
.done:
                rts

;===========================================================================
;  Transmit one byte                                           A, destroyed
;---------------------------------------------------------------------------
;  The mirror image of rx_byte.  sec plants a marker above the data; each
;  rora pushes the next bit out into the carry and pulls the marker down.
;  When the marker has walked all the way out A reads zero and the loop
;  ends, leaving TXD high for the stop bit.
;
;  The brn is a two-cycle do-nothing, padding the start bit out to the same
;  length as a data bit.
;===========================================================================
tx_byte:
                sec                     ; marker, and the first bit sent is
                                        ;   therefore the start bit (low)
.send_low:
                nop
                bclr    PF_TXD,PORTF    ; drive 0
                brn     *               ; two cycles of nothing
.next:
                bsr     bit_delay
                rora                    ; next bit -> carry
                bcc     .send_low
                clc                     ; keep feeding zeros in behind
                bset    PF_TXD,PORTF    ; drive 1
                bne     .next           ; marker gone -> A is zero -> stop
                                        ; falls into bit_delay for the stop
                                        ;   bit, then returns

;===========================================================================
;  Bit timing
;---------------------------------------------------------------------------
;  A chain of nested subroutine calls used purely to burn a known number of
;  cycles.  bsr and rts are six cycles each, so entering at the top costs
;  the caller 60 cycles and entering two bytes in - as rx_byte does to find
;  the middle of the first cell - costs 48.
;
;      bit_delay   +0   54 cycles below the caller's own bsr
;      bit_delay   +2   42
;      bit_delay   +4   30
;      bit_delay   +6   18
;      bit_delay   +8    6
;===========================================================================
bit_delay:
                bsr     bit_delay+2
                bsr     bit_delay+4
                bsr     bit_delay+6
                bsr     bit_delay+8
                rts

;===========================================================================
;  Advance the address pointer
;---------------------------------------------------------------------------
;  Steps addr_hi:addr_lo and skips the unmapped space above the firmware:
;  when the high byte would reach $50 it jumps to $FE, so $4FFF is followed
;  by $FE00 and the walk covers exactly the two ROM blocks.
;===========================================================================
addr_next:
                inc     addr_lo
                bne     .done
                lda     addr_hi
                inca
                cmp     #$50            ; one past ROM_END's high byte
                bne     .store
                lda     #$FE            ; MON_BASE's high byte
.store:
                sta     addr_hi
.done:
                rts

;===========================================================================
;  Receive a byte with flow control                                     -> A
;---------------------------------------------------------------------------
;  Used only by the downloader.  RTS goes low while the receiver is waiting
;  and high again once the byte is in.  A framing error parks here forever -
;  there is no way to report it and nothing sensible to do with half a
;  download.
;===========================================================================
rx_byte_rts:
                bclr    PF_RTS,PORTF    ; ready for a byte
                bsr     rx_byte
.framing:
                bcc     .framing        ; stop bit missing: give up here
                bset    PF_RTS,PORTF
                rts

;===========================================================================
;  Receive a byte and echo it                                          -> X
;---------------------------------------------------------------------------
;  The byte comes back in X because the echo destroys A.
;===========================================================================
rx_echo:
                bsr     rx_byte
                tax
                bra     tx_byte         ; echo, and return from there

;===========================================================================
;  Monitor command loop
;---------------------------------------------------------------------------
;  Every line printed is
;
;        CR LF <addr-hi><addr-lo> SP <byte at that address> SP
;
;  and then it waits.  What you type decides what happens:
;
;      two hex bytes     set the address pointer to them
;      one hex byte,
;        then anything
;        that is not a
;        hex digit       write that byte to the current address and step on
;      Ctrl-G ($07)      run from the current address
;      anything else     just step to the next address
;
;  There is no prompt and no error message; the next line printed is the
;  whole of the feedback.
;===========================================================================
cmd_store:
                sta     held            ; first byte entered
                bsr     get_hex_byte    ; is a second one coming?
                tax
                lda     held
                bcs     .write          ; no - so the first was data
                stx     addr_lo         ; yes - the pair is a new address
                sta     addr_hi
                bra     cmd_loop
.write:
                jsr     stub            ; sta: store A at the address
cmd_next:
                jsr     addr_next
cmd_loop:
                bsr     show_line
                bsr     get_hex_byte
                bcc     cmd_store       ; got a byte
                cmp     #$07            ; Ctrl-G?
                beq     cmd_go
                bra     cmd_next

;---------------------------------------------------------------------------
;  Run from the current address.  Rewrites the saved PC in the frame that
;  the swi at monitor_start pushed, then returns through it.
;---------------------------------------------------------------------------
cmd_go:
                lda     addr_hi
                sta     frame_pch
                lda     addr_lo
                sta     frame_pcl
                rti

;===========================================================================
;  Output helpers
;===========================================================================
put_crlf:
                lda     #$0D
                bsr     put_char
                lda     #$0A
                bsr     put_char
put_space:
                lda     #$20
                bra     put_char

                db      $28,$0C         ; two bytes the assembler left behind

;---------------------------------------------------------------------------
;  Print one "address  byte " line.  The stub's opcode is walked back from
;  sta to lda for the read and put straight again afterwards.
;---------------------------------------------------------------------------
show_line:
                bsr     put_crlf
                lda     addr_hi
                bsr     put_hex_byte
                lda     addr_lo
                bsr     put_hex_byte
                bsr     put_space
                dec     stub            ; sta -> lda
                jsr     stub            ; A = [addr]
                inc     stub            ; lda -> sta
                bsr     put_hex_byte
                bra     put_space

;===========================================================================
;  Read two hex digits                         -> A, carry set if not hex
;---------------------------------------------------------------------------
;  On a non-hex character the carry comes back set and A holds the character
;  itself, which is how the command loop recognises Ctrl-G and how a single
;  digit followed by a terminator is told apart from a pair.
;===========================================================================
get_hex_byte:
                bsr     get_hex_digit
                bcs     get_hex_digit.fail
                bsr     split_nibble    ; A = digit << 4
                sta     tmp
                bsr     get_hex_digit
                bcs     get_hex_digit.fail
                ora     tmp
                rts

;---------------------------------------------------------------------------
;  Read one hex digit, echoing it.  Anything below '0' is handed back as-is
;  with the carry set.  Letters are folded by subtracting 7, which also maps
;  a few characters above 'F' onto digits - the monitor does not care.
;---------------------------------------------------------------------------
get_hex_digit:
                bsr     rx_echo
                txa
                cmp     #'0'
                bcs     .fail           ; below '0': a terminator
                cmp     #'A'
                bcs     .digit
                sub     #7              ; 'A'-'F' (and some neighbours)
.digit:
                and     #$0F
                clc                     ; success
.fail:
                rts

;===========================================================================
;  Split a byte into nibbles                      A -> X = high, A = low<<4
;---------------------------------------------------------------------------
;  mul gives X:A = X * A, so multiplying by $10 shifts the byte four places
;  up: the high nibble overflows into X and the low nibble stays in A at the
;  top.  Two instructions instead of a shift loop.
;===========================================================================
split_nibble:
                ldx     #$10
                mul
                rts

;---------------------------------------------------------------------------
;  Print A as two hex characters.
;---------------------------------------------------------------------------
put_hex_byte:
                sta     tmp
                bsr     split_nibble    ; X = high nibble
                txa
                bsr     put_hex_digit
                lda     tmp
                and     #$0F
put_hex_digit:
                add     #'0'
                cmp     #'9'
                bls     put_char
                add     #7              ; 'A'-'F'
put_char:
                jmp     tx_byte

;===========================================================================
;  Bootstrap interrupt dispatch                 vectors at $FFE0-$FFEB
;---------------------------------------------------------------------------
;  Every bootstrap vector except reset and swi arrives here, so code loaded
;  into RAM can still take interrupts: put a jump table at $0040 and the
;  offset of the entry you want in the top byte of RAM.
;===========================================================================
boot_irq:
                ldx     RAM_PAGE1+$13F  ; $023F, the last byte of RAM
                jmp     RAM_BASE,x
