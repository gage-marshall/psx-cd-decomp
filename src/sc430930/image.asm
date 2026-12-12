;===========================================================================
;  SCPH-5501 (NTSC:U/C) - CD-ROM controller firmware, SC430930
;---------------------------------------------------------------------------
;  Builds the complete 16896-byte image:
;
;      $1000-$4FFF   main firmware          main.asm
;      $FE00-$FFCF   boot ROM and monitor   monitor.asm  (shared, 12 ROMs)
;      $FFD0-$FFFF   build stamp, vectors   below        (per image)
;
;  Verify with:
;      python3 tools/build.py src/sc430930/image.asm \
;              --against build/sc430930.bin --from 1000 --to 4FFF
;===========================================================================

                cpu     68HC08          ; ASL caps 6805/68HC05 at $1FFF of
                                        ; code space; this part uses the full
                                        ; 16-bit map.  68HC08 encodes the
                                        ; 68HC05 base set identically, and
                                        ; tools/roundtrip.py checks that no
                                        ; HC08-only instruction creeps in.
                padding off

                include "hardware.inc"
                include "ram.inc"

                include "main.asm"
                include "monitor.asm"

;===========================================================================
;  Per-image tail
;===========================================================================
                org     $FFC4
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$00,$00

;---------------------------------------------------------------------------
;  Build stamp.
;
;  rom_xor is chosen so that every byte of the image - $1000-$4FFF plus
;  $FE00-$FFFF - exclusive-ORs to exactly $FF.  That holds for all fifteen
;  known firmwares.
;---------------------------------------------------------------------------
                db      $98             ; rom_xor
                db      $00
                db      $00,$43,$09,$30 ; part number, BCD: SC430930

;---------------------------------------------------------------------------
;  Bootstrap-mode vectors.  Only reset and swi do anything; every other
;  source lands on boot_irq so downloaded code can dispatch it from RAM.
;---------------------------------------------------------------------------
                org     $FFE0
                dw      boot_irq        ; $FFE0
                dw      boot_irq
                dw      boot_irq
                dw      boot_irq
                dw      boot_irq
                dw      boot_irq
                dw      cmd_loop        ; swi   - enters the monitor
                dw      mon_reset       ; reset - picks a mode from PORTB

;---------------------------------------------------------------------------
;  Normal-mode vectors, into the main firmware.  Only one interrupt source
;  is live; the rest return immediately.
;---------------------------------------------------------------------------
                org     $FFF0
                dw      irq_ignore      ; $FFF0
                dw      irq_ignore
                dw      irq_tick        ; $FFF4
                dw      irq_ignore
                dw      irq_ignore
                dw      irq_ignore
                dw      irq_ignore      ; swi
                dw      reset           ; reset
