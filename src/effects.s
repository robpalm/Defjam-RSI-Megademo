; Recovered 68000 routines, mechanically translated from active code.
; The original byte layout is retained to make the reviewed relocation manifest
; applicable. Region include files are built as a binary, then the documented
; compatibility patches are applied and runtime addresses are relocated.
; Unclassified/data gaps are separate zeroed-code data assets.
ABSEXECBASE equ $4
ADKCON equ $dff09e
AUD0LCH equ $dff0a0
AUD0LEN equ $dff0a4
AUD0VOL equ $dff0a8
AUD1LCH equ $dff0b0
AUD1LEN equ $dff0b4
AUD1VOL equ $dff0b8
AUD2LCH equ $dff0c0
AUD2LEN equ $dff0c4
AUD2VOL equ $dff0c8
AUD3LCH equ $dff0d0
AUD3LEN equ $dff0d4
AUD3VOL equ $dff0d8
AUTO_INT3 equ $6c
AUTO_INT4 equ $70
BLTAFWM equ $dff044
CIAA_CRB equ $bfef01
CIAA_ICR equ $bfed01
CIAA_PRA equ $bfe001
CIAA_SDR equ $bfec01
CIAA_TBHI equ $bfe701
CIAA_TBLO equ $bfe601
COLOR00 equ $dff180
DMACON equ $dff096
DMACONR equ $dff002
HARDBASE equ $dff000
POTGOR equ $dff016
TRAPV equ $1c
TRAP_01 equ $80
TRAP_13 equ $b0
VHPOSR equ $dff006
        org $28000
        include "src/effects/06-closing-globe.i"
        incbin "assets/recovered/megademo-data.bin",$12d4,$1f52c
        include "src/effects/05-rotating-logo.i"
        incbin "assets/recovered/megademo-data.bin",$21938,$6c8
        include "src/effects/01-title-and-stars.i"
        incbin "assets/recovered/megademo-data.bin",$22810,$8d4
        include "src/effects/music-replay.i"
        incbin "assets/recovered/megademo-data.bin",$23696,$18c
        include "src/effects/intertitle.i"
        incbin "assets/recovered/megademo-data.bin",$23ce6,$31a
        include "src/effects/02-lettering-and-scroll.i"
        incbin "assets/recovered/megademo-data.bin",$24614,$9ec
        include "src/effects/03-sword-and-logo.i"
        incbin "assets/recovered/megademo-data.bin",$2595c,$6a4
        include "src/effects/04-wireframe-and-scroll.i"
        incbin "assets/recovered/megademo-data.bin",$270da,$21026
