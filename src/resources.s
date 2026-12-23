; Owned aligned arena, normal DOS resource I/O, and reviewed relocation
; tables. No address is overwritten unless Exec has granted the allocation.
AllocateArena:
        move.l ExecBase.w,a6
        ; Probe the exact size first, then reserve only the actual alignment
        ; padding, not a gratuitous full extra 64 KiB on a small machine.
        move.l #ArenaBytes,d0
        move.l #MEMF_CHIP,d1
        jsr AllocMem(a6)
        tst.l d0
        beq.s .search
        move.l d0,d6
        move.l d0,a1
        move.l #ArenaBytes,d0
        jsr FreeMem(a6)
        move.l d6,d7
        addi.l #$7fff,d7
        andi.l #AlignMask,d7
        addi.l #$8000,d7
        sub.l d6,d7
        addi.l #ArenaBytes,d7
        move.l d7,d0
        move.l #MEMF_CHIP_CLEAR,d1
        jsr AllocMem(a6)
        tst.l d0
        beq.s .search
        cmp.l d6,d0
        beq.s .exact
        move.l d0,a1
        move.l d7,d0
        jsr FreeMem(a6)
        bra.s .search
.exact:
        move.l d0,AllocationBase
        move.l d7,AllocationBytes
        addi.l #$7fff,d0
        andi.l #AlignMask,d0
        addi.l #$8000,d0
        move.l d0,ArenaBase
        moveq #0,d0
        rts
.search:
        ; On 512 KiB machines, a full extra 64 KiB may be unavailable.
        ; Search congruent starts; TypeOfMem and AllocAbs must both agree
        ; that this is Chip memory and free, not a historically fixed slot.
        move.l #$8000,d7
.candidate:
        move.l d7,a1
        jsr TypeOfMem(a6)
        btst #1,d0
        beq.s .next
        move.l d7,a1
        adda.l #ArenaBytes-1,a1
        jsr TypeOfMem(a6)
        btst #1,d0
        beq.s .next
        move.l #ArenaBytes,d0
        move.l d7,a1
        jsr AllocAbs(a6)
        tst.l d0
        beq.s .next
        move.l d0,AllocationBase
        move.l d0,ArenaBase
        move.l #ArenaBytes,AllocationBytes
        move.l d0,a0
        move.l #ArenaBytes/4,d1
.clear:
        clr.l (a0)+
        subq.l #1,d1
        bne.s .clear
        moveq #0,d0
        rts
.next:
        addi.l #$10000,d7
        cmpi.l #$200000-ArenaBytes,d7
        bls.s .candidate
        moveq #-1,d0
        rts

FreeArena:
        move.l AllocationBase,d0
        beq.s .done
        move.l d0,a1
        move.l AllocationBytes,d0
        move.l ExecBase.w,a6
        jsr FreeMem(a6)
        clr.l AllocationBase
        clr.l ArenaBase
.done:
        rts

RelocateBank:
        move.l ArenaBase,a1
        move.l a1,d1
        subi.l #HistoricalBase,d1
        lea LongRelocs(pc),a0
        move.w #(LongRelocsEnd-LongRelocs)/4-1,d7
.long:
        move.l a1,a2
        adda.l (a0)+,a2
        add.l d1,(a2)
        dbra d7,.long
        swap d1
        lea HighRelocs(pc),a0
        move.w #(HighRelocsEnd-HighRelocs)/4-1,d7
.high:
        move.l a1,a2
        adda.l (a0)+,a2
        add.w d1,(a2)
        dbra d7,.high
        lea GraphicsRelocs(pc),a0
        move.w #(GraphicsRelocsEnd-GraphicsRelocs)/4-1,d7
        move.l GraphicsBase,d0
        bsr.s PatchExternal
        lea RandomRelocs(pc),a0
        move.w #(RandomRelocsEnd-RandomRelocs)/4-1,d7
        move.l #RandomByte,d0
        bsr.s PatchExternal
        lea SilentRelocs(pc),a0
        move.w #(SilentRelocsEnd-SilentRelocs)/4-1,d7
        move.l #SilentSample,d0
        bsr.s PatchExternal
        rts
PatchExternal:
.loop:
        move.l a1,a2
        adda.l (a0)+,a2
        move.l d0,(a2)
        dbra d7,.loop
        rts

DosOpen equ -30
DosClose equ -36
DosRead equ -42
ModeOldFile equ 1005
OpenPack:
        move.l ExecBase.w,a6
        lea DosName(pc),a1
        moveq #0,d0
        jsr OpenLibrary(a6)
        move.l d0,PackDos
        beq.s .bad
        move.l d0,a6
        lea PackName(pc),a0
        bsr.s TryName
        tst.l d0
        bne.s .open
        lea PackDirect(pc),a0
        bsr.s TryName
        tst.l d0
        bne.s .open
        lea PackProgramDir(pc),a0
        bsr.s TryName
        tst.l d0
        beq.s .bad
.open:
        move.l d0,PackFile
        move.l d0,d1
        move.l #PackHeader,d2
        moveq #12,d3
        jsr DosRead(a6)
        cmpi.l #12,d0
        bne.s .bad
        cmpi.l #'MEGA',PackHeader
        bne.s .bad
        cmpi.l #ImageBytes,PackHeader+4
        bne.s .bad
        moveq #0,d0
        rts
.bad:
        moveq #-1,d0
        rts
TryName:
        move.l a0,d1
        move.l #ModeOldFile,d2
        jmp DosOpen(a6)

ReadBank:
        move.l PackDos,a6
        move.l PackFile,d1
        move.l ArenaBase,d2
        move.l #ImageBytes,d3
        jsr DosRead(a6)
        cmpi.l #ImageBytes,d0
        bne.s .bad
        move.l ArenaBase,a0
        move.l #ImageBytes/4,d1
        moveq #0,d2
.sum:
        add.l (a0)+,d2
        subq.l #1,d1
        bne.s .sum
        cmp.l PackHeader+8,d2
        bne.s .bad
        moveq #0,d0
        rts
.bad:
        moveq #-1,d0
        rts

ClosePack:
        move.l PackDos,d0
        beq.s .done
        move.l d0,a6
        move.l PackFile,d1
        beq.s .lib
        jsr DosClose(a6)
        clr.l PackFile
.lib:
        move.l PackDos,a1
        move.l ExecBase.w,a6
        jsr CloseLibrary(a6)
        clr.l PackDos
.done:
        rts

DosName: dc.b "dos.library",0
PackName: dc.b "megademo.dat",0
PackDirect: dc.b "RunProg:megademo.dat",0
PackProgramDir: dc.b "PROGDIR:megademo.dat",0
        even
