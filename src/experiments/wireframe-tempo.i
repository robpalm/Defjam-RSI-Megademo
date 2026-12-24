; Director's Cut: wall-clock-preserving wireframe animation rates.
; Include after wireframe-speed.i, call InstallWireframeTempo after
; InstallWireframeSpeed. RenderFrameCounter is a WORD incremented once in
; the existing MusicServer vertical-blank callback.
;
; Part 6 uses a third-degree VBL phase accumulator (old: one degree per
; three PAL frames). Part 4 merged loop is optional: exact original 25Hz
; state transitions every two frames, an interpolated inbetween on the
; first frame of each pair, exact state on the second. If it cannot meet
; the PAL budget on stock hardware, build with WireframePart4Merged=0.

WireframePart4Merged equ 0
WireframeHalfTrigBase equ $7d132-HistoricalBase
WireframeThirdTrigBase equ $7c642-HistoricalBase

InstallWireframeTempo:
        movem.l d0-d7/a0-a6,-(sp)
        movea.l ArenaBase,a5

        ; Replace the speed wrappers with extensions: same exact reciprocal
        ; generation plus interpolated trig tables within the owned arena.
        movea.l a5,a0
        adda.l #$4e000-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WireframeTempoBegin4,(a0)
        lea $28000-HistoricalBase(a5),a0
        move.w #$4ef9,(a0)+
        move.l #WireframeTempoBegin6,(a0)

        ; Globe's fixed original angular increments are (1,2,1) degrees
        ; per update. The new hook integrates elapsed PAL frames instead.
        lea $284ae-HistoricalBase(a5),a0
        move.w #$4ef9,(a0)+
        move.l #WireframeGlobeAngles,(a0)

        ; Even fallback uses a frame-gated raster wait. It cannot count
        ; the same vpos=$FF scanline twice, regardless of CPU optimizations.
        movea.l a5,a0
        adda.l #$4e328-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WireframeWaitRaster,(a0)

        ifne WireframePart4Merged
        movea.l a5,a0
        adda.l #$4e070-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WireframeLoop4,(a0)
        endc

        movem.l (sp)+,d0-d7/a0-a6
        rts

WireframeTempoBegin4:
        movem.l d0-d7/a0-a6,-(sp)
        move.w #WireframeRecipMax4,d2
        bsr.w WireframePrepareRecip
        ifne WireframePart4Merged
        movea.l ArenaBase,a0
        movea.l a0,a1
        adda.l #$4e6de-HistoricalBase,a0
        adda.l #WireframeHalfTrigBase,a1
        bsr.w WireframeBuildHalfTrig
        endc
        clr.w Wireframe4Half
        move.w RenderFrameCounter,d0
        subq.w #1,d0
        move.w d0,WireframeLastRaster
        movea.l ArenaBase,a0
        adda.l #$4e016-HistoricalBase,a0
        jsr (a0)
        movem.l (sp)+,d0-d7/a0-a6
        rts

WireframeTempoBegin6:
        movem.l d0-d7/a0-a6,-(sp)
        move.w #WireframeRecipMax6,d2
        bsr.w WireframePrepareRecip
        movea.l ArenaBase,a0
        movea.l a0,a1
        lea $28534-HistoricalBase(a0),a0
        adda.l #WireframeThirdTrigBase,a1
        bsr.w WireframeBuildThirdTrig
        clr.w WireframeGlobeStarted
        movea.l ArenaBase,a0
        lea $28016-HistoricalBase(a0),a0
        jsr (a0)
        movem.l (sp)+,d0-d7/a0-a6
        rts

; 450 Q15 sine values include the 90-degree extended cosine window.
; Preserve the original value exactly at every integer degree. The final
; lookahead is sin(450 degrees) = +32767; do not read past the old array.
; 900 words occupy $7D132..$7D83A exclusive, beyond part 4 reciprocal.
WireframeBuildHalfTrig:
        move.w #449,d6
.loop:
        move.w (a0)+,d0
        move.w d0,(a1)+
        ext.l d0
        move.w #32767,d1
        tst.w d6
        beq.s .last
        move.w (a0),d1
.last:
        ext.l d1
        add.l d1,d0
        addq.l #1,d0
        asr.l #1,d0
        move.w d0,(a1)+
        dbra d6,.loop
        rts

; 1350 words occupy $7C642..$7D0CE exclusive, after globe reciprocal.
; Interpolate signed delta/3 with symmetric nearest rounding (ties cannot
; occur), then mirror the second sample around the endpoint.
WireframeBuildThirdTrig:
        move.w #449,d6
.loop:
        move.w (a0)+,d0
        move.w d0,(a1)+
        move.w #32767,d1
        tst.w d6
        beq.s .last
        move.w (a0),d1
.last:
        move.w d1,d2
        sub.w d0,d2
        ext.l d2
        bmi.s .negative
        addq.l #1,d2
        bra.s .divide
.negative:
        subq.l #1,d2
.divide:
        divs #3,d2
        add.w d2,d0
        sub.w d2,d1
        move.w d0,(a1)+
        move.w d1,(a1)+
        dbra d6,.loop
        rts

; Preserve the first old rendered pose exactly: after the original first
; update, x/y/z were 1/2/1 degrees. Thereafter one elapsed PAL frame adds
; 1/3, 2/3, 1/3 degrees. The 16-bit VBL counter subtraction wraps naturally.
; A skipped VBL advances time, not update count; 360-degree period is 1080
; PAL frames (21.6 s), as the old measured 16.7Hz sequence.
WireframeGlobeAngles:
        move.l a5,-(sp)
        move.w RenderFrameCounter,d0
        tst.w WireframeGlobeStarted
        bne.s .elapsed
        move.w #1,WireframeGlobeStarted
        move.w d0,WireframeGlobeLastFrame
        move.w #3,WireframeGlobePhase
        bra.s .lookup
.elapsed:
        move.w d0,d1
        sub.w WireframeGlobeLastFrame,d1
        move.w d0,WireframeGlobeLastFrame
        andi.l #$0000ffff,d1
        moveq #0,d0
        move.w WireframeGlobePhase,d0
        add.l d1,d0
.wrap:
        cmpi.l #1080,d0
        blo.s .store
        subi.l #1080,d0
        bra.s .wrap
.store:
        move.w d0,WireframeGlobePhase
.lookup:
        movea.l ArenaBase,a5
        lea $288b8-HistoricalBase(a5),a0
        movea.l a5,a1
        adda.l #WireframeThirdTrigBase,a1
        lea 540(a1),a2
        move.w WireframeGlobePhase,d0
        add.w d0,d0
        move.w 0(a1,d0.w),d2
        move.w 0(a2,d0.w),d3
        move.w d2,d4
        neg.w d4
        movem.w d2-d4,(a0)
        movem.w d2-d4,12(a0)

        move.w WireframeGlobePhase,d0
        add.w d0,d0
        cmpi.w #1080,d0
        blo.s .yIndex
        subi.w #1080,d0
.yIndex:
        add.w d0,d0
        move.w 0(a1,d0.w),d2
        move.w 0(a2,d0.w),d3
        move.w d2,d4
        neg.w d4
        movem.w d2-d4,6(a0)
        movea.l (sp)+,a5
        rts

; Wait for a different VBL than the last raster synchronization before
; testing the old line-$FF marker. Preserve d0 to match legacy routine.
WireframeWaitRaster:
        move.w d0,-(sp)
.waitFrame:
        move.w RenderFrameCounter,d0
        cmp.w WireframeLastRaster,d0
        beq.s .waitFrame
.waitLine:
        cmpi.b #$ff,6(a6)
        bne.s .waitLine
        move.w RenderFrameCounter,WireframeLastRaster
        move.w (sp)+,d0
        rts

        ifne WireframePart4Merged

; Replacement of the main two-wait loop only; use the unchanged original
; clear, state transitions, line renderer, swap and scroller subroutines.
; Pair timing mirrors old loop: first midpoint, second exact new pose.
WireframeLoop4:
        bsr.w WireframeWaitRaster
        movea.l ArenaBase,a5
        adda.l #$4e3ec-HistoricalBase,a5
        jsr (a5)                      ; clear backbuffer

        tst.w Wireframe4Half
        bne.w .exact

        ; Snapshot previous angle/camera state. Then run the original
        ; state updates once (25Hz): same order and exact increments.
        movea.l ArenaBase,a5
        adda.l #$4ea74-HistoricalBase,a5
        move.l (a5),Wireframe4OldAngles
        move.w 4(a5),Wireframe4OldAngles+4
        movea.l ArenaBase,a5
        adda.l #$4ed74-HistoricalBase,a5
        move.w (a5),Wireframe4OldDistance

        movea.l ArenaBase,a5
        adda.l #$4e640-HistoricalBase,a5
        jsr (a5)                      ; old angle state tick
        movea.l ArenaBase,a5
        adda.l #$4e514-HistoricalBase,a5
        jsr (a5)                      ; old distance state tick
        movea.l ArenaBase,a5
        adda.l #$4ee6c-HistoricalBase,a5
        jsr (a5)                      ; old palette/fade state tick
        movea.l ArenaBase,a5
        adda.l #$4ed76-HistoricalBase,a5
        jsr (a5)                      ; old angle-script state tick

        ; Save current state, then display angle/camera halfway from old
        ; to current. Camera averaging uses difference to avoid 16-bit
        ; overflow at the distant initial zoom.
        movea.l ArenaBase,a5
        adda.l #$4ed74-HistoricalBase,a5
        move.w (a5),d0
        move.w d0,Wireframe4NewDistance
        sub.w Wireframe4OldDistance,d0
        asr.w #1,d0
        add.w Wireframe4OldDistance,d0
        move.w d0,(a5)
        bsr.w Wireframe4MidCoefficients
        move.w #1,Wireframe4Half
        bra.s .render
.exact:
        ; The original state already reached this integer-angle pose on
        ; the preceding midpoint frame. Exact lookup restores it without
        ; another camera/script/fade tick.
        bsr.w Wireframe4ExactCoefficients
        clr.w Wireframe4Half
.render:
        movea.l ArenaBase,a5
        adda.l #$4e58c-HistoricalBase,a5
        jsr (a5)                      ; precise rotation
        movea.l ArenaBase,a5
        adda.l #$4e4c2-HistoricalBase,a5
        jsr (a5)                      ; exact reciprocal projection
        tst.w Wireframe4Half
        beq.s .draw
        movea.l ArenaBase,a5
        adda.l #$4ed74-HistoricalBase,a5
        move.w Wireframe4NewDistance,(a5)
.draw:
        movem.l d0-d7/a0-a6,-(sp)
        movea.l ArenaBase,a5
        adda.l #$4e442-HistoricalBase,a5
        jsr (a5)                      ; original line renderer
        movem.l (sp)+,d0-d7/a0-a6
        movea.l ArenaBase,a5
        adda.l #$4e416-HistoricalBase,a5
        jsr (a5)                      ; old double-buffer swap
        movea.l ArenaBase,a5
        adda.l #$4f048-HistoricalBase,a5
        jsr (a5)                      ; exactly one scroller shift/frame

        btst #6,CIAA_PRA
        bne.w WireframeLoop4
        movea.l ArenaBase,a5
        adda.l #$4e0ba-HistoricalBase,a5
        jmp (a5)                      ; untouched historical exit

; Coefficient lookup helper setup, shared by midpoint and exact paths.
; a0 = live integer angle words, a1/2 = half-degree sin/cos, a4 = triplets.
Wireframe4CoeffPointers:
        movea.l ArenaBase,a5
        movea.l a5,a0
        adda.l #$4ea74-HistoricalBase,a0
        movea.l a5,a4
        adda.l #$4ea62-HistoricalBase,a4
        movea.l a5,a1
        adda.l #WireframeHalfTrigBase,a1
        lea 360(a1),a2
        moveq #2,d7
        rts

Wireframe4MidCoefficients:
        bsr.s Wireframe4CoeffPointers
        lea Wireframe4OldAngles(pc),a3
.loop:
        move.w (a0)+,d0
        move.w (a3)+,d1
        move.w d0,d2
        sub.w d1,d2
        cmpi.w #180,d2
        ble.s .negativeWrap
        subi.w #360,d2
.negativeWrap:
        cmpi.w #-180,d2
        bge.s .average
        addi.w #360,d2
.average:
        add.w d1,d1                    ; old angle in half-degree units
        add.w d2,d1                    ; shortest delta gives exact midpoint
        tst.w d1
        bpl.s .positive
        addi.w #720,d1
.positive:
        cmpi.w #720,d1
        blo.s .index
        subi.w #720,d1
.index:
        add.w d1,d1                    ; byte index
        move.w 0(a1,d1.w),d2
        move.w 0(a2,d1.w),d3
        move.w d2,d4
        neg.w d4
        movem.w d2-d4,(a4)
        lea 6(a4),a4
        dbra d7,.loop
        rts

Wireframe4ExactCoefficients:
        bsr.w Wireframe4CoeffPointers
.loop:
        move.w (a0)+,d1
        lsl.w #2,d1                    ; integer degree -> exact even entry
        move.w 0(a1,d1.w),d2
        move.w 0(a2,d1.w),d3
        move.w d2,d4
        neg.w d4
        movem.w d2-d4,(a4)
        lea 6(a4),a4
        dbra d7,.loop
        rts

        endc

WireframeGlobeStarted:   dc.w 0
WireframeGlobeLastFrame: dc.w 0
WireframeGlobePhase:     dc.w 0
WireframeLastRaster:     dc.w 0
Wireframe4Half:          dc.w 0
Wireframe4OldAngles:     dc.w 0,0,0
Wireframe4OldDistance:   dc.w 0
Wireframe4NewDistance:   dc.w 0
