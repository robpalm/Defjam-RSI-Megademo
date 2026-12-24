; Director's Cut: part 4 per-edge depth cue, OCS/ECS Extra Half-Brite.
; The existing 4-bitplane purple overlay remains intact. Plane 5 is the
; original white wireframe; plane 6 halves brightness only on far line
; pixels. No extra allocation: after part 3, its two old path/source areas
; $50000..$53E80 are dead, and serve as two 8000-byte shade buffers.
;
; Default is the true camera-Z palette fade, retaining both original
; cadences. Local EHB is a separate optional experiment: on stock 68000
; the extra display plane/draw pass reduced geometry to 16.7Hz, so leave
; it disabled unless later optimized. Optional spatial texture is off.

DepthLocalShade equ 0
DepthShadeDither equ 0
DepthShadeBase   equ $50000-HistoricalBase
DepthPlaneBytes  equ 8000

InstallWireframeDepth:
        movem.l d0-d7/a0-a6,-(sp)
        movea.l ArenaBase,a5
        movea.l a5,a0
        adda.l #$4e000-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WireframeDepthBegin,(a0)
        ifne DepthLocalShade
        movea.l a5,a0
        adda.l #$4e3ec-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WireframeDepthClear,(a0)
        endc
        movea.l a5,a0
        adda.l #$4e416-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WireframeDepthSwap,(a0)
        ifne DepthLocalShade
        movea.l a5,a0
        adda.l #$4e442-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WireframeDepthDraw,(a0)
        endc
        movem.l (sp)+,d0-d7/a0-a6
        rts

WireframeDepthBegin:
        movem.l d0-d7/a0-a6,-(sp)
        movea.l ArenaBase,a5
        ifne DepthLocalShade
        movea.l a5,a0
        adda.l #DepthShadeBase,a0
        ; Only this phase owns these buffers. Earlier phases have ended.
        move.w #DepthPlaneBytes*2/4-1,d7
.clear:
        clr.l (a0)+
        dbra d7,.clear

        ; No growth or relocation of the historical Copper list: COLOR30
        ; and COLOR31 are constant white in this phase, so write them once
        ; through the CPU and use their two redundant Copper MOVE slots
        ; to reload the sixth bitplane pointer each displayed frame.
        movea.l a5,a0
        adda.l #$4e0ec-HistoricalBase,a0
        move.w #$6200,$a(a0)         ; BPLCON0: six planes, EHB
        move.w #$00f4,$94(a0)        ; BPL6PTH
        move.l a5,d0
        addi.l #DepthShadeBase,d0
        swap d0
        move.w d0,$96(a0)
        move.w #$00f6,$98(a0)        ; BPL6PTL
        clr.w $9a(a0)                ; same low offset as plane 5
        else
        movea.l a5,a0
        adda.l #$4e0ec-HistoricalBase,a0
        endc
        bsr.w WireframeDepthPalette  ; initial distant camera: dark gray
        movem.l (sp)+,d0-d7/a0-a6
        bra.w WireframeTempoBegin4

WireframeDepthWait:
        btst #6,2(a6)
        bne.s WireframeDepthWait
        rts

WireframeDepthClear:
        bsr.s WireframeDepthWait
        clr.l 100(a6)
        move.w #$0100,64(a6)
        clr.w 66(a6)
        movea.l ArenaBase,a0
        movea.l a0,a1
        adda.l #$4e014-HistoricalBase,a1
        adda.l #DepthShadeBase,a0
        adda.w (a1),a0
        move.l a0,84(a6)
        move.w #$3214,88(a6)         ; 200 rows x 20 words, shade
        bsr.s WireframeDepthWait
        movea.l ArenaBase,a0
        adda.l #$70000-HistoricalBase,a0
        adda.w (a1),a0
        move.l a0,84(a6)
        move.w #$3214,88(a6)         ; original base clear overlaps rotation
        rts

WireframeDepthSwap:
        movea.l ArenaBase,a0
        movea.l a0,a1
        adda.l #$4e012-HistoricalBase,a1
        move.w 2(a1),d1
        move.w (a1),2(a1)
        move.w d1,(a1)
        adda.l #$4e0ec-HistoricalBase,a0
        move.w d1,6(a0)              ; original fifth-plane low pointer
        ifne DepthLocalShade
        move.w d1,$9a(a0)            ; sixth-plane low pointer, same frame
        endc
        ; Camera position already updated by original 25Hz state machine.
        ; The real palette changes smoothly as the whole logo zooms in.
        bsr.s WireframeDepthPalette
        rts

WireframeDepthPalette:
        ; a0 = phase Copper list. Camera Z is signed Q3 positive distance.
        ; Linear 4..15 nibble fade, dark gray at Z=3000, white at Z<=260.
        ; Round nearest with full 32-bit numerator; clamp both endpoints.
        movea.l ArenaBase,a1
        adda.l #$4ed74-HistoricalBase,a1
        move.w (a1),d0
        subi.w #260*8,d0
        ble.s .white
        cmpi.w #(3000-260)*8,d0
        bhs.s .dark
        mulu #11,d0
        addi.l #(3000-260)*4,d0
        divu #(3000-260)*8,d0
        moveq #15,d2
        sub.w d0,d2
        bra.s .rgb
.white:
        moveq #15,d2
        bra.s .rgb
.dark:
        moveq #4,d2
.rgb:
        move.w d2,d0
        lsl.w #4,d0
        or.w d0,d2
        lsl.w #4,d0
        or.w d0,d2
        lea $5e(a0),a1              ; COLOR16 value in original Copper list
        ifne DepthLocalShade
        moveq #13,d0
        else
        moveq #15,d0
        endc
.colors:
        move.w d2,(a1)
        addq.l #4,a1
        dbra d0,.colors
        ifne DepthLocalShade
        ; The two omitted constant Copper slots are reloaded by CPU.
        move.w d2,$1bc(a6)
        move.w d2,$1be(a6)
        endc
        rts

WireframeDepthDraw:
        ; Reproduce the original first 8-byte instruction overwritten by
        ; InstallWireframeDepth, then draw the entire original white mask
        ; with the unmodified historical routine. Its geometry is exact.
        move.l #$ffffffff,68(a6)
        movea.l ArenaBase,a5
        adda.l #$4e44a-HistoricalBase,a5
        jsr (a5)

        ; Wait for its final line before changing high pointer words.
        bsr.w WireframeDepthWait
        move.l #$ffffffff,68(a6)
        move.w #$8000,116(a6)
        move.w #$ffff,114(a6)
        move.w #$0028,96(a6)
        move.w #$0028,102(a6)
        movea.l ArenaBase,a5
        move.l a5,d0
        addi.l #DepthShadeBase,d0
        swap d0
        move.w d0,72(a6)
        move.w d0,84(a6)

        ; Same original edge descriptors; z comes from the Q3 rotated XYZ
        ; array and XY from the exact existing projection. The average of
        ; the two endpoint Zs classifies each whole line, with positive Z
        ; farther from the viewer (larger perspective denominator).
        movea.l a5,a1
        adda.l #$77000-HistoricalBase,a1
        movea.l a5,a2
        adda.l #$78000-HistoricalBase,a2
        movea.l a5,a3
        adda.l #$4ea82-HistoricalBase,a3
        movea.l a5,a4
        adda.l #$4e334-HistoricalBase,a4
.nextObject:
        movea.l (a3)+,a0
        move.w 4(a0),d7
        movea.l 6(a0),a0
.nextEdge:
        move.w (a0)+,d4
        move.w (a0)+,d5
        move.w d4,d6
        add.w d6,d6
        add.w d4,d6
        add.w d6,d6
        move.w 4(a2,d6.w),d6         ; z1 at 6*index+4
        move.w d5,d0
        add.w d0,d0
        add.w d5,d0
        add.w d0,d0
        add.w 4(a2,d0.w),d6          ; z1+z2 (twice mean), signed Q3

        ifne DepthShadeDither
        cmpi.w #-1152,d6
        ble.s .skip
        move.w #$8888,d3
        cmpi.w #-384,d6
        ble.s .pattern
        move.w #$aaaa,d3
        cmpi.w #384,d6
        ble.s .pattern
        move.w #$eeee,d3
        cmpi.w #1152,d6
        ble.s .pattern
        move.w #$ffff,d3
.pattern:
        bsr.w WireframeDepthWait
        move.w d3,114(a6)
        else
        ; Keep the front-facing flat logo bright and darken receding edges.
        tst.w d6
        ble.s .skip
        endc

        lsl.w #2,d4
        move.w 0(a1,d4.w),d0
        move.w 2(a1,d4.w),d2
        lsl.w #2,d5
        move.w 0(a1,d5.w),d1
        move.w 2(a1,d5.w),d3
        jsr (a4)                    ; same line renderer, now shade pointer
.skip:
        cmpi.w #$00ff,(a0)
        bne.w .nextEdge
        ; Projected and transformed vertex arrays concatenate objects.
        move.w d7,d4
        lsl.w #2,d4
        adda.w d4,a1
        move.w d7,d4
        add.w d4,d4
        add.w d7,d4
        add.w d4,d4
        adda.w d4,a2
        tst.l (a3)
        bne.w .nextObject
        ; Both masks must be complete before their common Copper swap.
        bsr.w WireframeDepthWait
        rts
