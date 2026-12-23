# Recovery notes

## Archive and image

The archive is the complete 901,120-byte ADF (immutable). Member 1 is the 128,168-byte HUNK. Use `python3 tools/analyze-megademo.py` to validate and extract the exact member and decode both layers into `analysis/generated/`.

| Original range/entry | Role |
|---|---|
| $28000 | Closing globe and text pages |
| $48800 | Rotating logo letters and scroller |
| $4A000 | Title/sprite-star opening |
| $4B000 | Historical top-level dispatcher |
| $4B0D8 | Blank Copper list |
| $4B0E4 | Replay initialization |
| $4B1F4 | Replay tick |
| $4B822 | Animated intertitle |
| $4C000 | Animated lettering, scroller |
| $4D000 | Sword and logo |
| $4E000 | Wireframe and scroller |
| $70000–$7FFFF | Dynamic graphics, Copper and sprite workspace |

The image spans $28000–$700FF; the arena extends to $7CFFF in historical coordinates. The upper bound was reduced after checking the generated double-Copper-list end and compacting the sword screen buffers; the exact size plus alignment padding permits the 512 KiB A1000. The restored resource uses 649 long relocations, 63 high-word relocations and explicit fixups for graphics.library, the random-byte routine and private silence. All offsets are relative to the copied image; see relocation manifest. The opcode/byte patches are verified against the hash-locked decoded image. The active CFG contains 2,860 instructions; `src/effects/` assembles them from named include files. The data asset has zeroed active instruction bytes. `-Fbin -no-opt` output matches the complete original decoded image SHA-256, before compatibility patches. `tools/annotate-megademo.py` regenerates the separately retained IRA listings from the original extraction. The mechanically lifted source retains historical data layout and only partly semantic symbols; further hand refactoring is optional.

Original addresses appear only as image offsets and in historical evidence. Exec AllocMem or checked AllocAbs acquires owned Chip RAM at a congruent address. An allocation failure returns without taking display/audio ownership; no fixed historic addresses are blindly claimed.

## Verification records

- A500/KS1.3 PAL direct launch: arena $18000 (delta −$10000), title code $3A000. Confirmed exception fix at original $4A75E: address error due to an odd pointer derived from modified CIA-init opcodes. LEA makes the seed source even and local.
- Successful scripted clicks at 20, 50, 80, 110, 140 and 170 seconds; AmigaDOS prompt at 185 seconds.
- Captures of title at 12 and 16 seconds, second part at 64s (PC $3C236), parts 3–6 at 75, 105, 135, 165 seconds.
- Mixed audio RMS between 25 and 170 seconds 0.11–0.19 in normalized float output, silent opening, absence of sustained music after return. This is evidence of sustained playback, not sample-exact fidelity.
- ADF companion readback equal to the exact resource bytes.

- A1000/KS1.2 PAL, 512 KiB, booted Refined ADF with Kickstart disk replaced at 40s. Opening verified at 85s. Resumed the booted state at 84s; clicks 90,120,150,180,210,240s and AmigaDOS 1.2 prompt at 255s. Sustained music before exit; after exit WAV held two constant DC channel levels (no continued musical signal).
- Final A500 direct run after exact VS Code build flags and active source-lift: clicks 20,50,80,110,140,170s, AmigaDOS 1.3 at 185s.
- Source/data-only independent build and 28 automated tests passed. Original disk SHA unchanged.

## Visual observations raised during live review

### Sword tip separation

Initial A500/ECS comparison yielded an exact pixel match between archival and Refined, both with a disconnected tip. Fenzie then confirmed the original A1000/KS1.2 displays the full blade, so the defect was environment dependent, not intentional. A500 ECS and A500 OCS with the same Kickstart/build and scripted clicks confirmed a chipset-dependent difference. Saved states had identical CPU registers/PC, Copper settings, DMA and bitplane controls; RAM comparison found 161 differing bytes only in the first 20 rows of three planes of the displayed sword buffer.

At original $4D600, `MULU #40,D1` multiplies a signed Y coordinate before clipping. Negative Y becomes a large unsigned value, adding $280000 to the address. A 512 KiB OCS address mask wraps this away, while ECS leaves an incorrect $80000 displacement. The reviewed patch changes the opcode to `MULS`, allowing the existing negative-Y clipping code to skip offscreen rows and correct the destination/source pointers before each blit. Completely offscreen objects return without a blit, visible height is bounded to 201 rows. All three final captures (A500 ECS, A500 OCS, A1000 OCS) match the complete blade pixel-for-pixel.

The review also found the historical second five-plane buffer at $72300 with $2800-byte stride reached $7EB00, beyond the $7D000 arena and A1000 Exec Chip RAM upper limit $7E800. The two sword screen buffers now use $2000-byte stride (201×40=8040 visible bytes, 8192 allocated per plane) at $65B00 and $6FB00, ending $79B00 exclusive. Initial Copper pointers, plane-step instructions and clear dimensions were updated together; source plane/asset strides are unchanged. The largest mapped title Copper list ends before $7D000 ($7B700 + 237×16 bytes plus terminator). The A1000 remains 512 KiB without extra RAM. The corrected A500/ECS and A1000/OCS screenshots are pixel-identical and match the earlier correct OCS blade. At A1000 sword completion, the Exec MemList free chunks sum to the exact header count $2508; the final free chunk $7D000–$7E800 remains intact, including its $1800 length and link.

### Hidden fragment rows (follow-up)

The initial $2000 stride was insufficient: the seven stone trajectories draw below the 201-line display, with a maximum exclusive plane offset of 9842 bytes (including horizontal word alignment). Drawing the hidden rows therefore crossed into the next plane and reappeared at the upper left. This was a regression in the buffer compaction, not in the signed-Y fix. The seven object trajectories and dimensions are now checked by the active-source test. The final stride is $2680 (9856 bytes); five-plane buffers start at $65B00/$71B80, with clear height 616 × 80 bytes and an exclusive end of $7DC00. The arena is $55C00 bytes. The entire draw and erase footprint fits while the signed multiplication patch remains unchanged. The earlier $2000-stride findings above describe the superseded revision.

Copperline 1.4.0, PAL, M68000: original A1000/OCS with Kickstart 1.2, refined A500/ECS (Agnus ECS8372Rev4 with Kickstart 1.3) and refined A1000/OCS with Kickstart 1.2. Captured 1200 frames per run, spanning the complete sword sequence. Excluding the first transition frame, all 895 sword frames on A500 and all 894 on A1000 match an original sword frame byte-for-byte as PNGs; 128 distinct sword images are common to all three. This includes the fragments falling completely below the lower edge and returning to the logo. Enlarged arena tested through boot and all six transitions on the 512 KiB A1000, with normal AmigaDOS 1.2 exit at 250 seconds. All 28 automated tests passed; the archival ADF hash is unchanged.

### Wireframe scroller cadence

The active scroll step is at historical $4F0A8 (`SUBQ.W #2,ScrollCountdown` before a two-pixel Blitter shift), relokated $3F0A8 for this A500 run. The old Refined had 50 one-frame and 49 two-frame gaps in 100 measured hits (approximately 33.3 steps/s), whereas Original had 1,199 one-frame gaps in 1,200 hits. The custom register snapshots showed equal DMA enable state ($7DF) and BPLCON0 ($5200), but INTENAR differed ($606C refined versus $602C original): BLIT interrupt bit $0040 was enabled only in Refined's direct-run environment. The many line blits poll completion directly, making the OS interrupt work redundant.

The wrapper now saves INTENA.BLIT following OwnBlitter/WaitBlit, masks it and clears its requests, restores the prior enable just before DisownBlitter. The exact same 1,200-step debugger measurement after the correction yielded 1,199 one-frame gaps, zero skipped frames: the original 50 Hz scroller cadence. No visual effect code was changed.

After the BLIT interrupt timing fix, both complete sequences were rerun: A500 direct, AmigaDOS 1.3 prompt at 185s; A1000 bootable ADF with 512 KiB, six clicks at 85, 115, 145, 175, 205 and 235s, AmigaDOS 1.2 prompt at 250s.
