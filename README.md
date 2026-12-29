# Defjam & RSI — Megademo No. 1 (version 0.8)

**Defjam / Red Sector Inc. · Fenzie · 1988**

![Refined title effect](assets/preview/title.png)

I wrote this six-part Amiga megademo as Fenzie of Defjam, with graphics by Lorien and soundtrack by The Black Adder.

## Historical Background

The surviving demo was preserved from **Accumulators Demo Collection 09**, whose menu identifies entry 1 as “DEFJAM MEGADEMO BY FENZIE”. The collection credits Cityhunter and gives 3 November 1988; this dates the archival collection, not necessarily the production's release. The uncompressed ADF in the [public Scene.org archive](https://files.scene.org/view/demos/groups/accumulators/amiga/accumulators-demo_collection_09.zip) was independently downloaded and SHA-256 verified to be identical to the preserved disk. [Demozoo’s pack entry](https://demozoo.org/productions/260646/) corroborates the compilation date. The surviving executable explicitly calls itself version 0.8 (“many improvements left”). Refined 1.0 is the 2026 restoration release of this v0.8 source, not the separately catalogued historical v1.0.

### Helloween Party 1988

I recall developing this demo before or during [Helloween Party 1988](https://demozoo.org/parties/1497/), held at Haga School in Alvesta, Sweden, on 3–6 November. I remember a member of The Outrunners asking me at the party what the sword and logo meant. The collection disk's date of 3 November coincides with the first day of the event. Grendel's contemporary [party report in Scandinavian News #6 (December 1988)](https://www.byterapers.scene.org/scene-binpart.htm) independently lists Defjam among the groups present. This supports my recollection, but does not establish an exact release date or a competition entry.

## Original and Refined

- **Original v0.8 (1988):** `original/Accumulators-DemoCollection09.adf`, the complete untouched historical disk; select demo 1 in its menu. SHA-256 `a6f0731cc1806987ff339579293a6b1257f2b310cbbbaad6b4441ae078bf62f3`.
- **Refined 1.0 (2026):** `src/main.s` is the new system-facing assembler entry point. The six recovered 68000 effects, intertitle and music replay are built from named assembler include files in `src/effects/`. They retain the historical byte layout, and the build verifies the assembled image before applying documented compatibility patches and runtime relocation. The routines are mechanically lifted and annotated, rather than individually re-authored from scratch.

## The Original Production

1. Lorien's title image with Copper scanline-pointer scaling/flipping and sprite stars.
2. DEFJAM letter animation and bidirectional scroller.
3. Sword and metallic DEFJAM lettering.
4. Wireframe text/object and large scroller.
5. Rotating logo letters, stars and scroller.
6. Closing wireframe globe and text pages.

The historical MEGADEMO intertitle separates the first five parts; left click advances (the transitions are animated). The final left click returns to AmigaDOS. The historical opening has no main music; the soundtrack begins after the first transition.

## Restoration Journey

The original member is a 128,168-byte HUNK executable. Two layers were recovered: a backwards Tetragon-style LZ stream and marker-$5E RLE, recovering 184,670 and then 295,168 bytes. SHA-256 verifies each stage. The original memory map spans $28000–$700FF, with workspaces above the decoded data. Relocating hundreds of 32-bit operands alone is insufficient: Copper and Blitter high words, descriptor tables, sprite addresses, code pointers and in-place writable state also depend on the layout.

The Refined entry point owns a dynamically allocated and aligned Chip RAM arena (64-KiB-congruent addresses preserve the original low-word pointer arithmetic). It dynamically opens graphics.library, reserves Paula with audio.device, takes and releases the Blitter, uses an Exec vertical-blank server rather than overwriting the native interrupt vector, and restores the caller's display and DMA state. Original TRAP-based supervisor changes, unsafe CIA timer writes and self-modifying alerts are removed. While owning the Blitter, Refined saves and masks the Blitter interrupt because the effects poll BBUSY; direct DOS launch can otherwise spend enough CPU time servicing line-blit interrupts to miss PAL frames. The original 50 Hz vector scroller cadence is restored and the prior interrupt enable is returned on exit. A particularly subtle historical star routine loaded the first four instruction bytes as a ROM pointer; after replacing timer instructions it would form an odd address. A local even address and private PRNG remove that dependency. The star distribution may differ from the historical CIA/ROM-derived seed, while the visual behavior remains.

See [analysis/restoration.md](analysis/restoration.md) and [analysis/relocations.json](analysis/relocations.json) for the reviewed compatibility map. The original data, including its text, is unchanged. The pipeline assembles 2,860 active instructions from named source files, matches the recovered image byte-for-byte, then applies explicitly verified byte patches and relocation offsets. Further semantic naming and modernization of individual routines remain possible; the image hash deliberately prevents accidental changes until the corresponding map is updated.

## Build & Run

Open the project in VS Code and press Cmd+Shift+B (**Amiga: Build**). This creates the executable and companion `build/megademo.dat`; both are required. The normal Copperline A500 direct run works with the resource in the same directory. **Amiga: ADF Refined** creates a bootable disk and verifies the resource readback. The original-disk task copies the archival ADF without altering it. Python 3, vasm, vlink, copperline-ctl and xdftool are required for the respective tasks; no private template is needed. The build uses the named assembler routines and checked data gaps, not the archive disk. Tested from an isolated copy containing only source, data asset, patch/relocation manifest and build helper, without the original disk or private template. All 28 unit tests pass.

## Recovered Assets

The raw data gaps are under `assets/recovered/megademo-data.bin`; the active instruction bytes have been zeroed there so the actual machine code comes from assembler. Screenshots for five effects (the closing page contains historical personal contact information) and a short soundtrack excerpt are under `assets/preview/`. The text transcription is [assets/scrolltext.txt](assets/scrolltext.txt), a reading copy, not a separately edited build input. In the first scroller words are sometimes reversed by design.

## Compatibility & Validation

Copperline A500, PAL, KS1.3: all six visual parts and intertitle transitions verified, music continuous after the first transition, clean return to the AmigaDOS 1.3 prompt after the sixth left click. Runtime resource ADF readback matches byte-for-byte. The modernized layout intentionally preserves visual effects rather than requiring byte-identical reconstructed executable code. Copperline A1000, PAL, KS1.2, 512 KiB: Refined ADF boot and animated title verified after reducing the arena and allocating exact alignment padding. All six click advances complete and return to AmigaDOS 1.2; the active score plays throughout the five music parts. The emulator WAV retains a constant (non-musical) DC level after exit on A1000, unlike the near-silent A500 capture. The sword originally rendered correctly on the A1000/OCS but not A500/ECS: the historical unsigned multiplication of a negative Y coordinate relied on 512 KiB Agnus address wrapping. Correct signed clipping now produces the same complete sword on both models (716×540, zero pixel differences). The sword’s two five-plane buffers use a 9856-byte plane stride. This preserves the 201 visible rows and the hidden rows used by the falling stone fragments, keeping the complete animation inside owned Chip RAM. On Copperline 1.4.0, 895 consecutive sword frames on A500/ECS and 894 on A1000/OCS match the archival A1000 animation pixel-for-pixel after the initial transition frame. The final A1000 boot and all six click advances still return to AmigaDOS 1.2 with 512 KiB. For the wireframe scroller, 1,200 consecutive scroll-step breakpoints in both Original and the corrected Refined show precisely one step each PAL frame (1,199 consecutive intervals). Later Kickstart versions are not yet verified.

## Original Scrolltext (Excerpt)

> Defjam and Red Sector Megademo Nr. 1. All routines made by Fenzie and all graphic made by Lorien! Ideas by Fenzie and Lorien. Version 0.8 (many improvements left)…

> Welcome to Defjam and Red Sector's Megademo. First a message from Fenzie and Lorien: The Young Ones are no longer alive, but the members are still alive, now in Defjam. Defjam routines by Fenzie, graphics by Lorien and soundtrack by The Black Adder. Press mousebutton to go on.

These are normalized readings of the active original scrollers. The complete historical bytes remain in the preserved image; personal contact details are not repeated in this reading copy.

## Credits & Acknowledgements

- Code and text: Mr Magoo / Fenzie (Robert Palmqvist), as credited by the active scrolltext.
- Graphics: Lorien (Petrus Kärkkäinen), explicitly credited in the graphics and scrolltext.
- Soundtrack: The Black Adder (Mårten Sundling), as credited by the original.
- Ideas: Fenzie and Lorien.
- Historical compilation: Cityhunter (Accumulators).
- 2026 compatibility restoration: my own restoration, with assistance from ChatGPT.
