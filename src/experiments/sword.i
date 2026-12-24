; Experimental rectangle erase. The old backbuffer contains only moving
; sword/stone pixels (black background). After the copper swap all of those
; old objects must be erased, so a D-only zero fill replaces the masked
; A/B/C/D blit. No mask fetch, source or destination read is necessary.
InstallSwordExperiment:
        move.l ArenaBase,a0
        adda.l #$4d750-HistoricalBase,a0
        move.w #$4ef9,(a0)+              ; JMP absolute long
        move.l #EraseOldObject,(a0)
        ; 60 steps at the original 16.7 Hz become 90 at 25 Hz.
        movea.l ArenaBase,a0
        adda.l #$4d0c6-HistoricalBase,a0
        move.w #90,(a0)
        movea.l ArenaBase,a0
        adda.l #$4d114-HistoricalBase,a0
        move.w #90,(a0)
        ; During forward stone motion, adjust the sword's velocity to
        ; -4,-3,-3 pixels per step: total -300 pixels over 90 steps.
        movea.l ArenaBase,a0
        adda.l #$4d0d4-HistoricalBase,a0
        move.l #AdvanceStoneMotion,(a0) ; target of the original JSR
        rts

AdvanceStoneMotion:
        movea.l ArenaBase,a2
        adda.l #$4d018-HistoricalBase,a2
        moveq #0,d0
        move.w (a2),d0
        divu.w #3,d0
        swap d0
        tst.w d0
        bne.s .three
        moveq #-4,d0
        bra.s .velocity
.three:
        moveq #-3,d0
.velocity:
        movea.l ArenaBase,a2
        adda.l #$4daea-HistoricalBase,a2
        move.w d0,8(a2)
        move.w d0,54(a2)
        movea.l ArenaBase,a2
        adda.l #$4d90c-HistoricalBase,a2
        jmp (a2)

EraseOldObject:
        movea.l 30(a0),a1                ; previous object top-left address
        move.l a1,d2
        movea.l ArenaBase,a2
        adda.l #$4d014-HistoricalBase,a2 ; current hidden buffer after swap
        sub.l (a2),d2
        cmpi.l #-$2680,d2
        blt.w .done
        cmpi.l #$2680,d2
        bge.w .done
        tst.l d2
        bpl.s .row
        subi.l #39,d2                    ; signed floor division, not truncation
.row:
        divs.w #40,d2                    ; old top-left Y
        move.w 10(a0),d0
        btst #7,(a0)
        beq.s .fragment
        ; Both sword source images are unshifted and have verified narrow
        ; nonzero bands. Clear only these bands in the old hidden buffer.
        tst.w 36(a0)
        bne.s .fullSword
        bra.w EraseSwordBands
.fullSword:
        lsr.w #4,d0                     ; sword: width and height in pixels
        move.w 12(a0),d1
        bra.s .clip
.fragment:
        move.w d0,d1                    ; fragments: packed BLTSIZE
        andi.w #$003f,d0
        lsr.w #6,d1
.clip:
        cmpi.w #201,d2
        bge.w .done
        tst.w d2
        bpl.s .bottom
        add.w d2,d1                     ; skip unseen rows above display
        ble.s .done
        move.w d2,d3
        neg.w d3
        mulu.w #40,d3
        adda.l d3,a1
        moveq #0,d2
.bottom:
        move.w #201,d3
        sub.w d2,d3
        cmp.w d3,d1
        ble.s .size
        move.w d3,d1
.size:
        tst.w d1
        ble.s .done
        lsl.w #6,d1
        or.w d0,d1                     ; BLTSIZE
        add.w d0,d0
        neg.w d0
        addi.w #40,d0                  ; D modulo = row bytes - width bytes
.waitfirst:
        btst #14,2(a6)
        bne.s .waitfirst
        move.w #$0100,64(a6)            ; D enabled, minterm zero
        clr.w 66(a6)
        move.w d0,102(a6)
        moveq #4,d7
.plane:
        btst #14,2(a6)
        bne.s .plane
        move.l a1,84(a6)
        move.w d1,88(a6)
        lea $2680(a1),a1
        dbra d7,.plane
.done:
        rts
