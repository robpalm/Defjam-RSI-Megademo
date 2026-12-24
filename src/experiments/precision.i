; Experimental parts 4/5/6. Include in the ordinary MegademoCode section.
; InstallPreciseEffects runs after relocation (not in the archived image).
; All historical data pointers below are offsets from the owned arena.

InstallPreciseEffects:
        movem.l d0-d7/a0-a6,-(sp)
        movea.l ArenaBase,a5

        ; Retain three fraction bits in all input and transformed vertices.
        ; Perspective distance uses the same scale; projection is unchanged.
        movea.l a5,a0
        adda.l #$4eaac-HistoricalBase,a0
        move.w #60*3-1,d7
        bsr.w PrecisionScaleVertices
        movea.l a5,a0
        adda.l #$4ecee-HistoricalBase,a0
        move.w #8*3-1,d7
        bsr.w PrecisionScaleVertices
        movea.l a5,a0
        adda.l #$288ec-HistoricalBase,a0
        move.w #72*3-1,d7
        bsr.w PrecisionScaleVertices

        movea.l a5,a0
        adda.l #$4ed74-HistoricalBase,a0
        move.w #3000*8,(a0)
        move.w #150*8,$288ea-HistoricalBase(a5)

        ; Scale only the six camera-distance immediates. Angles, speeds,
        ; mouse advance, scroller and fade timers stay in their old units.
        movea.l a5,a0
        adda.l #$4e500-HistoricalBase,a0
        move.w #25*8,$2e(a0)
        move.w #170*8,$36(a0)
        move.w #2*8,$46(a0)
        move.w #260*8,$4e(a0)
        move.w #260*8,$5a(a0)
        move.w #170*8,$74(a0)

        ; Same 1-degree indexing and addresses; better signed coefficients.
        ; 450 entries permit a 90-degree-offset cosine lookup.
        movea.l a5,a0
        adda.l #$4e6de-HistoricalBase,a0
        bsr.w PrecisionCopyTrig
        lea $28534-HistoricalBase(a5),a0
        bsr.w PrecisionCopyTrig
        ; Initially stationary axes are not refreshed by the part 4 lookup.
        movea.l a5,a0
        adda.l #$4ea62-HistoricalBase,a0
        bsr.w PrecisionInitAxes
        lea $288b8-HistoricalBase(a5),a0
        bsr.w PrecisionInitAxes

        ; Hook relocated entry points with JMP to native executable code.
        ; Write after RelocateBank, as the original entry operands may be
        ; present in the historical relocation map.
        movea.l a5,a0
        adda.l #$4e58c-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #PrecisionRotate4,(a0)
        lea $283fa-HistoricalBase(a5),a0
        move.w #$4ef9,(a0)+
        move.l #PrecisionRotate6,(a0)
        movea.l a5,a0
        adda.l #$48c74-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #PrecisionOrbits,(a0)
        movem.l (sp)+,d0-d7/a0-a6
        rts

PrecisionScaleVertices:
.loop:
        move.w (a0),d0
        lsl.w #3,d0
        move.w d0,(a0)+
        dbra d7,.loop
        rts

PrecisionCopyTrig:
        lea PrecisionTrigQ15(pc),a1
        move.w #225-1,d7
.loop:
        move.l (a1)+,(a0)+
        dbra d7,.loop
        rts

PrecisionInitAxes:
        move.w #32767,2(a0)
        move.w #32767,8(a0)
        move.w #32767,14(a0)
        rts

; Both historical phases have the same object descriptor and output layout.
; a0-a2: pointers to (sin,cos,-sin) triplets, a3: output, a5: object list.
PrecisionRotate4:
        move.l a6,-(sp)
        movea.l ArenaBase,a6
        movea.l a6,a5
        adda.l #$4ea82-HistoricalBase,a5
        movea.l a6,a3
        adda.l #$78000-HistoricalBase,a3
        movea.l a6,a0
        adda.l #$4ea62-HistoricalBase,a0
        bra.s PrecisionRotate
PrecisionRotate6:
        move.l a6,-(sp)
        movea.l ArenaBase,a6
        lea $288d8-HistoricalBase(a6),a5
        movea.l a6,a3
        adda.l #$78000-HistoricalBase,a3
        lea $288b8-HistoricalBase(a6),a0
PrecisionRotate:
        lea 6(a0),a1
        lea 12(a0),a2
        ; Rotate the three basis vectors once per animation step. This
        ; creates a signed Q14 matrix from Q15 sin/cos. The Q14 basis fits
        ; in the signed 16-bit operand of MULS, even for cardinal angles.
        ; Matrix row-major on stack; only 18 bytes, no extra chip storage.
        lea -18(sp),sp
        move.w #16384,d0
        moveq #0,d1
        moveq #0,d2
        bsr.w PrecisionBasis
        move.w d0,(sp)
        move.w d1,6(sp)
        move.w d2,12(sp)
        moveq #0,d0
        move.w #16384,d1
        moveq #0,d2
        bsr.w PrecisionBasis
        move.w d0,2(sp)
        move.w d1,8(sp)
        move.w d2,14(sp)
        moveq #0,d0
        moveq #0,d1
        move.w #16384,d2
        bsr.w PrecisionBasis
        move.w d0,4(sp)
        move.w d1,10(sp)
        move.w d2,16(sp)
        movea.l sp,a2

        ; Matrix times each Q3 vertex needs 9 MULS (legacy: 12).
        ; Round once after each full dot product, not after each Euler
        ; axis. Output is the same 3-word format, now with Q3 precision.
.nextObject:
        movea.l (a5)+,a4
        move.w 4(a4),d7
        movea.l (a4),a6
.nextVertex:
        move.w (a6)+,d0
        move.w (a6)+,d1
        move.w (a6)+,d2
        beq.w .planarVertex          ; 60/68 part-4 vertices have z=0
        move.w d0,d3
        move.w d1,d4
        move.w d2,d5
        muls 0(a2),d3
        muls 2(a2),d4
        muls 4(a2),d5
        add.l d4,d3
        add.l d5,d3
        addi.l #8192,d3
        add.l d3,d3
        add.l d3,d3
        swap d3
        move.w d3,(a3)+

        move.w d0,d3
        move.w d1,d4
        move.w d2,d5
        muls 6(a2),d3
        muls 8(a2),d4
        muls 10(a2),d5
        add.l d4,d3
        add.l d5,d3
        addi.l #8192,d3
        add.l d3,d3
        add.l d3,d3
        swap d3
        move.w d3,(a3)+

        move.w d0,d3
        move.w d1,d4
        move.w d2,d5
        muls 12(a2),d3
        muls 14(a2),d4
        muls 16(a2),d5
        add.l d4,d3
        add.l d5,d3
        addi.l #8192,d3
        add.l d3,d3
        add.l d3,d3
        swap d3
        move.w d3,(a3)+
        bra.s .vertexDone

.planarVertex:
        ; Same dot products with the zero Z term omitted. No rounding,
        ; matrix, coordinates or perspective arithmetic is changed.
        move.w d0,d3
        move.w d1,d4
        muls 0(a2),d3
        muls 2(a2),d4
        add.l d4,d3
        addi.l #8192,d3
        add.l d3,d3
        add.l d3,d3
        swap d3
        move.w d3,(a3)+

        move.w d0,d3
        move.w d1,d4
        muls 6(a2),d3
        muls 8(a2),d4
        add.l d4,d3
        addi.l #8192,d3
        add.l d3,d3
        add.l d3,d3
        swap d3
        move.w d3,(a3)+

        move.w d0,d3
        move.w d1,d4
        muls 12(a2),d3
        muls 14(a2),d4
        add.l d4,d3
        addi.l #8192,d3
        add.l d3,d3
        add.l d3,d3
        swap d3
        move.w d3,(a3)+
.vertexDone:
        subq.w #1,d7
        bne.w .nextVertex
        tst.l (a5)
        bne.w .nextObject
        lea 18(sp),sp
        movea.l (sp)+,a6
        rts

; Rotate a signed Q14 vector around X/Y/Z using signed Q15 coefficients.
; Round to nearest Q14 component after each axis. ADD.L + SWAP extracts
; the same signed bits as a 15-bit arithmetic shift, without a 68020 op.
; Called only three times per frame, to build the matrix.
PrecisionBasis:
        move.w d1,d3
        move.w d2,d4
        move.w d3,d5
        move.w d4,d6
        muls 2(a0),d3
        muls 0(a0),d4
        muls 4(a0),d5
        muls 2(a0),d6
        add.l d4,d3
        add.l d6,d5
        addi.l #16384,d3
        addi.l #16384,d5
        add.l d3,d3
        add.l d5,d5
        swap d3
        swap d5
        move.w d3,d1
        move.w d5,d2

        move.w d0,d3
        move.w d2,d4
        move.w d3,d5
        move.w d4,d6
        muls 2(a1),d3
        muls 4(a1),d4
        muls 0(a1),d5
        muls 2(a1),d6
        add.l d4,d3
        add.l d6,d5
        addi.l #16384,d3
        addi.l #16384,d5
        add.l d3,d3
        add.l d5,d5
        swap d3
        swap d5
        move.w d3,d0
        move.w d5,d2

        move.w d0,d3
        move.w d1,d4
        move.w d3,d5
        move.w d4,d6
        muls 2(a2),d3
        muls 0(a2),d4
        muls 4(a2),d5
        muls 2(a2),d6
        add.l d4,d3
        add.l d6,d5
        addi.l #16384,d3
        addi.l #16384,d5
        add.l d3,d3
        add.l d5,d5
        swap d3
        swap d5
        move.w d3,d0
        move.w d5,d1
        rts

; Part 5's radii (124,70) are fixed in the historical data. These two
; tables round ideal cosine positions once at build time; 12 MULS/frame
; and the legacy low-word-only ASR.W are no longer necessary.
PrecisionOrbits:
        movem.l a2/a5,-(sp)
        movea.l ArenaBase,a5
        movea.l a5,a0
        adda.l #$4923e-HistoricalBase,a0
        movea.l a5,a1
        adda.l #$48b44-HistoricalBase,a1
        movea.l a5,a2
        adda.l #$48b3a-HistoricalBase,a2
        lea PrecisionOrbitX(pc),a4
        lea PrecisionOrbitY(pc),a5
        moveq #6,d1
.loop:
        movea.l (a0)+,a3
        move.w (a1),d0
        add.w (a2),d0
        bsr.s PrecisionWrapAngle
        move.w d0,(a1)+
        add.w d0,d0
        move.w 0(a4,d0.w),d2
        addi.w #144,d2
        move.w d2,2(a3)
        move.w (a1),d0
        add.w 2(a2),d0
        bsr.s PrecisionWrapAngle
        move.w d0,(a1)+
        add.w d0,d0
        move.w 0(a5,d0.w),d2
        addi.w #84,d2
        move.w d2,4(a3)
        subq.b #1,d1
        bne.s .loop
        movem.l (sp)+,a2/a5
        rts

PrecisionWrapAngle:
        tst.w d0
        bmi.s .negative
        cmpi.w #360,d0
        blo.s .done
        subi.w #360,d0
.done:
        rts
.negative:
        addi.w #360,d0
        rts

        include "src/experiments/precision-tables.i"
