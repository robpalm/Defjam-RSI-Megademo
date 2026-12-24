; Director's Cut: exact projection and single-draw globe edges.
; Include in MegademoCode, call InstallWireframeSpeed after
; InstallPreciseEffects (and after RelocateBank). No archived data modified.
;
; Scratch begins at historical $7C000, beyond the intertitle Copper list and
; phase 4/6 display/vertex workspaces ($79000 exclusive). Per-phase generation
; occurs before its own display setup. At most 2201 words, $7D132 exclusive,
; within the existing $7DC00 arena. No extra Chip allocation.

WireframeRecipBase equ $7c000-HistoricalBase
WireframeRecipMin  equ 800
WireframeRecipMax4 equ 3000
WireframeRecipMax6 equ 1600

InstallWireframeSpeed:
        movem.l d0-d7/a0-a6,-(sp)
        movea.l ArenaBase,a5

        ; Phase wrappers build only their reciprocal range, before entering
        ; the historical main routine. The original MOVEM wrapper is
        ; reproduced verbatim by the native entry.
        movea.l a5,a0
        adda.l #$4e000-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WireframeBegin4,(a0)
        lea $28000-HistoricalBase(a5),a0
        move.w #$4ef9,(a0)+
        move.l #WireframeBegin6,(a0)

        ; Replace projection and globe polygon traversal only. Rotation,
        ; scroller, camera state, line drawing and phase ordering untouched.
        movea.l a5,a0
        adda.l #$4e4c2-HistoricalBase,a0
        move.w #$4ef9,(a0)+
        move.l #WireframeProject4,(a0)
        lea $283a8-HistoricalBase(a5),a0
        move.w #$4ef9,(a0)+
        move.l #WireframeProject6,(a0)
        lea $28322-HistoricalBase(a5),a0
        move.w #$4ef9,(a0)+
        move.l #WireframeUniqueGlobe,(a0)
        movem.l (sp)+,d0-d7/a0-a6
        rts

WireframeBegin4:
        movem.l d0-d7/a0-a6,-(sp)
        move.w #WireframeRecipMax4,d2
        bsr.w WireframePrepareRecip
        movea.l ArenaBase,a0
        adda.l #$4e016-HistoricalBase,a0
        jsr (a0)
        movem.l (sp)+,d0-d7/a0-a6
        rts

WireframeBegin6:
        movem.l d0-d7/a0-a6,-(sp)
        move.w #WireframeRecipMax6,d2
        bsr.w WireframePrepareRecip
        movea.l ArenaBase,a0
        lea $28016-HistoricalBase(a0),a0
        jsr (a0)
        movem.l (sp)+,d0-d7/a0-a6
        rts

WireframePrepareRecip:
        ; R[d] = floor(200 * 65536 / d), fits unsigned (and signed) word.
        ; The quotient is guaranteed <= 16384, so DIVU can't overflow.
        movea.l ArenaBase,a0
        adda.l #WireframeRecipBase,a0
        move.w #WireframeRecipMin,d1
.loop:
        move.l #200*65536,d0
        divu d1,d0
        move.w d0,(a0)+
        addq.w #1,d1
        cmp.w d2,d1
        bls.s .loop
        rts

; Both historical phases share descriptor and vertex-array layouts.
; a0 = projected XY words, a3 = Q3 rotated XYZ words, a5 = object list.
; a1 = reciprocal table, a2 = pointer to Q3 camera distance.
; d6 = maximum reciprocal index, a4 = object descriptor then scratch.
; Preserve a6 (custom register base) and exact projection-center offsets.
WireframeProject4:
        movea.l ArenaBase,a5
        movea.l a5,a0
        adda.l #$77000-HistoricalBase,a0
        movea.l a5,a3
        adda.l #$78000-HistoricalBase,a3
        movea.l a5,a1
        adda.l #WireframeRecipBase,a1
        movea.l a5,a2
        adda.l #$4ed74-HistoricalBase,a2
        adda.l #$4ea82-HistoricalBase,a5
        move.w #WireframeRecipMax4-WireframeRecipMin,d6
        move.w #100,-(sp)
        bra.s WireframeProject
WireframeProject6:
        movea.l ArenaBase,a5
        movea.l a5,a0
        adda.l #$77000-HistoricalBase,a0
        movea.l a5,a3
        adda.l #$78000-HistoricalBase,a3
        movea.l a5,a1
        adda.l #WireframeRecipBase,a1
        lea $288ea-HistoricalBase(a5),a2
        lea $288d8-HistoricalBase(a5),a5
        move.w #WireframeRecipMax6-WireframeRecipMin,d6
        move.w #106,-(sp)
WireframeProject:
.nextObject:
        movea.l (a5)+,a4
        move.w 4(a4),d7
.nextVertex:
        move.w (a2),d0
        add.w 4(a3),d0
        move.w d0,d4
        subi.w #WireframeRecipMin,d4
        cmp.w d6,d4
        bhi.s .divide
        add.w d4,d4
        move.w 0(a1,d4.w),d4

        move.w (a3),d1
        bsr.w WireframeQuotient
        addi.w #160,d1
        move.w d1,(a0)+
        move.w 2(a3),d1
        bsr.w WireframeQuotient
        add.w (sp),d1
        move.w d1,(a0)+
        bra.s .doneVertex
.divide:
        ; The early part 4 camera approach is deliberately unchanged.
        ; Direct DIVS also covers any denominator outside the table range.
        move.w (a3),d1
        muls #200,d1
        divs d0,d1
        addi.w #160,d1
        move.w d1,(a0)+
        move.w 2(a3),d1
        muls #200,d1
        divs d0,d1
        add.w (sp),d1
        move.w d1,(a0)+
.doneVertex:
        lea 6(a3),a3
        subq.b #1,d7
        bne.s .nextVertex
        tst.l (a5)
        bne.s .nextObject
        addq.l #2,sp
        rts

; Exact signed quotient truncating toward zero, as MULS #200 ; DIVS d0.
; Input d0=positive denominator, d1=signed coordinate, d4=floor reciprocal.
; Output d1.w. d2,d3,d5 clobbered; denominator/table/max/loop/pointers intact.
;
; For n=abs(x), P=n*R, exact value 200*n/d is in [P/65536, P/65536+n/65536).
; If low(P)+n < 65536, high(P) is therefore exact. Only on carry could
; it be one too small; verify (q+1)*d <= 200*n, using full 32-bit products.
; The unsigned path is followed by sign restoration, including negatives.
WireframeQuotient:
        move.w d1,d5
        bpl.s .absolute
        neg.w d1
.absolute:
        move.w d1,d2
        mulu d4,d1
        move.w d1,d3
        add.w d2,d3
        bcs.s .check
        swap d1
.sign:
        tst.w d5
        bpl.s .return
        neg.w d1
.return:
        rts
.check:
        swap d1
        addq.w #1,d1
        move.w d1,d3
        mulu d0,d3
        mulu #200,d2
        cmp.l d3,d2
        bhs.s .sign
        subq.w #1,d1
        bra.s .sign

; Draw the 154 unordered globe edges once. The historical table contains
; 84 closed polygons (308 directed edges), every edge exactly duplicated in
; reverse. Line mode is inclusive and its minterm sets pixels (not XOR).
; The original drawing routine is retained, including octant/tie handling.
WireframeUniqueGlobe:
        move.l #$ffffffff,68(a6)
        move.w #$8000,116(a6)
        move.w #$ffff,114(a6)
        move.w #$0028,96(a6)
        move.w #$0028,102(a6)
        ; Historical line renderer uses only low pointer writes for each
        ; line. Use the already-relocated high words from its original
        ; setup rather than hardcoding historical $0007.
        movea.l ArenaBase,a4
        move.l a4,d0
        addi.l #$70000-HistoricalBase,d0
        swap d0
        move.w d0,72(a6)
        move.w d0,84(a6)
        movea.l a4,a1
        adda.l #$77000-HistoricalBase,a1
        lea $2821e-HistoricalBase(a4),a4
        lea WireframeGlobePairs(pc),a0
        move.w #154-1,d6
.nextEdge:
        move.w (a0)+,d4
        move.w 0(a1,d4.w),d0
        move.w 2(a1,d4.w),d2
        move.w (a0)+,d4
        move.w 0(a1,d4.w),d1
        move.w 2(a1,d4.w),d3
        jsr (a4)
        dbra d6,.nextEdge
        rts

        include "src/experiments/wireframe-edges.i"
