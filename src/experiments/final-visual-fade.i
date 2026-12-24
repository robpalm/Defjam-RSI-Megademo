; Director's Cut: keep the original closing scene running after the final
; click. Fade all COLOR moves in its Copper list from their actual runtime
; values (including the brighter browns, stars, and the blue gradient).
; The 128-PAL-VBL audio fade supplies the shared 128..0 linear gain.
; Patch only runtime code; historical bytes are kept intact.
InstallFinalVisualFade:
        movea.l ArenaBase,a0
        adda.l #$2809a-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #FinalFadeButton,(a0)
        movea.l ArenaBase,a0
        adda.l #$28212-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #FinalFadeRaster,(a0)
        clr.w FinalVisualFadeActive
        clr.w FinalVisualFadeBlack
        rts

FinalFadeButton:
        tst.w FinalVisualFadeActive
        bne.s .alreadyFading
        btst #6,CIAA_PRA
        bne.s .continue
        movem.l d0-d7/a0-a5,-(sp)
        bsr.w FinalVisualCaptureColors
        move.w #-1,FinalVisualFadeLastGain
        clr.w FinalVisualFadeBlack
        move.w #1,FinalVisualFadeActive
        bsr.w StartFinalAudioFade
        movem.l (sp)+,d0-d7/a0-a5
        bra.s .continue
.alreadyFading:
        tst.w FinalVisualFadeBlack
        beq.s .continue
        move.w d0,-(sp)
        move.w RenderFrameCounter,d0
        sub.w FinalVisualBlackFrame,d0
        cmpi.w #2,d0
        blo.s .restoreContinue
        move.w (sp)+,d0
        ; At least one complete black field before original cleanup.
        move.l ArenaBase,-(sp)
        addi.l #$280a6-HistoricalBase,(sp)
        rts
.restoreContinue:
        move.w (sp)+,d0
.continue:
        move.l ArenaBase,-(sp)
        addi.l #$28074-HistoricalBase,(sp)
        rts

FinalVisualCaptureColors:
        movea.l ArenaBase,a0
        lea FinalVisualColorOffsets(pc),a1
        lea FinalVisualColors,a2
        moveq #30,d0
.copy:
        move.w (a1)+,d1
        move.w 0(a0,d1.w),(a2)+
        dbra d0,.copy
        rts

FinalFadeRaster:
.wait:
        cmpi.b #$ff,6(a6)
        bne.s .wait
        tst.w FinalVisualFadeActive
        beq.s .done
        movem.l d0-d7/a0-a5,-(sp)
        bsr.s FinalVisualApply
        movem.l (sp)+,d0-d7/a0-a5
.done:
        rts

FinalVisualApply:
        move.w FinalAudioFadeRemaining,d6
        cmp.w FinalVisualFadeLastGain,d6
        beq.w .done
        move.w d6,FinalVisualFadeLastGain
        ; Make the sixteen scaled RGB nibbles by repeated addition:
        ; rounded (component * gain + 64) / 128.
        lea FinalVisualNibbles,a3
        moveq #64,d0
        moveq #15,d7
.nibbles:
        move.w d0,d1
        lsr.w #7,d1
        move.b d1,(a3)+
        add.w d6,d0
        dbra d7,.nibbles
        lea FinalVisualNibbles,a3
        movea.l ArenaBase,a0
        lea FinalVisualColorOffsets(pc),a1
        lea FinalVisualColors,a2
        moveq #30,d7
.color:
        move.w (a2)+,d0
        move.w d0,d1
        andi.w #15,d1
        moveq #0,d4
        move.b 0(a3,d1.w),d4          ; blue
        lsr.w #4,d0
        move.w d0,d1
        andi.w #15,d1
        moveq #0,d2
        move.b 0(a3,d1.w),d2
        lsl.w #4,d2                   ; green
        or.w d2,d4
        lsr.w #4,d0
        andi.w #15,d0
        moveq #0,d2
        move.b 0(a3,d0.w),d2
        lsl.w #8,d2                   ; red
        or.w d2,d4
        move.w (a1)+,d1
        move.w d4,0(a0,d1.w)
        dbra d7,.color
        tst.w d6
        bne.s .done
        move.w RenderFrameCounter,FinalVisualBlackFrame
        move.w #1,FinalVisualFadeBlack
.done:
        rts

; Value words of every COLORnn MOVE in the original closing Copper list.
; WAITs, all bitplane/sprite addresses and display controls are untouched.
FinalVisualColorOffsets:
        dc.w $00d4,$00d8,$00dc,$00e0,$00e4,$00e8,$00ec
        dc.w $0154,$015c,$0164,$016c,$0174,$017c,$0184
        dc.w $018c,$0194,$019c,$01a4,$01ac,$01b4,$01bc
        dc.w $01c4,$01cc,$01d4,$01dc,$01e4,$01ec,$01f4
        dc.w $01fc,$0204,$020c
