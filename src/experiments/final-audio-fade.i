; Director's Cut: fade the existing four-channel music replay over 128
; PAL VBLs (2.56 seconds). Keep the original module, samples, periods,
; note sequencing, DMA and effects. Paula's AUDxVOL is write-only, and
; pattern Cxx writes do not update the replay's instrument volume word.
; Shadow every real volume write, retaining its original hardware access
; until the final fade. Once fading, only our scaled writes reach Paula.
;
; Call InstallFinalAudioFade after RelocateBank, before MusicInit.
; Call StartFinalAudioFade once when the closing fade begins.
; Call FinalAudioFadeTick after every existing MusicTick in MusicServer.
; FinalAudioFadeRemaining is 128 initially, decreases to zero on the
; 128th replay VBL, and remains zero while the display/OS is restored.

FinalAudioFadeFrames equ 128

InstallFinalAudioFade:
        movea.l ArenaBase,a0
        adda.l #$4b344-HistoricalBase,a0
        move.w #$4eb9,(a0)+
        move.l #FinalAudioWriteWord,(a0)
        movea.l ArenaBase,a0
        adda.l #$4b360-HistoricalBase,a0
        move.w #$4eb9,(a0)+
        move.l #FinalAudioWriteWord,(a0)
        movea.l ArenaBase,a0
        adda.l #$4b598-HistoricalBase,a0
        move.w #$4eb9,(a0)+
        move.l #FinalAudioWriteWord,(a0)
        movea.l ArenaBase,a0
        adda.l #$4b5b0-HistoricalBase,a0
        move.w #$4eb9,(a0)+
        move.l #FinalAudioWriteWord,(a0)
        movea.l ArenaBase,a0
        adda.l #$4b66a-HistoricalBase,a0
        move.w #$4eb9,(a0)+
        move.l #FinalAudioWriteByte,(a0)
        clr.l FinalAudioRawVolumes
        clr.l FinalAudioRawVolumes+4
        clr.w FinalAudioFadeActive
        clr.w FinalAudioFadeRemaining
        rts

; Both replacement JSRs occupy exactly the six original bytes. The
; replay passes A5=Paula channel base and A6=its channel state. Preserve
; all registers and emulate the original MOVE flags on either path.
FinalAudioWriteWord:
        movem.l d0-d1/a0,-(sp)
        move.w 18(a6),d1
        bsr.s FinalAudioShadow
        movem.l (sp)+,d0-d1/a0
        tst.w FinalAudioFadeActive
        bne.s .fading
        move.w 18(a6),8(a5)
        rts
.fading:
        tst.w 18(a6)
        rts

FinalAudioWriteByte:
        movem.l d0-d1/a0,-(sp)
        moveq #0,d1
        move.b 3(a6),d1
        bsr.s FinalAudioShadow
        movem.l (sp)+,d0-d1/a0
        tst.w FinalAudioFadeActive
        bne.s .fading
        move.b 3(a6),8(a5)
        rts
.fading:
        tst.b 3(a6)
        rts

FinalAudioShadow:
        ; AUDxVOL's low seven bits are effective; bit 6 means max 64.
        andi.w #$007f,d1
        cmpi.w #64,d1
        bls.s .valid
        moveq #64,d1
.valid:
        move.w a5,d0
        subi.w #$f0a0,d0
        lsr.w #3,d0                   ; four 16-byte channels -> 4 words
        lea FinalAudioRawVolumes,a0
        move.w d1,0(a0,d0.w)
        rts

StartFinalAudioFade:
        move.w #FinalAudioFadeFrames,FinalAudioFadeRemaining
        move.w #1,FinalAudioFadeActive
        rts

FinalAudioFadeTick:
        tst.w FinalAudioFadeActive
        beq.s .done
        move.w FinalAudioFadeRemaining,d1
        beq.s .scale
        subq.w #1,d1
        move.w d1,FinalAudioFadeRemaining
.scale:
        lea FinalAudioRawVolumes,a0
        lea $dff0a8,a1
        moveq #3,d2
.loop:
        move.w (a0)+,d0
        mulu.w d1,d0
        addi.w #64,d0                ; round(vol * gain / 128)
        lsr.w #7,d0
        move.w d0,(a1)
        lea 16(a1),a1
        dbra d2,.loop
.done:
        rts

FinalAudioRawVolumes:    dc.w 0,0,0,0
FinalAudioFadeActive:    dc.w 0
FinalAudioFadeRemaining: dc.w 0
