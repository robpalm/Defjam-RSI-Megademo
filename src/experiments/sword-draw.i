; Experimental faster renderer for the existing 5-plane sword/stone effect.
; All objects still use the original source imagery and coordinates. Offscreen
; rows never need DMA. Where an object cannot overlap any earlier object in
; the freshly erased backbuffer, omit both A and C reads (the original B artwork is already masked).
InstallSwordDrawExperiment:
        movea.l ArenaBase,a0
        adda.l #$4d8e8-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #DrawSwordObjects,(a0)
        ; The faster renderer can finish early in sparse scenes. Keep all
        ; motion at the established 25 Hz instead of accelerating on those
        ; frames. Copper swaps still occur at the historical raster line.
        movea.l ArenaBase,a0
        adda.l #$4d2ba-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #SwordPacedSwap,(a0)
        rts

SwordPacedSwap:
.waitBlitter:
        btst #6,2(a6)
        bne.s .waitBlitter
.waitTwo:
        move.w RenderFrameCounter,d0
        sub.w SwordLastSwapFrame,d0
        cmpi.w #2,d0
        blo.s .waitTwo
.raster:
        cmpi.b #$ff,6(a6)
        bne.s .raster
        move.w RenderFrameCounter,SwordLastSwapFrame
        movea.l ArenaBase,a0
        adda.l #$4d1a6-HistoricalBase,a0 ; displaced LEA
        move.l ArenaBase,d0
        addi.l #$4d2c0-HistoricalBase,d0
        move.l d0,-(sp)                ; continue historical swap
        rts

DrawSwordObjects:
        movem.l d0-d7/a0-a5,-(sp)
        lea -72(sp),sp                 ; nine rectangles, four words each
        movea.l sp,a5                  ; next rectangle
        movea.l ArenaBase,a4
        adda.l #$4d95c-HistoricalBase,a4
        move.l #$ffffffff,68(a6)
.next:
        movea.l (a4)+,a0
        bsr.w DrawVisibleSwordObject
        tst.w (a4)
        bne.s .next
        lea 72(sp),sp
        movem.l (sp)+,d0-d7/a0-a5
        rts

DrawVisibleSwordObject:
        ; Conservative word-aligned half-open rectangle in visible plane.
        move.w 2(a0),d0
        lsr.w #4,d0                    ; x start in words
        move.w 4(a0),d2                ; signed y start
        move.w 10(a0),d5
        btst #7,(a0)
        beq.s .fragmentBounds
        lsr.w #4,d5                    ; sword width pixels -> words
        move.w 12(a0),d3               ; sword height
        bra.s .bounds
.fragmentBounds:
        move.w d5,d3                   ; fragment already encodes BLTSIZE
        andi.w #$3f,d5
        lsr.w #6,d3
.bounds:
        move.w d0,d1
        add.w d5,d1                    ; x end (exclusive)
        add.w d2,d3                    ; y end (exclusive)
        cmpi.w #201,d2
        bge.w .done
        tst.w d3
        ble.w .done
        tst.w d2
        bpl.s .topOK
        moveq #0,d2
.topOK:
        cmpi.w #20,d1                 ; historical right-edge word wrap
        ble.s .rightOK
        moveq #0,d0                    ; conservative whole-row occupancy
        moveq #20,d1
        addq.w #1,d3
.rightOK:
        cmpi.w #201,d3
        ble.s .compare
        move.w #201,d3
.compare:
        lea 4(sp),a1                   ; rectangle buffer above return PC
        moveq #0,d4                    ; no prior overlap yet
.check:
        cmpa.l a5,a1
        beq.s .record
        cmp.w 2(a1),d0
        bge.s .advance
        cmp.w (a1),d1
        ble.s .advance
        cmp.w 6(a1),d2
        bge.s .advance
        cmp.w 4(a1),d3
        ble.s .advance
        moveq #1,d4
        bra.s .record
.advance:
        addq.l #8,a1
        bra.s .check
.record:
        move.w d0,(a5)+
        move.w d1,(a5)+
        move.w d2,(a5)+
        move.w d3,(a5)+

        ; The unshifted sword artwork has long, narrow nonzero bands.
        ; It is drawn first, so disjoint sword sections can be copied
        ; with much smaller rectangular blits, preserving every pixel.
        tst.b d4
        bne.s .normal
        btst #7,(a0)
        beq.s .normal
        tst.w 34(a0)
        bne.s .normal
        bra.w DrawSwordBands
.normal:
        ; Set up the original A (mask), B (artwork), D (destination) and,
        ; only when necessary, C (existing destination contents).
.wait:
        btst #6,2(a6)
        bne.s .wait
        move.w 34(a0),d2
        move.w d2,66(a6)
        tst.b d4
        bne.s .maskedMerge
        ori.w #$05cc,d2                ; B only, original source already masked
        bra.s .control
.maskedMerge:
        ori.w #$0fca,d2                ; original A?B:C
.control:
        move.w d2,64(a6)
        move.w 16(a0),98(a6)
        move.w 16(a0),100(a6)
        movea.l 26(a0),a1
        movea.l 18(a0),a2
        movea.l 22(a0),a3
        move.w 10(a0),d0
        move.w 12(a0),d1
        move.w 4(a0),d2
        btst #7,(a0)
        beq.s .fragmentSize
        ; Sword: clip negative Y by advancing 40 destination and 12 source
        ; bytes per skipped row, exactly as the original signed clipping.
        lsr.w #4,d0
        tst.w d2
        bpl.s .limit
        add.w d2,d1
        neg.w d2
        move.w d2,d3
        mulu.w #40,d3
        adda.l d3,a1
        move.w d2,d3
        mulu.w #12,d3
        adda.l d3,a2
        adda.l d3,a3
        moveq #0,d2
        bra.s .limit
.fragmentSize:
        move.w d0,d1
        andi.w #$3f,d0
        lsr.w #6,d1
.limit:
        move.w #201,d3
        sub.w d2,d3
        cmp.w d3,d1
        ble.s .size
        move.w d3,d1
.size:
        lsl.w #6,d1
        or.w d0,d1                     ; BLTSIZE
        add.w d0,d0
        neg.w d0
        addi.w #40,d0                  ; destination modulo
        move.w d0,102(a6)
        move.w d0,96(a6)
        moveq #4,d7
.plane:
        btst #6,2(a6)
        bne.s .plane
        move.l a3,80(a6)
        move.l a2,76(a6)
        move.l a1,72(a6)
        move.l a1,84(a6)
        move.w d1,88(a6)
        lea $2680(a1),a1
        adda.w 14(a0),a2
        dbra d7,.plane
.done:
        rts

; Band tables are derived from the exact nonzero source/mask footprint.
; start row, end row exclusive, first source word, width in words.
; Slightly wider grouped bands trade a few DMA words for fewer launches.
SwordBladeBands:
        dc.w 0,200,2,2
        dc.w -1
SwordHiltBands:
        dc.w 0,78,2,2
        dc.w 78,88,0,6
        dc.w 88,103,2,2
        dc.w 103,174,1,4
        dc.w 174,200,3,2
        dc.w -1

DrawSwordBands:
        move.l 18(a0),d7
        sub.l ArenaBase,d7
        lea SwordBladeBands(pc),a3
        cmpi.l #$50f00-HistoricalBase,d7
        beq.s .band
        lea SwordHiltBands(pc),a3
.band:
        move.w (a3)+,d0
        bmi.w .done
        move.w (a3)+,d1
        move.w (a3)+,d2
        move.w (a3)+,d3
        move.w 4(a0),d4
        move.w d4,d5
        add.w d0,d4                   ; screen-space start
        add.w d1,d5                   ; screen-space exclusive end
        ble.s .band
        cmpi.w #201,d4
        bge.s .band
        tst.w d4
        bpl.s .top
        sub.w d4,d0                   ; skip hidden source rows
        moveq #0,d4
.top:
        cmpi.w #201,d5
        ble.s .bottom
        move.w #201,d5
.bottom:
        sub.w d4,d5                   ; visible row count
        lsl.w #6,d5
        or.w d3,d5                    ; BLTSIZE
        movea.l 26(a0),a1
        movea.l 18(a0),a2
        move.w d0,d6
        mulu.w #40,d6
        adda.l d6,a1
        mulu.w #12,d0
        adda.l d0,a2
        add.w d2,d2
        adda.w d2,a1
        adda.w d2,a2
        add.w d3,d3
        move.w #40,d4
        sub.w d3,d4                   ; D modulo
        moveq #12,d6
        sub.w d3,d6                   ; B modulo
.wait:
        btst #6,2(a6)
        bne.s .wait
        move.w #$05cc,64(a6)
        clr.w 66(a6)
        move.w d4,102(a6)
        move.w d6,98(a6)
        moveq #4,d7
.bandPlane:
        btst #6,2(a6)
        bne.s .bandPlane
        move.l a2,76(a6)
        move.l a1,84(a6)
        move.w d5,88(a6)
        lea $2680(a1),a1
        adda.w 14(a0),a2
        dbra d7,.bandPlane
        bra.w .band
.done:
        rts

; A1 = previous destination address; D2 = previous signed top row.
EraseSwordBands:
        move.l 18(a0),d7
        sub.l ArenaBase,d7
        lea SwordBladeBands(pc),a3
        cmpi.l #$50f00-HistoricalBase,d7
        beq.s .band
        lea SwordHiltBands(pc),a3
.band:
        move.w (a3)+,d0
        bmi.w .done
        move.w (a3)+,d1
        move.w (a3)+,d3               ; first word
        move.w (a3)+,d4               ; width in words
        move.w d2,d5
        move.w d2,d6
        add.w d0,d5
        add.w d1,d6
        ble.s .band
        cmpi.w #201,d5
        bge.s .band
        tst.w d5
        bpl.s .top
        sub.w d5,d0
        moveq #0,d5
.top:
        cmpi.w #201,d6
        ble.s .bottom
        move.w #201,d6
.bottom:
        sub.w d5,d6
        lsl.w #6,d6
        or.w d4,d6                    ; BLTSIZE
        movea.l 30(a0),a1
        mulu.w #40,d0
        adda.l d0,a1
        add.w d3,d3
        adda.w d3,a1
        add.w d4,d4
        neg.w d4
        addi.w #40,d4
.wait:
        btst #6,2(a6)
        bne.s .wait
        move.w #$0100,64(a6)
        clr.w 66(a6)
        move.w d4,102(a6)
        moveq #4,d7
.bandPlane:
        btst #6,2(a6)
        bne.s .bandPlane
        move.l a1,84(a6)
        move.w d6,88(a6)
        lea $2680(a1),a1
        dbra d7,.bandPlane
        bra.w .band
.done:
        rts
