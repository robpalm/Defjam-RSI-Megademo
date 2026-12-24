        include "src/hardware.i"
        section MegademoCode,code
        xdef Start,CallBank,PhaseIndex
; Six-phase compatibility restoration: the decoded original effects are
; loaded into one owned CHIP allocation and fixed up against its address.
; The OS, audio, random source and phase orchestration are modern code.
ArenaBytes     equ $55c00
ImageBytes     equ $48100
HistoricalBase equ $28000
AlignMask      equ $ffff0000
AllocAbs       equ -204
TypeOfMem      equ -534
AddIntServer   equ -168
RemIntServer   equ -174
MEMF_CHIP      equ 2
LVOIntVertB    equ 5

Start:
        movem.l d2-d7/a2-a6,-(sp)
        move.l ExecBase.w,a6
        lea GraphicsName(pc),a1
        moveq #0,d0
        jsr OpenLibrary(a6)
        move.l d0,GraphicsBase
        beq.w NoGraphics
        bsr.w AllocateArena
        tst.l d0
        bne.w FailArena
        bsr.w OpenPack
        tst.l d0
        bne.w FailPack
        bsr.w ReadBank
        tst.l d0
        bne.w FailRead
        bsr.w ClosePack
        bsr.w RelocateBank
        bsr.w InstallSwordExperiment
        bsr.w InstallSwordDrawExperiment
        bsr.w InstallPreciseEffects
        bsr.w InstallWireframeSpeed
        bsr.w InstallWireframeTempo
        bsr.w InstallWireframeDepth
        bsr.w InstallIntertitleSkip
        bsr.w InstallFinalAudioFade
        bsr.w InstallFinalVisualFade
        bsr.w ReservePaula
        tst.l d0
        bne.w FailPaula
        bsr.w TakePaulaRegisters
        move.l GraphicsBase,a6
        jsr OwnBlitter(a6)
        jsr WaitBlit(a6)
        ; The effects poll BBUSY. Avoid servicing a graphics interrupt
        ; for every line blit (direct DOS launches may leave INTENA.BLIT set).
        move.w INTENAR,d0
        andi.w #$0040,d0
        move.w d0,SavedBlitterIRQ
        move.w #$0040,INTENA
        move.w #$0040,INTREQ
        move.w #$0040,INTREQ
        move.w DMACONR,d0
        andi.w #$07ff,d0
        move.w d0,SavedDMA
        move.l GfxView(a6),SavedView
        move.l GfxLOF(a6),SavedLOF
        move.l GfxCopInit(a6),SavedCopInit
        suba.l a1,a1
        jsr LoadView(a6)
        jsr WaitTOF(a6)
        jsr WaitTOF(a6)
        move.l ExecBase.w,a6
        jsr Forbid(a6)
        move.l ArenaBase,d0
        addi.l #$4b0d8-HistoricalBase,d0
        move.l d0,BlankCopper
        move.l GraphicsBase,a6
        move.l d0,GfxCopInit(a6)
        move.l d0,GfxLOF(a6)
        move.w #$05af,DMACON
        move.l d0,COP1LC
        clr.w COPJMP1
        move.w #$83e0,DMACON
        bsr.w BlankSprites
        move.w #$ace1,RandomState

        ; Start with the title effect, then original intertitle transitions.
        move.w #1,PhaseIndex
        move.l #$4a000-HistoricalBase,d0
        bsr.w CallBank
        bsr.w Intertitle
        move.l #$4b0e4-HistoricalBase,d0
        bsr.w CallBank
        move.l ArenaBase,d0
        addi.l #$4b1f4-HistoricalBase,d0
        move.l d0,ActiveMusicTick
        move.l ExecBase.w,a6
        lea MusicInterrupt,a1
        moveq #LVOIntVertB,d0
        jsr AddIntServer(a6)

        move.w #2,PhaseIndex
        move.l #$4c000-HistoricalBase,d0
        bsr.w CallBank
        bsr.w Intertitle
        move.w #3,PhaseIndex
        move.l #$4d000-HistoricalBase,d0
        bsr.w CallBank
        bsr.w Intertitle
        move.w #4,PhaseIndex
        move.l #$4e000-HistoricalBase,d0
        bsr.w CallBank
        bsr.w Intertitle
        move.w #5,PhaseIndex
        move.l #$48800-HistoricalBase,d0
        bsr.w CallBank
        bsr.w Intertitle
        move.w #6,PhaseIndex
        move.l #$28000-HistoricalBase,d0
        bsr.w CallBank

        ; No native level-3 vector is modified.
        move.l ExecBase.w,a6
        lea MusicInterrupt,a1
        moveq #LVOIntVertB,d0
        jsr RemIntServer(a6)
        clr.l ActiveMusicTick
        move.w #$000f,DMACON
        clr.w $dff0a8
        clr.w $dff0b8
        clr.w $dff0c8
        clr.w $dff0d8
        move.l GraphicsBase,a6
        jsr WaitBlit(a6)
        move.w #$05af,DMACON
        bsr.w RestorePaulaRegisters
        move.l GraphicsBase,a6
        move.l SavedCopInit,GfxCopInit(a6)
        move.l SavedLOF,GfxLOF(a6)
        move.l SavedView,a1
        jsr LoadView(a6)
        move.l GfxCopInit(a6),COP1LC
        move.l GfxCopInit(a6),COP2LC
        clr.w COPJMP1
        move.w #$07ff,DMACON
        move.w SavedDMA,d0
        ori.w #$8000,d0
        move.w d0,DMACON
        move.l ExecBase.w,a6
        jsr Permit(a6)
        move.l GraphicsBase,a6
        jsr WaitTOF(a6)
        jsr WaitTOF(a6)
        ; Clear only requests raised by our own blits before handing back.
        move.w #$0040,INTREQ
        move.w #$0040,INTREQ
        move.w SavedBlitterIRQ,d0
        ori.w #$8000,d0
        move.w d0,INTENA
        jsr DisownBlitter(a6)
        bsr.w ReleasePaula
        moveq #0,d7
        bra.s Finish
FailPack:
        moveq #21,d7
        bra.s FailBeforeDisplay
FailArena:
        moveq #22,d7
        bra.s FailBeforeDisplay
FailRead:
        moveq #23,d7
        bra.s FailBeforeDisplay
FailPaula:
        moveq #24,d7
FailBeforeDisplay:
        bsr.w ClosePack
Finish:
        bsr.w FreeArena
        move.l GraphicsBase,a1
        move.l ExecBase.w,a6
        jsr CloseLibrary(a6)
        move.l d7,d0
        bra.s ReturnDOS
NoGraphics:
        moveq #20,d0
ReturnDOS:
        movem.l (sp)+,d2-d7/a2-a6
        rts

Intertitle:
        clr.w IntertitleClickArmed
        move.l #$4b822-HistoricalBase,d0
        ; Fall through to the common protected call.

CallBank:
        movem.l d0-d7/a0-a6,-(sp)
        move.l ArenaBase,a0
        adda.l d0,a0
        ; Keep the graphics interrupt's live Copper pointer consistent.
        lea PhaseCopperTable(pc),a1
.findCopper:
        move.l (a1)+,d1
        bmi.s .run
        cmp.l d0,d1
        beq.s .selectCopper
        addq.l #4,a1
        bra.s .findCopper
.selectCopper:
        move.l (a1),d1
        add.l ArenaBase,d1
        move.l GraphicsBase,a6
        move.l d1,GfxLOF(a6)
.run:
        lea $dff000,a6
        jsr (a0)
        move.l GraphicsBase,a6
        move.l BlankCopper,GfxLOF(a6)
        movem.l (sp)+,d0-d7/a0-a6
        rts

PhaseCopperTable:
        dc.l $4a000-HistoricalBase,$7a000-HistoricalBase
        dc.l $4c000-HistoricalBase,$7a000-HistoricalBase
        dc.l $4d000-HistoricalBase,$4d1a6-HistoricalBase
        dc.l $4e000-HistoricalBase,$4e0ec-HistoricalBase
        dc.l $48800-HistoricalBase,$48928-HistoricalBase
        dc.l $28000-HistoricalBase,$280be-HistoricalBase
        dc.l $4b822-HistoricalBase,$7a000-HistoricalBase
        dc.l -1

MusicServer:
        addq.w #1,RenderFrameCounter
        movem.l d0-d7/a0-a6,-(sp)
        move.l ActiveMusicTick,d0
        beq.s .done
        move.l d0,a0
        jsr (a0)
        bsr.w FinalAudioFadeTick
.done:
        movem.l (sp)+,d0-d7/a0-a6
        moveq #0,d0
        rts

RandomByte:
        ; Replacement for the original CIA-A timer-B random read.
        move.l d0,-(sp)
        move.w RandomState,d0
        lsr.w #1,d0
        bcc.s .feedback
        eori.w #$b400,d0
.feedback:
        move.w d0,RandomState
        move.b d0,d1
        movem.l (sp)+,d0
        rts

BlankSprites:
        lea $dff120,a0
        moveq #7,d0
.loop:
        move.l #SilentSample,(a0)+
        dbra d0,.loop
        rts

GraphicsName: dc.b "graphics.library",0
MusicName: dc.b "Defjam Megademo replay",0
        even
MusicInterrupt:
        dc.l 0,0
        dc.b 2,0
        dc.l MusicName,0,MusicServer
        even

        include "src/experiments/sword.i"
        include "src/experiments/sword-draw.i"
        include "src/experiments/precision.i"
        include "src/experiments/wireframe-speed.i"
        include "src/experiments/wireframe-tempo.i"
        include "src/experiments/wireframe-depth.i"
        include "src/experiments/intertitle.i"
        include "src/experiments/final-audio-fade.i"
        include "src/experiments/final-visual-fade.i"
        include "src/audio-device.s"
        include "src/resources.s"
        include "src/relocations.i"

        section MegademoState,bss
GraphicsBase: ds.l 1
ArenaBase: ds.l 1
AllocationBase: ds.l 1
AllocationBytes: ds.l 1
BlankCopper: ds.l 1
SavedView: ds.l 1
SavedLOF: ds.l 1
SavedCopInit: ds.l 1
SavedDMA: ds.w 1
SavedBlitterIRQ: ds.w 1
SavedPaulaIRQ: ds.w 1
SavedModulation: ds.w 1
RandomState: ds.w 1
PhaseIndex: ds.w 1
RenderFrameCounter: ds.w 1
SwordLastSwapFrame: ds.w 1
IntertitleClickArmed: ds.w 1
FinalVisualFadeActive: ds.w 1
FinalVisualFadeLastGain: ds.w 1
FinalVisualFadeBlack: ds.w 1
FinalVisualBlackFrame: ds.w 1
FinalVisualColors: ds.w 31
FinalVisualNibbles: ds.b 16
        even
ActiveMusicTick: ds.l 1
PackDos: ds.l 1
PackFile: ds.l 1
PackHeader: ds.b 12
AudioPort: ds.b 34
AudioIO: ds.b 68

        section MegademoSilent,bss_c
SilentSample: ds.l 2
