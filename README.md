# Defjam & RSI — Megademo — No. 1 (version 0.8)

![Refined title effect](assets/preview/title.png)

A six-part Amiga megademo by Fenzie of Defjam, with graphics by Lorien and soundtrack by The Black Adder. Preserved from **Accumulators Demo Collection 09**, whose menu identifies entry 1 as “DEFJAM MEGADEMO BY FENZIE”. The collection credits Cityhunter and gives 3 November 1988; this dates the archival collection, not necessarily the production's release. The uncompressed ADF in the [public Scene.org archive](https://files.scene.org/view/demos/groups/accumulators/amiga/accumulators-demo_collection_09.zip) was independently downloaded and SHA-256 verified to be identical to the preserved disk. [Demozoo’s pack entry](https://demozoo.org/productions/260646/) corroborates the compilation date. The surviving executable explicitly calls itself version 0.8 (“many improvements left”). Refined 1.0 is the 2026 restoration release of this v0.8 source, not the separately catalogued historical v1.0.

### Historical context: Helloween Party 1988

Fenzie recalls developing this demo before or during [Helloween Party 1988](https://demozoo.org/parties/1497/), held at Haga School in Alvesta, Sweden, on 3–6 November. He remembers a member of The Outrunners asking him at the party what the sword and logo meant. The collection disk's date of 3 November coincides with the first day of the event. Grendel's contemporary [party report in Scandinavian News #6 (December 1988)](https://www.byterapers.scene.org/scene-binpart.htm) independently lists Defjam among the groups present. This supports the author's recollection, but does not establish an exact release date or a competition entry.

## Director's Cut experiment (2026)

This branch starts from the historically faithful Refined 1.0, but revisits effects as if development had continued with more time and experience. The archived 1988 disk and Refined 1.0 on `main` remain unchanged.

### Part 2: full-width lettering and shorter intertitles

The original text uses horizontal overscan: eleven 32-pixel glyphs occupy 352 pixels, rather than a standard 320-pixel low-resolution screen. The archival Copper list fetches 22 words per line (44 bytes) with DDFSTRT/DDFSTOP set to $30/$D8. The original Copperline TV crop cuts the outer letters of full rows such as “RED SECTORS”; even full overscan clips the last letter with the original horizontal positioning. Director’s Cut moves the data fetch eight color-clock cycles earlier and delays both playfields four pixels (BPLCON1=$44), moving the display window and its contents 12 low-resolution pixels left. This retains the exact 352-pixel width, original glyphs, spacing, palette, and timing. The project's Copperline configuration uses Full overscan; the corrected original-sized lettering fits with a margin on both sides. A conventionally cropped 320-pixel viewport cannot show all 352 source pixels without reducing their size or spacing.

The intertitle prepares its own Copper list and sprite trajectories, then animates for 350 PAL frame waits (about seven seconds) in the historical version. It does not initialize the next effect or load assets during that timed animation. Music continues through the later transitions. Director's Cut reduces the countdown to 150 frame waits (three seconds), preserving the transition artwork, animation rate and soundtrack playback. A fresh left-mouse click can now end the transition sooner; the click that left the preceding effect must first be released, and the original release wait prevents the skip click from advancing the next effect. The original wait and Copper list are preserved on main.

### Part 3: sword and stone fragments

- The original initial still-logo delay counts down 255 raster waits (about 5.1 seconds). Director's Cut uses 128 (about 2.56 seconds), so the sword begins moving earlier without accelerating the motion or changing any recorded trajectories. The later pause between the outward and return sequences is unchanged.
- The original seven mouse-recorded trajectories contain 27–51 points each. Rather than replace the character of the motion, a light low-pass filter and clamped cubic interpolation provide 40–76 positions, preserving the original endpoints and the hidden lower edge. This happens offline during the resource build and costs nothing on the 68000.
- The original moving fragments advanced every third PAL field (16.7 Hz). After swapping the double buffers, the previously visible buffer contains only objects that need to disappear, on a black background. A D-only rectangular zero fill replaces the expensive masked erase and clips to the visible height. The improved version advances every second PAL field (25 Hz).
- The outward and return sequences now use 90 instead of 60 steps and preserve the original roughly 3.6-second motion duration per sequence. Sword motion advances by -4/-3/-3 pixels instead of -5 at each step, keeping its total travel unchanged. No source artwork changes.
- On Copperline 1.4.0 A500/ECS, the faster erase alone preserved every distinct frame from the reference capture while increasing cadence. With resampling enabled the complete sword still renders, fragments disappear below the display and return, and the final logo frame is byte-identical to Refined 1.0. Automated tests verify path endpoints, lower-edge hiding, peak step reduction and plane write bounds.

### Parts 4–6: more precise rotation and orbiting letters

The original tables already contain accurate 1-degree sine/cosine values, scaled by 256. The main source of jitter was truncating transformed vertex coordinates after each Euler rotation. The experiment instead uses three fractional bits in the vertex coordinates (Q3), updates a Q14 rotation matrix from Q15 trigonometric coefficients once per animation step, and retains fractions until perspective projection. Each vertex needs nine multiplies rather than twelve. All signed products and projected coordinates were checked against the scripted motion ranges. Compared with floating-point reference projections, RMS pixel error drops from 0.691 to 0.581 for the wireframe lettering, and from 1.298 to 0.576 for the globe.

Part 5's orbiting letters use two precomputed rounded cosine tables, matching the original horizontal and vertical radii of 124 and 70 pixels. This removes twelve multiplies per step and restores exact opposite-angle symmetry. RMS positioning error drops from 0.573/0.574 pixels to 0.299/0.267 pixels. The tables and arithmetic are reproducible and covered by tests. Angular speeds and scripts are retained; the improvements are primarily spatial precision rather than increased angular resolution or an altered tempo.

Before the further raster optimisations below, Copperline 1.4.0 playback was tested on A500/ECS/KS1.3 and A1000/OCS/KS1.2 with 512 KiB Chip RAM: both complete all six parts and return to AmigaDOS. A500 frame captures show the part 4 scroller still updates every PAL frame (50 Hz) and its wireframe every two frames (25 Hz); part 5 continues updating each frame. The globe's approximately 16.7 Hz temporal cadence is unchanged from Refined 1.0; its improved precision does not make it 50 Hz. All 33 automated tests passed. No original archive bytes or main branch changes.

### Part 4: camera-distance grayscale

The vector logo now changes brightness uniformly with the camera's Z distance. At the distant starting position (Z=3000) it uses dark gray ($444); brightness is linearly interpolated and rounded to the Amiga's four-bit RGB channel resolution, reaching white ($FFF) at Z≤260 and remaining white during the close rotation. All sixteen wireframe palette entries receive the same gray, independently of the purple overlay and orange scroller. The font/geometry, the five original planes and original line-drawing workload are retained. The optional per-edge Extra Half-Brite experiment is disabled: besides not matching the intended uniform fade, its extra line work slowed the geometry to 16.7 Hz and occasionally skipped scroll steps. The enabled palette-only effect does not allocate or use additional shade buffers. On the A500, actual saved states at Z=2450 and 1225 show all sixteen vector colors set to $666 and $BBB respectively; close-up states use $FFF. A consecutive-frame capture shows 124 two-field geometry holds (25 Hz) and 188 distinct consecutive single-field scroller updates (50 Hz). The final A1000/512 KiB ADF test shows the complete 'RED SECTORS' row with both margins, a uniformly white close-up wireframe, and successful return to AmigaDOS 1.2.

### Part 6: closing text contrast

Both brown text colors in the original Copper list are one hardware RGB step brighter ($510→$621 and $830→$941), preserving their warm hue and distinction. The raster split, blue globe, motion and stars are unchanged. A500 captures of 120 consecutive PAL frames contain both new RGB values and no original brown pixels; the blue globe still advances every two frames (25 Hz).

### Final audiovisual fade

After the last left click, the closing scene continues rotating as its image and existing soundtrack fade together. One shared 128-field PAL countdown (2.56 seconds) scales the 31 closing Copper color values from their actual starting RGB values, including the text, stars and blue globe gradient. Original replay volume writes are shadowed without altering the music before the fade; during it all four Paula channels are scaled from the unattenuated replay volumes, so note sequencing and volume effects keep running without progressive rounding or compounding. The palette reaches black, all four volumes reach zero, and only then does the existing DOS/system cleanup proceed. No source artwork, music data, notes or sample content is changed.

A500 capture: five fully black fields precede the restored DOS display, with visible motion during the fade. Emulator saved states at eight intervals from 90.2 to 92.7 seconds confirm that every active channel's actual volume equals its replay volume times the shared gain, rounded to the nearest hardware step, and all four volumes reach zero. A separate late-song run verifies that the tracker’s original Cxx volume commands also remain effective during the fade. A1000/KS1.2 with 512 KiB shows the same smooth fade, five fully black fields, and a clean return to the AmigaDOS prompt.

### Further raster optimisations

- **Part 3:** Skip wholly hidden objects and clip visible rows. All five original source bitplanes are already masked, so disjoint objects need only B and D Blitter channels; overlapping objects retain the original four-channel masked merge. The unshifted sword uses verified narrow horizontal bands for drawing and erasing instead of copying and clearing its full 96-pixel rectangle. This reduces unnecessary Chip RAM traffic. The renderer reproduces all 183 distinct Director's Cut sword images pixel-for-pixel. Sparse poses can now render in one PAL frame, but the busiest poses still need two on a stock A500. A vertical-blank counter therefore locks buffer swaps at stable 25 Hz instead of accelerating the animation in easier scenes. No artwork or paths changed in this optimisation.
- **Parts 4 and 6:** Replace most of the slow signed perspective divisions with a reusable, per-phase reciprocal table, with a precise integer correction when needed. The quotient is exactly the same as the previous `MULS #200; DIVS` sequence, including negative values; distant part 4 camera positions use the original division fallback. The table occupies an existing inactive workspace, within the allocated 512 KiB-compatible arena. Part 4 also omits three unnecessary matrix multiplications per planar vertex (60 of 68 vertices). The rotation remains at 25 Hz, the scroller and background overlay at 50 Hz. The attempted combined 50 Hz rotation loop is disabled (`WireframePart4Merged equ 0`) because it could not meet the PAL frame budget without degrading the scroller.
- **Part 6:** The 84 historical polygons contain 308 directed edges but only 154 unique edges, each present twice in opposite directions. The original line renderer now draws each unique edge once. The closing globe advances every two PAL frames (25 Hz instead of 16.7 Hz). Its rotation remains at the old actual angular speed: a VBL-based phase accumulator advances one third of a degree per PAL frame, with interpolated Q15 sine/cosine values and every integer-degree table entry retained exactly. One revolution remains 1080 PAL frames (21.6 s); intermediate poses make the movement smoother rather than faster. At a shared completed pose (195 degrees on the X axis), all 72 projected XY vertices and every byte of the 8000-byte displayed globe bitplane were identical in saved machine states before and after the edge/projection optimisation. An extended comparison verified 11 completed poses (88,000 displayed bytes) with zero differences before fractional tempo interpolation. The surrounding stars are independently animated, so full-screen PNGs need not match at different timestamps.

Verification in Copperline 1.4.0: A500/ECS/KS1.3 and A1000/OCS/KS1.2 with 512 KiB complete all six parts and return to AmigaDOS. A500 captures measure 25 Hz for the sword and globe (120 consecutive globe poses over 240 PAL frames), and a direct 24-frame bitplane capture measures 25 Hz for the part 4 wireframe, independent of its 50 Hz scroller and moving background. A500 audio capture also confirms sustained music before exit and no varying signal afterwards (a constant emulator DC level on one channel). All 43 automated tests pass, including the two-million-plus reciprocal quotient checks, unique edge geometry, interpolated-angle bounds, mask coverage and original disk integrity. No changes were made to the original ADF or Refined 1.0 on `main`.

## Original and Refined

- **Original v0.8 (1988):** `original/Accumulators-DemoCollection09.adf`, the complete untouched historical disk; select demo 1 in its menu. SHA-256 `a6f0731cc1806987ff339579293a6b1257f2b310cbbbaad6b4441ae078bf62f3`.
- **Refined 1.0 (2026):** `src/main.s` is the new system-facing assembler entry point. The six recovered 68000 effects, intertitle and music replay are built from named assembler include files in `src/effects/`. They retain the historical byte layout, and the build verifies the assembled image before applying documented compatibility patches and runtime relocation. The routines are mechanically lifted and annotated, rather than individually re-authored from scratch.

## Effects

1. Lorien's title image with Copper scanline-pointer scaling/flipping and sprite stars.
2. DEFJAM letter animation and bidirectional scroller.
3. Sword and metallic DEFJAM lettering.
4. Wireframe text/object and large scroller.
5. Rotating logo letters, stars and scroller.
6. Closing wireframe globe and text pages.

The historical MEGADEMO intertitle separates the first five parts; left click advances (the transitions are animated). The final left click returns to AmigaDOS. The historical opening has no main music; the soundtrack begins after the first transition.

## Restoration

The original member is a 128,168-byte HUNK executable. Two layers were recovered: a backwards Tetragon-style LZ stream and marker-$5E RLE, recovering 184,670 and then 295,168 bytes. SHA-256 verifies each stage. The original memory map spans $28000–$700FF, with workspaces above the decoded data. Relocating hundreds of 32-bit operands alone is insufficient: Copper and Blitter high words, descriptor tables, sprite addresses, code pointers and in-place writable state also depend on the layout.

The Refined entry point owns a dynamically allocated and aligned Chip RAM arena (64-KiB-congruent addresses preserve the original low-word pointer arithmetic). It dynamically opens graphics.library, reserves Paula with audio.device, takes and releases the Blitter, uses an Exec vertical-blank server rather than overwriting the native interrupt vector, and restores the caller's display and DMA state. Original TRAP-based supervisor changes, unsafe CIA timer writes and self-modifying alerts are removed. While owning the Blitter, Refined saves and masks the Blitter interrupt because the effects poll BBUSY; direct DOS launch can otherwise spend enough CPU time servicing line-blit interrupts to miss PAL frames. The original 50 Hz vector scroller cadence is restored and the prior interrupt enable is returned on exit. A particularly subtle historical star routine loaded the first four instruction bytes as a ROM pointer; after replacing timer instructions it would form an odd address. A local even address and private PRNG remove that dependency. The star distribution may differ from the historical CIA/ROM-derived seed, while the visual behavior remains.

See [analysis/restoration.md](analysis/restoration.md) and [analysis/relocations.json](analysis/relocations.json) for the reviewed compatibility map. The original data, including its text, is unchanged. The pipeline assembles 2,860 active instructions from named source files, matches the recovered image byte-for-byte, then applies explicitly verified byte patches and relocation offsets. Further semantic naming and modernization of individual routines remain possible; the image hash deliberately prevents accidental changes until the corresponding map is updated.

## Build and launch

Open the project in VS Code and press Cmd+Shift+B (**Amiga: Build**). This creates the executable and companion `build/megademo.dat`; both are required. The normal Copperline A500 direct run works with the resource in the same directory. **Amiga: ADF Refined** creates a bootable disk and verifies the resource readback. The original-disk task copies the archival ADF without altering it. Python 3, vasm, vlink, copperline-ctl and xdftool are required for the respective tasks; no private template is needed. The build uses the named assembler routines and checked data gaps, not the archive disk. Tested from an isolated copy containing only source, data asset, patch/relocation manifest and build helper, without the original disk or private template. The Refined 1.0 baseline passed 28 unit tests; the earlier Director’s Cut experiment passed 43; the overscan, intertitle, depth-palette, sword-intro, closing-palette and final-fade regressions bring the suite to 62.

## Assets and previews

The raw data gaps are under `assets/recovered/megademo-data.bin`; the active instruction bytes have been zeroed there so the actual machine code comes from assembler. Screenshots for five effects (the closing page contains historical personal contact information) and a short soundtrack excerpt are under `assets/preview/`. The text transcription is [assets/scrolltext.txt](assets/scrolltext.txt), a reading copy, not a separately edited build input. In the first scroller words are sometimes reversed by design.

## Refined 1.0 verification

Copperline A500, PAL, KS1.3: all six visual parts and intertitle transitions verified, music continuous after the first transition, clean return to the AmigaDOS 1.3 prompt after the sixth left click. Runtime resource ADF readback matches byte-for-byte. The modernized layout intentionally preserves visual effects rather than requiring byte-identical reconstructed executable code. Copperline A1000, PAL, KS1.2, 512 KiB: Refined ADF boot and animated title verified after reducing the arena and allocating exact alignment padding. All six click advances complete and return to AmigaDOS 1.2; the active score plays throughout the five music parts. The emulator WAV retains a constant (non-musical) DC level after exit on A1000, unlike the near-silent A500 capture. The sword originally rendered correctly on the A1000/OCS but not A500/ECS: the historical unsigned multiplication of a negative Y coordinate relied on 512 KiB Agnus address wrapping. Correct signed clipping now produces the same complete sword on both models (716×540, zero pixel differences). The sword’s two five-plane buffers use a 9856-byte plane stride. This preserves the 201 visible rows and the hidden rows used by the falling stone fragments, keeping the complete animation inside owned Chip RAM. On Copperline 1.4.0, 895 consecutive sword frames on A500/ECS and 894 on A1000/OCS match the archival A1000 animation pixel-for-pixel after the initial transition frame. The final A1000 boot and all six click advances still return to AmigaDOS 1.2 with 512 KiB. For the wireframe scroller, 1,200 consecutive scroll-step breakpoints in both Original and the corrected Refined show precisely one step each PAL frame (1,199 consecutive intervals). Later Kickstart versions are not yet verified.

## Original scrolltext (excerpt)

> Defjam and Red Sector Megademo Nr. 1. All routines made by Fenzie and all graphic made by Lorien! Ideas by Fenzie and Lorien. Version 0.8 (many improvements left)…

> Welcome to Defjam and Red Sector's Megademo. First a message from Fenzie and Lorien: The Young Ones are no longer alive, but the members are still alive, now in Defjam. Defjam routines by Fenzie, graphics by Lorien and soundtrack by The Black Adder. Press mousebutton to go on.

These are normalized readings of the active original scrollers. The complete historical bytes remain in the preserved image; personal contact details are not repeated in this reading copy.

## Credits

- Code and text: Fenzie (Robert Palmqvist), as credited by the active scrolltext.
- Graphics: Lorien, explicitly credited in the graphics and scrolltext.
- Soundtrack: The Black Adder, as credited by the original.
- Ideas: Fenzie and Lorien.
- Historical compilation: Cityhunter (Accumulators).
- 2026 compatibility restoration: Fenzie and dot-assisted reverse engineering.
