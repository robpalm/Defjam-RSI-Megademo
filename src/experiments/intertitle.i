; Director's Cut: the three-second intertitle may be skipped by a NEW
; left-mouse click. A held click from the preceding effect must not skip
; it. The original exit waits for release before the next effect starts.
InstallIntertitleSkip:
        movea.l ArenaBase,a0
        adda.l #$4ba3c-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WaitIntertitleOrClick,(a0)
        rts

WaitIntertitleOrClick:
.raster:
        cmpi.b #$ff,VHPOSR
        bne.s .raster
        btst #6,CIAA_PRA
        beq.s .pressed
        move.w #1,IntertitleClickArmed
        rts
.pressed:
        tst.w IntertitleClickArmed
        beq.s .done
        move.l a0,-(sp)
        movea.l ArenaBase,a0
        ; The original SUBQ follows this hook. Set 1 so the countdown
        ; reaches zero on its normal exit path, including button release.
        adda.l #$4b896-HistoricalBase,a0
        move.w #1,(a0)
        movea.l (sp)+,a0
.done:
        rts
