                org     $1000


reset:
                sei     
                lda     #$02
                sta     SYSCTL

loc_1005:
                brclr   7,SYSCTL,loc_1005
                rsp     
                jsr     sub_10A4
                jsr     sub_10E1
                jsr     sub_10BE
                lda     #$2E
                sta     $20
                jsr     sub_10F2
                lda     #$71
                sta     SPCR
                cli     
                ldx     #$64
                jsr     sub_40CA
                sei     
                ldx     #$0A
                stx     PORTE
                lda     #$71
                jsr     sub_400D
                lda     #$0C
                sta     INTMASK
                bset    3,INTSTAT
                bset    2,INTSTAT
                cli     
                jsr     sub_2A39
                bset    0,ram_48
                jsr     sub_4160
                jsr     sub_40D5
                jsr     sub_4121
                jsr     sub_4100
                jsr     sub_1163
                lda     #$89
                ldx     #$80
                stx     ram_88
                clrx    
                stx     ram_89
                jsr     sub_426E
                lda     #$A0
                ldx     #$40
                stx     ram_88
                jsr     sub_427C
                lda     #$9B
                ldx     #$10
                stx     ram_88
                clrx    
                stx     ram_89
                jsr     sub_426E
                jsr     sub_4110
                lda     #$01
                sta     ram_6D
                bset    4,ram_BC
                lda     #$20
                sta     ram_BB
                jsr     sub_298C
                lda     #$01
                sta     ram_020E
                sta     ram_020D
                jsr     sub_1142
                jsr     sub_49E4

loc_1089:
                jsr     sub_11BE
                jsr     sub_1444
                jsr     sub_1C72
                jsr     sub_2AC8
                jsr     sub_4A5C
                jsr     sub_4B36
                jsr     sub_4B0E
                bra     loc_1089

dat_10A0:
                db      $99

dat_10A1:
                db      $02

dat_10A2:
                db      $01

dat_10A3:
                db      $C3

; 1 caller(s)
sub_10A4:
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

; 1 caller(s)
sub_10BE:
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

; 1 caller(s)
sub_10E1:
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

; 1 caller(s)
sub_10F2:
                clra    
                ldx     #$80

loc_10F5:
                decx    
                bmi     loc_10FC
                sta     ram_40,x
                bra     loc_10F5

loc_10FC:
                ldx     #$FF
                sta     ram_0100,x

loc_1101:
                decx    
                beq     loc_1109
                sta     ram_0100,x
                bra     loc_1101

loc_1109:
                sta     ram_0100
                ldx     #$3F
                sta     ram_0200,x

loc_1111:
                decx    
                bmi     loc_1119
                sta     ram_0200,x
                bra     loc_1111

loc_1119:
                rts     
                db      $4F,$AE,$80,$5A,$2B,$04,$E7,$40
                db      $20,$F9,$AE,$FF,$D7,$01,$00,$5A
                db      $27,$05,$D7,$01,$00,$20,$F8,$C7
                db      $01,$00,$AE,$2F,$D7,$02,$00,$5A
                db      $2B,$05,$D7,$02,$00,$20,$F8,$81

; 6 caller(s)
sub_1142:
                ldx     #$49
                stx     ram_88
                ldx     #$AA
                stx     ram_89
                bra     loc_115E

; 1 caller(s)
sub_114C:
                ldx     #$47
                stx     ram_88
                ldx     #$AA
                stx     ram_89
                bra     loc_115E

; 1 caller(s)
sub_1156:
                ldx     #$46
                stx     ram_88
                ldx     #$AA
                stx     ram_89

loc_115E:
                lda     #$37
                jmp     sub_426E

; 1 caller(s)
sub_1163:
                lda     #$3B
                ldx     #$72
                stx     ram_88
                ldx     #$50
                stx     ram_89
                jsr     sub_426E
                clrx    
                stx     ram_88
                ldx     #$E6
                stx     ram_89
                jsr     sub_11B9
                ldx     #$11
                stx     ram_88
                ldx     #$4A
                stx     ram_89
                jsr     sub_11B9
                ldx     #$1D
                stx     ram_88
                ldx     #$6F
                stx     ram_89
                jsr     sub_11B9
                ldx     #$1F
                stx     ram_88
                ldx     #$64
                stx     ram_89
                jsr     sub_11B9
                ldx     #$22
                stx     ram_88
                ldx     #$20
                stx     ram_89
                jsr     sub_11B9
                ldx     #$2D
                stx     ram_88
                ldx     #$28
                stx     ram_89
                jsr     sub_11B9
                ldx     #$3E
                stx     ram_88
                ldx     #$70
                stx     ram_89

; 6 caller(s)
sub_11B9:
                lda     #$34
                jmp     sub_426E

; 1 caller(s)
sub_11BE:
                brset   0,ram_40,sub_11C5
                brset   7,ram_48,loc_11F6
                rts     

; 1 caller(s)
sub_11C5:
                lda     #$11
                jsr     sub_4284
                jsr     sub_1142
                lda     #$32
                jsr     sub_4284
                brset   2,PORTB,loc_11EF
                bclr    0,ram_40
                lda     #$20
                jsr     sub_4284
                brset   0,ram_6D,loc_11EE
                brclr   1,ram_6D,loc_11EB
                brset   7,ram_40,loc_11EE
                brset   2,ram_49,loc_11EE
                brset   6,ram_40,loc_11EE

loc_11EB:
                jmp     sub_41D3

loc_11EE:
                rts     

loc_11EF:
                bset    0,ram_40
                lda     #$23
                jmp     sub_4284

loc_11F6:
                lda     ram_6C
                cmp     #$09
                bne     loc_120F
                lda     #$32
                jsr     sub_4284
                lda     #$5F
                sta     ram_61
                brset   2,PORTB,loc_1210
                bclr    7,ram_48
                lda     #$20
                jsr     sub_4284

loc_120F:
                rts     

loc_1210:
                lda     #$23
                jmp     sub_4284

; 1 caller(s)
sub_1215:
                lda     ram_6C
                beq     loc_123C
                lda     #$A0
                jsr     sub_428E
                bset    0,ram_41
                brset   7,PORTB,loc_1225
                bclr    0,ram_41

loc_1225:
                brset   5,ram_4C,loc_123C
                brset   2,ram_41,loc_123C
                brclr   1,ram_41,loc_1235
                brclr   0,ram_41,loc_1235
                bset    2,ram_41
                bset    1,ram_BC

loc_1235:
                bset    1,ram_41
                brset   0,ram_41,loc_123C
                bclr    1,ram_41

loc_123C:
                rts     

; 1 caller(s)
sub_123D:
                brset   3,ram_41,loc_125F
                lda     ram_51
                bne     loc_125F
                lda     ram_6B
                bne     loc_125F
                lda     ram_6D
                cmp     #$14
                beq     loc_1252
                brclr   2,ram_6D,loc_125F
                rts     

loc_1252:
                brset   0,ram_6A,loc_125F
                jsr     sub_4B0B
                jsr     sub_43A2
                clrx    
                jmp     sub_29CD

loc_125F:
                rts     

; 1 caller(s)
sub_1260:
                brclr   2,ram_6D,loc_127F
                brset   3,ram_6D,loc_127F
                lda     ram_6B
                bne     loc_127F
                jsr     sub_1280
                brclr   6,ram_50,loc_127F
                lda     ram_0220
                sta     ram_4D
                lda     ram_0221
                sta     ram_4E
                lda     ram_0222
                sta     ram_4F

loc_127F:
                rts     

; 1 caller(s)
sub_1280:
                lda     ram_0217
                sta     ram_88
                lda     ram_0218
                sta     ram_89
                lda     ram_0219
                sta     ram_8A
                clra    
                sta     ram_8B
                sta     ram_8C
                lda     #$02
                sta     ram_8D
                clc     
                jsr     sub_42DB
                lda     ram_01FD
                sta     ram_5D
                lda     ram_01FE
                sta     ram_5E
                lda     ram_01FF
                sta     ram_5F
                rts     

loc_12AC:
                lda     ram_6B
                bne     loc_12C6
                brset   3,ram_41,loc_12C6
                lda     ram_6D
                cmp     #$04
                bne     loc_12C6
                brset   4,ram_42,loc_12C6
                lda     ram_6C
                cmp     #$0A
                beq     loc_12C9
                cmp     #$0C
                beq     loc_12C9

loc_12C6:
                jmp     loc_1365

loc_12C9:
                lda     ram_57
                sta     ram_88
                lda     ram_58
                sta     ram_89
                lda     ram_59
                sta     ram_8A
                lda     ram_0217
                sta     ram_8B
                lda     ram_0218
                sta     ram_8C
                lda     ram_0219
                sta     ram_8D
                jsr     sub_4391
                bcs     loc_12FE
                clc     
                jsr     sub_42A1
                lda     ram_01FD
                bne     loc_12FE
                lda     ram_01FE
                bne     loc_12FE
                lda     ram_01FF
                cmp     #$30
                bcs     loc_1365

loc_12FE:
                lda     #$01
                sta     ram_6B
                bset    2,ram_42
                lda     #$20
                sta     ram_6D
                lda     #$7D
                sta     ram_70
                clra    
                sta     ram_88
                sta     ram_89
                lda     #$30
                sta     ram_8A
                lda     ram_0217
                sta     ram_8B
                lda     ram_0218
                sta     ram_8C
                lda     ram_0219
                sta     ram_8D
                clc     
                jsr     sub_42DB
                lda     ram_01FD
                sta     ram_5D
                lda     ram_01FE
                sta     ram_5E
                lda     ram_01FF
                sta     ram_5F
                clra    
                sta     ram_88
                sta     ram_89
                lda     #$30
                sta     ram_8A
                lda     ram_0220
                sta     ram_8B
                lda     ram_0221
                sta     ram_8C
                lda     ram_0222
                sta     ram_8D
                clc     
                jsr     sub_42DB
                lda     ram_01FD
                sta     ram_4D
                lda     ram_01FE
                sta     ram_4E
                lda     ram_01FF
                sta     ram_4F
                jsr     sub_4160

loc_1365:
                lda     ram_0211
                cmp     ram_51
                beq     loc_1374
                jsr     sub_13A7
                jsr     sub_139C
                bra     loc_139B

loc_1374:
                lda     ram_0211
                cmp     ram_51
                bne     loc_1398
                lda     ram_0212
                cmp     ram_52
                bne     loc_1398
                lda     ram_0213
                cmp     ram_53
                bne     loc_1398
                lda     ram_0214
                cmp     ram_54
                bne     loc_1398
                lda     ram_0215
                cmp     ram_55
                bne     loc_1398
                rts     

loc_1398:
                jsr     sub_139C

loc_139B:
                rts     

; 2 caller(s)
sub_139C:
                ldx     #$09

loc_139E:
                lda     ram_50,x
                sta     ram_0210,x
                decx    
                bne     loc_139E
                rts     

; 1 caller(s)
sub_13A7:
                bcc     loc_1421
                lda     ram_51
                cmp     #$AA
                bne     loc_13EF
                lda     ram_020E
                cmp     ram_020D
                beq     loc_13C6
                lda     ram_020E
                inca    
                sta     ram_020E
                cmp     ram_020D
                bne     loc_13C5
                bset    6,ram_4C

loc_13C5:
                rts     

loc_13C6:
                brclr   6,ram_50,loc_13CC
                brset   0,ram_6A,loc_13D8

loc_13CC:
                brset   4,ram_6D,loc_13DE
                brclr   2,ram_6D,loc_1420
                brclr   3,ram_6D,loc_13DE
                jsr     sub_41C7

loc_13D8:
                lda     #$AA
                sta     ram_0211
                rts     

loc_13DE:
                jsr     sub_4B0B
                brclr   1,ram_BB,loc_13EB
                brset   3,ram_6D,loc_1420
                jsr     sub_2929
                rts     

loc_13EB:
                jsr     sub_2956
                rts     

loc_13EF:
                brset   5,ram_6D,loc_1420
                brclr   1,ram_BB,loc_1407
                brset   3,ram_6D,loc_1420
                brclr   2,ram_43,loc_140C
                lda     ram_79
                cmp     ram_51
                bne     loc_1420
                bclr    2,ram_43

loc_1403:
                jsr     sub_4171
                rts     

loc_1407:
                brset   1,ram_43,loc_1420
                bra     loc_1403

loc_140C:
                lda     ram_0211
                beq     loc_1420
                brset   5,ram_41,loc_1420
                bset    2,ram_43
                lda     ram_51
                sta     ram_79
                jsr     sub_2929
                jsr     sub_4B0B

loc_1420:
                rts     

loc_1421:
                brset   5,ram_6D,loc_1420
                brclr   1,ram_BB,loc_1420
                brset   3,ram_6D,loc_1420
                brclr   2,ram_43,loc_1436
                lda     ram_79
                cmp     ram_51
                bne     loc_1420
                bclr    2,ram_43
                rts     

loc_1436:
                bset    2,ram_43
                lda     ram_0211
                sta     ram_79
                jsr     sub_2929
                jsr     sub_4B0B
                rts     

; 1 caller(s)
sub_1444:
                brclr   7,INTSTAT,loc_146E
                bset    3,INTSTAT
                lda     ram_6C
                cmp     #$10
                bcc     loc_146E
                brset   5,ram_42,loc_146E
                bclr    0,ram_9E
                brclr   0,PORTC,loc_1459
                bset    0,ram_9E

loc_1459:
                lda     ram_50
                sta     ram_89
                clrx    

loc_145E:
                jsr     sub_4092
                sta     ram_0200,x
                incx    
                cpx     #$0C
                bne     loc_145E
                brclr   7,INTSTAT,loc_146F
                bset    3,INTSTAT

loc_146E:
                rts     

loc_146F:
                jsr     sub_4BD5
                brclr   0,ram_9E,loc_146E
                lda     ram_89
                sta     ram_88
                ldx     #$0B
                stx     ram_8F

loc_147D:
                lda     ram_0200,x
                sta     ram_50,x
                decx    
                bpl     loc_147D
                lda     ram_89
                sta     ram_88
                lda     ram_50
                and     #$0B
                cmp     #$01
                bne     loc_146E
                lda     ram_50
                cmp     ram_88
                bne     loc_149C
                lda     ram_50
                sta     ram_0210

loc_149C:
                lda     ram_51
                cmp     #$AB
                bcc     loc_146E
                lda     ram_52
                cmp     #$D1
                bcc     loc_146E
                cmp     #$C0
                beq     loc_14D3
                and     #$F0
                cmp     #$B0
                beq     loc_14D3
                lda     ram_56
                bne     loc_146E
                ldx     #$06
                stx     ram_8F

loc_14BA:
                ldx     ram_8F
                lda     ram_53,x
                and     #$0F
                cmp     #$0A
                bcc     loc_146E
                lda     ram_53,x
                and     #$F0
                cmp     #$A0
                bcc     loc_146E
                jsr     sub_2FCB
                dec     ram_8F
                bpl     loc_14BA

loc_14D3:
                brclr   2,ram_BB,loc_152C
                brset   1,ram_43,loc_152C
                brset   5,ram_41,loc_152C
                brset   4,ram_6D,loc_14F1
                lda     ram_0219
                and     #$F0
                sta     ram_88
                lda     ram_59
                and     #$F0
                cmp     ram_88
                beq     loc_152C
                brclr   7,ram_BC,loc_152C

loc_14F1:
                ldx     #$11
                stx     PORTE
                jsr     sub_4001
                sta     ram_B5
                and     #$07
                bne     loc_152C
                lda     ram_6D
                cmp     #$14
                bne     loc_1509
                jsr     sub_15E1
                bra     loc_150C

loc_1509:
                jsr     sub_15B2

loc_150C:
                lda     ram_5A
                sta     ram_01F6
                lda     ram_5B
                sta     ram_01F7
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                clrx    

loc_151E:
                lda     ram_01F0,x
                jsr     sub_400D
                incx    
                cpx     #$08
                bcs     loc_151E
                jsr     sub_3FC6

loc_152C:
                bclr    0,ram_46
                lda     #$FA
                sta     ram_74
                brset   3,ram_41,loc_1596
                brset   2,ram_45,loc_1541
                brset   7,ram_40,loc_1596
                brset   2,ram_49,loc_1596
                brset   5,ram_4C,loc_1550

loc_1541:
                brset   6,ram_49,loc_1545
                rts     

loc_1545:
                lda     ram_51
                beq     loc_1581
                bclr    3,ram_42
                lda     #$80
                jmp     loc_1B69

loc_1550:
                lda     ram_51
                brset   4,ram_4C,loc_1562
                cmp     #$00
                beq     loc_1573
                bset    4,ram_4C
                bclr    3,ram_4C
                lda     #$64
                sta     ram_5C
                rts     

loc_1562:
                cmp     #$00
                beq     loc_157A
                brset   3,ram_4C,loc_1573
                cmp     #$AA
                bne     loc_1573
                bset    3,ram_4C
                lda     #$64
                sta     ram_5C

loc_1573:
                bset    3,ram_42
                lda     #$80
                jmp     loc_1B69

loc_157A:
                bclr    4,ram_4C
                bclr    5,ram_4C
                bclr    3,ram_4C
                rts     

loc_1581:
                brset   1,ram_49,loc_1590
                brset   3,ram_45,loc_15A6
                brset   4,ram_45,loc_15AF
                bset    1,ram_49
                lda     #$9C
                sta     ram_67

loc_1590:
                jsr     sub_1610
                jmp     loc_16C5

loc_1596:
                brclr   1,ram_44,loc_159A
                rts     

loc_159A:
                jsr     sub_123D
                jsr     sub_1260
                jsr     sub_1740
                jmp     loc_12AC

loc_15A6:
                brset   1,ram_90,loc_15AE
                clr     ram_70
                jmp     loc_220B

loc_15AE:
                rts     

loc_15AF:
                jmp     loc_1E56

; 1 caller(s)
sub_15B2:
                lda     ram_BC
                sta     ram_01F0
                lda     ram_51
                sta     ram_01F1
                lda     ram_52
                sta     ram_01F2
                ldx     #$02
                brset   4,ram_59,loc_15D0

loc_15C6:
                lda     ram_57,x
                sta     ram_01F3,x
                decx    
                bpl     loc_15C6
                bra     loc_15E0

loc_15D0:
                lda     ram_53,x
                sta     ram_01F3,x
                decx    
                bpl     loc_15D0
                lda     ram_01F4
                ora     #$80
                sta     ram_01F4

loc_15E0:
                rts     

; 1 caller(s)
sub_15E1:
                lda     ram_BC
                sta     ram_01F0
                lda     ram_51
                sta     ram_01F1
                lda     ram_52
                sta     ram_01F2
                ldx     #$02
                brset   0,ram_59,loc_15FF

loc_15F5:
                lda     ram_57,x
                sta     ram_01F3,x
                decx    
                bpl     loc_15F5
                bra     loc_160F

loc_15FF:
                lda     ram_53,x
                sta     ram_01F3,x
                decx    
                bpl     loc_15FF
                lda     ram_01F4
                ora     #$80
                sta     ram_01F4

loc_160F:
                rts     

; 1 caller(s)
sub_1610:
                brclr   6,ram_50,loc_1613

loc_1613:
                lda     ram_50
                and     #$0F
                cmp     #$01
                beq     loc_1620
                cmp     #$05
                beq     loc_163C
                rts     

loc_1620:
                lda     ram_52
                cmp     #$A0
                bcs     loc_1654
                beq     loc_166D
                cmp     #$A1
                beq     loc_168C
                lda     ram_57
                sta     ram_01C8
                lda     ram_58
                sta     ram_01C9
                lda     ram_59
                sta     ram_01CA
                rts     

loc_163C:
                lda     ram_52
                cmp     #$B0
                beq     loc_16A5
                cmp     #$C0
                beq     loc_164D
                and     #$F0
                cmp     #$B0
                beq     loc_1651
                rts     

loc_164D:
                lda     ram_54
                sta     ram_92

loc_1651:
                bset    7,ram_4C
                rts     

loc_1654:
                brset   6,ram_50,loc_165B
                bset    4,ram_90
                bra     loc_165D

loc_165B:
                bset    1,ram_45

loc_165D:
                lda     ram_52
                jsr     sub_4244
                lda     ram_57
                sta     ram_0100,x
                lda     ram_58
                sta     ram_0101,x
                rts     

loc_166D:
                bclr    2,ram_46
                lda     ram_58
                sta     ram_91
                beq     loc_1677
                bset    2,ram_46

loc_1677:
                lda     ram_57
                sta     ram_01C6
                cmp     #$01
                beq     loc_168B
                jsr     sub_4244
                decx    
                clra    

loc_1685:
                sta     ram_0100,x
                decx    
                bpl     loc_1685

loc_168B:
                rts     

loc_168C:
                lda     ram_57
                sta     ram_01C7
                cmp     #$99
                beq     loc_16A4
                jsr     sub_4329
                jsr     sub_4244
                clra    

loc_169C:
                sta     ram_0100,x
                incx    
                cpx     #$C6
                bne     loc_169C

loc_16A4:
                rts     

loc_16A5:
                bset    7,ram_4C
                lda     ram_020D
                cmp     ram_020E
                bne     loc_16B2
                bset    6,ram_4C
                rts     

loc_16B2:
                lda     ram_020E
                jsr     sub_4329
                sta     ram_020E
                jsr     sub_4082
                bset    5,ram_4C
                bclr    4,ram_4C
                bclr    3,ram_4C
                rts     

loc_16C5:
                lda     ram_020D
                cmp     ram_020E
                bne     loc_172A
                clrx    
                lda     #$FF

loc_16D0:
                cmp     ram_0100,x
                beq     loc_172A
                incx    
                cpx     #$CB
                bne     loc_16D0
                lda     ram_6C
                cmp     #$0A
                beq     loc_16E4
                cmp     #$0C
                bne     loc_172A

loc_16E4:
                brclr   1,ram_45,loc_16EE
                brset   0,ram_90,loc_16F2
                lda     ram_75
                bne     loc_172A

loc_16EE:
                lda     #$01
                sta     ram_75

loc_16F2:
                lda     ram_01C8
                jsr     sub_4336
                bclr    6,ram_41
                cmp     #$16
                bcc     loc_1700
                bset    6,ram_41

loc_1700:
                bset    7,ram_40
                bclr    1,ram_49
                bclr    2,ram_49
                clr     ram_67
                lda     #$03
                jsr     sub_4A4D
                brset   0,ram_43,loc_1717
                jsr     sub_1732
                jsr     sub_41F9
                rts     

loc_1717:
                brset   1,ram_43,loc_171F
                bclr    0,ram_43
                jmp     sub_28E4

loc_171F:
                bclr    1,ram_43
                bclr    0,ram_43
                lda     #$02
                sta     ram_6D
                jmp     sub_2929

loc_172A:
                rts     

; 1 caller(s)
sub_172B:
                bclr    7,ram_4C
                lda     #$01
                sta     ram_020D

; 2 caller(s)
sub_1732:
                lda     #$01
                sta     ram_020E
                bclr    5,ram_4C
                bclr    4,ram_4C
                bclr    6,ram_4C
                bclr    3,ram_4C
                rts     

; 1 caller(s)
sub_1740:
                lda     ram_50
                and     #$0F
                cmp     #$01
                bne     loc_177B
                lda     ram_51
                bne     loc_1758
                lda     ram_53
                sta     ram_57
                lda     ram_54
                sta     ram_58
                lda     ram_55
                sta     ram_59

loc_1758:
                lda     ram_6B
                beq     loc_177B
                bclr    6,ram_BC
                brclr   5,ram_6D,loc_1763
                bset    6,ram_BC

loc_1763:
                bclr    5,ram_BC
                bclr    7,ram_BC
                brset   5,ram_42,loc_177B
                brset   6,ram_42,loc_177B
                lda     ram_6C
                cmp     #$0A
                beq     loc_1778
                cmp     #$0C
                beq     loc_1778
                rts     

loc_1778:
                brset   0,ram_41,loc_177C

loc_177B:
                rts     

loc_177C:
                lda     ram_51
                bne     loc_1792
                brclr   7,ram_4C,loc_178A
                lda     ram_020E
                cmp     #$01
                bne     loc_1792

loc_178A:
                brset   2,ram_45,loc_177B
                brset   6,ram_44,loc_177B
                bra     loc_1798

loc_1792:
                brclr   2,ram_42,loc_179B
                jmp     loc_1896

loc_1798:
                jmp     loc_181E

loc_179B:
                lda     ram_6B
                cmp     #$0D
                bcs     loc_17A4
                jmp     loc_18D0

loc_17A4:
                lda     ram_01F9
                cmp     ram_51
                bne     loc_17C2
                jsr     sub_19AC
                lda     ram_01FD
                sta     ram_5D
                lda     ram_01FE
                sta     ram_5E
                lda     ram_01FF
                sta     ram_5F
                bset    2,ram_42
                jmp     loc_1896

loc_17C2:
                lda     ram_01F9
                jsr     sub_422E
                sta     ram_5D
                sta     ram_4D
                stx     ram_5E
                stx     ram_4E
                clra    
                sta     ram_5F
                sta     ram_4F
                jsr     sub_1AA2

loc_17D8:
                jsr     sub_19E8

loc_17DB:
                lda     ram_6B
                cmp     #$02
                bcc     loc_1814
                lda     ram_7B
                cmp     #$03
                bcs     loc_1814
                lda     ram_01C8
                jsr     sub_4336
                tax     
                lda     ram_5D
                jsr     sub_4336
                sta     ram_88
                txa     
                sub     ram_88
                cmp     #$03
                bcs     loc_1808
                lda     ram_7B
                sub     #$02
                sta     ram_7B

loc_1802:
                inc     ram_6B
                jmp     loc_1AF0
                db      $81

loc_1808:
                lda     ram_7B
                cmp     #$05
                bcs     loc_1814
                sub     #$03
                sta     ram_7B
                bra     loc_1802

loc_1814:
                brclr   2,ram_42,loc_1828
                lda     #$0C
                sta     ram_6B
                jmp     loc_1B5D

loc_181E:
                bset    3,ram_42
                lda     #$32
                jmp     loc_1B69

loc_1825:
                jmp     loc_18D0

loc_1828:
                lda     ram_6B
                cmp     #$04
                bcc     loc_1832
                lda     #$04
                sta     ram_6B

loc_1832:
                jsr     sub_19CF
                lda     ram_6B
                and     #$01
                beq     loc_1840
                brset   3,ram_42,loc_184B
                bra     loc_1843

loc_1840:
                brclr   3,ram_42,loc_184B

loc_1843:
                inc     ram_6B
                lda     ram_6B
                cmp     #$0C
                beq     loc_1825

loc_184B:
                brclr   1,ram_42,loc_187F
                brclr   3,ram_42,loc_1856
                lda     ram_52
                sta     ram_0219

loc_1856:
                lda     ram_6B
                cmp     #$0B
                bne     loc_187F
                lda     ram_01F9
                cmp     ram_51
                bcc     loc_187F
                lda     ram_0219
                sta     ram_01FA
                lda     #$01
                sta     ram_6B
                lda     ram_01FA
                cmp     #$01
                beq     loc_1878
                lda     #$03
                sta     ram_6B

loc_1878:
                lda     ram_01FA
                sta     ram_0212
                rts     

loc_187F:
                lda     ram_6B
                sub     #$04
                tax     
                lda     dat_188E,x
                clr     ram_7B
                sta     ram_7C
                jmp     loc_1B5D

dat_188E:
                db      $80,$80,$40,$20,$0A,$03,$02,$01

loc_1896:
                brclr   0,ram_6A,loc_18A5
                brset   0,ram_49,loc_18A5
                brclr   0,ram_BB,loc_18A2
                brclr   6,ram_50,loc_18A5

loc_18A2:
                jmp     loc_3B9E

loc_18A5:
                jsr     sub_1AA2
                lda     ram_6B
                cmp     #$0D
                bcc     loc_18D0
                lda     ram_7D
                bne     loc_18CC
                lda     ram_7E
                bne     loc_18CC
                brclr   3,ram_42,loc_18CC
                lda     ram_7F
                cmp     #$31
                bcc     loc_18CC
                cmp     #$02
                bcc     loc_18D0
                bclr    3,ram_42
                lda     #$01
                sta     ram_7A
                jmp     loc_1C3D

loc_18CC:
                jmp     loc_17D8
                db      $81

loc_18D0:
                brclr   0,ram_42,loc_18D6
                jsr     sub_19CF

loc_18D6:
                brclr   3,ram_42,loc_18E4
                brclr   2,ram_42,loc_1929
                lda     ram_7D
                bne     loc_1927
                lda     ram_7E
                bne     loc_1927

loc_18E4:
                brclr   7,ram_BB,loc_18E9
                bset    3,PORTC

loc_18E9:
                lda     ram_6B
                cmp     #$0E
                bcc     loc_1909
                brclr   3,ram_42,loc_18F8
                lda     ram_7F
                cmp     #$03
                bcc     loc_1929

loc_18F8:
                brset   1,ram_43,loc_1930
                lda     ram_0211
                cmp     #$AA
                beq     loc_1945
                lda     #$0E
                sta     ram_6B
                jsr     sub_4171

loc_1909:
                brset   3,ram_42,loc_192F
                clr     ram_6B
                lda     #$04
                sta     ram_6D
                lda     #$0B
                sta     ram_76
                bset    5,ram_41
                bclr    6,ram_BC
                brset   0,ram_6A,loc_1922
                bset    7,ram_BC
                bclr    5,ram_BC
                rts     

loc_1922:
                bset    5,ram_BC
                bclr    7,ram_BC
                rts     

loc_1927:
                bra     loc_1968

loc_1929:
                lda     #$0D
                sta     ram_6B
                bset    2,ram_42

loc_192F:
                rts     

loc_1930:
                bclr    6,ram_BC
                bclr    7,ram_BC
                bclr    5,ram_BC
                lda     #$01
                jsr     sub_4A4D
                lda     #$05
                jsr     sub_4A4D
                lda     #$04
                jsr     sub_4A4D

loc_1945:
                lda     #$0C
                sta     ram_6D
                brset   2,ram_42,loc_1964
                lda     ram_57
                sta     ram_5D
                lda     ram_58
                sta     ram_5E
                lda     ram_59
                sta     ram_5F
                lda     ram_53
                sta     ram_0213
                lda     ram_54
                sta     ram_0214
                bset    2,ram_42

loc_1964:
                lda     #$7D
                sta     ram_70

loc_1968:
                lda     #$01
                sta     ram_6B
                jmp     sub_4160
                db      $B6,$5D,$CD,$43,$36,$97,$CD,$1A
                db      $4A,$B7,$8C,$A6,$08,$B7,$8A,$A6
                db      $CA,$B7,$8B,$CD,$1C,$49,$B6,$8B
                db      $B7,$89,$B6,$7F,$CD,$43,$36,$5F
                db      $5C,$B0,$89,$24,$FB,$5A,$07,$42
                db      $07,$A3,$01,$25,$0B,$06,$42,$01
                db      $5C,$BF,$7C,$3F,$7B,$CC,$1B,$5D
                db      $BE,$7F,$CC,$18,$D0

; 1 caller(s)
sub_19AC:
                lda     ram_57
                sta     ram_88
                lda     ram_58
                sta     ram_89
                lda     ram_59
                sta     ram_8A
                lda     ram_53
                sta     ram_8B
                lda     ram_54
                sta     ram_8C
                lda     ram_55
                sta     ram_8D
                clc     
                lda     ram_52
                beq     loc_19CC
                jmp     sub_42A1

loc_19CC:
                jmp     sub_42DB

; 2 caller(s)
sub_19CF:
                lda     ram_51
                cmp     ram_01F9
                bne     sub_19DB
                lda     ram_52
                cmp     ram_01FA

; 3 caller(s)
sub_19DB:
                bcc     loc_19E0
                bset    3,ram_42
                rts     

loc_19E0:
                bclr    3,ram_42
                rts     
                db      $C6,$02,$20,$20,$02

; 2 caller(s)
sub_19E8:
                lda     ram_57
                clr     ram_7B
                clr     ram_7C
                jsr     sub_4336
                tax     
                lda     ram_7D
                beq     loc_1A0F
                jsr     sub_4336
                sta     ram_88

loc_19FB:
                jsr     sub_1A4A
                jsr     sub_1A3C
                jsr     sub_1A3C
                brclr   3,ram_42,loc_1A0A
                incx    
                bra     loc_1A0B

loc_1A0A:
                decx    

loc_1A0B:
                dec     ram_88
                bne     loc_19FB

loc_1A0F:
                lda     ram_7E
                beq     loc_1A2F
                jsr     sub_4336
                sta     ram_8F
                jsr     sub_1A4A
                sta     ram_8B
                clr     ram_8A
                lda     #$1E
                sta     ram_8C
                jsr     sub_1C49
                lda     ram_8B

loc_1A28:
                jsr     sub_1A3C
                dec     ram_8F
                bne     loc_1A28

loc_1A2F:
                lda     ram_7F
                lsra    
                lsra    
                lsra    
                lsra    
                and     #$0F
                lsra    
                brset   3,ram_42,sub_1A3C
                inca    

; 3 caller(s)
sub_1A3C:
                sta     ram_8E
                clc     
                adc     ram_7C
                sta     ram_7C
                bcc     loc_1A47
                inc     ram_7B

loc_1A47:
                lda     ram_8E
                rts     

; 3 caller(s)
sub_1A4A:
                cpx     #$47
                bcc     loc_1A52
                lda     dat_1A55,x
                rts     

loc_1A52:
                lda     #$1E
                rts     

dat_1A55:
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

; 2 caller(s)
sub_1AA2:
                lda     ram_57
                sta     ram_88
                lda     ram_58
                sta     ram_89
                lda     ram_59
                sta     ram_8A
                lda     ram_5D
                sta     ram_8B
                lda     ram_5E
                sta     ram_8C
                lda     ram_5F
                sta     ram_8D
                ldx     #$03
                jsr     sub_4391
                jsr     sub_19DB
                bcc     loc_1ADC
                lda     ram_5D
                sta     ram_88
                lda     ram_5E
                sta     ram_89
                lda     ram_5F
                sta     ram_8A
                lda     ram_57
                sta     ram_8B
                lda     ram_58
                sta     ram_8C
                lda     ram_59
                sta     ram_8D

loc_1ADC:
                clc     
                jsr     sub_42A1
                lda     ram_01FD
                sta     ram_7D
                lda     ram_01FE
                sta     ram_7E
                lda     ram_01FF
                sta     ram_7F
                rts     

loc_1AF0:
                lda     #$3C
                ldx     #$40
                stx     ram_88
                ldx     #$80
                stx     ram_89
                jsr     sub_426E
                lda     #$3E
                clrx    
                stx     ram_88
                ldx     #$08
                stx     ram_89
                jsr     sub_426E
                bset    4,ram_42
                bset    6,ram_42
                lda     ram_7B
                sta     ram_7C
                lsr     ram_7C
                lsr     ram_7C
                lda     #$17
                jsr     sub_4284
                jsr     sub_1142
                lda     #$32
                jsr     sub_4284
                lda     #$22
                brset   3,ram_42,loc_1B28
                inca    

loc_1B28:
                jsr     sub_4284
                lda     #$32
                sta     ram_62
                lda     #$E8
                brclr   3,ram_42,loc_1B36
                lda     #$EA

loc_1B36:
                clr     ram_88
                clr     ram_89
                jsr     sub_426E
                jsr     sub_43F8
                sta     ram_68
                lda     #$08
                jsr     sub_4284
                lda     #$B0
                ldx     #$10
                stx     ram_88
                clr     ram_89
                jsr     sub_426E
                bset    7,ram_42
                bclr    3,PORTC
                rts     

loc_1B57:
                jmp     loc_1C36

loc_1B5A:
                jmp     loc_1C3B

loc_1B5D:
                lda     ram_7B
                bne     loc_1B57
                lda     ram_7C
                bmi     loc_1B57
                cmp     #$0A
                bcs     loc_1B5A

loc_1B69:
                bclr    3,PORTC
                brset   4,ram_43,loc_1B79
                tax     
                lda     ram_6C
                cmp     #$0A
                beq     loc_1B7A
                cmp     #$0C
                beq     loc_1B7A

loc_1B79:
                rts     

loc_1B7A:
                txa     
                clr     ram_7A
                lsra    
                sta     ram_8E
                lsra    
                lsra    
                lsra    
                lsra    
                and     #$0F
                sta     ram_8D
                lda     ram_7C
                lsra    
                lsra    
                lsra    
                lsra    
                lsra    
                lsra    
                sta     ram_66
                beq     loc_1B96
                bset    4,ram_43

loc_1B96:
                lda     #$61
                clr     ram_88
                jsr     sub_427C
                lda     ram_8E
                and     #$0F
                lsla    
                lsla    
                lsla    
                lsla    
                sta     ram_89
                lda     ram_8D
                sta     ram_88
                lda     #$70
                jsr     sub_426E
                lda     ram_7B
                cmp     #$20
                bcs     loc_1BB6

loc_1BB6:
                lda     #$5A
                jsr     sub_4284
                bclr    3,ram_43
                lda     #$4C

loc_1BBF:
                brset   3,ram_42,loc_1BC3
                inca    

loc_1BC3:
                sta     ram_8F
                lda     #$17
                jsr     sub_4284
                jsr     sub_114C
                lda     #$31
                jsr     sub_4284
                lda     ram_8F
                clr     ram_88
                jsr     sub_427C
                bset    5,ram_42
                bset    4,ram_42
                bset    0,ram_46
                lda     #$0C
                sta     ram_62
                lda     #$9B
                brclr   7,ram_BB,loc_1BEA
                lda     #$9F

loc_1BEA:
                ldx     #$10
                stx     ram_88
                clrx    
                stx     ram_89
                jsr     sub_426E
                bclr    1,ram_B7
                brclr   7,ram_BB,loc_1BFB
                bset    1,ram_B7

loc_1BFB:
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     sub_400D
                clra    
                ldx     #$10
                stx     PORTE
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                ldx     #$07
                stx     PORTE
                lda     ram_B7
                jsr     sub_400D
                ldx     #$03
                stx     PORTE
                lda     ram_B6
                jsr     sub_400D
                bset    0,ram_BA
                ldx     #$0A
                stx     PORTE
                lda     ram_BA
                jsr     sub_400D
                bclr    0,ram_BA
                rts     

loc_1C36:
                lda     #$80
                jmp     loc_1B69

loc_1C3B:
                sta     ram_7A

loc_1C3D:
                lda     #$54
                jsr     sub_4284
                bset    3,ram_43
                lda     #$48
                jmp     loc_1BBF

; 4 caller(s)
sub_1C49:
                ldx     #$10
                clr     ram_88
                clr     ram_89

loc_1C4F:
                clc     
                rol     ram_8B
                rol     ram_8A
                rol     ram_89
                rol     ram_88
                lda     ram_89
                sub     ram_8C
                bcc     loc_1C6A
                lda     ram_88
                sub     #$01
                bcs     loc_1C6E
                sta     ram_88
                lda     ram_89
                sub     ram_8C

loc_1C6A:
                sta     ram_89
                bset    0,ram_8B

loc_1C6E:
                decx    
                bne     loc_1C4F
                rts     

; 1 caller(s)
sub_1C72:
                brclr   7,ram_4B,loc_1CDC
                bclr    7,ram_4B
                inc     ram_60
                jsr     sub_25F0
                jsr     sub_2642
                jsr     sub_2773
                jsr     sub_277E
                brset   0,ram_60,loc_1CDC
                jsr     sub_2421
                jsr     sub_24B8
                jsr     sub_1215
                jsr     sub_1CDD
                jsr     sub_25E0
                brset   1,ram_60,loc_1CDC
                jsr     sub_4DBA
                jsr     sub_28BA
                jsr     sub_1D04
                jsr     sub_1D17
                jsr     sub_1D2F
                jsr     sub_27A3
                jsr     sub_27B5
                brset   2,ram_60,loc_1CDC
                jsr     sub_1E90
                jsr     sub_28C9
                brset   3,ram_60,loc_1CDC
                jsr     sub_2862
                jsr     sub_28DD
                brset   4,ram_60,loc_1CDC
                jsr     sub_23B0
                brset   5,ram_60,loc_1CDC
                jsr     sub_237B
                jsr     sub_1DC9
                jsr     sub_1E18
                jsr     sub_2706
                jsr     sub_2760
                jsr     sub_2857

loc_1CDC:
                rts     

; 1 caller(s)
sub_1CDD:
                lda     ram_5C
                beq     loc_1D03
                brclr   3,ram_4C,loc_1D03
                dec     ram_5C
                bne     loc_1D03
                bclr    3,ram_4C
                bclr    1,ram_49
                bset    2,ram_49
                lda     #$01
                sta     ram_020D
                clr     ram_67
                lda     #$05
                jsr     sub_3B4D
                jsr     sub_2988
                jsr     sub_41F9
                jmp     sub_296D

loc_1D03:
                rts     

; 1 caller(s)
sub_1D04:
                lda     ram_0229
                beq     loc_1D16
                deca    
                sta     ram_0229
                bne     loc_1D16
                bclr    5,ram_45
                lda     #$10
                sta     ram_022A

loc_1D16:
                rts     

; 1 caller(s)
sub_1D17:
                lda     ram_64
                beq     loc_1D28
                dec     ram_64
                bne     loc_1D28
                brset   6,ram_40,loc_1D26
                lda     #$32
                sta     ram_64

loc_1D26:
                clr     ram_64

loc_1D28:
                rts     
                db      $CC,$29,$93,$CC,$29,$A3

; 1 caller(s)
sub_1D2F:
                brset   3,PORTB,loc_1D39
                lda     ram_6D
                cmp     #$01
                beq     sub_1DA2
                rts     

loc_1D39:
                brset   3,ram_41,loc_1D42
                lda     ram_6D
                cmp     #$01
                bne     loc_1D43

loc_1D42:
                rts     

loc_1D43:
                bset    4,ram_BC
                lda     ram_6D
                and     #$3C
                bne     loc_1D57
                lda     ram_020C
                cmp     #$00
                bne     loc_1D57
                brset   6,ram_47,loc_1D57
                bra     loc_1D6A

loc_1D57:
                brclr   3,ram_45,loc_1D62
                bset    6,ram_47
                clra    
                sta     ram_020C
                bra     loc_1D6A

loc_1D62:
                brclr   0,ram_90,loc_1D6A
                lda     #$03
                jsr     sub_3B4D

loc_1D6A:
                lda     #$01
                sta     ram_6D
                jsr     sub_172B
                jsr     sub_41F9
                bclr    3,ram_41
                bclr    7,ram_40
                bclr    1,ram_49
                bclr    2,ram_49
                bclr    6,ram_40
                bclr    1,ram_47
                bclr    0,ram_47
                bclr    1,ram_45
                bclr    6,ram_46
                bclr    2,ram_45
                bclr    3,ram_45
                bclr    4,ram_45
                clra    
                sta     ram_90
                sta     ram_91
                sta     ram_92
                sta     ram_63
                sta     ram_020C
                jsr     sub_296D
                jsr     sub_298C
                jsr     sub_4D65
                rts     

; 2 caller(s)
sub_1DA2:
                bset    0,ram_43
                bset    1,ram_43
                bset    0,ram_49
                bclr    3,ram_41
                bclr    6,ram_44
                lda     #$02
                sta     ram_6D
                jsr     sub_298C
                jsr     sub_4082
                jsr     sub_4110
                jsr     sub_4100
                jsr     sub_2271
                jsr     sub_11C5
                clra    
                sta     ram_9D
                sta     ram_010A
                rts     

; 1 caller(s)
sub_1DC9:
                brset   3,ram_41,loc_1E17
                lda     ram_70
                beq     loc_1E17
                lda     ram_6C
                cmp     #$0C
                beq     loc_1DDA
                cmp     #$0A
                bne     loc_1E13

loc_1DDA:
                dec     ram_70
                bne     loc_1E17
                brset   1,ram_43,loc_1DFE
                brset   5,ram_6D,loc_1DE7
                brclr   3,ram_6D,loc_1E17

loc_1DE7:
                brset   0,ram_6A,loc_1E05
                lda     #$0E
                sta     ram_6B
                clr     ram_7D
                clr     ram_7E
                clr     ram_7F
                bclr    0,ram_42
                bclr    3,ram_42
                jsr     sub_4171
                jmp     loc_18D0

loc_1DFE:
                brset   0,ram_6A,loc_1E05
                lda     #$06
                bra     loc_1E07

loc_1E05:
                lda     #$02

loc_1E07:
                jsr     sub_3B4D
                jsr     sub_2988
                jsr     sub_41F9
                jmp     sub_296D

loc_1E13:
                lda     #$7D
                sta     ram_70

loc_1E17:
                rts     

; 1 caller(s)
sub_1E18:
                lda     ram_67
                beq     loc_1E55
                brset   2,ram_45,loc_1E39
                brclr   1,ram_49,loc_1E55
                jsr     sub_2271
                dec     ram_67
                bne     loc_1E55
                bset    2,ram_49
                lda     #$06
                jsr     sub_3B4D
                jsr     sub_2988
                jsr     sub_41F9
                jmp     sub_296D

loc_1E39:
                lda     ram_51
                bne     loc_1E55
                dec     ram_67
                bne     loc_1E55
                clra    
                sta     ram_020C
                bclr    2,ram_45
                bclr    4,ram_45
                lda     #$06
                jsr     sub_3B4D
                lda     ram_01C6
                clrx    
                jsr     sub_29CD

loc_1E55:
                rts     

loc_1E56:
                lda     ram_0200
                and     #$0F
                cmp     ram_01E1
                bne     loc_1E7C
                lda     ram_0202
                cmp     ram_01E2
                bne     loc_1E7C
                clr     ram_67
                bclr    2,ram_45
                jsr     sub_3B1A
                jsr     sub_1E7D
                jsr     sub_3FCF
                lda     ram_01C6
                clrx    
                jmp     sub_29CD

loc_1E7C:
                rts     

; 1 caller(s)
sub_1E7D:
                bclr    4,ram_45
                ldx     #$17
                stx     PORTE
                clrx    

loc_1E84:
                lda     ram_0200,x
                jsr     sub_400D
                incx    
                cpx     #$0B
                bne     loc_1E84
                rts     

; 1 caller(s)
sub_1E90:
                lda     ram_6C
                beq     sub_1EDF
                lda     ram_61
                beq     loc_1EA6
                lda     ram_6C
                deca    
                ldx     #$03
                mul     
                tax     
                dec     ram_61
                bne     loc_1EE0
                jmp     tbl_1EA9,x

loc_1EA6:
                jmp     loc_1F19

;--- dispatch table, 18 entries ---------------------------------------
tbl_1EA9:
                jmp     sub_1F4F
                jmp     sub_1F92
                jmp     sub_1F4F
                jmp     sub_1F92
                jmp     sub_1FA1
                jmp     sub_1FC1
                jmp     sub_1FCA
                jmp     sub_20A0
                jmp     sub_21D5
                jmp     sub_1EDF
                jmp     sub_2228
                jmp     sub_1EDF
                jmp     sub_2271
                jmp     sub_1EDF
                jmp     sub_1EDF
                jmp     sub_2332
                jmp     sub_234B
                jmp     sub_235F

sub_1EDF:
                rts     

loc_1EE0:
                jmp     tbl_1EE3,x

;--- dispatch table, 18 entries ---------------------------------------
tbl_1EE3:
                jmp     sub_1F46
                jmp     sub_1F67
                jmp     sub_1EDF
                jmp     sub_1F67
                jmp     sub_1EDF
                jmp     sub_1EDF
                jmp     sub_1FCC
                jmp     sub_203E
                jmp     sub_20C2
                jmp     sub_1EDF
                jmp     sub_230B
                jmp     sub_1EDF
                jmp     sub_22E6
                jmp     sub_1EDF
                jmp     sub_1EDF
                jmp     sub_2332
                jmp     sub_233E
                jmp     sub_1EDF

loc_1F19:
                lda     ram_6C
                cmp     #$07
                beq     loc_1F36
                cmp     #$0A
                beq     loc_1F39
                cmp     #$0B
                beq     loc_1F3F
                cmp     #$0C
                beq     loc_1F3C
                cmp     #$0D
                beq     loc_1F42
                cmp     #$10
                bne     sub_1EDF
                jmp     sub_2332

loc_1F36:
                jmp     sub_1FCC

loc_1F39:
                jmp     loc_22D1

loc_1F3C:
                jmp     loc_22BC

loc_1F3F:
                jmp     sub_230B

loc_1F42:
                jmp     sub_22E6
                db      $81

sub_1F46:
                lda     ram_61
                cmp     #$0A
                bne     loc_1F4E
                bset    5,ram_4B

loc_1F4E:
                rts     

sub_1F4F:
                lda     #$96
                sta     ram_61
                jsr     sub_4149
                bset    6,ram_4B
                lda     #$A0
                sta     ram_0228
                lda     #$47
                clr     ram_88
                jsr     sub_427C
                inc     ram_6C
                rts     

sub_1F67:
                lda     #$40
                jsr     sub_428E
                lda     #$7D
                jsr     sub_4B85
                brclr   7,PORTB,loc_1F91
                lda     #$E8
                clr     ram_88
                clr     ram_89
                jsr     sub_426E
                lda     #$20
                sta     ram_73
                lda     #$14
                sta     ram_61
                lda     #$FA
                sta     ram_74
                lda     #$7D
                sta     ram_71
                lda     #$06
                sta     ram_6C

loc_1F91:
                rts     

sub_1F92:
                jsr     sub_40D5
                lda     #$50
                sta     ram_61
                lda     #$02
                jsr     sub_4284
                inc     ram_6C
                rts     

sub_1FA1:
                brset   2,ram_48,loc_1FA7
                brclr   1,ram_BC,sub_1FAD

loc_1FA7:
                jsr     sub_43F3
                jmp     sub_2956

; 1 caller(s)
sub_1FAD:
                clr     ram_6C
                jsr     sub_4121
                bset    6,ram_40
                lda     #$41
                sta     ram_90
                bclr    7,ram_40
                bclr    1,ram_49
                bclr    2,ram_49
                jmp     sub_2956

sub_1FC1:
                inc     ram_6C
                lda     #$20
                sta     ram_61
                jmp     sub_4138

sub_1FCA:
                bclr    6,ram_41

sub_1FCC:
                brset   6,ram_49,loc_1FEF
                jsr     sub_424B
                lda     #$17
                jsr     sub_4284
                bclr    5,ram_42
                bset    4,ram_42
                lda     #$40
                sta     ram_62
                inc     ram_6C
                lda     #$41
                sta     ram_61
                lda     #$31
                jsr     sub_4284
                lda     #$25
                jmp     sub_4284

loc_1FEF:
                brclr   0,ram_6A,loc_1FF9
                bset    4,ram_B7
                jsr     sub_3F3E
                bra     loc_1FFE

loc_1FF9:
                bclr    4,ram_B7
                jsr     sub_3F82

loc_1FFE:
                lda     #$0A
                brclr   7,ram_BB,loc_2011
                brset   6,ram_42,loc_203D
                brset   5,ram_42,loc_203D
                brclr   0,ram_90,loc_203D
                jsr     sub_2228
                lda     #$0B

loc_2011:
                sta     ram_6C
                lda     #$17
                jsr     sub_4284
                lda     #$31
                jsr     sub_4284
                bclr    5,ram_42
                bset    4,ram_42
                lda     #$40
                sta     ram_62
                jsr     sub_424B
                lda     #$25
                jsr     sub_4284
                bset    5,ram_45
                lda     #$3C
                sta     ram_0229
                brclr   3,ram_41,loc_203D
                brclr   6,ram_44,loc_203D
                jsr     sub_4D20

loc_203D:
                rts     

sub_203E:
                brclr   4,ram_42,loc_2042
                rts     

loc_2042:
                brset   1,ram_4A,loc_2071
                brset   5,ram_4A,loc_2062
                bset    5,ram_4A
                lda     #$41
                sta     ram_61
                jsr     sub_49F0
                lda     ram_88
                ora     #$02
                sta     ram_88
                lda     ram_89
                and     #$FB
                sta     ram_89
                lda     #$38
                jmp     sub_426E

loc_2062:
                lda     #$38
                jsr     sub_428E
                brclr   7,PORTB,loc_2070
                bset    1,ram_4A
                bclr    5,ram_4A
                bra     loc_2071

loc_2070:
                rts     

loc_2071:
                brset   0,ram_4A,sub_20A0
                brset   4,ram_4A,loc_2091
                bset    4,ram_4A
                lda     #$41
                sta     ram_61
                jsr     sub_49F0
                lda     ram_88
                ora     #$01
                sta     ram_88
                lda     ram_89
                and     #$FB
                sta     ram_89
                lda     #$38
                jmp     sub_426E

loc_2091:
                lda     #$38
                jsr     sub_428E
                brclr   7,PORTB,loc_209F
                bset    0,ram_4A
                bclr    4,ram_4A
                bra     sub_20A0

loc_209F:
                rts     

sub_20A0:
                brset   1,ram_4A,loc_20A9
                bset    1,ram_4A
                bset    5,ram_4A
                bra     loc_2071

loc_20A9:
                bset    0,ram_4A
                bclr    4,ram_4A
                jsr     sub_49F0
                lda     ram_89
                and     #$FB
                sta     ram_89
                lda     #$38
                jsr     sub_426E
                inc     ram_6C
                lda     #$FF
                sta     ram_61
                rts     

sub_20C2:
                brset   2,ram_4A,loc_20C8
                jmp     loc_215C

loc_20C8:
                brclr   3,ram_4A,loc_20CE
                jmp     sub_21FC

loc_20CE:
                bset    7,ram_4A
                lda     ram_61
                cmp     #$81
                bne     loc_20F4
                jsr     sub_2144
                jsr     sub_1156
                lda     #$0C
                jsr     sub_4284
                lda     #$E0
                clr     ram_88
                clr     ram_89
                jsr     sub_426E
                lda     #$31
                jsr     sub_4284
                lda     #$22
                jsr     sub_4284

loc_20F4:
                lda     ram_61
                cmp     #$63
                bne     loc_20FF
                lda     #$20
                jsr     sub_4284

loc_20FF:
                lda     ram_61
                cmp     #$63
                bne     loc_210A
                jsr     sub_2154
                bset    7,ram_48

loc_210A:
                lda     ram_61
                cmp     #$5A
                bne     loc_212A
                jsr     sub_1142
                lda     #$31
                jsr     sub_4284
                lda     #$17
                jsr     sub_4284
                lda     #$25
                jsr     sub_4284
                jsr     sub_424B
                lda     #$08
                jsr     sub_4284

loc_212A:
                lda     ram_61
                cmp     #$3C
                bne     loc_2143
                lda     #$11
                jsr     sub_4284
                jsr     sub_49F0
                lda     ram_88
                ora     #$01
                sta     ram_88
                lda     #$38
                jsr     sub_426E

loc_2143:
                rts     

; 1 caller(s)
sub_2144:
                jsr     sub_49F0
                lda     ram_89
                and     #$FB
                ora     #$A0
                sta     ram_89
                lda     #$38
                jmp     sub_426E

; 1 caller(s)
sub_2154:
                jsr     sub_49F0
                lda     #$38
                jmp     sub_426E

loc_215C:
                lda     #$FF
                sta     ram_61
                brclr   6,ram_4A,loc_21B9
                brclr   5,ram_49,loc_2193
                brset   4,ram_48,loc_2194
                brset   1,ram_46,loc_2193
                brclr   4,ram_49,loc_2190
                lda     ram_0106
                inca    
                cmp     #$10
                sta     ram_0106
                bcs     loc_2193
                jsr     sub_471C
                jsr     sub_45B9
                jsr     sub_45C5
                clra    
                sta     ram_0106
                sta     ram_0107
                sta     ram_0100
                sta     ram_0101

loc_2190:
                jmp     sub_44F5

loc_2193:
                rts     

loc_2194:
                brset   7,ram_49,loc_21A0
                bclr    3,ram_49
                bset    7,ram_49
                bset    6,ram_48
                jmp     loc_4749

loc_21A0:
                jsr     sub_49A8
                brclr   4,ram_40,loc_2193
                bclr    5,ram_48
                lda     ram_AE
                beq     loc_21AE
                bset    5,ram_48

loc_21AE:
                lda     ram_AF
                sta     ram_01CF
                jsr     sub_45EF
                jmp     sub_21D8

loc_21B9:
                brclr   0,ram_41,loc_21D4
                lda     #$25
                jsr     sub_4284
                bset    6,ram_48
                bset    6,ram_4A
                bset    4,ram_49
                clra    
                sta     ram_0106
                sta     ram_0100
                sta     ram_0101
                jmp     loc_46A7

loc_21D4:
                rts     

sub_21D5:
                brset   2,ram_4A,sub_21FC

; 1 caller(s)
sub_21D8:
                brset   0,ram_6A,loc_21E2
                bclr    4,ram_B7
                jsr     sub_3F82
                bra     loc_21E7

loc_21E2:
                bset    4,ram_B7
                jsr     sub_3F3E

loc_21E7:
                bclr    6,ram_4A
                bset    2,ram_4A
                bclr    7,ram_49
                bclr    3,ram_49
                bclr    7,ram_40
                jsr     sub_4082
                jsr     sub_3AD5
                lda     #$82
                sta     ram_61
                rts     

; 1 caller(s)
sub_21FC:
                bclr    7,ram_4A
                bset    3,ram_4A
                lda     #$41
                sta     ram_61
                lda     #$11
                jsr     sub_4284
                inc     ram_6C

loc_220B:
                jsr     sub_49F0
                lda     #$38
                jsr     sub_426E
                bset    6,ram_49
                jsr     sub_4138
                jsr     sub_4EC0
                lda     #$0A
                sta     ram_6C
                bset    1,ram_90
                lda     #$5D
                sta     ram_75
                jmp     loc_4D1A

; 2 caller(s)
sub_2228:
                lda     #$9F
                ldx     #$10
                stx     ram_88
                clrx    
                stx     ram_89
                jsr     sub_426E
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     sub_400D
                ldx     #$10
                stx     PORTE
                clra    
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                bset    1,ram_B7
                ldx     #$07
                stx     PORTE
                lda     ram_B7
                jsr     sub_400D
                ldx     #$03
                stx     PORTE
                lda     ram_B6
                jsr     sub_400D
                bset    0,ram_BA
                ldx     #$0A
                stx     PORTE
                lda     ram_BA
                jsr     sub_400D
                bclr    0,ram_BA
                rts     

; 4 caller(s)
sub_2271:
                lda     #$9B
                ldx     #$10
                stx     ram_88
                clrx    
                stx     ram_89
                jsr     sub_426E
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     sub_400D
                bclr    3,PORTC
                ldx     #$10
                stx     PORTE
                clra    
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                bclr    1,ram_B7
                ldx     #$07
                stx     PORTE
                lda     ram_B7
                jsr     sub_400D
                ldx     #$03
                stx     PORTE
                lda     ram_B6
                jsr     sub_400D
                bset    0,ram_BA
                ldx     #$0A
                stx     PORTE
                lda     ram_BA
                jsr     sub_400D
                bclr    0,ram_BA
                rts     

loc_22BC:
                brset   7,ram_BB,loc_22D0
                brset   6,ram_42,loc_22D0
                brset   5,ram_42,loc_22D0
                lda     #$0D
                sta     ram_6C
                lda     #$96
                sta     ram_61
                jsr     sub_2271

loc_22D0:
                rts     

loc_22D1:
                brclr   7,ram_BB,loc_22E5
                brset   6,ram_42,loc_22E5
                brset   5,ram_42,loc_22E5
                lda     #$0B
                sta     ram_6C
                lda     #$96
                sta     ram_61
                jsr     sub_2228

loc_22E5:
                rts     

sub_22E6:
                lda     #$A0
                jsr     sub_428E
                brclr   7,PORTB,loc_230A
                brclr   0,ram_6A,loc_22F8
                bset    4,ram_B7
                jsr     sub_3F3E
                bra     loc_22FD

loc_22F8:
                bclr    4,ram_B7
                jsr     sub_3F82

loc_22FD:
                bset    5,ram_45
                lda     #$3C
                sta     ram_0229
                lda     #$0A
                sta     ram_6C
                clr     ram_61

loc_230A:
                rts     

sub_230B:
                lda     #$A0
                jsr     sub_428E
                brclr   7,PORTB,loc_2331
                bset    3,PORTC
                brclr   0,ram_6A,loc_231F
                bset    4,ram_B7
                jsr     sub_3F3E
                bra     loc_2324

loc_231F:
                bclr    4,ram_B7
                jsr     sub_3F82

loc_2324:
                bset    5,ram_45
                lda     #$3C
                sta     ram_0229
                lda     #$0C
                sta     ram_6C
                clr     ram_61

loc_2331:
                rts     

sub_2332:
                bclr    3,PORTC
                brclr   3,ram_40,loc_233D
                lda     #$7D
                sta     ram_61
                inc     ram_6C

loc_233D:
                rts     

sub_233E:
                lda     #$EA
                clr     ram_88
                clr     ram_89
                jsr     sub_426E
                brclr   7,PORTB,sub_234B
                rts     

sub_234B:
                lda     ram_61
                eor     #$FF
                sec     
                sbc     #$82
                lsra    
                sta     ram_61
                bne     loc_2359
                inc     ram_61

loc_2359:
                jsr     sub_412A
                inc     ram_6C
                rts     

sub_235F:
                clr     ram_6C
                jsr     sub_4121
                jsr     sub_2271
                bclr    6,ram_45
                bclr    1,ram_BC
                bclr    2,ram_41
                lda     #$02
                jsr     sub_4A4D
                bclr    7,ram_43
                bclr    6,ram_43
                clr     ram_69
                jmp     sub_11C5

; 1 caller(s)
sub_237B:
                lda     ram_72
                beq     loc_2391
                dec     ram_72
                bne     loc_2391
                lda     ram_6C
                beq     loc_2391
                cmp     #$08
                bcc     loc_2391
                jsr     sub_43F3
                jmp     sub_2956

loc_2391:
                rts     
                db      $0F,$40,$1A,$0D,$50,$17,$01,$B1
                db      $14,$B6,$6C,$A1,$0A,$25,$0E,$18
                db      $B7,$CD,$3F,$3E,$AE,$0A,$BF,$04
                db      $A6,$01,$CD,$40,$0D,$81

; 1 caller(s)
sub_23B0:
                lda     ram_6C
                cmp     #$0A
                beq     loc_23BA
                cmp     #$0C
                bne     loc_23BD

loc_23BA:
                brset   4,ram_42,loc_23BD

loc_23BD:
                brset   3,ram_41,loc_23F5
                lda     ram_6C
                cmp     #$06
                bcs     loc_23F5
                cmp     #$10
                bcc     loc_23F5
                brset   4,ram_42,loc_23EE
                brset   0,ram_41,loc_23EE
                lda     ram_71
                beq     loc_23F5
                dec     ram_71
                bne     loc_23F5
                jsr     sub_4121
                jsr     sub_43F3
                lda     ram_020D
                cmp     #$01
                bne     loc_23E8
                brclr   7,ram_40,loc_23EB

loc_23E8:
                jmp     sub_2956

loc_23EB:
                jmp     sub_1FAD

loc_23EE:
                lda     #$7D
                sta     ram_71
                jmp     loc_23F5

loc_23F5:
                brset   3,ram_41,loc_2420
                lda     ram_6C
                cmp     #$0A
                bcs     loc_2420
                cmp     #$10
                bcc     loc_2420
                brset   4,ram_42,loc_2420
                lda     ram_74
                beq     loc_2420
                dec     ram_74
                bne     loc_2420
                jsr     sub_43F3
                lda     ram_020D
                cmp     #$01
                bne     loc_241A
                brclr   7,ram_40,loc_241D

loc_241A:
                jmp     sub_2956

loc_241D:
                jmp     sub_1FAD

loc_2420:
                rts     

; 1 caller(s)
sub_2421:
                lda     ram_6C
                cmp     #$06
                bcs     loc_2484
                lda     #$50
                jsr     sub_428E
                brset   7,PORTB,loc_248C
                lda     ram_73
                beq     loc_2484
                dec     ram_73
                bne     loc_2484
                jsr     sub_2495
                brset   4,ram_40,loc_2484
                lda     ram_6C
                cmp     #$08
                beq     loc_2447
                cmp     #$09
                bne     loc_2460

loc_2447:
                brclr   6,ram_4A,loc_245D
                brset   7,ram_49,loc_2460
                lda     ram_010A
                cmp     #$01
                bcc     loc_245D
                inca    
                sta     ram_010A
                jsr     sub_4626
                bra     loc_2460

loc_245D:
                jsr     sub_40E4

loc_2460:
                lda     ram_6C
                cmp     #$11
                beq     loc_2485
                bcc     loc_2484
                lda     #$BB
                sta     ram_8F
                lda     ram_6C
                cmp     #$06
                beq     loc_2476
                cmp     #$07
                bne     loc_247A

loc_2476:
                lda     ram_72
                sta     ram_8F

loc_247A:
                brset   6,ram_40,loc_2484
                jsr     sub_41D3
                lda     ram_8F
                sta     ram_72

loc_2484:
                rts     

loc_2485:
                lda     #$01
                sta     ram_61
                inc     ram_6C
                rts     

loc_248C:
                lda     ram_73
                cmp     #$20
                beq     loc_2484
                inc     ram_73
                rts     

; 1 caller(s)
sub_2495:
                bclr    4,ram_40
                lda     #$12
                sta     ram_77
                inc     ram_9D
                lda     ram_9D
                cmp     #$0A
                bcc     loc_24A4
                rts     

loc_24A4:
                jsr     sub_43F3
                brset   7,ram_40,loc_24AE
                jsr     sub_1FAD
                rts     

loc_24AE:
                bset    4,ram_40
                clr     ram_6C
                jsr     sub_4121
                jmp     sub_2956

; 1 caller(s)
sub_24B8:
                lda     ram_62
                beq     loc_24E8
                brclr   4,ram_42,loc_24E8
                dec     ram_62
                bne     loc_24D5
                brset   5,ram_42,loc_24FA
                brset   6,ram_42,loc_2530
                bclr    4,ram_42
                lda     #$11
                jsr     sub_4284
                lda     #$31
                jmp     sub_4284

loc_24D5:
                brset   5,ram_42,loc_24EC
                brset   6,ram_42,loc_24E9
                brclr   2,ram_41,loc_24E8
                lda     #$13
                jsr     sub_4284
                lda     #$31
                jmp     sub_4284

loc_24E8:
                rts     

loc_24E9:
                jmp     loc_2561

loc_24EC:
                lda     #$40
                jsr     sub_428E
                lda     #$7D
                jsr     sub_4B85
                brset   7,PORTB,loc_24FA
                rts     

loc_24FA:
                jsr     sub_40D5
                brset   3,ram_43,loc_250F
                brclr   0,ram_6A,loc_250A
                bset    4,ram_B7
                jsr     sub_3F3E
                bra     loc_250F

loc_250A:
                bclr    4,ram_B7
                jsr     sub_3F82

loc_250F:
                jsr     sub_424B
                bclr    2,ram_41
                bclr    5,ram_42
                lda     ram_7A
                beq     loc_2528
                dec     ram_7A
                beq     loc_2521
                jmp     loc_1C3D

loc_2521:
                lda     #$04
                sta     ram_62
                brset   3,ram_6D,loc_252C

loc_2528:
                lda     #$40
                sta     ram_62

loc_252C:
                rts     

loc_252D:
                jmp     loc_25BA

loc_2530:
                lda     ram_7B
                bne     loc_252D
                lda     #$17
                jsr     sub_4284
                lda     #$31
                jsr     sub_4284
                lda     #$25
                jsr     sub_4284
                jsr     sub_424B
                clr     ram_68
                lda     #$40
                sta     ram_62
                bclr    6,ram_42
                bclr    2,ram_41
                bset    5,ram_45
                lda     #$3C
                sta     ram_0229
                brset   0,ram_6D,loc_255D
                brclr   1,ram_6D,loc_2560

loc_255D:
                jmp     sub_41F9

loc_2560:
                rts     

loc_2561:
                ldx     ram_7B
                beq     loc_2586
                lda     #$C5
                jsr     sub_428E
                lda     #$7D
                jsr     sub_4B85
                brset   7,ram_42,loc_2579
                brclr   7,PORTB,loc_2586
                bset    7,ram_42
                bra     loc_257E

loc_2579:
                brset   7,PORTB,loc_2586
                bclr    7,ram_42

loc_257E:
                dec     ram_7B
                beq     loc_2587
                lda     #$20
                sta     ram_62

loc_2586:
                rts     

loc_2587:
                lda     #$20
                jsr     sub_4284
                lda     #$3E
                clrx    
                stx     ram_88
                stx     ram_89
                jsr     sub_426E
                lda     #$3C
                clrx    
                stx     ram_88
                ldx     #$80
                stx     ram_89
                jsr     sub_426E
                lda     #$17
                jsr     sub_4284
                lda     #$30
                jsr     sub_4284
                lda     #$22
                brclr   3,ram_42,loc_25B2
                inca    

loc_25B2:
                jsr     sub_4284
                lda     #$11
                sta     ram_62
                rts     

loc_25BA:
                bclr    4,ram_42
                bclr    6,ram_42
                lda     #$03
                sta     ram_6B
                clr     ram_6C
                lda     #$3C
                clrx    
                stx     ram_88
                ldx     #$80
                stx     ram_89
                jsr     sub_426E
                lda     #$3E
                clrx    
                stx     ram_88
                stx     ram_89
                jsr     sub_426E
                jsr     sub_4121
                jmp     sub_11C5

; 1 caller(s)
sub_25E0:
                brclr   3,ram_49,loc_25EF
                jsr     sub_46B1
                brset   5,ram_49,loc_25EC
                jmp     loc_46F6

loc_25EC:
                jmp     loc_4702

loc_25EF:
                rts     

; 1 caller(s)
sub_25F0:
                lda     ram_63
                beq     loc_25FE
                dec     ram_63
                bne     loc_25FE
                brset   4,ram_6D,loc_25FB

loc_25FB:
                jmp     loc_25FF

loc_25FE:
                rts     

loc_25FF:
                bclr    7,ram_BC
                bclr    6,ram_BC
                bclr    5,ram_BC
                lda     #$50
                sta     ram_63
                brclr   0,ram_41,loc_2628
                lda     ram_6C
                cmp     #$0A
                beq     loc_2616
                cmp     #$0C
                bne     loc_2628

loc_2616:
                brset   6,ram_42,loc_2628
                clr     ram_6B
                lda     #$28
                brset   1,ram_43,loc_2625
                jsr     sub_4171
                lda     #$0A

loc_2625:
                jmp     loc_1B69

loc_2628:
                rts     

loc_2629:
                clr     ram_63
                lda     #$04
                sta     ram_6D
                lda     #$A0
                ldx     #$40
                stx     ram_88
                jsr     sub_427C
                brclr   1,ram_43,loc_263E
                jmp     sub_41C7

loc_263E:
                jsr     sub_4171
                rts     

; 1 caller(s)
sub_2642:
                brset   3,ram_41,loc_2698
                lda     #$A0
                jsr     sub_428E
                lda     ram_6C
                cmp     #$0A
                beq     loc_2655
                cmp     #$0C
                beq     loc_2655
                rts     

loc_2655:
                brset   5,ram_43,loc_2699
                brset   6,ram_43,loc_26CB
                brclr   7,ram_43,loc_2661
                jmp     loc_26EA

loc_2661:
                brset   7,PORTB,loc_2671
                lda     ram_022A
                beq     loc_2678
                deca    
                beq     loc_2678
                sta     ram_022A
                bra     loc_2698

loc_2671:
                lda     #$10
                sta     ram_022A
                bra     loc_2698

loc_2678:
                brset   5,ram_45,loc_2698
                brset   4,ram_42,loc_2698
                lda     #$13
                jsr     sub_4284
                lda     #$31
                jsr     sub_4284
                jsr     sub_26F9
                lda     #$26
                jsr     sub_4284
                bset    5,ram_43
                bclr    2,ram_41
                lda     #$64
                sta     ram_69

loc_2698:
                rts     

loc_2699:
                brclr   7,PORTB,loc_26B4
                bclr    5,ram_43
                clr     ram_69
                lda     #$11
                jsr     sub_4284
                lda     #$31
                jsr     sub_4284
                jsr     sub_1142
                lda     #$25
                jsr     sub_4284
                bra     loc_2671

loc_26B4:
                dec     ram_69
                bne     loc_2698
                jsr     sub_26F9
                lda     #$22
                jsr     sub_4284
                bset    6,ram_43
                bclr    5,ram_43
                bclr    2,ram_41
                lda     #$C8
                sta     ram_69
                rts     

loc_26CB:
                dec     ram_69
                bne     loc_2698
                lda     #$17
                jsr     sub_4284
                lda     #$31
                jsr     sub_4284
                jsr     sub_1142
                lda     #$25
                jsr     sub_4284
                bclr    6,ram_43
                lda     #$C8
                sta     ram_69
                bset    7,ram_43
                rts     

loc_26EA:
                brset   7,PORTB,loc_26F1
                dec     ram_69
                bne     loc_2698

loc_26F1:
                clr     ram_69
                bclr    7,ram_43
                jmp     loc_2671
                db      $81

; 2 caller(s)
sub_26F9:
                lda     #$37
                ldx     #$40
                stx     ram_88
                ldx     #$AA
                stx     ram_89
                jmp     sub_426E

; 1 caller(s)
sub_2706:
                brset   0,ram_90,loc_2740
                brset   2,ram_49,loc_2741
                brset   6,ram_40,loc_2741
                brclr   1,ram_90,loc_2740
                lda     ram_75
                beq     loc_2740
                dec     ram_75
                beq     loc_2749
                brclr   2,ram_44,loc_2740
                bclr    7,ram_90
                bclr    6,ram_90
                bclr    4,ram_90

loc_2723:
                bclr    1,ram_90
                bset    0,ram_90
                brclr   2,ram_45,loc_272D
                jsr     sub_274F

loc_272D:
                jsr     sub_4D65
                lda     ram_020C
                cmp     #$06
                bne     loc_2740
                lda     #$00
                sta     ram_020C
                bset    7,ram_47
                bset    6,ram_47

loc_2740:
                rts     

loc_2741:
                bclr    7,ram_90
                bset    6,ram_90
                bclr    4,ram_90
                bra     loc_2723

loc_2749:
                bset    7,ram_90
                bclr    6,ram_90
                bra     loc_2723

; 1 caller(s)
sub_274F:
                bclr    2,ram_45
                bclr    3,ram_45
                bclr    1,ram_43
                bclr    0,ram_43
                bclr    1,ram_49
                lda     #$02
                sta     ram_6D
                jmp     sub_2929

; 1 caller(s)
sub_2760:
                lda     ram_76
                beq     loc_276E
                lda     ram_6D
                cmp     #$14
                beq     loc_276E
                dec     ram_76
                bne     loc_2772

loc_276E:
                bclr    5,ram_41
                clr     ram_76

loc_2772:
                rts     

; 1 caller(s)
sub_2773:
                lda     ram_66
                beq     loc_277B
                dec     ram_66
                bne     loc_277D

loc_277B:
                bclr    4,ram_43

loc_277D:
                rts     

; 1 caller(s)
sub_277E:
                brclr   6,ram_4B,loc_278E
                lda     ram_0228
                deca    
                sta     ram_0228
                beq     loc_2798
                cmp     #$9F
                beq     loc_278F

loc_278E:
                rts     

loc_278F:
                lda     #$E8
                clr     ram_88
                clr     ram_89
                jmp     sub_426E

loc_2798:
                bclr    6,ram_4B
                lda     #$E0
                clr     ram_88
                clr     ram_89
                jmp     sub_426E

; 1 caller(s)
sub_27A3:
                lda     ram_68
                beq     loc_27B4
                dec     ram_68
                bne     loc_27B4
                lda     #$E0
                clr     ram_88
                clr     ram_89
                jsr     sub_426E

loc_27B4:
                rts     

; 1 caller(s)
sub_27B5:
                brset   5,ram_49,loc_27E6
                lda     ram_010F
                deca    
                sta     ram_010F
                bne     loc_27E6
                lda     ram_0100
                sta     ram_8B
                lda     ram_0101
                sta     ram_8A
                lda     ram_0107
                sta     ram_8C
                jsr     sub_1C49
                lda     ram_8B
                lda     #$FF
                sta     ram_0230
                clra    
                sta     ram_0107
                sta     ram_0100
                sta     ram_0101
                bset    5,ram_49

loc_27E6:
                rts     
                db      $A6,$EE,$3F,$88,$3F,$89,$CD,$42
                db      $6E,$A6,$20,$CD,$42,$84,$AE,$64
                db      $CD,$40,$CA,$CD,$41,$49,$A6,$13
                db      $CD,$42,$84,$A6,$31,$CD,$42,$84
                db      $CD,$28,$1A,$B6,$8F,$AB,$30,$CD
                db      $42,$84,$CD,$42,$4B,$A6,$25,$CD
                db      $42,$84,$81,$19,$40,$A6,$20,$B7
                db      $88,$B7,$8A,$4F,$B7,$89,$B7,$8B
                db      $C6,$01,$E9,$AB,$30,$CD,$42,$84
                db      $0F,$01,$10,$B6,$8B,$26,$0A,$3A
                db      $8B,$B6,$8A,$27,$18,$3A,$8A,$20
                db      $02,$3A,$8B,$B6,$89,$26,$0A,$3A
                db      $89,$B6,$88,$27,$0A,$3A,$88,$20
                db      $DF,$3A,$89,$20,$DB,$18,$40,$81

; 1 caller(s)
sub_2857:
                lda     ram_77
                beq     loc_2861
                dec     ram_77
                bne     loc_2861
                clr     ram_9D

loc_2861:
                rts     

; 1 caller(s)
sub_2862:
                brclr   5,ram_4B,loc_28B9
                brset   4,ram_4B,loc_28B9
                brset   3,ram_4B,loc_287B
                lda     #$38
                ldx     #$08
                stx     ram_88
                clrx    
                stx     ram_89
                jsr     sub_426E
                bset    3,ram_4B
                bra     loc_28B9

loc_287B:
                brset   2,ram_4B,loc_288E
                lda     #$38
                ldx     #$80
                stx     ram_88
                clrx    
                stx     ram_89
                jsr     sub_426E
                bset    2,ram_4B
                bra     loc_28B9

loc_288E:
                brset   1,ram_4B,loc_28A1
                lda     #$38
                ldx     #$20
                stx     ram_88
                clrx    
                stx     ram_89
                jsr     sub_426E
                bset    1,ram_4B
                bra     loc_28B9

loc_28A1:
                brset   0,ram_4B,loc_28B4
                lda     #$38
                clrx    
                stx     ram_88
                ldx     #$10
                stx     ram_89
                jsr     sub_426E
                bset    0,ram_4B
                bra     loc_28B9

loc_28B4:
                jsr     sub_4149
                bset    4,ram_4B

loc_28B9:
                rts     

; 1 caller(s)
sub_28BA:
                brclr   1,ram_46,loc_28C8
                lda     ram_010E
                deca    
                sta     ram_010E
                bne     loc_28C8
                bclr    1,ram_46

loc_28C8:
                rts     

; 1 caller(s)
sub_28C9:
                brclr   0,ram_44,loc_28DC
                lda     ram_022D
                beq     loc_28DC
                deca    
                sta     ram_022D
                bne     loc_28DC
                bclr    0,ram_44
                jmp     loc_4E27

loc_28DC:
                rts     

; 1 caller(s)
sub_28DD:
                brclr   3,ram_44,loc_28E3
                jsr     sub_4D24

loc_28E3:
                rts     

; 3 caller(s)
sub_28E4:
                lda     ram_6D
                cmp     #$14
                beq     loc_2914
                brset   1,ram_43,sub_2929
                brset   0,ram_43,loc_291F

; 1 caller(s)
sub_28F0:
                brclr   0,ram_6D,loc_28F6
                jsr     sub_1DA2

loc_28F6:
                brclr   2,ram_43,loc_2901
                lda     ram_79
                cmp     ram_51
                bne     loc_2901
                bclr    2,ram_43

loc_2901:
                lda     #$A0
                ldx     #$40
                stx     ram_88
                jsr     sub_427C
                bset    0,ram_43
                lda     ram_01C6
                clrx    
                jsr     sub_29CD
                rts     

loc_2914:
                bset    7,ram_BC
                bclr    6,ram_BC
                bclr    5,ram_BC
                bclr    1,ram_43
                jmp     loc_2629

loc_291F:
                lda     #$A0
                ldx     #$40
                stx     ram_88
                jsr     sub_427C
                rts     

; 9 caller(s)
sub_2929:
                lda     ram_6D
                cmp     #$14
                beq     loc_294B
                brset   0,ram_43,loc_2935
                jsr     sub_28F0

loc_2935:
                brclr   1,ram_43,loc_293C
                bclr    1,ram_43
                bra     loc_293E

loc_293C:
                bset    1,ram_43

loc_293E:
                brclr   1,ram_43,loc_294A
                lda     ram_6D
                cmp     #$04
                bne     loc_294A
                jsr     sub_41C7

loc_294A:
                rts     

loc_294B:
                bclr    7,ram_BC
                bclr    6,ram_BC
                bclr    5,ram_BC
                bset    1,ram_43
                jmp     loc_2629

; 3 caller(s)
sub_2956:
                brset   0,ram_6D,loc_2965
                jsr     sub_2988
                brclr   0,ram_43,loc_2962
                jsr     sub_41F9

loc_2962:
                jmp     sub_296D

loc_2965:
                jsr     sub_2988
                jsr     sub_1DA2
                bra     loc_2962

; 1 caller(s)
sub_296D:
                jsr     sub_1732
                bclr    0,ram_43
                bclr    1,ram_43
                bclr    3,ram_41
                bclr    6,ram_44
                clra    
                sta     ram_5D
                sta     ram_5E
                sta     ram_5F
                sta     ram_4D
                sta     ram_4E
                sta     ram_4F
                sta     ram_9D
                rts     

; 5 caller(s)
sub_2988:
                lda     #$02
                sta     ram_6D

; 3 caller(s)
sub_298C:
                bclr    5,ram_BC
                bclr    6,ram_BC
                bclr    7,ram_BC
                rts     
                db      $01,$43,$0A,$C6,$02,$11,$CD,$43
                db      $29,$5F,$CC,$29,$CD,$A6,$01,$81
                db      $0B,$6D,$03,$02,$42,$20,$05,$6D
                db      $39,$C6,$02,$11,$A1,$AA,$27,$19
                db      $C6,$02,$13,$26,$11,$C6,$02,$14
                db      $26,$0C,$C6,$02,$12,$26,$07,$C6
                db      $02,$11,$26,$02,$20,$1C,$C6,$02
                db      $11,$5F

; 3 caller(s)
sub_29CD:
                sta     ram_01F9
                bclr    1,ram_42
                cpx     #$00
                beq     loc_29DB
                stx     ram_01FA
                bset    1,ram_42

loc_29DB:
                bclr    1,ram_42
                lda     #$20
                sta     ram_6D
                jsr     sub_4184
                rts     
                db      $01,$43,$14,$C6,$01,$C6,$B1,$51
                db      $26,$05,$C6,$01,$C6,$20,$05,$B6
                db      $51,$CD,$43,$30,$5F,$20,$D1,$C6
                db      $01,$F9,$CD,$43,$29,$C7,$01,$F9
                db      $81

; 1 caller(s)
sub_2A06:
                clra    
                sta     ram_8F
                lda     ram_0211
                cmp     #$AA
                bne     loc_2A15
                rts     

; 1 caller(s)
sub_2A11:
                lda     #$FF
                sta     ram_8F

loc_2A15:
                clra    
                brset   2,ram_6D,loc_2A1C
                brclr   3,ram_6D,loc_2A38

loc_2A1C:
                lda     #$A1
                ldx     #$40
                stx     ram_88
                jsr     sub_427C
                bclr    2,ram_43
                lda     #$14
                sta     ram_6D
                lda     #$01
                sta     ram_63
                lda     ram_8F
                bset    3,ram_42
                inca    
                bne     loc_2A38
                bclr    3,ram_42

loc_2A38:
                rts     

; 4 caller(s)
sub_2A39:
                lda     #$08
                sta     ram_B6
                ldx     #$03
                stx     PORTE
                jsr     sub_400D
                ldx     #$00
                stx     PORTE
                lda     #$28
                jsr     sub_400D
                ldx     #$01
                stx     PORTE
                lda     #$40
                jsr     sub_400D
                ldx     #$02
                stx     PORTE
                lda     #$02
                jsr     sub_400D
                ldx     #$0A
                stx     PORTE
                lda     #$70
                sta     ram_BA
                jsr     sub_400D
                clra    
                sta     ram_BA
                ldx     #$0B
                stx     PORTE
                lda     #$FF
                jsr     sub_400D
                ldx     #$09
                stx     PORTE
                lda     #$DE
                sta     ram_B8
                jsr     sub_400D
                clra    
                sta     ram_A3
                sta     ram_A4
                sta     ram_A5
                ldx     #$10
                stx     PORTE
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                ldx     #$04
                stx     PORTE
                lda     #$23
                sta     ram_A0
                jsr     sub_400D
                inc     PORTE
                lda     #$09
                sta     ram_A1
                jsr     sub_400D
                inc     PORTE
                clra    
                sta     ram_A2
                jsr     sub_400D
                ldx     #$0C
                stx     PORTE
                lda     ram_A8
                jsr     sub_400D
                inc     PORTE
                lda     #$40
                sta     ram_A9
                jsr     sub_400D
                rts     

; 1 caller(s)
sub_2AC8:
                jsr     sub_4031
                bset    2,INTSTAT
                jsr     sub_2B66
                brclr   7,ram_B5,loc_2AD6
                jsr     sub_2DBE

loc_2AD6:
                brclr   6,ram_50,loc_2AF3
                brclr   0,ram_6A,loc_2AF3
                brclr   0,ram_47,loc_2AEE
                brset   1,ram_47,loc_2AEE
                lda     ram_0226
                and     #$40
                bne     loc_2AEE
                bset    1,ram_47
                jsr     sub_3E14

loc_2AEE:
                bclr    0,ram_47
                brset   0,ram_45,loc_2AF5

loc_2AF3:
                bra     loc_2B5A

loc_2AF5:
                brset   3,ram_47,loc_2AFB
                brclr   3,ram_46,loc_2B5A

loc_2AFB:
                brset   4,ram_6D,loc_2B5A
                brset   2,ram_6D,loc_2B04
                brclr   3,ram_6D,loc_2B5A

loc_2B04:
                brset   5,ram_4C,loc_2B5A
                lda     ram_6B
                bne     loc_2B5A
                brclr   2,ram_46,loc_2B49
                brclr   1,ram_B0,loc_2B49
                brclr   3,ram_BB,loc_2B20
                lda     ram_84
                cmp     ram_6E
                bne     loc_2B49
                lda     ram_85
                cmp     ram_6F
                bne     loc_2B49

loc_2B20:
                brclr   6,ram_BB,loc_2B49
                lda     ram_0226
                and     #$40
                beq     loc_2B49
                lda     ram_0226
                and     #$04
                beq     loc_2B49
                lda     ram_87
                and     #$55
                ldx     #$1B
                stx     PORTE
                jsr     sub_400D
                lda     ram_AA
                ora     #$80
                ldx     #$19
                stx     PORTE
                jsr     sub_400D
                bra     loc_2B5A

loc_2B49:
                brclr   3,ram_BB,loc_2B55
                lda     ram_0226
                and     #$44
                cmp     #$44
                beq     loc_2B5A

loc_2B55:
                jsr     sub_3EE2
                bra     loc_2B5C

loc_2B5A:
                bclr    0,ram_45

loc_2B5C:
                brclr   0,ram_48,loc_2B62
                jsr     sub_3F30

loc_2B62:
                jsr     sub_3B84
                rts     

; 1 caller(s)
sub_2B66:
                ldx     #$07
                stx     PORTE
                jsr     sub_4001
                sta     ram_B3
                beq     loc_2BA4
                and     #$FD
                ldx     #$0B
                stx     PORTE
                jsr     sub_400D
                brclr   7,ram_B3,loc_2B80
                jsr     sub_2BB6

loc_2B80:
                brclr   6,ram_B3,loc_2B86
                jsr     sub_2BD3

loc_2B86:
                brclr   5,ram_B3,loc_2B8C
                jsr     sub_2BDA

loc_2B8C:
                brclr   4,ram_B3,loc_2B92
                jsr     sub_2BDB

loc_2B92:
                brclr   3,ram_B3,loc_2B98
                jsr     sub_2BDC

loc_2B98:
                brclr   2,ram_B3,loc_2B9E
                jsr     sub_2BFE

loc_2B9E:
                brclr   0,ram_B3,loc_2BA4
                jsr     sub_3B7E

loc_2BA4:
                lda     ram_B3
                and     #$02
                sta     ram_B3
                ldx     #$09
                stx     PORTE
                lda     #$DE
                sta     ram_B8
                jsr     sub_400D
                rts     

; 1 caller(s)
sub_2BB6:
                ldx     #$04
                stx     PORTE
                lda     #$23
                sta     ram_A0
                jsr     sub_400D
                inc     PORTE
                lda     #$5D
                sta     ram_A1
                jsr     sub_400D
                inc     PORTE
                clra    
                sta     ram_A2
                jsr     sub_400D
                rts     

; 1 caller(s)
sub_2BD3:
                brset   6,ram_50,loc_2BD9
                jsr     sub_3F82

loc_2BD9:
                rts     

; 1 caller(s)
sub_2BDA:
                rts     

; 1 caller(s)
sub_2BDB:
                rts     

; 1 caller(s)
sub_2BDC:
                bclr    3,ram_B5
                brclr   0,ram_45,loc_2BFD
                brclr   3,ram_46,loc_2BFD
                brset   5,ram_4C,loc_2BFD
                lda     ram_6B
                bne     loc_2BFD
                brclr   3,ram_BB,loc_2BFA
                lda     ram_84
                cmp     ram_6E
                bne     loc_2BFD
                lda     ram_85
                cmp     ram_6F
                bne     loc_2BFD

loc_2BFA:
                jsr     sub_3EE2

loc_2BFD:
                rts     

; 1 caller(s)
sub_2BFE:
                bclr    3,ram_46
                brclr   6,ram_50,loc_2C14
                brclr   1,ram_BC,loc_2C14
                brclr   2,ram_41,loc_2C14
                brset   2,ram_49,loc_2C15
                brclr   7,ram_40,loc_2C14
                brset   5,ram_42,loc_2C14
                bra     loc_2C15

loc_2C14:
                rts     

loc_2C15:
                ldx     #$05
                stx     PORTE
                jsr     sub_4001
                sta     ram_AA
                ldx     #$03
                stx     PORTE
                jsr     sub_4001
                sta     ram_80
                jsr     sub_4001
                sta     ram_81
                jsr     sub_4001
                sta     ram_82
                jsr     sub_4001
                sta     ram_83
                ldx     #$00
                stx     PORTE
                jsr     sub_4001
                sta     ram_B0
                jsr     sub_2CD4
                brclr   4,ram_40,loc_2C48
                jmp     loc_2CB0

loc_2C48:
                ldx     #$02
                stx     PORTE
                jsr     sub_4001
                sta     ram_B2
                lda     ram_B2
                bne     loc_2CB0
                lda     ram_80
                jsr     sub_2FCB
                bcc     loc_2CB0
                lda     ram_81
                jsr     sub_2FCB
                bcc     loc_2CB0
                lda     ram_82
                jsr     sub_2FCB
                bcc     loc_2CB0
                jsr     sub_2CF9
                brclr   4,ram_40,loc_2CB0
                jsr     sub_2D3E
                brclr   4,ram_40,loc_2CB0
                ldx     #$04
                stx     PORTE
                clrx    

loc_2C7B:
                jsr     sub_4001
                sta     ram_84,x
                incx    
                txa     
                cmp     #$04
                bne     loc_2C7B
                ldx     #$07
                stx     PORTE
                jsr     sub_4001
                sta     ram_AC
                brclr   2,ram_AC,loc_2C94
                bra     loc_2CB0

loc_2C94:
                brset   6,ram_45,loc_2CA0
                brclr   7,ram_4C,loc_2C9D
                brclr   6,ram_4C,loc_2CA0

loc_2C9D:
                jsr     sub_3DB6

loc_2CA0:
                bset    3,ram_46
                bclr    3,ram_47
                bset    0,ram_45
                jsr     sub_2D91
                brset   0,ram_49,loc_2CD2
                jsr     sub_3BC2
                rts     

loc_2CB0:
                brset   4,ram_6D,loc_2CD2
                lda     ram_6B
                bne     loc_2CD2
                brset   2,ram_47,loc_2CCB
                brclr   2,ram_46,loc_2CC4
                lda     ram_0226
                and     #$40
                bne     loc_2CCB

loc_2CC4:
                bset    0,ram_47
                bclr    3,ram_47
                bclr    0,ram_45
                rts     

loc_2CCB:
                bclr    0,ram_47
                bset    3,ram_47
                bset    0,ram_45
                rts     

loc_2CD2:
                nop     
                rts     

; 1 caller(s)
sub_2CD4:
                bset    4,ram_40
                brset   5,ram_B0,loc_2CF8
                brset   1,ram_B0,loc_2CE4

loc_2CDC:
                brclr   3,ram_B0,loc_2CF8
                brclr   2,ram_B0,loc_2CF8
                bra     loc_2CF6

loc_2CE4:
                brclr   2,ram_46,loc_2CF3
                brset   0,ram_B0,loc_2CEC
                bra     loc_2CDC

loc_2CEC:
                brset   7,ram_B0,loc_2CF3
                brset   3,ram_B0,loc_2CF6
                rts     

loc_2CF3:
                brset   6,ram_B0,loc_2CF8

loc_2CF6:
                bclr    4,ram_40

loc_2CF8:
                rts     

; 1 caller(s)
sub_2CF9:
                bclr    4,ram_40
                lda     ram_80
                sta     ram_88
                lda     ram_81
                sta     ram_89
                lda     ram_82
                sta     ram_8A
                lda     ram_01DD
                sta     ram_8B
                lda     ram_01DE
                sta     ram_8C
                lda     ram_01DF
                sta     ram_8D
                ldx     #$03
                jsr     sub_4391
                bcs     loc_2D33
                jsr     sub_42A1
                lda     ram_01FD
                bne     loc_2D33
                lda     ram_01FE
                bne     loc_2D33
                lda     ram_01FF
                cmp     #$01
                bne     loc_2D33
                bset    4,ram_40

loc_2D33:
                ldx     #$02

loc_2D35:
                lda     ram_80,x
                sta     ram_01DD,x
                decx    
                bpl     loc_2D35
                rts     

; 1 caller(s)
sub_2D3E:
                bclr    4,ram_40
                lda     ram_80
                sta     ram_88
                lda     ram_81
                sta     ram_89
                lda     ram_82
                sta     ram_8A
                lda     ram_57
                sta     ram_8B
                lda     ram_58
                sta     ram_8C
                lda     ram_59
                sta     ram_8D
                ldx     #$03
                jsr     sub_4391
                bcc     loc_2D77
                lda     ram_57
                sta     ram_88
                lda     ram_58
                sta     ram_89
                lda     ram_59
                sta     ram_8A
                lda     ram_80
                sta     ram_8B
                lda     ram_81
                sta     ram_8C
                lda     ram_82
                sta     ram_8D

loc_2D77:
                clc     
                jsr     sub_42A1
                lda     ram_01FD
                bne     loc_2D90
                lda     ram_01FE
                beq     loc_2D8E
                cmp     #$01
                bne     loc_2D90
                lda     ram_01FF
                bne     loc_2D90

loc_2D8E:
                bset    4,ram_40

loc_2D90:
                rts     

; 1 caller(s)
sub_2D91:
                ldx     #$03

loc_2D93:
                lda     ram_80,x
                sta     ram_0220,x
                decx    
                bpl     loc_2D93
                brclr   2,ram_46,loc_2DAF
                lda     ram_83
                cmp     #$02
                bne     loc_2DAF
                ldx     #$03

loc_2DA6:
                lda     ram_84,x
                sta     ram_0224,x
                decx    
                bpl     loc_2DA6
                rts     

loc_2DAF:
                clra    
                sta     ram_0224
                sta     ram_0225
                sta     ram_0226
                sta     ram_0227
                rts     

loc_2DBD:
                rts     

; 1 caller(s)
sub_2DBE:
                ldx     #$11
                stx     PORTE
                jsr     sub_4001
                sta     ram_B5
                and     #$07
                bne     loc_2DBD
                ldx     #$13
                stx     PORTE
                jsr     sub_4001
                sta     ram_01E0
                beq     loc_2E0C
                cmp     #$1C
                bne     loc_2DE1
                jsr     sub_3AE2
                jmp     reset

loc_2DE1:
                cmp     #$17
                beq     loc_2E0C
                cmp     #$18
                beq     loc_2E0C
                cmp     #$1F
                bcc     loc_2E0C
                clra    
                sta     ram_8B

loc_2DF0:
                ldx     #$11
                stx     PORTE
                jsr     sub_4001
                sta     ram_B5
                brclr   4,ram_B5,loc_2E0F
                ldx     #$12
                stx     PORTE
                jsr     sub_4001
                ldx     ram_8B
                sta     ram_01E1,x
                inc     ram_8B
                bra     loc_2DF0

loc_2E0C:
                jmp     loc_393A

loc_2E0F:
                lda     ram_8B
                sta     ram_88
                ldx     ram_01E0
                decx    
                lda     ram_01E0
                cmp     #$19
                beq     loc_2E29
                cmp     #$03
                beq     loc_2E41
                lda     dat_2E6E,x
                cmp     ram_88
                bne     loc_2E47

loc_2E29:
                lda     dat_2E50,x
                sta     ram_020C
                lda     ram_01E0
                lsla    
                add     ram_01E0
                sub     #$03
                tax     
                jsr     tbl_2E8C,x
                bcs     loc_2E4B
                jmp     $2EE6,x

loc_2E41:
                lda     ram_88
                cmp     #$02
                bcs     loc_2E29

loc_2E47:
                lda     #$05
                bra     loc_2E4D

loc_2E4B:
                lda     #$07

loc_2E4D:
                jmp     sub_3B28

dat_2E50:
                db      $00,$00,$00,$00,$00,$00,$01,$02
                db      $01,$01,$00,$00,$00,$00,$00,$00
                db      $00,$03,$00,$00,$04,$05,$00,$00
                db      $00,$00,$00,$00,$07,$01

dat_2E6E:
                db      $00,$03,$00,$00,$00,$00,$00,$00
                db      $00,$00,$00,$00,$02,$01,$00,$00
                db      $00,$01,$00,$01,$00,$00,$07,$00
                db      $00,$00,$00,$00,$02,$00

;--- dispatch table, 60 entries ---------------------------------------
tbl_2E8C:
                jmp     sub_2F7F
                jmp     sub_2F58
                jmp     sub_2F58
                jmp     sub_2F40
                jmp     sub_2F40
                jmp     sub_2F58
                jmp     sub_2F7C
                jmp     sub_2F7C
                jmp     sub_2F7C
                jmp     sub_2F7F
                jmp     sub_2F58
                jmp     sub_2F58
                jmp     sub_2F7C
                jmp     sub_2F7F
                jmp     sub_2F7F
                jmp     sub_2F4A
                jmp     sub_2F40
                jmp     sub_2F6A
                jmp     sub_2F7C
                jmp     sub_2F7C
                jmp     sub_2F58
                jmp     sub_2F58
                jmp     sub_2F7A
                jmp     sub_2F7A
                jmp     sub_2F7F
                jmp     sub_2F7F
                jmp     sub_2F58
                jmp     sub_2F7F
                jmp     sub_2F40
                jmp     sub_2F7F
                jmp     sub_2F81
                jmp     sub_2F8A
                jmp     sub_2FD9
                jmp     sub_305F
                jmp     sub_3083
                jmp     sub_30A7
                jmp     sub_3104
                jmp     sub_3125
                jmp     sub_3151
                jmp     sub_317B
                jmp     sub_31C4
                jmp     sub_31DB
                jmp     sub_31EB
                jmp     sub_3201
                jmp     sub_3209
                jmp     sub_3298
                jmp     sub_3264
                jmp     sub_32C2
                jmp     sub_32F7
                jmp     sub_3330
                jmp     sub_33B1
                jmp     sub_3386
                jmp     sub_33E2
                jmp     sub_33E2
                jmp     sub_33E3
                jmp     sub_3895
                jmp     sub_30B4
                jmp     sub_38B5
                jmp     sub_38BB
                jmp     sub_38D8

sub_2F40:
                lda     ram_6D
                cmp     #$14
                beq     sub_2F7C
                cmp     #$20
                beq     sub_2F7C

sub_2F4A:
                brset   0,ram_47,sub_2F7C
                brset   1,ram_47,sub_2F7C
                lda     ram_6D
                cmp     #$04
                beq     sub_2F7C
                bra     loc_2F74

sub_2F58:
                lda     ram_6D
                cmp     #$14
                beq     sub_2F7C
                brset   0,ram_47,sub_2F7C
                brset   1,ram_47,sub_2F7C
                lda     ram_6D
                cmp     #$04
                beq     sub_2F7C

sub_2F6A:
                lda     ram_6D
                cmp     #$02
                beq     sub_2F7C
                cmp     #$20
                beq     sub_2F7C

loc_2F74:
                lda     ram_6D
                cmp     #$0C
                beq     sub_2F7C

sub_2F7A:
                sec     
                rts     

sub_2F7C:
                brset   6,ram_40,sub_2F7A

sub_2F7F:
                clc     
                rts     

sub_2F81:
                jsr     sub_3AE2
                brset   3,PORTB,loc_2F89
                bclr    4,ram_BC

loc_2F89:
                rts     

sub_2F8A:
                lda     ram_01E2
                cmp     #$60
                bcc     loc_2FC6
                ldx     #$01
                stx     ram_8F

loc_2F95:
                ldx     ram_8F
                lda     ram_01E1,x
                jsr     sub_2FCB
                bcc     loc_2FC6
                dec     ram_8F
                bpl     loc_2F95
                lda     ram_01E3
                cmp     #$75
                bcc     loc_2FC6
                jsr     sub_2FCB
                bcc     loc_2FC6
                lda     ram_01E1
                sta     ram_01ED
                lda     ram_01E2
                sta     ram_01EE
                lda     ram_01E3
                sta     ram_01EF
                bset    6,ram_46
                jmp     sub_3AE2

loc_2FC6:
                lda     #$04
                jmp     sub_3B28

; 7 caller(s)
sub_2FCB:
                tax     
                and     #$0F
                cmp     #$0A
                bcc     loc_2FD7
                txa     
                and     #$F0
                cmp     #$A0

loc_2FD7:
                txa     
                rts     

sub_2FD9:
                brclr   5,ram_47,loc_2FEA
                lda     ram_6D
                cmp     #$14
                bne     loc_2FEA
                brclr   0,ram_46,loc_2FEA
                lda     #$07
                jmp     sub_3B28

loc_2FEA:
                bclr    2,ram_43
                bclr    2,ram_47
                lda     ram_88
                beq     loc_2FF5
                jmp     loc_3034

loc_2FF5:
                brclr   1,ram_43,loc_2FFC
                lda     #$04
                sta     ram_6D

loc_2FFC:
                jsr     sub_28E4
                brclr   6,ram_46,loc_3028
                lda     ram_01ED
                sta     ram_4D
                sta     ram_5D
                lda     ram_01EE
                sta     ram_4E
                sta     ram_5E
                lda     ram_01EF
                sta     ram_4F
                sta     ram_5F
                bset    2,ram_42
                lda     #$01
                sta     ram_6B
                lda     #$7D
                sta     ram_70
                lda     #$20
                sta     ram_6D
                jsr     sub_4160

loc_3028:
                bclr    0,ram_6A
                bset    0,ram_49
                jsr     sub_3F82
                bclr    6,ram_46
                jmp     sub_3AE2

loc_3034:
                jsr     sub_28E4
                lda     ram_01E1
                bne     loc_303F
                jmp     loc_2FF5

loc_303F:
                cmp     ram_01C6
                bcc     loc_3047
                lda     ram_01C6

loc_3047:
                cmp     ram_01C7
                bcs     loc_304F
                lda     ram_01C7

loc_304F:
                clrx    
                jsr     sub_29CD
                bclr    0,ram_6A
                bset    0,ram_49
                jsr     sub_3F82
                bclr    6,ram_46
                jmp     sub_3AE2

sub_305F:
                brset   5,ram_41,loc_307E
                lda     ram_6B
                bne     loc_307E
                lda     ram_6D
                cmp     #$04
                beq     loc_3076
                cmp     #$0C
                beq     loc_3076
                cmp     #$14
                beq     loc_3076
                bra     loc_307E

loc_3076:
                bclr    6,ram_46
                jsr     sub_2A06
                jmp     sub_3AE2

loc_307E:
                lda     #$07
                jmp     sub_3B28

sub_3083:
                brset   5,ram_41,loc_30A2
                lda     ram_6B
                bne     loc_30A2
                lda     ram_6D
                cmp     #$04
                beq     loc_309A
                cmp     #$0C
                beq     loc_309A
                cmp     #$14
                beq     loc_309A
                bra     loc_30A2

loc_309A:
                bclr    6,ram_46
                jsr     sub_2A11
                jmp     sub_3AE2

loc_30A2:
                lda     #$07
                jmp     sub_3B28

sub_30A7:
                brclr   0,ram_90,loc_30FF
                brset   7,ram_9F,loc_30B0
                brset   7,ram_90,loc_30FF

loc_30B0:
                bclr    2,ram_47
                bra     loc_30BF

sub_30B4:
                brclr   0,ram_90,loc_30FF
                brset   7,ram_9F,loc_30BD
                brset   7,ram_90,loc_30FF

loc_30BD:
                bset    2,ram_47

loc_30BF:
                bclr    2,ram_43
                jsr     sub_28E4
                brclr   6,ram_46,loc_30F3
                lda     ram_01ED
                sta     ram_4D
                lda     ram_01EE
                sta     ram_4E
                lda     ram_01EF
                sta     ram_4F
                lda     ram_01ED
                sta     ram_5D
                lda     ram_01EE
                sta     ram_5E
                lda     ram_01EF
                sta     ram_5F
                bset    2,ram_42
                lda     #$01
                sta     ram_6B
                lda     #$7D
                sta     ram_70
                lda     #$20
                sta     ram_6D

loc_30F3:
                bset    0,ram_6A
                bclr    0,ram_49
                jsr     sub_3F3E
                bclr    6,ram_46
                jmp     sub_3AE2

loc_30FF:
                lda     #$06
                jmp     sub_3B28

sub_3104:
                brset   1,ram_BC,loc_3120
                lda     ram_6D
                cmp     #$01
                beq     loc_311C
                brset   6,ram_40,loc_311C
                bclr    1,ram_43
                jsr     sub_2929
                bset    0,ram_49
                bclr    2,ram_43
                jmp     sub_3AE2

loc_311C:
                lda     #$07
                bra     loc_3122

loc_3120:
                lda     #$05

loc_3122:
                jmp     sub_3B28

sub_3125:
                lda     #$01
                cmp     ram_6D
                beq     loc_3176
                lda     ram_6D
                cmp     #$02
                beq     loc_3148
                bclr    2,ram_43
                jsr     sub_2956
                jsr     sub_4160

loc_3139:
                clra    
                sta     ram_01ED
                sta     ram_01EE
                sta     ram_01EF
                bclr    6,ram_46
                jmp     sub_3AE2

loc_3148:
                bset    6,ram_47
                lda     #$00
                sta     ram_020C
                bra     loc_3139

sub_3151:
                lda     ram_6D
                cmp     #$01
                beq     loc_3176
                cmp     #$04
                beq     loc_3163
                cmp     #$20
                beq     loc_3176
                cmp     #$14
                bne     loc_316D

loc_3163:
                bclr    1,ram_43
                jsr     sub_2929
                bset    0,ram_49

loc_316A:
                jmp     sub_3AE2

loc_316D:
                bset    6,ram_47
                lda     #$00
                sta     ram_020C
                bra     loc_316A

loc_3176:
                lda     #$07
                jmp     sub_3B28

sub_317B:
                jsr     sub_2A39
                bset    4,ram_B7
                lda     #$01
                cmp     ram_6D
                beq     loc_31BB
                brset   6,ram_40,loc_31BB
                bclr    1,ram_43
                bclr    0,ram_43
                lda     #$02
                sta     ram_6D
                jsr     sub_2929
                bset    0,ram_49
                bclr    2,ram_43
                jsr     sub_4160

loc_319B:
                clra    
                sta     ram_01ED
                sta     ram_01EE
                sta     ram_01EF
                bclr    6,ram_46
                lda     #$20
                sta     ram_BB
                lda     ram_BC
                and     #$F2
                sta     ram_BC
                clra    
                sta     ram_BD
                sta     ram_BE
                sta     ram_BF
                jmp     sub_3AE2

loc_31BB:
                bset    6,ram_47
                lda     #$00
                sta     ram_020C
                bra     loc_319B

sub_31C4:
                jsr     sub_31CA
                jmp     sub_3AE2

; 1 caller(s)
sub_31CA:
                bset    1,ram_40
                lda     ram_B7
                ora     #$E0
                sta     ram_B7

loc_31D2:
                ldx     #$07
                stx     PORTE
                lda     ram_B7
                jmp     sub_400D

sub_31DB:
                jsr     sub_31E1
                jmp     sub_3AE2

; 1 caller(s)
sub_31E1:
                bclr    1,ram_40
                lda     ram_B7
                and     #$1F
                sta     ram_B7
                bra     loc_31D2

sub_31EB:
                lda     ram_6D
                cmp     #$01
                beq     loc_31FE
                lda     ram_01E1
                sta     ram_6E
                lda     ram_01E2
                sta     ram_6F
                jmp     sub_3AE2

loc_31FE:
                jmp     loc_3176

sub_3201:
                lda     ram_01E1
                sta     ram_BB
                jmp     sub_3AE2

sub_3209:
                jsr     sub_3B1A
                lda     ram_BC
                sta     ram_01F0
                lda     ram_BB
                sta     ram_01F1
                lda     ram_BC
                and     #$0D
                bne     loc_3222
                clra    
                sta     ram_01F2
                bra     loc_323A

loc_3222:
                brclr   3,ram_BC,loc_322A
                lda     ram_BD
                sta     ram_01F2

loc_322A:
                brclr   2,ram_BC,loc_3232
                lda     ram_BE
                sta     ram_01F2

loc_3232:
                brclr   0,ram_BC,loc_323A
                lda     ram_BF
                sta     ram_01F2

loc_323A:
                lda     ram_01F0
                and     #$F2
                sta     ram_01F0
                clra    
                sta     ram_01F2
                lda     ram_6E
                sta     ram_01F3
                lda     ram_6F
                sta     ram_01F4
                ldx     #$17
                stx     PORTE
                clrx    

loc_3255:
                lda     ram_01F0,x
                jsr     sub_400D
                incx    
                txa     
                cmp     #$05
                bne     loc_3255
                jmp     loc_3AF4

sub_3264:
                jsr     sub_3B1A
                ldx     #$04

loc_3269:
                lda     ram_0211,x
                sta     ram_01F0,x
                decx    
                bpl     loc_3269
                lda     ram_0217
                sta     ram_01F5
                lda     ram_0218
                sta     ram_01F6
                lda     ram_0219
                sta     ram_01F7
                ldx     #$17
                stx     PORTE
                clrx    

loc_3289:
                lda     ram_01F0,x
                jsr     sub_400D
                incx    
                txa     
                cmp     #$08
                bne     loc_3289
                jmp     loc_3AF4

sub_3298:
                brclr   0,ram_6A,loc_32BD
                jsr     sub_3B1A
                ldx     #$07

loc_32A0:
                lda     ram_0220,x
                sta     ram_01F0,x
                decx    
                bpl     loc_32A0
                ldx     #$17
                stx     PORTE
                clrx    

loc_32AE:
                lda     ram_01F0,x
                jsr     sub_400D
                incx    
                txa     
                cmp     #$08
                bne     loc_32AE
                jmp     loc_3AF4

loc_32BD:
                lda     #$07
                jmp     sub_3B28

sub_32C2:
                lda     ram_01E1
                beq     loc_32F2
                sta     ram_020D
                lda     #$01
                sta     ram_020E
                bclr    6,ram_4C
                bclr    5,ram_4C
                bclr    4,ram_4C
                bclr    2,ram_43
                bset    0,ram_43
                bset    1,ram_43
                bset    0,ram_40
                bclr    7,ram_40
                bclr    1,ram_49
                bclr    2,ram_49
                jsr     sub_4082
                jsr     sub_3AE2
                lda     #$02
                sta     ram_6D
                lda     #$9C
                sta     ram_67
                rts     

loc_32F2:
                lda     #$04
                jmp     sub_3B28

sub_32F7:
                brclr   7,ram_40,loc_332B
                jsr     sub_3B1A
                lda     ram_01C6
                sta     ram_01F1
                lda     ram_01C7
                sta     ram_01F2
                lda     ram_BC
                and     #$F2
                sta     ram_BC
                sta     ram_01F0
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                lda     ram_01F1
                jsr     sub_400D
                lda     ram_01F2
                jsr     sub_400D
                jmp     loc_3AF4

loc_332B:
                lda     #$07
                jmp     sub_3B28

sub_3330:
                brclr   7,ram_40,loc_3381
                jsr     sub_3B1A
                lda     ram_01E1
                beq     loc_3375
                jsr     sub_2FCB
                bcc     loc_337D
                cmp     ram_01C6
                bcs     loc_337D
                cmp     ram_01C7
                bhi     loc_337D
                jsr     sub_422E

loc_334D:
                sta     ram_01F1
                stx     ram_01F2
                lda     ram_BC
                and     #$F2
                sta     ram_BC
                sta     ram_01F0
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                lda     ram_01F1
                jsr     sub_400D
                lda     ram_01F2
                jsr     sub_400D
                jmp     loc_3AF4

loc_3375:
                lda     ram_01C8
                ldx     ram_01C9
                bra     loc_334D

loc_337D:
                lda     #$04
                bra     loc_3383

loc_3381:
                lda     #$07

loc_3383:
                jmp     sub_3B28

sub_3386:
                bclr    1,ram_43
                jsr     sub_2929
                lda     ram_01ED
                sta     ram_5D
                lda     ram_01EE
                sta     ram_5E
                lda     ram_01EF
                sta     ram_5F
                lda     #$20
                sta     ram_6D
                bclr    0,ram_6A
                bset    2,ram_42
                lda     #$7D
                sta     ram_70
                bset    0,ram_49
                bclr    2,ram_43
                lda     #$01
                sta     ram_6B
                jmp     sub_3AE2

sub_33B1:
                bclr    1,ram_43
                jsr     sub_2929
                lda     ram_01ED
                sta     ram_5D
                sta     ram_4D
                lda     ram_01EE
                sta     ram_5E
                sta     ram_4E
                lda     ram_01EF
                sta     ram_5F
                sta     ram_4F
                lda     #$20
                sta     ram_6D
                bset    0,ram_6A
                bset    2,ram_42
                lda     #$7D
                sta     ram_70
                bclr    0,ram_49
                bclr    2,ram_43
                lda     #$01
                sta     ram_6B
                jmp     sub_3AE2

sub_33E2:
                rts     

sub_33E3:
                lda     ram_01E1
                and     #$F0
                beq     loc_3428
                cmp     #$10
                beq     loc_3410
                cmp     #$20
                beq     loc_3413
                cmp     #$30
                beq     loc_3416
                cmp     #$40
                beq     loc_3419
                cmp     #$50
                beq     loc_341C
                cmp     #$60
                beq     loc_341F
                cmp     #$70
                beq     loc_3422

sub_3406:
                lda     #$04
                jmp     sub_3B28

sub_340B:
                lda     #$05

;--- dispatch table, 9 entries ---------------------------------------
tbl_340D:
                jmp     sub_3B28
loc_3410:
                jmp     sub_34E6
loc_3413:
                jmp     sub_3524
loc_3416:
                jmp     sub_3634
loc_3419:
                jmp     sub_3634
loc_341C:
                jmp     sub_3637
loc_341F:
                jmp     sub_36EF
loc_3422:
                jmp     sub_372D
                jmp     sub_3879

loc_3428:
                lda     ram_88
                cmp     #$01
                bne     sub_340B
                lda     ram_01E1
                cmp     #$00
                beq     loc_3446
                deca    
                beq     loc_345B
                deca    
                beq     loc_346B
                deca    
                beq     loc_347B
                deca    
                beq     loc_3484
                deca    
                beq     loc_34AA
                bra     sub_3406

loc_3446:
                brset   1,ram_BC,loc_3458
                bset    3,ram_41
                bset    4,ram_41
                bclr    1,ram_43
                bset    0,ram_43
                lda     #$04
                sta     ram_6D
                jsr     sub_41D3

loc_3458:
                jmp     sub_3AE2

loc_345B:
                bset    3,ram_41
                bclr    4,ram_41
                lda     #$E6
                clr     ram_88
                clr     ram_89
                jsr     sub_426E
                jmp     sub_3AE2

loc_346B:
                bset    3,ram_41
                bset    4,ram_41
                lda     #$EE
                clr     ram_88
                clr     ram_89
                jsr     sub_426E
                jmp     sub_3AE2

loc_347B:
                brclr   1,ram_BC,loc_3481
                jsr     sub_2956

loc_3481:
                jmp     sub_3AE2

loc_3484:
                bset    3,ram_41
                bset    6,ram_44
                bclr    4,ram_41
                bclr    7,ram_44
                brset   6,PORTB,loc_3491
                bset    7,ram_44

loc_3491:
                bclr    1,ram_43
                bset    0,ram_43
                lda     #$04
                sta     ram_6D
                brset   1,ram_BC,loc_34A1
                jsr     sub_41D3
                bra     loc_34A7

loc_34A1:
                jsr     sub_4D65
                jsr     sub_4D20

loc_34A7:
                jmp     sub_3AE2

loc_34AA:
                bclr    6,ram_44
                bclr    7,ram_44
                lda     ram_01D8
                sta     ram_01F0
                lda     ram_78
                cmp     #$03
                bcs     loc_34C5
                cmp     #$06
                bcc     loc_34C5
                lda     ram_01D8
                deca    
                sta     ram_01F0

loc_34C5:
                lda     ram_01D9
                sta     ram_01F1
                bclr    3,ram_41
                jsr     sub_4D65
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                lda     ram_01F1
                jsr     sub_400D
                jmp     loc_3AF4

sub_34E6:
                lda     ram_88
                cmp     #$01
                bne     loc_3514
                lda     ram_01E1
                cmp     #$1B
                bcc     loc_3517
                and     #$0F
                beq     loc_3504
                deca    
                tax     
                lda     dat_351A,x
                bclr    7,PORTD

loc_34FE:
                jsr     sub_4284
                jmp     sub_3AE2

loc_3504:
                bset    7,PORTD
                lda     #$00
                jsr     sub_4284
                lda     #$20
                jsr     sub_4284
                lda     #$E0
                bra     loc_34FE

loc_3514:
                jmp     sub_340B

loc_3517:
                jmp     sub_3406

dat_351A:
                db      $03,$02,$28,$2C,$22,$23,$E8,$EA
                db      $25,$21

sub_3524:
                lda     ram_88
                cmp     #$01
                bne     loc_353E
                lda     ram_01E1
                and     #$0F
                cmp     #$06
                bcc     loc_3541
                sta     ram_01E1
                lsla    
                add     ram_01E1
                tax     
                jmp     tbl_3544,x

;--- dispatch table, 8 entries ---------------------------------------
loc_353E:
                jmp     sub_340B
loc_3541:
                jmp     sub_3406
tbl_3544:
                jmp     sub_3556
                jmp     sub_3590
                jmp     sub_35BA
                jmp     sub_35D0
                jmp     sub_35E6
                jmp     sub_35FC

sub_3556:
                jsr     sub_3B1A
                lda     dat_10A0
                sta     ram_01F0
                lda     dat_10A1
                sta     ram_01F1
                lda     dat_10A2
                sta     ram_01F2
                lda     dat_10A3
                sta     ram_01F3
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                lda     ram_01F1
                jsr     sub_400D
                lda     ram_01F2
                jsr     sub_400D
                lda     ram_01F3
                jsr     sub_400D
                jmp     loc_3AF4

sub_3590:
                jsr     sub_3B1A
                clra    
                sta     ram_01F0
                brset   2,PORTB,loc_35A2
                lda     ram_01F0
                ora     #$01
                sta     ram_01F0

loc_35A2:
                brclr   3,PORTB,loc_35AD
                lda     ram_01F0
                ora     #$02
                sta     ram_01F0

loc_35AD:
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                jmp     loc_3AF4

sub_35BA:
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                clrx    

loc_35C2:
                lda     dat_3612,x
                jsr     sub_400D
                incx    
                cpx     #$0A
                bne     loc_35C2
                jmp     loc_3AF4

sub_35D0:
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                clrx    

loc_35D8:
                lda     dat_361C,x
                jsr     sub_400D
                incx    
                cpx     #$08
                bne     loc_35D8
                jmp     loc_3AF4

sub_35E6:
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                clrx    

loc_35EE:
                lda     dat_3624,x
                jsr     sub_400D
                incx    
                cpx     #$08
                bne     loc_35EE
                jmp     loc_3AF4

sub_35FC:
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                clrx    

loc_3604:
                lda     dat_362C,x
                jsr     sub_400D
                incx    
                cpx     #$08
                bne     loc_3604
                jmp     loc_3AF4

dat_3612:
                db      $66,$6F,$72,$20,$45,$75,$72,$6F
                db      $70,$65

dat_361C:
                db      $43,$58,$44,$32,$39,$34,$30,$51

dat_3624:
                db      $43,$58,$44,$32,$39,$34,$30,$51

dat_362C:
                db      $43,$58,$44,$32,$39,$34,$30,$51

sub_3634:
                jmp     sub_3406

sub_3637:
                lda     ram_01E1
                cmp     #$50
                bne     loc_3641
                jmp     loc_364B

loc_3641:
                cmp     #$51
                bne     loc_3648
                jmp     loc_36A1

loc_3648:
                jmp     sub_3406

loc_364B:
                lda     ram_88
                cmp     #$01
                beq     loc_369E
                lda     ram_88
                cmp     #$02
                beq     loc_3688
                cmp     #$03
                beq     loc_3690
                cmp     #$04
                beq     loc_3676
                lda     ram_01E5
                sta     ram_8A
                lda     ram_01E4
                sta     ram_89
                lda     ram_01E3
                sta     ram_88
                lda     ram_01E2
                jsr     sub_425C
                bra     loc_369B

loc_3676:
                lda     ram_01E4
                sta     ram_89
                lda     ram_01E3
                sta     ram_88
                lda     ram_01E2
                jsr     sub_426E
                bra     loc_369B

loc_3688:
                lda     ram_01E2
                jsr     sub_4284
                bra     loc_369B

loc_3690:
                lda     ram_01E3
                sta     ram_88
                lda     ram_01E2
                jsr     sub_427C

loc_369B:
                jmp     sub_3AE2

loc_369E:
                jmp     sub_340B

loc_36A1:
                lda     ram_01E2
                ldx     ram_01E3
                stx     ram_88
                ldx     ram_01E4
                stx     ram_89
                jsr     sub_426E
                jsr     sub_4B8B
                lda     ram_BC
                sta     ram_01F0
                lda     ram_88
                sta     ram_01F1
                lda     ram_89
                sta     ram_01F2
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                clrx    

loc_36CB:
                lda     ram_01F0,x
                jsr     sub_400D
                incx    
                cpx     #$03
                bcs     loc_36CB
                jmp     loc_3AF4
                db      $9B,$10,$3E,$AE,$06,$BF,$00,$11
                db      $3E,$9A,$81,$9B,$10,$3E,$AE,$00
                db      $BF,$00,$11,$3E,$9A,$81

sub_36EF:
                lda     ram_01E1
                and     #$0F
                beq     loc_36F9
                jmp     sub_3406

loc_36F9:
                lda     ram_88
                cmp     #$03
                bne     loc_372A
                ldx     ram_01E2
                lda     ram_01E3
                and     #$03
                beq     loc_3711
                deca    
                beq     loc_3714
                lda     ram_0200,x
                bra     loc_3717

loc_3711:
                lda     ,x
                bra     loc_3717

loc_3714:
                lda     ram_0100,x

loc_3717:
                sta     ram_01F0
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                jmp     loc_3AF4

loc_372A:
                jmp     sub_340B

sub_372D:
                lda     ram_01E1
                cmp     #$70
                bne     loc_3737
                jmp     sub_3406

loc_3737:
                cmp     #$71
                bne     loc_373D
                bra     loc_3762

loc_373D:
                cmp     #$72
                bne     loc_3743
                bra     loc_3786

loc_3743:
                cmp     #$73
                bne     loc_374A
                jmp     loc_379D

loc_374A:
                cmp     #$74
                bne     loc_3751
                jmp     loc_37D0

loc_3751:
                cmp     #$75
                bne     loc_3758
                jmp     loc_37F2

loc_3758:
                cmp     #$76
                bne     loc_375F
                jmp     loc_383F

loc_375F:
                jmp     sub_3406

loc_3762:
                lda     ram_88
                cmp     #$02
                beq     loc_376B
                jmp     sub_340B

loc_376B:
                ldx     ram_01E2
                stx     PORTE
                jsr     sub_4001
                sta     ram_01F0
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                jmp     loc_3AF4

loc_3786:
                lda     ram_88
                cmp     #$03
                beq     loc_378F
                jmp     sub_340B

loc_378F:
                ldx     ram_01E2
                stx     PORTE
                lda     ram_01E3
                jsr     sub_400D
                jmp     sub_3AE2

loc_379D:
                lda     ram_88
                cmp     #$03
                beq     loc_37A6
                jmp     sub_340B

loc_37A6:
                clrx    
                txa     
                add     ram_01E2
                sta     PORTE
                jsr     sub_4001
                sta     ram_01F0,x
                incx    
                cpx     ram_01E3
                bne     loc_37A6
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                clrx    

loc_37C1:
                lda     ram_01F0,x
                jsr     sub_400D
                incx    
                cpx     ram_01E3
                bne     loc_37C1
                jmp     loc_3AF4

loc_37D0:
                lda     ram_88
                sub     #$03
                cmp     ram_01E3
                beq     loc_37DC
                jmp     sub_340B

loc_37DC:
                clrx    
                txa     
                add     ram_01E2
                sta     PORTE
                lda     ram_01E4,x
                jsr     sub_400D
                incx    
                cpx     ram_01E3
                bne     loc_37DC
                jmp     sub_3AE2

loc_37F2:
                lda     ram_88
                cmp     #$01
                beq     loc_37FB
                jmp     sub_340B

loc_37FB:
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     sub_400D
                ldx     #$0A
                stx     PORTE
                jsr     sub_4001
                sta     ram_01F0
                incx    
                stx     PORTE
                jsr     sub_4001
                sta     ram_01F1
                incx    
                stx     PORTE
                jsr     sub_4001
                sta     ram_01F2
                incx    
                stx     PORTE
                jsr     sub_4001
                sta     ram_01F3
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                clrx    

loc_3831:
                lda     ram_01F0,x
                jsr     sub_400D
                incx    
                cpx     #$04
                bcs     loc_3831
                jmp     loc_3AF4

loc_383F:
                lda     ram_88
                cmp     #$05
                beq     loc_3848
                jmp     sub_340B

loc_3848:
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     sub_400D
                ldx     #$0C
                stx     PORTE
                lda     ram_01E2
                jsr     sub_400D
                incx    
                stx     PORTE
                lda     ram_01E3
                jsr     sub_400D
                incx    
                stx     PORTE
                lda     ram_01E4
                jsr     sub_400D
                incx    
                stx     PORTE
                lda     ram_01E5
                jsr     sub_400D
                jmp     sub_3AE2

sub_3879:
                lda     ram_88
                cmp     #$02
                beq     loc_3882
                jmp     sub_340B

loc_3882:
                lda     ram_01E1
                cmp     #$80
                beq     loc_388C
                jmp     sub_3406

loc_388C:
                lda     ram_01E2
                sta     ram_01F8
                jmp     sub_3AE2

sub_3895:
                lda     ram_6D
                cmp     #$01
                beq     loc_38B0
                brclr   0,ram_90,loc_38B0
                brset   6,ram_40,loc_38A4
                brclr   7,ram_40,loc_38B0

loc_38A4:
                bset    7,ram_47
                bset    6,ram_47
                lda     #$00
                sta     ram_020C
                jmp     sub_3AE2

loc_38B0:
                lda     #$07
                jmp     sub_3B28

sub_38B5:
                jsr     sub_3AE2
                jmp     reset

sub_38BB:
                lda     ram_6D
                cmp     #$01
                beq     loc_38D3
                cmp     #$02
                beq     loc_38D3
                brset   6,ram_40,loc_38D3
                bset    2,ram_45
                bset    4,ram_45
                lda     #$9C
                sta     ram_67
                jmp     sub_3AE2

loc_38D3:
                lda     #$07
                jmp     sub_3B28

sub_38D8:
                bset    2,ram_48
                jsr     sub_2A39
                bset    4,ram_B7
                lda     #$01
                cmp     ram_6D
                beq     loc_38F2
                lda     ram_6C
                beq     loc_38ED
                cmp     #$0A
                bcs     loc_38F5

loc_38ED:
                brset   6,ram_40,loc_38F2
                bra     loc_38F8

loc_38F2:
                jmp     loc_392E

loc_38F5:
                jmp     loc_3938

loc_38F8:
                bclr    1,ram_43
                bclr    0,ram_43
                lda     #$02
                sta     ram_6D
                jsr     sub_2929
                bset    0,ram_49
                bclr    2,ram_43
                jsr     sub_4160
                bset    2,ram_45
                bset    3,ram_45
                lda     ram_90
                and     #$10
                sta     ram_90

loc_3914:
                bclr    6,ram_46
                lda     #$20
                sta     ram_BB
                lda     ram_BC
                and     #$F2
                sta     ram_BC
                clra    
                sta     ram_BD
                sta     ram_BE
                sta     ram_BF
                lda     #$5D
                sta     ram_75
                jmp     sub_3AE2

loc_392E:
                bset    6,ram_47
                lda     #$00
                sta     ram_020C
                jmp     loc_3914

loc_3938:
                bra     loc_392E

loc_393A:
                lda     ram_01E0
                and     #$F0
                cmp     #$50
                beq     loc_3948

loc_3943:
                lda     #$06
                jmp     sub_3B28

loc_3948:
                clra    
                sta     ram_8B

loc_394B:
                ldx     #$11
                stx     PORTE
                jsr     sub_4001
                sta     ram_B5
                brclr   4,ram_B5,loc_3967
                ldx     #$12
                stx     PORTE
                jsr     sub_4001
                ldx     ram_8B
                sta     ram_0230,x
                inc     ram_8B
                bra     loc_394B

loc_3967:
                lda     ram_01E0
                and     #$0F
                sta     ram_88
                lsla    
                add     ram_88
                tax     
                jsr     tbl_397A,x
                jsr     sub_3AD5
                bra     loc_3943

;--- dispatch table, 8 entries ---------------------------------------
tbl_397A:
                jmp     sub_3A09
                jmp     sub_3A10
                jmp     sub_3A2D
                jmp     sub_3A4D
                jmp     sub_3A70
                jmp     sub_3A96
                jmp     sub_3ABF
                jmp     sub_3AD1

dat_3992:
                db      $4C,$69,$63,$65,$6E,$73,$65,$64
                db      $20,$62,$79

dat_399D:
                db      $53,$6F,$6E,$79

dat_39A1:
                db      $43,$6F,$6D,$70,$75,$74,$65,$72

dat_39A9:
                db      $45,$6E,$74,$65,$72,$74,$61,$69
                db      $6E,$6D,$65,$6E,$74,$6F,$66,$20
                db      $41,$6D,$65,$72,$69,$63,$61,$09
                db      $09,$3B,$66,$6F,$72,$20,$4E,$6F
                db      $72,$74,$68,$20,$41,$6D,$65,$72
                db      $69,$63,$61,$20,$61,$72,$65,$61

dat_39D9:
                db      $28,$45,$75,$72,$6F,$70,$65,$29
                db      $09,$09,$3B,$66,$6F,$72,$20,$45
                db      $75,$72,$6F,$70,$65,$20,$61,$72
                db      $65,$61,$49,$6E,$63,$2E,$09,$09
                db      $09,$3B,$66,$6F,$72,$20,$4A,$61
                db      $70,$61,$6E,$20,$61,$72,$65,$61

sub_3A09:
                lda     ram_8B
                bne     loc_3A0F
                bset    0,ram_9F

loc_3A0F:
                rts     

sub_3A10:
                lda     ram_8B
                cmp     #$0B
                bne     loc_3A2A
                clrx    

loc_3A17:
                lda     dat_3992,x
                cmp     ram_0230,x
                bne     loc_3A2A
                incx    
                cpx     #$0B
                bne     loc_3A17
                brclr   0,ram_9F,loc_3A2A
                bset    1,ram_9F
                rts     

loc_3A2A:
                jmp     sub_3AD1

sub_3A2D:
                lda     ram_8B
                cmp     #$04
                bne     loc_3A4A
                clrx    

loc_3A34:
                lda     dat_399D,x
                cmp     ram_0230,x
                bne     loc_3A4A
                incx    
                cpx     #$04
                bne     loc_3A34
                brclr   0,ram_9F,loc_3A4A
                brclr   1,ram_9F,loc_3A4A
                bset    2,ram_9F
                rts     

loc_3A4A:
                jmp     sub_3AD1

sub_3A4D:
                lda     ram_8B
                cmp     #$08
                bne     loc_3A6D
                clrx    

loc_3A54:
                lda     dat_39A1,x
                cmp     ram_0230,x
                bne     loc_3A6D
                incx    
                cpx     #$08
                bne     loc_3A54
                brclr   0,ram_9F,loc_3A6D
                brclr   1,ram_9F,loc_3A6D
                brclr   2,ram_9F,loc_3A6D
                bset    3,ram_9F
                rts     

loc_3A6D:
                jmp     sub_3AD1

sub_3A70:
                lda     ram_8B
                cmp     #$0D
                bne     loc_3A93
                clrx    

loc_3A77:
                lda     dat_39A9,x
                cmp     ram_0230,x
                bne     loc_3A93
                incx    
                cpx     #$0D
                bne     loc_3A77
                brclr   0,ram_9F,loc_3A93
                brclr   1,ram_9F,loc_3A93
                brclr   2,ram_9F,loc_3A93
                brclr   3,ram_9F,loc_3A93
                bset    4,ram_9F
                rts     

loc_3A93:
                jmp     sub_3AD1

sub_3A96:
                lda     ram_8B
                cmp     #$08
                bne     loc_3ABC
                clrx    

loc_3A9D:
                lda     dat_39D9,x
                cmp     ram_0230,x
                bne     loc_3ABC
                incx    
                cpx     #$08
                bne     loc_3A9D
                brclr   0,ram_9F,loc_3ABC
                brclr   1,ram_9F,loc_3ABC
                brclr   2,ram_9F,loc_3ABC
                brclr   3,ram_9F,loc_3ABC
                brclr   4,ram_9F,loc_3ABC
                bset    5,ram_9F
                rts     

loc_3ABC:
                jmp     sub_3AD1

sub_3ABF:
                lda     ram_8B
                bne     sub_3AD1
                brset   5,ram_9F,loc_3AC8
                bra     sub_3AD1

loc_3AC8:
                bset    7,ram_9F
                lda     ram_9F
                and     #$80
                sta     ram_9F
                rts     

sub_3AD1:
                clra    
                sta     ram_9F
                rts     

; 2 caller(s)
sub_3AD5:
                clra    
                ldx     #$0F

loc_3AD8:
                sta     ram_0230,x
                decx    
                bne     loc_3AD8
                sta     ram_0230
                rts     

; 4 caller(s)
sub_3AE2:
                bsr     sub_3B1A
                lda     ram_BC
                and     #$F2
                sta     ram_BC
                sta     ram_01F0
                ldx     #$17
                stx     PORTE
                jsr     sub_400D

loc_3AF4:
                jsr     sub_3AFD
                jsr     sub_3B0C
                jmp     loc_3FD8

; 2 caller(s)
sub_3AFD:
                lda     ram_B3
                and     #$FD
                sta     ram_B3
                lda     #$02
                ldx     #$0B
                stx     PORTE
                jmp     sub_400D

; 2 caller(s)
sub_3B0C:
                bset    6,ram_BA
                ldx     #$0A
                stx     PORTE
                lda     ram_BA
                jsr     sub_400D
                bclr    6,ram_BA
                rts     

; 25 caller(s)
sub_3B1A:
                bset    5,ram_BA
                ldx     #$0A
                stx     PORTE
                lda     ram_BA
                jsr     sub_400D
                bclr    5,ram_BA
                rts     

sub_3B28:
                ldx     #$00
                stx     ram_020C
                tax     
                lda     dat_3B63,x
                sta     ram_BF
                sta     ram_01F1
                lda     ram_BC
                and     #$F2
                ora     #$01
                sta     ram_BC
                sta     ram_01F0
                jsr     sub_3B6B
                jsr     sub_3AFD
                jsr     sub_3B0C
                jmp     loc_3FEA

; 5 caller(s)
sub_3B4D:
                ldx     #$00
                stx     ram_020C
                tax     
                lda     dat_3B63,x
                sta     ram_BE
                lda     ram_BC
                and     #$F2
                sta     ram_BC
                bset    2,ram_BC
                bset    4,ram_47
                rts     

dat_3B63:
                db      $01,$02,$04,$08,$10,$20,$40,$80

; 1 caller(s)
sub_3B6B:
                jsr     sub_3B1A
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                lda     ram_01F1
                jmp     sub_400D

; 1 caller(s)
sub_3B7E:
                jsr     sub_4121
                jmp     reset

; 1 caller(s)
sub_3B84:
                lda     ram_6D
                cmp     #$01
                beq     loc_3B9A
                cmp     #$02
                beq     loc_3B9A
                brset   6,ram_50,loc_3B9A
                brclr   0,ram_6A,loc_3B97
                brclr   0,ram_BB,loc_3B9A

loc_3B97:
                jmp     sub_3F82

loc_3B9A:
                jsr     sub_3F3E
                rts     

loc_3B9E:
                lda     ram_6B
                cmp     #$0D
                bcc     loc_3BC1
                jsr     sub_3CCE
                lda     ram_7D
                bne     loc_3BB2
                lda     ram_7E
                bne     loc_3BB2
                jmp     loc_3C92

loc_3BB2:
                jsr     sub_19E8
                jmp     loc_17DB

loc_3BB8:
                brclr   7,ram_BB,loc_3BBD
                bset    3,PORTC

loc_3BBD:
                lda     #$0D
                sta     ram_6B

loc_3BC1:
                rts     

; 1 caller(s)
sub_3BC2:
                lda     ram_6B
                beq     loc_3BF5
                lda     ram_6B
                cmp     #$0D
                bcs     loc_3BF5
                brset   5,ram_42,loc_3BF5
                brset   6,ram_42,loc_3BF5
                lda     ram_6C
                cmp     #$0A
                beq     loc_3BDD
                cmp     #$0C
                beq     loc_3BDD
                rts     

loc_3BDD:
                brclr   0,ram_41,loc_3BF5
                jsr     sub_3D65
                brset   3,ram_42,loc_3BF6
                lda     ram_7D
                ora     ram_7E
                ora     ram_7F
                beq     loc_3BF6
                lda     #$01
                sta     ram_7A
                jmp     loc_1C3D

loc_3BF5:
                rts     

loc_3BF6:
                brclr   3,ram_42,loc_3C0C
                brset   2,ram_42,loc_3BFF
                jmp     loc_3C47

loc_3BFF:
                lda     ram_7D
                bne     loc_3C09
                lda     ram_7E
                bne     loc_3C09
                bra     loc_3C0C

loc_3C09:
                jmp     loc_3C89

loc_3C0C:
                lda     ram_6B
                cmp     #$0E
                bcc     loc_3C25
                brclr   3,ram_42,loc_3C1B
                lda     ram_7F
                cmp     #$03
                bcc     loc_3C4B

loc_3C1B:
                brset   1,ram_43,loc_3C4E
                lda     #$0E
                sta     ram_6B
                jsr     sub_4171

loc_3C25:
                brset   3,ram_42,loc_3C4D
                lda     ram_7F
                cmp     #$01
                bcc     loc_3C4D
                clr     ram_6B
                lda     #$04
                sta     ram_6D
                bclr    1,ram_47
                bset    0,ram_45
                bclr    6,ram_BC
                brset   0,ram_6A,loc_3C42
                bset    7,ram_BC
                bclr    5,ram_BC
                rts     

loc_3C42:
                bset    5,ram_BC
                bclr    7,ram_BC
                rts     

loc_3C47:
                lda     #$0C
                sta     ram_6B

loc_3C4B:
                bset    2,ram_42

loc_3C4D:
                rts     

loc_3C4E:
                bclr    6,ram_BC
                bclr    7,ram_BC
                bclr    5,ram_BC
                lda     #$01
                jsr     sub_4A4D
                lda     #$04
                jsr     sub_4A4D
                lda     #$0C
                sta     ram_6D
                brset   2,ram_42,loc_3C85
                lda     ram_0220
                sta     ram_4D
                lda     ram_0221
                sta     ram_4E
                lda     ram_0222
                sta     ram_4F
                lda     ram_0217
                sta     ram_5D
                lda     ram_0218
                sta     ram_5E
                lda     ram_0219
                sta     ram_5F
                bset    2,ram_42

loc_3C85:
                lda     #$7D
                sta     ram_70

loc_3C89:
                lda     #$01
                sta     ram_6B
                bset    3,ram_40
                jmp     sub_4160

loc_3C92:
                lda     ram_4D
                jsr     sub_4336
                tax     
                jsr     sub_1A4A
                sta     ram_8C
                lda     #$08
                sta     ram_8A
                lda     #$CA
                sta     ram_8B
                jsr     sub_1C49
                lda     ram_7F
                jsr     sub_4336
                ldx     ram_8B
                stx     ram_89
                clrx    

loc_3CB2:
                incx    
                sub     ram_89
                bcc     loc_3CB2
                decx    
                brclr   3,ram_42,loc_3CC2
                cpx     #$01
                bcs     loc_3CCB
                brset   3,ram_42,loc_3CC3

loc_3CC2:
                incx    

loc_3CC3:
                clra    
                sta     ram_7B
                stx     ram_7C
                jmp     loc_1B5D

loc_3CCB:
                jmp     loc_3BB8

; 1 caller(s)
sub_3CCE:
                brclr   6,ram_45,loc_3D0B
                lda     ram_57
                sta     ram_88
                lda     ram_58
                sta     ram_89
                lda     ram_59
                sta     ram_8A
                lda     ram_01CB
                sta     ram_8B
                lda     ram_01CC
                sta     ram_8C
                lda     ram_01CD
                sta     ram_8D
                ldx     #$03
                clc     
                brset   7,ram_45,loc_3CF7
                jsr     sub_42DB
                bra     loc_3D0B

loc_3CF7:
                jsr     sub_42A1
                lda     ram_01FD
                sta     ram_7D
                lda     ram_01FE
                sta     ram_7E
                lda     ram_01FF
                sta     ram_7F
                bra     loc_3D17

loc_3D0B:
                lda     ram_57
                sta     ram_7D
                lda     ram_58
                sta     ram_7E
                lda     ram_59
                sta     ram_7F

loc_3D17:
                lda     ram_7D
                sta     ram_88
                lda     ram_7E
                sta     ram_89
                lda     ram_7F
                sta     ram_8A
                lda     ram_4D
                sta     ram_8B
                lda     ram_4E
                sta     ram_8C
                lda     ram_4F
                sta     ram_8D
                ldx     #$03
                jsr     sub_4391
                jsr     sub_19DB
                bcc     loc_3D51
                lda     ram_4D
                sta     ram_88
                lda     ram_4E
                sta     ram_89
                lda     ram_4F
                sta     ram_8A
                lda     ram_7D
                sta     ram_8B
                lda     ram_7E
                sta     ram_8C
                lda     ram_7F
                sta     ram_8D

loc_3D51:
                clc     
                jsr     sub_42A1
                lda     ram_01FD
                sta     ram_7D
                lda     ram_01FE
                sta     ram_7E
                lda     ram_01FF
                sta     ram_7F
                rts     

; 1 caller(s)
sub_3D65:
                lda     ram_80
                sta     ram_88
                lda     ram_81
                sta     ram_89
                lda     ram_82
                sta     ram_8A
                lda     ram_4D
                sta     ram_8B
                lda     ram_4E
                sta     ram_8C
                lda     ram_4F
                sta     ram_8D
                ldx     #$03
                jsr     sub_4391
                jsr     sub_19DB
                bcc     loc_3DA2
                lda     ram_4D
                sta     ram_88
                lda     ram_4E
                sta     ram_89
                lda     ram_4F
                sta     ram_8A
                lda     ram_0220
                sta     ram_8B
                lda     ram_0221
                sta     ram_8C
                lda     ram_0222
                sta     ram_8D

loc_3DA2:
                clc     
                jsr     sub_42A1
                lda     ram_01FD
                sta     ram_7D
                lda     ram_01FE
                sta     ram_7E
                lda     ram_01FF
                sta     ram_7F
                rts     

; 1 caller(s)
sub_3DB6:
                lda     ram_80
                sta     ram_88
                lda     ram_81
                sta     ram_89
                lda     ram_82
                sta     ram_8A
                lda     ram_57
                sta     ram_8B
                lda     ram_58
                sta     ram_8C
                lda     ram_59
                sta     ram_8D
                ldx     #$03
                jsr     sub_4391
                bclr    7,ram_45
                bcc     loc_3DF1
                bset    7,ram_45
                lda     ram_57
                sta     ram_88
                lda     ram_58
                sta     ram_89
                lda     ram_59
                sta     ram_8A
                lda     ram_80
                sta     ram_8B
                lda     ram_81
                sta     ram_8C
                lda     ram_82
                sta     ram_8D

loc_3DF1:
                clc     
                jsr     sub_42A1
                lda     ram_01FD
                bne     loc_3E13
                lda     ram_01FE
                bne     loc_3E13
                lda     ram_01FD
                sta     ram_01CB
                lda     ram_01FE
                sta     ram_01CC
                lda     ram_01FF
                sta     ram_01CD
                bset    6,ram_45

loc_3E13:
                rts     

; 1 caller(s)
sub_3E14:
                brclr   2,ram_6D,loc_3E5F
                lda     #$0C
                sta     ram_6B
                bset    2,ram_42
                lda     #$20
                sta     ram_6D
                lda     #$7D
                sta     ram_70
                clra    
                sta     ram_88
                sta     ram_89
                lda     #$01
                sta     ram_8A
                lda     ram_0220
                sta     ram_8B
                lda     ram_0221
                sta     ram_8C
                lda     ram_0222
                sta     ram_8D
                clc     
                jsr     sub_42DB
                lda     ram_01FD
                sta     ram_4D
                lda     ram_01FE
                sta     ram_4E
                lda     ram_01FF
                sta     ram_4F
                lda     ram_01FD
                sta     ram_5D
                lda     ram_01FE
                sta     ram_5E
                lda     ram_01FF
                sta     ram_5F

loc_3E5F:
                rts     

; 1 caller(s)
sub_3E60:
                clra    
                sta     ram_A6
                lda     ram_AA
                lsla    
                lsla    
                sta     ram_A7
                bclr    4,ram_A9
                brclr   6,ram_AA,loc_3E70
                bset    4,ram_A9

loc_3E70:
                brset   4,ram_BB,loc_3E9D
                brset   5,ram_BB,loc_3E93
                clra    
                sta     ram_A8
                lda     #$08
                sta     ram_A9
                brset   1,ram_B0,loc_3E88
                lda     ram_A6
                add     #$04
                sta     ram_A6
                bra     loc_3EB1

loc_3E88:
                brclr   2,ram_46,loc_3EDD
                lda     ram_A6
                add     #$0C
                sta     ram_A6
                bra     loc_3EB1

loc_3E93:
                lda     #$24
                sta     ram_A8
                lda     #$09
                sta     ram_A9
                bra     loc_3EB1

loc_3E9D:
                brclr   2,ram_46,loc_3EDD
                brclr   0,ram_B0,loc_3EDD
                lda     ram_A6
                add     #$0C
                sta     ram_A6
                lda     #$18
                sta     ram_A8
                lda     #$09
                sta     ram_A9

loc_3EB1:
                ldx     #$0E
                stx     PORTE
                lda     ram_A6
                jsr     sub_400D
                inc     PORTE
                lda     ram_A7
                jsr     sub_400D
                bclr    7,ram_A9
                brset   3,ram_46,loc_3EC8
                bset    7,ram_A9

loc_3EC8:
                bset    6,ram_A9
                ldx     #$0C
                stx     PORTE
                lda     ram_A8
                jsr     sub_400D
                inc     PORTE
                lda     ram_A9
                jsr     sub_400D
                bset    3,ram_B5
                rts     

loc_3EDD:
                bset    3,ram_BC
                bset    2,ram_BD
                rts     

; 2 caller(s)
sub_3EE2:
                ldx     #$11
                stx     PORTE
                jsr     sub_4001
                sta     ram_B5
                and     #$07
                bne     loc_3F2F
                jsr     sub_3E60
                jsr     sub_3B1A
                lda     ram_BC
                sta     ram_01F0
                brclr   3,ram_47,loc_3F20
                bclr    3,ram_47
                lda     ram_01F0
                and     #$F2
                ora     #$04
                sta     ram_01F0
                lda     #$04
                sta     ram_01F1
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                lda     ram_01F1
                jsr     sub_400D
                bra     loc_3F2A

loc_3F20:
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D

loc_3F2A:
                bclr    0,ram_45
                jsr     sub_3FC6

loc_3F2F:
                rts     

; 1 caller(s)
sub_3F30:
                jsr     sub_4160
                brclr   1,ram_48,loc_3F3B
                bclr    1,ram_48
                jsr     sub_2A39

loc_3F3B:
                bclr    0,ram_48
                rts     

; 7 caller(s)
sub_3F3E:
                brclr   4,ram_B7,loc_3F81
                lda     #$89
                ldx     #$04
                stx     ram_88
                ldx     #$08
                stx     ram_89
                jsr     sub_426E
                ldx     #$03
                stx     PORTE
                lda     #$08
                jsr     sub_400D
                ldx     #$10
                stx     PORTE
                clra    
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                lda     #$0D
                sta     ram_B6
                bclr    4,ram_B7
                ldx     #$07
                stx     PORTE
                lda     ram_B7
                jsr     sub_400D
                ldx     #$03
                stx     PORTE
                lda     ram_B6
                jsr     sub_400D

loc_3F81:
                rts     

; 8 caller(s)
sub_3F82:
                brset   4,ram_B7,loc_3FC5
                lda     #$81
                ldx     #$04
                stx     ram_88
                ldx     #$08
                stx     ram_89
                jsr     sub_426E
                lda     #$0F
                sta     ram_B6
                bset    4,ram_B7
                lda     #$08
                ldx     #$03
                stx     PORTE
                jsr     sub_400D
                ldx     #$10
                stx     PORTE
                clra    
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                inc     PORTE
                jsr     sub_400D
                ldx     #$07
                stx     PORTE
                lda     ram_B7
                jsr     sub_400D
                ldx     #$03
                stx     PORTE
                lda     ram_B6
                jsr     sub_400D

loc_3FC5:
                rts     

; 2 caller(s)
sub_3FC6:
                bset    0,ram_B9
                bclr    1,ram_B9
                bclr    2,ram_B9
                jmp     loc_3FF3

; 1 caller(s)
sub_3FCF:
                bclr    0,ram_B9
                bset    1,ram_B9
                bclr    2,ram_B9
                jmp     loc_3FF3

loc_3FD8:
                bset    0,ram_B9
                bset    1,ram_B9
                bclr    2,ram_B9
                jmp     loc_3FF3

loc_3FE1:
                bclr    0,ram_B9
                bclr    1,ram_B9
                bset    2,ram_B9
                jmp     loc_3FF3

loc_3FEA:
                bset    0,ram_B9
                bclr    1,ram_B9
                bset    2,ram_B9
                jmp     loc_3FF3

loc_3FF3:
                lda     ram_B9
                and     #$07
                ldx     #$16
                stx     PORTE
                jsr     sub_400D
                clr     ram_B9
                rts     

; 29 caller(s)
sub_4001:
                bclr    4,PORTD
                bclr    6,PORTD
                nop     
                lda     PORTA
                bset    6,PORTD
                bset    4,PORTD
                rts     

; 115 caller(s)
sub_400D:
                stx     ram_88
                sei     
                bset    0,SYSCTL
                ldx     #$FF
                stx     PORTA
                bclr    0,SYSCTL
                cli     
                sta     PORTA
                bclr    4,PORTD
                bclr    5,PORTD
                nop     
                bset    5,PORTD
                bset    4,PORTD
                sei     
                bset    0,SYSCTL
                ldx     #$00
                stx     PORTA
                bclr    0,SYSCTL
                cli     
                ldx     ram_88
                rts     

; 1 caller(s)
sub_4031:
                ldx     #$01
                stx     PORTE
                jsr     sub_4001
                sta     ram_B1
                ldx     #$11
                stx     PORTE
                jsr     sub_4001
                sta     ram_B5
                rts     

; 4 caller(s)
sub_4044:
                bcs     loc_404A
                cmp     #$99
                bls     sub_4052

loc_404A:
                nega    
                sub     #$60
                nega    
                bsr     sub_4052
                sec     
                rts     

; 1 caller(s)
sub_4052:
                bhcc    loc_4057
                add     #$06
                rts     

loc_4057:
                add     #$06
                bhcs    loc_405D
                sub     #$06

loc_405D:
                rts     

; 4 caller(s)
sub_405E:
                eor     #$FF
                add     ,x
                eor     #$FF
                bcc     sub_406B
                bsr     sub_406B
                sub     #$60
                sec     
                rts     

; 1 caller(s)
sub_406B:
                bhcc    loc_406F
                sub     #$06

loc_406F:
                rts     

; 3 caller(s)
sub_4070:
                eor     #$FF
                adc     ,x
                eor     #$FF
                bcc     sub_407D
                bsr     sub_407D
                sub     #$60
                sec     
                rts     

; 1 caller(s)
sub_407D:
                bhcc    loc_4081
                sub     #$06

loc_4081:
                rts     

; 4 caller(s)
sub_4082:
                clra    
                sta     ram_6A
                clrx    

loc_4086:
                lda     #$FF
                sta     ram_0100,x
                incx    
                txa     
                cmp     #$CB
                bcs     loc_4086
                rts     

; 2 caller(s)
sub_4092:
                lda     SPSR
                clra    
                sta     SPDR

loc_4097:
                brclr   7,SPSR,loc_4097
                lda     SPDR
                rts     

; 1 caller(s)
sub_409D:
                clra    
                clc     
                brclr   0,PORTC,loc_40A3
                sec     

loc_40A3:
                rora    
                ldx     #$07

loc_40A6:
                bclr    2,PORTC
                clc     
                brclr   0,PORTC,loc_40AD
                sec     

loc_40AD:
                rora    
                bset    2,PORTC
                decx    
                bne     loc_40A6
                sta     ram_88
                bset    2,PORTC
                lda     #$71
                sta     SPCR
                lda     ram_88
                rts     
                db      $AE,$01,$20,$08,$AE,$06,$20,$04

; 3 caller(s)
sub_40C6:
                ldx     #$FF
                bra     sub_40CA

; 1 caller(s)
sub_40CA:
                bclr    7,ram_4B

loc_40CC:
                brclr   7,ram_4B,loc_40CC
                bclr    7,ram_4B
                decx    
                bne     loc_40CC
                rts     

; 5 caller(s)
sub_40D5:
                lda     #$40
                clr     ram_88
                jsr     sub_427C
                lda     #$02

loc_40DE:
                jsr     sub_4B85
                bne     loc_40DE
                rts     

; 2 caller(s)
sub_40E4:
                jsr     sub_4138
                bclr    6,ram_49
                bset    5,ram_49
                bclr    3,ram_49
                brclr   7,ram_4A,loc_40F6
                jsr     sub_467F
                jsr     sub_21FC

loc_40F6:
                brclr   6,ram_4A,loc_40FF
                jsr     sub_4696
                jsr     sub_21D8

loc_40FF:
                rts     

; 2 caller(s)
sub_4100:
                bclr    6,ram_49
                bset    5,ram_49
                jsr     sub_461F
                jsr     sub_4626
                jsr     sub_4650
                jmp     loc_4661

; 2 caller(s)
sub_4110:
                lda     #$D7
                clrx    
                stx     ram_88
                stx     ram_89
                jsr     sub_426E
                lda     #$C6
                clr     ram_88
                jmp     sub_427C

; 8 caller(s)
sub_4121:
                lda     #$E0
                clr     ram_88
                clr     ram_89
                jsr     sub_426E

; 1 caller(s)
sub_412A:
                bset    7,PORTD
                clr     ram_68
                lda     #$00
                jsr     sub_4284
                lda     #$20
                jmp     sub_4284

; 2 caller(s)
sub_4138:
                jsr     sub_49F0
                brset   3,ram_4A,loc_4144
                lda     ram_89
                and     #$FB
                sta     ram_89

loc_4144:
                lda     #$38
                jmp     sub_426E

; 2 caller(s)
sub_4149:
                jsr     sub_49F0
                brset   3,ram_4A,loc_4155
                lda     ram_89
                and     #$FB
                sta     ram_89

loc_4155:
                lda     ram_89
                ora     #$80
                sta     ram_89
                lda     #$38
                jmp     sub_426E

; 8 caller(s)
sub_4160:
                bset    3,ram_40
                lda     ram_B7
                ora     #$20
                sta     ram_B7

loc_4168:
                ldx     #$07
                stx     PORTE
                lda     ram_B7
                jmp     sub_400D

; 6 caller(s)
sub_4171:
                brset   1,ram_40,sub_4160
                brclr   6,ram_50,loc_417A
                brclr   0,ram_6A,sub_4160

loc_417A:
                bclr    3,ram_40
                lda     ram_B7
                and     #$DF
                sta     ram_B7
                bra     loc_4168

; 1 caller(s)
sub_4184:
                brset   1,ram_42,loc_418C
                lda     #$01
                sta     ram_01FA

loc_418C:
                lda     ram_01F9
                jsr     sub_43DB
                bcc     loc_419A
                lda     ram_01C7
                sta     ram_01F9

loc_419A:
                lda     ram_01F9
                sta     ram_0211
                lda     ram_01FA
                sta     ram_0212
                clra    
                sta     ram_0213
                sta     ram_0214
                bset    0,ram_42
                bclr    2,ram_42

loc_41B1:
                lda     #$7D
                sta     ram_70
                clra    
                sta     ram_63
                lda     #$01
                sta     ram_6B
                clra    
                cmp     ram_6C
                bne     loc_41C4
                jsr     sub_41D3

loc_41C4:
                jmp     sub_4160

; 2 caller(s)
sub_41C7:
                bset    2,ram_42
                bclr    0,ram_42
                bclr    1,ram_42
                lda     #$0C
                sta     ram_6D
                bra     loc_41B1

; 4 caller(s)
sub_41D3:
                brset   3,ram_41,loc_41DF
                lda     ram_6D
                cmp     #$01
                beq     loc_41F8
                brset   0,ram_40,loc_41F8

loc_41DF:
                lda     #$BB
                sta     ram_72
                jsr     sub_40D5
                jsr     sub_4121
                lda     #$2B
                sta     ram_61
                bclr    7,PORTD
                lda     #$01
                sta     ram_6C
                lda     #$02
                jmp     sub_4284

loc_41F8:
                rts     

; 6 caller(s)
sub_41F9:
                brset   6,ram_42,loc_4228
                jsr     sub_40D5
                clra    
                sta     ram_6B
                sta     ram_7A
                sta     ram_42
                jsr     sub_4160
                lda     ram_6C
                cmp     #$06
                bcs     loc_4225
                cmp     #$08
                beq     loc_4217
                cmp     #$09
                bne     loc_421A

loc_4217:
                jsr     sub_40E4

loc_421A:
                lda     ram_6C
                cmp     #$10
                bcc     loc_4224
                lda     #$10
                sta     ram_6C

loc_4224:
                rts     

loc_4225:
                jmp     sub_235F

loc_4228:
                clra    
                sta     ram_7B
                jmp     loc_2587

; 2 caller(s)
sub_422E:
                jsr     sub_4244
                lda     ram_0101,x
                sta     ram_01FB
                lda     ram_0100,x
                sta     ram_01FC
                lda     ram_01FC
                ldx     ram_01FB
                rts     

; 4 caller(s)
sub_4244:
                jsr     sub_4336
                deca    
                lsla    
                tax     
                rts     

; 5 caller(s)
sub_424B:
                lda     #$E6
                brclr   3,ram_41,loc_4255
                brclr   4,ram_41,loc_4255
                lda     #$EE

loc_4255:
                clr     ram_88
                clr     ram_89
                jmp     sub_426E

; 2 caller(s)
sub_425C:
                sta     ram_8B
                lda     ram_8A
                bsr     sub_428E
                lda     ram_89
                bsr     sub_428E
                lda     ram_88
                bsr     sub_428E
                lda     ram_8B
                bra     sub_4284

; 41 caller(s)
sub_426E:
                sta     ram_8A
                lda     ram_89
                bsr     sub_428E
                lda     ram_88
                bsr     sub_428E
                lda     ram_8A
                bra     sub_4284

; 10 caller(s)
sub_427C:
                sta     ram_8A
                lda     ram_88
                bsr     sub_428E
                lda     ram_8A

; 58 caller(s)
sub_4284:
                bsr     sub_428E
                bclr    2,PORTD
                nop     
                nop     
                nop     
                bset    2,PORTD
                rts     

; 18 caller(s)
sub_428E:
                ldx     #$07

loc_4290:
                bclr    3,PORTD
                lsra    
                bcc     loc_4299
                bset    1,PORTD
                bra     loc_429B

loc_4299:
                bclr    1,PORTD

loc_429B:
                bset    3,PORTD
                decx    
                bpl     loc_4290
                rts     

; 8 caller(s)
sub_42A1:
                lda     ram_8A
                ldx     #$8D
                jsr     sub_4070
                bcc     loc_42B4
                ldx     #$25
                stx     ram_8D
                ldx     #$8D
                jsr     sub_405E
                sec     

loc_42B4:
                sta     ram_01FF
                bra     loc_42BA
                db      $98

loc_42BA:
                lda     ram_89
                ldx     #$8C
                jsr     sub_4070
                bcc     loc_42CD
                ldx     #$40
                stx     ram_8C
                ldx     #$8C
                jsr     sub_405E
                sec     

loc_42CD:
                sta     ram_01FE
                lda     ram_88
                ldx     #$8B
                jsr     sub_4070
                sta     ram_01FD
                rts     

; 5 caller(s)
sub_42DB:
                lda     ram_8A
                adc     ram_8D
                jsr     sub_4044
                bcs     loc_42E8
                cmp     #$75
                bcs     loc_42F7

loc_42E8:
                ldx     #$75
                stx     ram_8A
                ldx     #$8A
                jsr     sub_405E
                sec     
                sta     ram_01FF
                bra     loc_42FE

loc_42F7:
                clc     
                sta     ram_01FF
                bra     loc_42FE
                db      $98

loc_42FE:
                lda     ram_89
                adc     ram_8C
                jsr     sub_4044
                bcs     loc_430B
                cmp     #$60
                bcs     loc_431A

loc_430B:
                ldx     #$60
                stx     ram_8C
                ldx     #$8C
                jsr     sub_405E
                sec     
                sta     ram_01FE
                bra     loc_431E

loc_431A:
                clc     
                sta     ram_01FE

loc_431E:
                lda     ram_88
                adc     ram_8B
                jsr     sub_4044
                sta     ram_01FD
                rts     

; 2 caller(s)
sub_4329:
                sec     
                adc     #$00
                jsr     sub_4044
                rts     
                db      $AE,$01,$CD,$40,$5E,$81

; 9 caller(s)
sub_4336:
                stx     ram_01FC
                tax     
                and     #$0F
                sta     ram_01FB
                txa     
                lsra    
                lsra    
                lsra    
                lsra    
                ldx     #$0A
                mul     
                add     ram_01FB
                ldx     ram_01FC
                rts     
                db      $CF,$01,$FC,$5F,$A1,$63,$23,$06
                db      $A0,$C8,$24,$02,$AB,$64,$44,$56
                db      $44,$56,$44,$56,$A0,$0A,$24,$02
                db      $AB,$0A,$59,$49,$A0,$0A,$24,$02
                db      $AB,$0A,$59,$49,$A0,$0A,$24,$02
                db      $AB,$0A,$59,$49,$A0,$0A,$24,$02
                db      $AB,$0A,$59,$58,$58,$58,$58,$CF
                db      $01,$FB,$AA,$F0,$C8,$01,$FB,$CE
                db      $01,$FC,$81

; 7 caller(s)
sub_4391:
                lda     ram_88
                cmp     ram_8B
                bne     loc_43A1
                lda     ram_89
                cmp     ram_8C
                bne     loc_43A1
                lda     ram_8A
                cmp     ram_8D

loc_43A1:
                rts     

; 2 caller(s)
sub_43A2:
                lda     #$01
                brclr   7,ram_40,loc_43AA
                lda     ram_01C6

loc_43AA:
                rts     

; 1 caller(s)
sub_43AB:
                lda     #$99
                brclr   7,ram_40,loc_43B3
                lda     ram_01C7

loc_43B3:
                rts     
                db      $C6,$01,$FA,$0A,$6D,$03,$C6,$02
                db      $12,$81,$C6,$01,$F9,$0A,$6D,$0A
                db      $C6,$02,$11,$A1,$AA,$26,$03,$CC
                db      $43,$AB,$81,$A6,$0C,$4A,$26,$FD
                db      $0E,$01,$02,$98,$81,$99,$81

; 1 caller(s)
sub_43DB:
                sta     ram_88
                jsr     sub_43A2
                cmp     ram_88
                bhi     loc_43EF
                jsr     sub_43AB
                cmp     ram_88
                bcs     loc_43EF
                clc     
                lda     ram_88
                rts     

loc_43EF:
                sec     
                lda     ram_88
                rts     

; 5 caller(s)
sub_43F3:
                lda     #$04
                jmp     sub_3B4D

; 1 caller(s)
sub_43F8:
                brclr   3,ram_42,loc_4400
                jsr     sub_4413
                bra     loc_4403

loc_4400:
                jsr     sub_4484

loc_4403:
                brset   6,ram_41,loc_4409
                brset   7,ram_BB,loc_4412

loc_4409:
                lsra    
                lsra    
                lsra    
                sta     ram_88
                bne     loc_4412
                lda     #$01

loc_4412:
                rts     

; 1 caller(s)
sub_4413:
                lda     ram_7D
                lsra    
                lsra    
                lsra    
                lsra    
                and     #$0F
                sta     ram_88
                lda     ram_57
                lsra    
                lsra    
                lsra    
                lsra    
                and     #$0F
                sta     ram_89
                lsla    
                lsla    
                lsla    
                add     ram_89
                add     ram_88
                tax     
                lda     dat_4433,x
                rts     

dat_4433:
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

; 1 caller(s)
sub_4484:
                lda     ram_7D
                lsra    
                lsra    
                lsra    
                lsra    
                and     #$0F
                sta     ram_88
                lda     ram_5D
                lsra    
                lsra    
                lsra    
                lsra    
                and     #$0F
                sta     ram_89
                lsla    
                lsla    
                lsla    
                add     ram_89
                add     ram_88
                tax     
                lda     dat_44A4,x
                rts     

dat_44A4:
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

; 1 caller(s)
sub_44F5:
                brclr   6,ram_48,loc_4520
                jsr     sub_4545
                bcs     loc_4502
                jsr     sub_45A5
                bcs     loc_451D

loc_4502:
                bset    4,ram_46
                bset    3,ram_48
                bclr    6,ram_48
                bclr    4,ram_49
                lda     ram_0105
                sta     ram_0231
                tax     
                decx    
                lda     ram_0110,x
                sta     ram_0108
                clra    
                sta     ram_0105
                rts     

loc_451D:
                jmp     sub_45EF

loc_4520:
                jsr     sub_456C
                bcs     loc_452A
                jsr     sub_45AF
                bcc     loc_451D

loc_452A:
                bset    4,ram_46
                bset    4,ram_48
                bset    6,ram_48
                bclr    4,ram_49
                lda     ram_0105
                sta     ram_0232
                tax     
                decx    
                lda     ram_0130,x
                sta     ram_0109
                clra    
                sta     ram_0105
                rts     

; 1 caller(s)
sub_4545:
                lda     ram_01CF
                brclr   5,ram_48,loc_454F
                add     #$06
                bra     loc_4551

loc_454F:
                add     #$0C

loc_4551:
                bcc     loc_4568
                brset   5,ram_48,loc_4562
                bset    3,ram_48
                bclr    6,ram_48
                bclr    4,ram_49
                sec     
                lda     ram_01CF
                bra     loc_4568

loc_4562:
                bset    4,ram_49
                bclr    5,ram_48
                clc     
                clra    

loc_4568:
                sta     ram_01CF
                rts     

; 1 caller(s)
sub_456C:
                lda     ram_01CF
                brset   5,ram_48,loc_4576
                sub     #$06
                bra     loc_4578

loc_4576:
                sub     #$0C

loc_4578:
                bcc     loc_45A1
                brclr   5,ram_48,loc_4589
                bset    4,ram_48
                bset    6,ram_48
                bclr    4,ram_49
                sec     
                lda     ram_01CF
                bra     loc_45A1

loc_4589:
                bset    1,ram_46
                bset    4,ram_49
                bset    5,ram_48
                lda     #$01
                sta     ram_010E
                clra    
                sta     ram_0100
                sta     ram_0101
                sta     ram_0107
                sub     #$0C
                clc     

loc_45A1:
                sta     ram_01CF
                rts     

; 1 caller(s)
sub_45A5:
                sec     
                brset   5,ram_48,loc_45AE
                lda     ram_01CF
                cmp     #$A9

loc_45AE:
                rts     

; 1 caller(s)
sub_45AF:
                clc     
                brclr   5,ram_48,loc_45B8
                lda     ram_01CF
                cmp     #$57

loc_45B8:
                rts     

; 1 caller(s)
sub_45B9:
                lda     ram_0100
                cmp     ram_0230
                bcc     loc_45C4
                sta     ram_0230

loc_45C4:
                rts     

; 1 caller(s)
sub_45C5:
                lda     ram_0230
                add     #$0A
                cmp     ram_0100
                bcc     loc_45EE
                bclr    4,ram_49
                brclr   6,ram_48,loc_45E0
                bset    3,ram_48
                bclr    6,ram_48
                lda     ram_0105
                sta     ram_0231
                bra     loc_45EA

loc_45E0:
                bset    4,ram_48
                bset    6,ram_48
                lda     ram_0105
                sta     ram_0232

loc_45EA:
                clra    
                sta     ram_0105

loc_45EE:
                rts     

; 2 caller(s)
sub_45EF:
                lda     ram_01CF
                lsla    
                sta     ram_89
                lda     ram_01CE
                rola    
                and     #$01
                brclr   5,ram_48,loc_4600
                ora     #$02

loc_4600:
                ora     #$F4
                sta     ram_88
                lda     #$34
                jmp     sub_426E

loc_4609:
                lda     #$3A
                ldx     #$40
                stx     ram_88
                clrx    
                stx     ram_89
                jmp     sub_426E

; 1 caller(s)
sub_4615:
                lda     #$3A
                clrx    
                stx     ram_88
                stx     ram_89
                jmp     sub_426E

; 1 caller(s)
sub_461F:
                bclr    3,ram_4A
                bclr    7,ram_4A
                jmp     sub_467F

; 2 caller(s)
sub_4626:
                bclr    2,ram_4A
                bclr    6,ram_4A
                bclr    1,ram_46
                bclr    4,ram_46
                lda     #$FF
                sta     ram_0108
                sta     ram_0109
                bclr    4,ram_49
                bclr    3,ram_48
                bclr    4,ram_48
                bclr    5,ram_48
                bset    6,ram_48
                bset    5,ram_49
                bclr    7,ram_49
                bclr    7,ram_48
                jsr     sub_4615
                clra    
                sta     ram_0105
                jmp     loc_468B

; 1 caller(s)
sub_4650:
                bclr    1,ram_4A
                bclr    5,ram_4A
                lda     #$34
                ldx     #$13
                stx     ram_88
                ldx     #$30
                stx     ram_89
                jmp     sub_426E

loc_4661:
                bclr    0,ram_4A
                bclr    4,ram_4A
                lda     #$34
                ldx     #$23
                stx     ram_88
                ldx     #$30
                stx     ram_89
                jsr     sub_426E
                lda     #$34
                ldx     #$07
                stx     ram_88
                ldx     #$30
                stx     ram_89
                jmp     sub_426E

; 1 caller(s)
sub_467F:
                lda     #$34
                ldx     #$F0
                stx     ram_88
                clrx    
                stx     ram_89
                jmp     sub_426E

loc_468B:
                bclr    5,ram_48
                clrx    
                stx     ram_01CE
                stx     ram_01CF
                bra     loc_46A1

; 1 caller(s)
sub_4696:
                bclr    5,ram_48
                clrx    
                stx     ram_01CE
                ldx     #$10
                stx     ram_01CF

loc_46A1:
                jsr     sub_45EF
                jmp     loc_4609

loc_46A7:
                lda     #$3C
                sta     ram_010F
                bclr    5,ram_49
                bset    3,ram_49
                rts     

; 1 caller(s)
sub_46B1:
                lda     #$31
                sta     SPCR
                bset    2,PORTC
                lda     #$81
                ldx     #$24
                stx     ram_88
                clrx    
                stx     ram_89
                jsr     sub_426E
                jsr     sub_409D
                sta     ram_0102
                jsr     sub_4092
                sta     ram_88
                and     #$07
                sta     ram_0103
                lda     ram_88
                and     #$38
                ldx     #$03

loc_46D9:
                lsra    
                decx    
                bne     loc_46D9
                sta     ram_0104
                lda     #$31
                sta     SPCR
                bset    2,PORTC
                lda     #$02

loc_46E8:
                bclr    2,PORTC
                bset    2,PORTC
                deca    
                bne     loc_46E8
                bset    2,PORTC
                lda     #$71
                sta     SPCR
                rts     

loc_46F6:
                lda     ram_0102
                cmp     ram_0100
                bcc     loc_4701
                sta     ram_0100

loc_4701:
                rts     

loc_4702:
                lda     ram_0107
                inca    
                sta     ram_0107
                lda     ram_0102
                add     ram_0100
                sta     ram_0100
                bcc     loc_471B
                lda     ram_0101
                inca    
                sta     ram_0101

loc_471B:
                rts     

; 1 caller(s)
sub_471C:
                lda     ram_0100
                sta     ram_8B
                lda     ram_0101
                sta     ram_8A
                lda     ram_0107
                sta     ram_8C
                jsr     sub_1C49
                lda     ram_8B
                sta     ram_0100
                lda     ram_0100
                ldx     ram_0105
                brset   5,ram_48,loc_4741
                sta     ram_0110,x
                bra     loc_4744

loc_4741:
                sta     ram_0130,x

loc_4744:
                incx    
                stx     ram_0105
                rts     

loc_4749:
                jsr     sub_4944
                sta     ram_0233
                jsr     sub_4976
                sta     ram_0234
                jsr     sub_478A
                sta     ram_023C
                sta     ram_8A
                sta     ram_88
                lda     ram_0233
                sta     ram_89
                jsr     sub_479F
                cmp     #$FF
                beq     loc_4783
                lda     ram_0234
                sta     ram_89
                lda     ram_8A
                sta     ram_88
                jsr     sub_47D3
                cmp     #$FF
                beq     loc_4783
                jsr     sub_485C
                jsr     sub_4803
                bra     loc_4786

loc_4783:
                jsr     sub_48D5

loc_4786:
                sta     ram_0237
                rts     

; 1 caller(s)
sub_478A:
                jsr     sub_492E
                brset   4,ram_46,loc_4793
                add     #$0A
                rts     

loc_4793:
                lda     ram_0108
                cmp     ram_0109
                bcs     loc_479E
                lda     ram_0109

loc_479E:
                rts     

; 1 caller(s)
sub_479F:
                lda     ram_89
                and     #$7F
                tax     
                lda     ram_89
                and     #$80
                beq     loc_47BD

loc_47AA:
                lda     ram_0130,x
                cmp     ram_88
                bcc     loc_47B6
                decx    
                bpl     loc_47AA
                bra     loc_47BC

loc_47B6:
                txa     
                ora     #$80
                tax     
                bra     loc_47CC

loc_47BC:
                clrx    

loc_47BD:
                lda     ram_0110,x
                cmp     ram_88
                bcc     loc_47CC
                incx    
                cpx     ram_0231
                bcs     loc_47BD
                ldx     #$FF

loc_47CC:
                stx     ram_0235
                lda     ram_0235
                rts     

; 1 caller(s)
sub_47D3:
                lda     ram_89
                and     #$7F
                tax     
                lda     ram_89
                and     #$80
                bne     loc_47E9

loc_47DE:
                lda     ram_0110,x
                cmp     ram_88
                bcc     loc_47FC
                decx    
                bpl     loc_47DE
                clrx    

loc_47E9:
                lda     ram_0130,x
                cmp     ram_88
                bcc     loc_47F8
                incx    
                cpx     ram_0232
                bcs     loc_47E9
                ldx     #$FF

loc_47F8:
                txa     
                ora     #$80
                tax     

loc_47FC:
                stx     ram_0236
                lda     ram_0236
                rts     

; 1 caller(s)
sub_4803:
                bclr    4,ram_40
                lda     ram_0235
                and     #$80
                bne     loc_4815
                lda     ram_0236
                and     #$80
                beq     loc_483C
                bra     loc_481C

loc_4815:
                lda     ram_0236
                and     #$80
                bne     loc_4845

loc_481C:
                lda     ram_0236
                and     #$7F
                inca    
                sta     ram_88
                lda     ram_0235
                and     #$7F
                sta     ram_89
                cmp     ram_88
                bcs     loc_4833
                sub     ram_88
                bra     loc_4839

loc_4833:
                lda     ram_88
                sub     ram_89
                bset    4,ram_40

loc_4839:
                lsra    
                bra     loc_4856

loc_483C:
                lda     ram_0235
                add     ram_0236
                lsra    
                bra     loc_4856

loc_4845:
                bset    4,ram_40
                lda     ram_0236
                and     #$7F
                sta     ram_88
                lda     ram_0235
                and     #$7F
                add     ram_88
                lsra    

loc_4856:
                brclr   4,ram_40,loc_485B
                ora     #$80

loc_485B:
                rts     

; 1 caller(s)
sub_485C:
                bclr    4,ram_40
                lda     ram_0235
                and     #$80
                bne     loc_486E
                lda     ram_0236
                and     #$80
                beq     loc_489D
                bra     loc_4875

loc_486E:
                lda     ram_0236
                and     #$80
                bne     loc_48B0

loc_4875:
                lda     ram_0236
                and     #$7F
                inca    
                ldx     #$0C
                mul     
                sta     ram_88
                lda     ram_0235
                and     #$7F
                ldx     #$0C
                mul     
                sta     ram_89
                cmp     ram_88
                bcs     loc_4893
                sub     ram_88
                lsra    
                bra     loc_48C8

loc_4893:
                lda     ram_88
                sub     ram_89
                bset    4,ram_40
                lsra    
                nega    
                bra     loc_48C8

loc_489D:
                lda     ram_0235
                ldx     #$0C
                mul     
                sta     ram_88
                lda     ram_0236
                ldx     #$0C
                mul     
                add     ram_88
                rora    
                bra     loc_48C8

loc_48B0:
                bset    4,ram_40
                lda     ram_0236
                and     #$7F
                ldx     #$0C
                mul     
                sta     ram_88
                lda     ram_0235
                and     #$7F
                ldx     #$0C
                mul     
                add     ram_88
                rora    
                nega    

loc_48C8:
                sta     ram_AF
                clra    
                sta     ram_AE
                brclr   4,ram_40,loc_48D4
                lda     #$01
                sta     ram_AE

loc_48D4:
                rts     

; 1 caller(s)
sub_48D5:
                bclr    4,ram_40
                lda     ram_0233
                and     #$80
                bne     loc_48E7
                lda     ram_0234
                and     #$80
                beq     loc_490E
                bra     loc_48EE

loc_48E7:
                lda     ram_0234
                and     #$80
                bne     loc_4917

loc_48EE:
                lda     ram_0234
                and     #$7F
                inca    
                sta     ram_88
                lda     ram_0233
                and     #$7F
                sta     ram_89
                cmp     ram_88
                bcs     loc_4905
                sub     ram_88
                bra     loc_490B

loc_4905:
                lda     ram_88
                sub     ram_89
                bset    4,ram_40

loc_490B:
                lsra    
                bra     loc_4928

loc_490E:
                lda     ram_0233
                add     ram_0234
                lsra    
                bra     loc_4928

loc_4917:
                bset    4,ram_40
                lda     ram_0234
                and     #$7F
                sta     ram_88
                lda     ram_0233
                and     #$7F
                add     ram_88
                lsra    

loc_4928:
                brclr   4,ram_40,loc_492D
                ora     #$80

loc_492D:
                rts     

; 1 caller(s)
sub_492E:
                lda     ram_0233
                and     #$7F
                tax     
                lda     ram_0233
                and     #$80
                bne     loc_4940
                lda     ram_0110,x
                bra     loc_4943

loc_4940:
                lda     ram_0130,x

loc_4943:
                rts     

; 1 caller(s)
sub_4944:
                ldx     ram_0232
                decx    
                lda     #$FF
                sta     ram_88

loc_494C:
                lda     ram_0130,x
                cmp     ram_88
                beq     loc_4955
                bcc     loc_495C

loc_4955:
                sta     ram_88
                txa     
                ora     #$80
                sta     ram_89

loc_495C:
                decx    
                bpl     loc_494C
                clrx    

loc_4960:
                lda     ram_0110,x
                cmp     ram_88
                beq     loc_4969
                bcc     loc_496D

loc_4969:
                sta     ram_88
                stx     ram_89

loc_496D:
                incx    
                cpx     ram_0231
                bcs     loc_4960
                lda     ram_89
                rts     

; 1 caller(s)
sub_4976:
                ldx     ram_0231
                decx    
                lda     #$FF
                sta     ram_88

loc_497E:
                lda     ram_0110,x
                cmp     ram_88
                beq     loc_4987
                bcc     loc_498B

loc_4987:
                sta     ram_88
                stx     ram_89

loc_498B:
                decx    
                bpl     loc_497E
                clrx    

loc_498F:
                lda     ram_0130,x
                cmp     ram_88
                beq     loc_4998
                bcc     loc_499F

loc_4998:
                sta     ram_88
                txa     
                ora     #$80
                sta     ram_89

loc_499F:
                incx    
                cpx     ram_0232
                bcs     loc_498F
                lda     ram_89
                rts     

; 1 caller(s)
sub_49A8:
                jsr     sub_44F5
                bclr    4,ram_40
                lda     ram_0237
                and     #$7F
                sta     ram_88
                lda     ram_0237
                and     #$80
                bne     loc_49CE
                brset   5,ram_48,loc_49E3
                lda     ram_88
                ldx     #$0C
                mul     
                sta     ram_88
                lda     ram_01CF
                cmp     ram_88
                bcs     loc_49E3
                bra     loc_49E1

loc_49CE:
                brclr   5,ram_48,loc_49E1
                lda     ram_88
                inca    
                ldx     #$0C
                mul     
                nega    
                sta     ram_88
                lda     ram_01CF
                cmp     ram_88
                bcs     loc_49E3

loc_49E1:
                bset    4,ram_40

loc_49E3:
                rts     

; 1 caller(s)
sub_49E4:
                lda     #$3F
                clrx    
                stx     ram_88
                ldx     #$08
                stx     ram_89
                jmp     sub_426E

; 9 caller(s)
sub_49F0:
                ldx     #$14
                stx     ram_88
                ldx     #$0E
                stx     ram_89
                rts     

; 1 caller(s)
sub_49F9:
                sta     ram_8E
                lda     #$34
                ldx     #$98
                stx     ram_88
                ldx     ram_8E
                lslx    
                lslx    
                lslx    
                lslx    
                stx     ram_89
                clrx    
                stx     ram_8A
                jmp     sub_425C

; 1 caller(s)
sub_4A0F:
                jmp     loc_4E59
                db      $A6,$81,$AE,$20,$BF,$88,$5F,$BF
                db      $89,$CD,$42,$6E,$A6,$31,$B7,$0A
                db      $14,$02,$CD,$40,$9D,$CD,$40,$92
                db      $CD,$40,$92,$B7,$88,$CD,$40,$92
                db      $B7,$89,$BE,$88,$B6,$89,$A4,$0F
                db      $27,$02,$AE,$FF,$BF,$8F,$A6,$81
                db      $5F,$BF,$88,$BF,$89,$CD,$42,$6E
                db      $B6,$8F,$81

; 7 caller(s)
sub_4A4D:
                cmp     ram_020C
                bne     loc_4A5B
                lda     #$00
                sta     ram_020C
                bset    6,ram_47
                bclr    7,ram_47

loc_4A5B:
                rts     

; 1 caller(s)
sub_4A5C:
                brclr   6,ram_47,loc_4A80
                ldx     #$11
                stx     PORTE
                jsr     sub_4001
                and     #$07
                bne     loc_4A80
                bclr    2,ram_48
                bclr    6,ram_47
                jsr     sub_3B1A
                brset   7,ram_47,loc_4A81
                lda     ram_BC
                ldx     #$17
                stx     PORTE
                jsr     sub_400D
                jmp     sub_3FCF

loc_4A80:
                rts     

loc_4A81:
                bclr    7,ram_47
                brset   7,ram_90,loc_4A98
                brset   6,ram_90,loc_4A98
                lda     ram_BC
                sta     ram_01F0
                clra    
                sta     ram_01F1
                jsr     sub_4AB4
                jmp     sub_3FCF

loc_4A98:
                lda     ram_BC
                and     #$F2
                sta     ram_BC
                bset    3,ram_BC
                lda     ram_BC
                sta     ram_01F0
                lda     ram_90
                and     #$FE
                sta     ram_BD
                sta     ram_01F1
                jsr     sub_4AB4
                jmp     loc_3FEA

; 2 caller(s)
sub_4AB4:
                lda     ram_91
                sta     ram_01F2
                lda     ram_92
                sta     ram_01F3
                lda     ram_01D0
                sta     ram_01F4
                lda     ram_01D1
                sta     ram_01F5
                lda     ram_01D2
                sta     ram_01F6
                lda     ram_01D3
                sta     ram_01F7
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                lda     ram_01F1
                jsr     sub_400D
                lda     ram_01F2
                jsr     sub_400D
                lda     ram_01F3
                jsr     sub_400D
                lda     ram_01F4
                jsr     sub_400D
                lda     ram_01F5
                jsr     sub_400D
                lda     ram_01F6
                jsr     sub_400D
                lda     ram_01F7
                jsr     sub_400D
                rts     

; 4 caller(s)
sub_4B0B:
                bset    5,ram_47
                rts     

; 1 caller(s)
sub_4B0E:
                brclr   5,ram_47,loc_4B35
                ldx     #$11
                stx     PORTE
                jsr     sub_4001
                sta     ram_B5
                and     #$07
                bne     loc_4B35
                bclr    5,ram_47
                jsr     sub_3B1A
                lda     ram_BC
                sta     ram_01F0
                ldx     #$17
                stx     PORTE
                lda     ram_01F0
                jsr     sub_400D
                jmp     loc_3FE1

loc_4B35:
                rts     

; 1 caller(s)
sub_4B36:
                brclr   4,ram_47,loc_4B84
                ldx     #$11
                stx     PORTE
                jsr     sub_4001
                sta     ram_B5
                and     #$07
                bne     loc_4B84
                bclr    4,ram_47
                bclr    2,ram_48
                lda     ram_BC
                and     #$0D
                beq     loc_4B84
                brclr   3,ram_BC,loc_4B58
                lda     ram_BD
                sta     ram_01F1

loc_4B58:
                brclr   2,ram_BC,loc_4B60
                lda     ram_BE
                sta     ram_01F1

loc_4B60:
                brclr   0,ram_BC,loc_4B68
                lda     ram_BF
                sta     ram_01F1

loc_4B68:
                jsr     sub_3B1A
                lda     ram_BC
                sta     ram_01F0
                ldx     #$17
                stx     PORTE
                jsr     sub_400D
                lda     ram_01F1
                ldx     #$17
                stx     PORTE
                jsr     sub_400D
                jmp     loc_3FEA

loc_4B84:
                rts     

; 5 caller(s)
sub_4B85:
                nop     
                deca    
                bne     sub_4B85
                rts     

irq_ignore:
                rti     

; 1 caller(s)
sub_4B8B:
                lda     ram_88
                and     #$20
                bne     loc_4BA0
                lda     ram_88
                and     #$02
                bne     loc_4BB7
                lda     ram_88
                and     #$0C
                beq     loc_4BB7
                jmp     loc_4BAB

loc_4BA0:
                jsr     sub_4BBF
                sta     ram_88
                jsr     sub_4BBF
                sta     ram_89
                rts     

loc_4BAB:
                clrx    
                jsr     sub_4BC1
                sta     ram_88
                jsr     sub_4BBF
                sta     ram_89
                rts     

loc_4BB7:
                clr     ram_88
                jsr     sub_4BBF
                sta     ram_89
                rts     

; 4 caller(s)
sub_4BBF:
                ldx     #$07

; 1 caller(s)
sub_4BC1:
                clra    

loc_4BC2:
                bclr    5,PORTC
                clc     
                brclr   7,PORTB,loc_4BC9
                sec     

loc_4BC9:
                rola    
                bset    5,PORTC
                decx    
                bpl     loc_4BC2
                rts     

irq_tick:
                bset    7,ram_4B
                bset    2,TICKSTAT
                rti     

; 1 caller(s)
sub_4BD5:
                brclr   1,ram_44,loc_4BF7
                brset   2,ram_44,loc_4BF7
                lda     ram_022F
                beq     loc_4BE1
                deca    

loc_4BE1:
                sta     ram_022F
                jsr     sub_4A0F
                sta     ram_8F
                lda     ram_78
                lsla    
                add     ram_78
                tax     
                lda     ram_8F
                jsr     tbl_4BF8,x
                jmp     loc_4E27

loc_4BF7:
                rts     

;--- dispatch table, 8 entries ---------------------------------------
tbl_4BF8:
                jmp     sub_4C10
                jmp     sub_4C2F
                jmp     sub_4C4C
                jmp     sub_4C7A
                jmp     sub_4C98
                jmp     sub_4CB6
                jmp     sub_4CD4
                jmp     sub_4CE6

; 1 caller(s)
sub_4C10:
                clra    
                sta     ram_01D0
                sta     ram_01D1
                sta     ram_01D2
                sta     ram_01D3
                sta     ram_022E
                sta     ram_78
                lda     #$01
                sta     ram_78
                lda     #$05
                sta     ram_022F
                rts     

; 1 caller(s)
sub_4C2C:
                jmp     loc_4D0D

sub_4C2F:
                cmp     #$00
                bne     loc_4C48
                lda     ram_022F
                bne     loc_4C4B
                clra    
                sta     ram_01D0
                sta     ram_01D1
                sta     ram_01D2
                sta     ram_01D3
                jmp     loc_4D02

loc_4C48:
                jmp     sub_4C10

loc_4C4B:
                rts     

sub_4C4C:
                cmp     #$00
                bne     loc_4C61
                lda     ram_022E
                inca    
                sta     ram_022E
                cmp     #$0F
                bcs     loc_4C79
                jsr     sub_4C2C

loc_4C5E:
                jmp     sub_4C10

loc_4C61:
                cmp     #$53
                bne     loc_4C5E
                sta     ram_01D0
                lda     ram_022F
                cmp     #$03
                beq     loc_4C5E
                lda     ram_01D8
                inca    
                sta     ram_01D8
                jmp     loc_4D02

loc_4C79:
                rts     

sub_4C7A:
                cmp     #$00
                bne     loc_4C86
                lda     ram_022F
                bne     loc_4C97

loc_4C83:
                jmp     sub_4C10

loc_4C86:
                cmp     #$43
                bne     loc_4C83
                sta     ram_01D1
                lda     ram_022F
                cmp     #$03
                beq     loc_4C83
                jmp     loc_4D02

loc_4C97:
                rts     

sub_4C98:
                cmp     #$00
                bne     loc_4CA4
                lda     ram_022F
                bne     loc_4CB5

loc_4CA1:
                jmp     sub_4C10

loc_4CA4:
                cmp     #$45
                bne     loc_4CA1
                sta     ram_01D2
                lda     ram_022F
                cmp     #$03
                beq     loc_4CA1
                jmp     loc_4D02

loc_4CB5:
                rts     

sub_4CB6:
                cmp     #$00
                bne     loc_4CC2
                lda     ram_022F
                bne     loc_4CD3

loc_4CBF:
                jmp     sub_4C10

loc_4CC2:
                cmp     #$45
                bne     loc_4CBF
                sta     ram_01D3
                lda     ram_022F
                cmp     #$03
                beq     loc_4CBF
                jmp     loc_4D02

loc_4CD3:
                rts     

sub_4CD4:
                cmp     #$00
                bne     loc_4CE2
                lda     ram_01D9
                inca    
                sta     ram_01D9
                jmp     sub_4CE6

loc_4CE2:
                jmp     sub_4C10
                db      $81

sub_4CE6:
                brset   4,ram_44,loc_4CEF
                bset    2,ram_44
                clra    
                sta     ram_78
                rts     

loc_4CEF:
                lda     ram_01D8
                cmp     #$FF
                beq     loc_4CFF
                jsr     sub_4C10
                lda     #$04
                sta     ram_022F
                rts     

loc_4CFF:
                jmp     sub_4D65

loc_4D02:
                lda     ram_78
                inca    
                sta     ram_78
                lda     #$04
                sta     ram_022F
                rts     

loc_4D0D:
                bset    0,ram_44
                lda     #$02
                sta     ram_022D
                jsr     sub_4D81
                jmp     sub_4DA5

loc_4D1A:
                bclr    2,ram_44
                bclr    4,ram_44
                bra     sub_4D24

; 2 caller(s)
sub_4D20:
                bclr    2,ram_44
                bset    4,ram_44

; 1 caller(s)
sub_4D24:
                lda     #$40
                jsr     sub_428E
                lda     #$7D
                jsr     sub_4B85
                brset   7,PORTB,loc_4D34
                bset    3,ram_44
                rts     

loc_4D34:
                bset    1,ram_44
                bclr    3,ram_44
                clra    
                sta     ram_78
                sta     ram_01D0
                sta     ram_01D1
                sta     ram_01D2
                sta     ram_01D3
                sta     ram_01D8
                sta     ram_01D9
                lda     #$3C
                ldx     #$20
                stx     ram_88
                ldx     #$80
                stx     ram_89
                jsr     sub_426E
                jsr     sub_4D95
                lda     #$0C
                jsr     sub_49F9
                jmp     loc_4D0D

; 4 caller(s)
sub_4D65:
                bclr    1,ram_44
                bclr    0,ram_44
                lda     #$3C
                clrx    
                stx     ram_88
                ldx     #$80
                stx     ram_89
                jsr     sub_426E
                jsr     sub_4D87
                jsr     sub_4DA5
                jsr     sub_4E09
                jmp     sub_3AD5

; 1 caller(s)
sub_4D81:
                ldx     #$92
                stx     ram_88
                bra     loc_4D8B

; 1 caller(s)
sub_4D87:
                ldx     #$91
                stx     ram_88

loc_4D8B:
                clrx    
                stx     ram_89
                stx     ram_8A
                lda     #$34
                jmp     sub_425C

; 1 caller(s)
sub_4D95:
                lda     #$34
                ldx     #$94
                stx     ram_88
                ldx     #$4A
                stx     ram_89
                clrx    
                stx     ram_8A
                jmp     sub_425C

; 1 caller(s)
sub_4DA5:
                lda     #$9C
                brclr   7,ram_44,loc_4DAC
                ora     #$01

loc_4DAC:
                sta     ram_88
                ldx     #$10
                stx     ram_89
                clrx    
                stx     ram_8A
                lda     #$34
                jmp     sub_425C

; 1 caller(s)
sub_4DBA:
                brclr   1,ram_44,loc_4DE6
                brset   4,ram_44,loc_4DE6
                lda     #$17
                sta     ram_88
                cmp     ram_75
                bcs     loc_4DCB
                jmp     loc_4DEF

loc_4DCB:
                add     ram_88
                cmp     ram_75
                bcs     loc_4DD4
                jmp     loc_4DE7

loc_4DD4:
                add     ram_88
                cmp     ram_75
                bcs     loc_4DDD
                jmp     loc_4E00

loc_4DDD:
                add     ram_88
                cmp     ram_75
                bcs     loc_4DE6
                jmp     loc_4DF8

loc_4DE6:
                rts     

loc_4DE7:
                brclr   0,PORTB,loc_4DF5
                jsr     sub_4E09
                bra     loc_4DF5

loc_4DEF:
                brclr   0,PORTB,loc_4DF5
                jsr     sub_4E19

loc_4DF5:
                bset    4,PORTC
                rts     

loc_4DF8:
                brclr   0,PORTB,loc_4E06
                jsr     sub_4E09
                bra     loc_4E06

loc_4E00:
                brclr   0,PORTB,loc_4E06
                jsr     sub_4E19

loc_4E06:
                bclr    4,PORTC
                rts     

; 3 caller(s)
sub_4E09:
                bclr    5,ram_48
                lda     ram_AE
                beq     loc_4E11
                bset    5,ram_48

loc_4E11:
                lda     ram_AF
                sta     ram_01CF
                jmp     sub_45EF

; 2 caller(s)
sub_4E19:
                lda     ram_AF
                sub     #$14
                bcc     loc_4E21
                bset    5,ram_48

loc_4E21:
                sta     ram_01CF
                jmp     sub_45EF

loc_4E27:
                brset   0,ram_44,loc_4E58
                jsr     sub_4EA9
                tax     
                and     #$F0
                bne     loc_4E3C
                jsr     sub_4EB8
                tax     
                and     #$F0
                bne     loc_4E3C
                ldx     #$11

loc_4E3C:
                txa     
                ora     #$01
                and     #$F1
                sta     ram_89
                sta     ram_0232
                and     #$01
                beq     loc_4E4C
                lda     #$80

loc_4E4C:
                tax     
                stx     ram_8A
                ldx     #$91
                stx     ram_88
                lda     #$34
                jsr     sub_425C

loc_4E58:
                rts     

loc_4E59:
                bset    4,ram_40
                lda     ram_0232
                lsra    
                sta     ram_0232
                bcs     loc_4E66
                bclr    4,ram_40

loc_4E66:
                clra    
                sta     ram_0230
                sta     ram_0231
                ldx     #$07

loc_4E6F:
                lda     ram_0232
                lsra    
                sta     ram_0232
                bcc     loc_4E83
                lda     ram_0202,x
                ora     ram_0230
                sta     ram_0230
                bra     loc_4E8C

loc_4E83:
                lda     ram_0202,x
                ora     ram_0231
                sta     ram_0231

loc_4E8C:
                decx    
                bne     loc_4E6F
                lda     ram_0230
                cmp     ram_0231
                bne     loc_4E9E
                clra    
                sta     ram_0230
                sta     ram_0231

loc_4E9E:
                lda     ram_0230
                beq     loc_4EA8
                brset   4,ram_40,loc_4EA8
                eor     #$FF

loc_4EA8:
                rts     

; 1 caller(s)
sub_4EA9:
                lda     ram_60
                and     #$0F
                tax     
                lda     ram_60
                lsra    
                lsra    
                lsra    
                lsra    
                mul     
                add     ram_60
                rts     

; 1 caller(s)
sub_4EB8:
                ldx     #$0F

loc_4EBA:
                adc     ram_60,x
                decx    
                bpl     loc_4EBA
                rts     

; 1 caller(s)
sub_4EC0:
                brclr   5,PORTB,loc_4EC4
                rts     

loc_4EC4:
                lda     #$22
                jsr     sub_4284
                jsr     sub_40C6
                lda     #$25
                jsr     sub_4284

loc_4ED1:
                brclr   5,PORTB,loc_4ED1
                lda     #$EE
                clrx    
                stx     ram_88
                stx     ram_89
                jsr     sub_426E
                lda     #$20
                jsr     sub_4284

loc_4EE3:
                brset   5,PORTB,loc_4EE3
                lda     #$EA
                clrx    
                stx     ram_88
                stx     ram_89
                jsr     sub_426E
                jsr     sub_40C6
                jsr     sub_40C6
                lda     #$E0
                clrx    
                stx     ram_88
                stx     ram_89
                jsr     sub_426E
                lda     #$00
                jsr     sub_4284

loc_4F05:
                bra     loc_4F05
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
