;---------------------------------------------------------------------------
;  PlayStation CD-ROM controller - on-chip register map
;
;  Motorola 68HC05 core, Sony mask.  Direct page $00-$3F is I/O; see
;  docs/registers.md for how each of these was established.
;
;  Peripherals hanging off this part:
;    CXD2545Q   RF amp + servo + CD signal processor   (16/24-bit serial)
;    CXD1815Q   CD-ROM decoder, host interface         (parallel, A0-A4)
;---------------------------------------------------------------------------

; --- ports -----------------------------------------------------------------
PORTA       equ     $00     ; decoder data bus D0-D7, bidirectional
PORTB       equ     $01     ; inputs: mode straps, CXD2545 SENS
PORTC       equ     $02     ; bit0 SQSO in, bit2 SQCK out, bits 3-5 control out
PORTD       equ     $03     ; serial + decoder strobes, see bit names below
PORTE       equ     $04     ; decoder register address A0-A4 (bits 0-4)
PORTF       equ     $05     ; monitor's bit-banged debug UART

; PORTB - inputs.  The boot monitor reads bits 0 and 1 as mode straps; the
; main firmware reads them too.  See docs/servo.md.
PB_MODE0    equ     0       ; mode strap, low bit
PB_MODE1    equ     1       ; mode strap, high bit - and, once the firmware
PB_SCEX     equ     1       ;   is running, the serial line the region
                            ;   authentication reads.  Both uses are real:
                            ;   the monitor samples it at reset, the main
                            ;   firmware clocks data off it.
PB_LIMIT    equ     2       ; sled inner-limit switch; gates reverse sled moves
PB_LID      equ     3       ; lid/shell switch; mutes audio and shows in status
PB_SENS     equ     7       ; CXD2545 SENS output (pin 80).  A MULTIPLEXER:
                            ;   what it reports depends on the register last
                            ;   addressed over the servo bus - $38 -> AGOK,
                            ;   $4X -> XBUSY, $AX -> GFS, and so on.

; PORTD - shared between the two buses
PD_DATA     equ     1       ; -> CXD2545 DATA  (pin 86) serial data
PD_XLAT     equ     2       ; -> CXD2545 XLAT  (pin 87) command latch
PD_CLOK     equ     3       ; -> CXD2545 CLOK  (pin 88) serial clock
PD_XCS      equ     4       ; -> decoder XCS, active low
PD_XWR      equ     5       ; -> decoder XWR, active low
PD_XRD      equ     6       ; -> decoder XRD, active low

; PORTF - the debug UART.  Idle high, 8 data bits, LSB first.
PF_TXD      equ     0       ; output, serial data to host
PF_RXD      equ     1       ; input,  serial data from host
PF_RTS      equ     2       ; output, pulled low while waiting for a byte
PF_DONE     equ     3       ; output, pulled low when the download finishes

; --- other on-chip blocks --------------------------------------------------
INTMASK     equ     $08     ; interrupt enables
INTSTAT     equ     $09     ; interrupt flags; bit 7 = new Sub Q frame ready
IS_SUBQ     equ     7       ;   poll with brclr
IS_SUBQACK  equ     3       ;   acknowledge by setting this bit

SPCR        equ     $0A     ; SPI control  ($71 on, $31 off, SPE = bit 6)
SPSR        equ     $0B     ; SPI status; bit 7 = SPIF, transfer complete
SPDR        equ     $0C     ; SPI data - reads Sub Q from the CXD2545 SQSO pin
SP_SPIF     equ     7

TCR         equ     $12     ; 16-bit timer: control
TSR         equ     $13     ;   status, bit 6 = output compare flag
TS_OCF      equ     6
OCRH        equ     $16     ;   output compare, high
OCRL        equ     $17     ;   output compare, low
CNTH        equ     $18     ;   counter, high  (read first; latches the pair)
CNTL        equ     $19     ;   counter, low

TICKCTL     equ     $1C     ; periodic tick: control  ($40 = enable)
TICKSTAT    equ     $1D     ;   status; bit 6 = flag, bit 2 = acknowledge
TK_FLAG     equ     6
TK_ACK      equ     2
TICKHI      equ     $1E     ;   period, high
TICKLO      equ     $1F     ;   period, low

SYSCTL      equ     $3E     ; bit 0 banks the data-direction registers over
SC_DDR      equ     0       ;   the ports; bit 7 reads as a ready flag
SC_READY    equ     7

; --- memory map ------------------------------------------------------------
RAM_BASE    equ     $0040   ; $0040-$00BF  variables
STACK_TOP   equ     $00FF   ; $00C0-$00FF  64-byte hardware stack
RAM_PAGE1   equ     $0100   ; $0100-$023F  variables
ROM_BASE    equ     $1000   ; $1000-$4FFF  program ROM
ROM_END     equ     $4FFF
MON_BASE    equ     $FE00   ; $FE00-$FFFF  boot/monitor ROM and vectors
