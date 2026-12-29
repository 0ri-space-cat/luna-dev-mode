# Seven illustrated character locomotion banks recovered 29.12

This intentionally excludes `assets/production/characters/{source,prepared}`
and the legacy chibi master: both are pixel artwork, even when stored inside a
large PNG. Mixing them with smooth motion atlas cells produced the user's
reported idle/walk style jump. The entire native bank is from the actual original
Godot ZIP archives in the user's Library, not from preview video or old pixel art.

| Character | Real original archive | Actual source views / walk cels |
|---|---|---|
| Ori / Leia | LUNA-Ori-Leya-Walk-Godot43 | 5×4 each, paired idle |
| Miya | LUNA-Miya-Actions-Godot43 | 6/8/4/4/6; idle and walk SHA match Checked-Diagonals |
| Toffi | LUNA-Toffi-Sprites-v4 | 5×8; approved №1 proportion, forward gaze and sweater |
| Yuki | LUNA-Yuki-Weight-Walk-Godot43 | 5×4; approved design option 02, straight pink hair |
| Oni | LUNA-Oni-First-Look-Godot43 (idle) + LUNA-Oni-Walk-Eight-Godot43 | 5×4; original distinct calibrated regions |
| Chibi | LUNA-Chibi-Walk-Eight-Godot43 | 5×4 with original turnaround and per-view units |

203 distinct original cells: 35 idle and 168 walk. The 3 mirrored aliases are
explicitly present in the original source player, not extra hand-drawn views.
Every source file name and the exact SHA-256 of archive and extracted PNG is
recorded in `manifest.json`. Atlas PNGs are converted losslessly to transparent
WebP; original colors, registration and source cell layout retained. The source
archive's own foot anchors, cadence and per-view unit are preserved; world scale
is calibrated once per bank (paired heading calibration for Oni/Chibi), never
independently per animated frame. Chibi stays shorter than the six other heroes.
No generative rerender, interpolated anatomy, pixel fallback or replaced source.

## Engine seam

`meadow_hero_locomotion.gd` is the reusable presentation component. `configure`
selects an explicit named bank, rejects unknown keys, and `step` uses actual
travel distance with a voluntary direction and real grounded/elevation/scale.
Blocked, stationary, externally pushed, airborne or teleported bodies do not
invent a walking cycle. The atlas shader clamps sampling to the selected cell,
with the established native pigment and glitch contracts; no cross-cel bleed.
No physics, health, control, ID, character identity, clone right, save data or
story state are authored here. Named-entity and selectable-hero integration,
full action banks, future role-specific hack restrictions, and scene animation
reactions remain separate engine work; no changes to the campaign or default
prototype population. Do not confuse the author's temporary Mac playground with
that permanent implementation.

QA: full native-scale source contact sheets across 35 rows and 203 cels reviewed;
wide F6 entry test exercises all eight direction aliases, actual foot projection,
texture/atlas sampling, resize and pigment independence, rejects unknown pixel
fallback, and two independent live physical bodies through the normal session.
Actual Mac playground was separately viewed with the same recovered full banks in
idle and movement; native window render of this new reusable component not yet
verified on cloud. Preserve the authored drawings while connecting other states.
