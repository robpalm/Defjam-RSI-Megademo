ExecBase       equ 4
DMACONR        equ $dff002
COP1LC         equ $dff080
COP2LC         equ $dff084
COPJMP1        equ $dff088
DMACON         equ $dff096
CIAA_PRA       equ $bfe001

OpenLibrary    equ -552
CloseLibrary   equ -414
AllocMem       equ -198
FreeMem        equ -210
Forbid         equ -132
Permit         equ -138
LoadView       equ -222
WaitBlit       equ -228
WaitTOF        equ -270
OwnBlitter     equ -456
DisownBlitter  equ -462
GfxView        equ 34
GfxCopInit     equ 38
GfxLOF         equ 50
MEMF_CHIP_CLEAR equ $10002

; Save and clear sprite DMA, but never enable it for our bitplane-only display.
DMA_SPRITE     equ $0020
DMA_COPPER     equ $0080
DMA_BITPLANE   equ $0100
DMA_MASTER     equ $0200
DisplayOwned   equ DMA_COPPER+DMA_BITPLANE+DMA_MASTER
DisplayDMA     equ DMA_COPPER+DMA_BITPLANE+DMA_SPRITE

VPOSR          equ $dff004
VHPOSR         equ $dff006
BLTCON0        equ $dff040
BLTCON1        equ $dff042
BLTAFWM        equ $dff044
BLTAPTH        equ $dff050
BLTDPTH        equ $dff054
BLTSIZE        equ $dff058
BLTAMOD        equ $dff064
BLTDMOD        equ $dff066
DMA_BLITTER    equ $0040
INTREQ equ $dff09c
