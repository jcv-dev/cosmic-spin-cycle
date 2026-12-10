# Decisions log

Format: id · date · decision · why · how to change it.
The GDD wins over `AGENTS.md`; this file records explicit overrides and gaps.

## D001 — Engine version: Godot 4.7.2 stable
2026-11-24 · Verified with `godot --version` (`4.7.2.stable.arch_linux.ed1daf0bf`).
Target ≥ 4.4 per AGENTS §A1; CI pins 4.7.2. Change: bump the project features and CI
version together, then re-run the full suite.

## D002 — Test framework: GUT 9.6.1 (vendored)
2026-11-24 · GUT is pure GDScript, vendored in `addons/gut` (MIT), and was smoke-tested
against Godot 4.7.2 before adoption. gdUnit4 was not verified on 4.7. Change requires
rewriting `tests/` and CI.

## D003 — Renderer: `gl_compatibility`
2026-11-24 · Minimum spec is OpenGL 3.3 and the build box has no GPU (llvmpipe). The 2D
game does not need Forward+. Verified a 1280×720 window renders and screenshots.

## D004 — Pixel scale and coordinates
2026-11-24 · 1 art px = 4 world px (`Config.ART_SCALE`), art canvas 320×180.
`data/layout.json` stores **art-pixel** integer coordinates with a top-left origin;
runtime converts with `× 4`. This keeps the design and the art pipeline in one unit.

## D005 — Rhythm clock architecture
2026-11-24 · `BeatConductor` is a **scene** autoload (AGENTS §A6 #16) with an
`AudioStreamPlayer` child. `get_song_time()` derives from audio playback + mix time −
output latency − user calibration − stem offset when a stream plays, and free-runs from
accumulated frame delta otherwise, so headless tests and silent greybox runs use the same
API. Beats are emitted in `_process`, never a Timer. `set_bpm()` starts a new musical
clock at a stem/phase boundary. M1 owns refinement and tests; the public API is frozen in
`docs/CONTRACTS.md`.

## D006 — Conveyor model: velocity steering, not instant override
2026-11-24 · GDD §5.3 allows "velocity override or force". Belts steer each non-held
body's velocity toward `flow × speed × item.belt_speed_scale` at `BELT_ACCEL` (900 px/s²)
per physics tick. Instant assignment was rejected because it would cancel item-item and
item-wall collisions. Socks use a 1.6× belt speed scale (GDD §6: "muy ligero y rápido").

## D007 — Friction interpretation (§A6 #17)
2026-11-24 · With no input: `v *= pow(1.0 - 0.12, 60.0 * delta)`, i.e. ~0.5 s to stop from
340 px/s. Exposed as `Config.PLAYER_FRICTION`; balance may tune it.

## D008 — Item variants
2026-11-24 · An item instance is `(item_id, color, pattern)`. Sheets expose the nine
`<color>_<pattern>` animations. `galaxy_core` is a wildcard and has no variants. Colour
and pattern data live in `data/items.tres`; art ids stay `item_rocky` etc.

## D009 — Commit policy (owner override)
2026-11-24 · The project owner explicitly requires **many small commits**, superseding
AGENTS §A8's "one commit per milestone". See `docs/COMMITS.md`. Every commit must be green
(relevant tests + lint) and carry a conventional message.

## D010 — Internet-sourced, keep-able placeholders (owner override)
2026-11-24 · Instead of AGENTS M0's flat palette-shape placeholder generator, all
placeholder sprites, music, SFX and fonts are **sourced from the internet** under
CC0/public-domain or openly licensed terms, then adapted deterministically to the frozen
frame/palette contract. They are good enough to keep if the owner likes them, and are
recorded in `docs/PROVENANCE.md`. Procedural art remains a fallback only if a source
cannot be found or licensed.

## D011 — Layout
2026-11-24 · Frozen in `data/layout.json` (art px). Washers in the four inner corners,
north/south/west perimeter belts, central chute, player spawn at (160,128). The west belt
is dormant until phase 3 and runs south→north ("in reverse"). Track B may propose a better
layout, but it must land as a data change + `docs/HANDOFF.md` note, not silently.

## D012 — Stability bar asset split
2026-11-24 · AGENTS B5 describes `ui_bar_stability` as "96×10 + 1×6 fill", which cannot be
one uniform-frame sheet under the §B6 contract. Split into `ui_bar_stability` (96×10) and
`ui_bar_stability_fill` (8×6 tile), both with JSON. Everything else follows §B5.

## D013 — Phase timing and BPM
2026-11-24 · GDD §2.5 table is authoritative (AGENTS §A6 #1): phases at 0/120/270/420 s
with 105/118/130/142 BPM. The §1.7 narrative is not used for numbers.

## D014 — Debug seed
2026-11-24 · One `RandomNumberGenerator` (`GameState.rng`) drives all spawns. `reset(seed)`
is deterministic for non-zero seeds; 0 means "pick a random seed", which is stored and
shown on the end screen. Debug builds can force a seed via `Settings.db_seed`.

## D015 — Final Load composition
2026-11-24 · 4 gas giants + 4 moons + 4 rocky planets + 1 core, spawned across the final
60 s (`Config.FINAL_LOAD_*`, §A6 #15). M3 implements the convoy schedule; M9 validates
winnability with `tools/balance_sim.gd`.

## D016 — CI target
2026-11-24 · GitHub Actions uses `chickensoft-games/setup-godot@v2` with 4.7.2, imports
the project, runs GUT, then gdlint/gdformat and `tools/lint_sprites.py` when it exists.

## D017 — Localization keys for M0–M3 UI
2026-11-24 · Player-facing strings go through `tr()` from day one, but until the Godot
`Translation` resources land (M6), the **Spanish source string is the key** (`tr("TURNO")`,
gettext-style). This keeps the UI readable now and lets English be added later without
rewriting call sites. M6 must add `data/i18n/es.*`/`en.*` keyed by these strings and switch
to stable `HUD_*` keys only if the Spanish copy changes.

## D018 — Runtime art scale and physics units
2026-11-24 · Sprites ship at art size; Godot renders them at exactly ×4 (`Config.ART_SCALE`)
with Nearest filtering and the JSON pivot. `ItemData.radius` is stored in **art pixels** and
multiplied by ×4 only when creating the physics circle (rocky 8 art px → 32 world px,
gas 12→48, core 16→64), so collisions match the visible silhouette. The hold point is
`HOLD_DISTANCE + item radius`, so a 96 px gas giant clears the 96 px Pip instead of covering
him. No other scale factors are used; non-integer scaling is forbidden.

## D019 — Audio buses created at runtime
2026-11-24 · `Settings._ready()` creates `Music` (−6 dB), `SFX` (−6 dB) and `UI` (−6 dB)
buses sent to Master, idempotently. `BeatConductor` sends its player to `Music`, item
squelch and the belt warning to `SFX`. AGENTS M8 recommends a persisted
`default_bus_layout.tres` and a `Loops` bus; that is deferred to M8 because the current
three-bus split is sufficient and avoids checking in a generated binary resource before the
mix exists.

## D020 — HUD occupies the top wall band
2026-11-24 · The frozen layout places the north belt at y = 40–104 world px. A 74 px HUD
hid it. The HUD is now a 48 px full-width bar (clock, stability, beat dots, combo, score)
sitting over the 32 px wall band; belts and items are visible. The bottom hint is below the
south belt. M6 may restyle it, but it must not cover the north belt.

## D021 — QA warp uses seek, not replay
2026-11-24 · `MainLevel.warp_to(t)` jumps to a phase without instantiating every historical
spawn: it applies the phase, then `SpawnDirector.seek(t)` skips the past events and play
continues from `t`. It is deferred until `_ready` completes (the first `add_child` in a
`SceneTree` script happens before `_ready`, which caused replay piles). `set_shift_time(t)`
remains the replay path used by tests. M5's F1 cheat will use `warp_to`.

## D022 — Belt-reversal warning sound placeholder
2026-11-24 · Belts turn their chevrons orange and emit `reverse_warning(beats_left)` four
beats before a flip; `MainLevel` plays `turbulent_alarm.ogg` at −7 dB on the warning beat.
M8 should replace it with a dedicated two-note belt alarm; the signal and timing are final.

## D023 — Placeholder provenance policy (owner override of M0 placeholders)
2026-11-24 · Every shipped sprite is either adapted/composed from a pinned CC0 Kenney pack
or explicitly `authored-fallback` with a recorded reason (Pip: the character pack transfer
failed twice and the industrial pack has no characters; sock/core: no 16/32 px CC0
silhouette reads correctly). No AI images, no unlicensed material. Full table and hashes in
`docs/PROVENANCE.md`. The owner may keep any of these assets; replacements must preserve the
same ids, frame sizes and JSON.

## D024 — M3 level scope
2026-11-24 · `MainLevel` runs the complete 480 s spine: clock, phase changes, BPM/stem
switch, belt activation, seeded spawns, item physics, shredders, HUD, music, belt warning
and a temporary end label. Washers, chute and the real win/lose evaluation are M4/M5, so
today ending at 480 s only checks stability > 0. This is deliberate and documented rather
than faking M4 systems.

## D025 — Sprite import settings
2026-11-24 · `assets/sprites/*.import` are committed with Lossless compression, mipmaps
off, no alpha-border fix, no 3D detection; Bronze/source scans under `art/sources/` are
excluded with `.gdignore`. Re-importing must not change pixels or filtering.

## D026 — Washer assignment ramp and the pattern machine
2026-11-24 · M4 needs a per-phase requirement for four washers. The GDD (§A6 #10) is
underspecified. Adopted: **P1** NW=`red`, NE=`blue`, SW/SE **locked** (`FUERA DE
SERVICIO`); **P2** SW unlocks as `solid`; **P3** SE unlocks as `spotted` (yellow world
introduced); **P4** NW=`yellow`, NE=`red`, SW=`solid`, SE=`ringed`. Rationale: two
choices in the first 20 s (the onboarding target), one new machine per phase, and the
pattern machine always rotates so patterns stay meaningful without breaking coverage —
every `(colour, pattern)` the spawner can produce in a phase has at least one home
(`WasherAssignments.coverage_ok` is unit-tested). Locked washers bounce items with no
stability penalty. Change: edit `WasherAssignments` + the coverage test.

## D027 — Victory condition: survive the shift, rank by delivery
2026-11-24 · §A6 #11 proposed "Final Load delivered clean to the chute" as the win
condition. Delivering 13 heavy items in the last 60 s with one pair of hands is not
winnable (the research measured a 2.53 s loop vs a 1.7 s spawn interval in phase 3), so
gating victory on it would make the game feel broken. **Adopted: victory = stability > 0
at 06:00; defeat = stability 0 at any time.** The Final Load is a climactic wave that
threatens stability, and deliveries/rank (S/A/B/C) carry the skill expression.
`FINAL_LOAD_COUNTS_DONE_IN_WASHER` stays as a stat, not a gate. Change: reintroduce the
gate in `ShiftRules.evaluate` and retune the convoy.

## D028 — Screen flow lives in `App.gd`; screens are signal-only
2026-11-24 · `Main.tscn` root is now `App` (`scripts/main/App.gd`), which owns level
lifetime, pause (`get_tree().paused`), fades and persistence. Every screen is a `Control`
that emits intent signals (`start_requested`, `resume_requested`, …) and is optional at
runtime (`ResourceLoader.exists`): a missing screen falls back to a styled
`FallbackScreens` version, so `main` always boots. Screens never load scenes or touch
autoloads beyond `Settings` values. Change: keep the signal names in
`docs/CONTRACTS.md` §9 consistent or update App's `_connect_screen` map.

## D029 — HUD: corner plaques replace the top bar and the bottom strip
2026-11-24 · Supersedes D020. The 48 px full-width bar still clipped the north belt
(y=40) by 8 px and gave four numbers the same visual weight. The HUD is now two corner
plaques (0–312 × 0–104 and 968–1280 × 0–104) plus a 480 px mission ribbon in the wall
band; the middle 608 px of the play field stays clear. The 73-character bottom
instruction strip is deleted (measured 11 px at 3.90:1 — below the 4.5:1 floor). All
world-relevant information moves to the objects it describes (washer holograms, chute
beacon, reticle states, beat ring). Change: `scripts/ui/HUD.gd` + `docs/HUD.md`.

## D030 — Tutorial contract
2026-11-24 · A 7-gate, ~150 s tutorial runs the **real** MainLevel in `mode =
"tutorial"` (`Tutorial.tscn` instances it): scripted items, no spawner, phase locked to
1, fixed seed `Config.TUTORIAL_SEED`, negative stability disabled until gate 7. Gates:
move → grab → throw → beat → match → strike → deliver, ending with a real wash→deliver
cycle. Skippable at any time (ESC → confirm) and soft-skippable per gate after 12 s.
`Settings.tutorial_completed` / `tutorial_skipped` / `first_run_done` persist and drive
the first-run prompt, which appears **after** pressing Play and never again. Replayable
from the title forever; nothing is gated behind completion.

## D031 — Research-derived feel constraints
2026-11-24 · From `docs/UX_RESEARCH.md` (21 sources): beat ring contracts over **2
beats**; action transients ≤ 0.45 × T_beat (257/229/208/190 ms); screen shake quantised
to whole art pixels (4/8 px, never 6); **no hitstop on graded throws/grabs** (it desyncs
the player's clock) — explosions only, 33 ms, reduce-motion gated; no shake on the beat;
no full-screen flashes; every colour-coded state carries a glyph + text. These are
tested where practical (`tests/unit/test_diegetic_layer.gd`, `test_juice.gd`).

## D032 — `Juice` autoload and `CameraRig`
2026-11-24 · Impact effects are centralised in a `Juice` autoload (`shake`, `hitstop`,
`flash`, `punch_zoom`, `rumble`, `set_reduce_motion`) so no entity hard-codes shake
logic, and `Juice.hitstop` measures wall-clock time (Engine.time_scale scales `_process`
delta, which made a naive timer 20× too long). `CameraRig` replaces the plain
`Camera2D` (same node name `Camera2D`, so existing tests keep passing) and owns
lead/deadzone/shake offsets. `Settings.reduce_motion` disables shake, hitstop, flash and
zoom; the beat ring remains (it is information).

## D033 — First-run prompt policy
2026-11-24 · Pressing `INICIAR TURNO` for the first time opens a modal that recommends
the tutorial with two choices: `HACER EL TUTORIAL` (default focus) and `EMPEZAR EL
TURNO` (persists `first_run_done`). Skipping is a legitimate choice and is never
punished or repeated. The prompt is not shown before the first press, so the first
interaction is always the big one.

## D034 — First 20 seconds
2026-11-24 · A dirty starter item (`rocky`, red, solid) is placed 96 px from Pip at
1.2 s so the first useful action is a grab, not a walk. The objective ribbon starts as
`OBJETIVO · LAVA Y ENTREGA HASTA LAS 06:00`. Phase banners are suppressed before 20 s
and only `rocky`+`solid` spawn in phase 1. Measured against the 20-second test in
`docs/UX_BIBLE.md` §2; guarded by `tests/integration/test_first_20s.gd`.

## D035 — A single loaded item starts washing (owner playtest)
2026-11-24 · AGENTS §A6 #4 said a cycle starts when the drum is full **or** on a rhythm
strike. Playtested build: a player throws one item into a machine and nothing happens, so
the machines read as broken ("I have no idea what the black holes do"). **Adopted:** a load
of ≥ 1 item auto-starts after `Config.WASHER_AUTO_START_S` (1.2 s) with the holo showing the
countdown; a rhythm strike still starts it instantly, and filling the drum still works.
Change: `WasherFSM._advance` / `Config.WASHER_AUTO_START_S`.

## D036 — Balance retuned to one player's throughput (E2E bot evidence)
2026-11-24 · `tools/playtest_bot.gd` measured the real loop at ~13 s (grab → walk → wash →
walk → deliver). The old cadence (3.5/2.4/1.7 s = 197 spawns) was **1.5× faster than one
pair of hands**, so stability always hit zero: the game was unwinnable by construction.
**Adopted:** phase intervals `10 / 8 / 6 s` (66 spawns per shift), shredder loss `−3` (was
−8), and the chute funnel (D037) so clean items are not lost to a missed throw. The bot now
reports 100 % throw accuracy and 94–100 stability over 90 s. Change: `data/phases.tres`,
`Config.PHASE_SPAWN_INTERVAL_S`, `Config.STABILITY_FELL_OFF_BELT`; the spawn-count tests
assert the new numbers.

## D037 — Chute position bug, generous catch volumes and the delivery funnel
2026-11-24 · Three playtest findings, one root cause each:
1. `MainLevel` passed **world** pixels into `DeliveryChute.configure()`, which multiplies by
   `ART_SCALE`; the chute lived at (2560, 1440), off-screen, so delivery was impossible and
   the "green ring" players aimed at was scenery. Fixed to pass art pixels; an integration
   test now asserts `(640, 360)`.
2. The washer catch volume was a 60 px circle at the door. A throw that grazed the cabinet
   did nothing ("aiming exactly at the door is near impossible"). The catch is now a 122 px
   circle centred on the **cabinet**, and the whole machine draws a cyan bracket + chevrons
   while a compatible item is carried.
3. The chute is now a funnel: a 110 px hatch plus a 240 px suction field pulls clean items
   in, and thrown items home for 0.55 s toward the nearest valid destination (washers or
   chute) so the player aims the machine, not a pixel.

## D038 — Owner playtest #2: causal copy, silent-stem fix, friendly volumes
2026-11-25 · Evidence and reasoning in `docs/UX_RESEARCH_ADDENDUM.md`. Changes:
1. **Tutorial copy is causal** ("Muévete para alcanzar la ropa", "Golpea para lavar y calmar").
   No riddle nouns; every prompt names the object it affects and its purpose. Gates 3 and 6
   now stage the machine they talk about, so the sentence is literally true.
2. **Music was silent from the first frame.** `AudioStreamPlayer.stream` stops playback when
   assigned (engine contract), and phase setup re-assigned the stream after `start()`.
   `BeatConductor.set_stream()` now restarts a live player. A headless check asserts
   `playing=true` after `LEVEL_READY`.
3. **Friendly volumes never push bodies.** The chute no longer bounces dirty items; it shows
   `LAVA PRIMERO`. Washers reject `clean` items (`REJECT_CLEAN`), which stops a washed item
   ejected from an upper machine being re-inserted into the lower one.
4. **Strike feedback:** a 160 ms cyan arc, a pitched whoosh (hit vs whiff), the same graded
   action, and a tutorial gate that explains the verb's two uses.
5. **Cadence:** 7/6/5 s (83 spawns/shift) after the owner asked for more pressure; the E2E
   bot remains the gate that proves it stays survivable.
6. **Conveyor audio:** a −24 dB belt hum loop plus a pitched-down arrival click on each spawn.

## D039 — Playtest #3: wider windows, an audible beat, sticky aim and aim-based homing
2026-11-25 · The owner could not feel the beat and could not tell where a throw was going.
1. **Windows widened**: PERFECT ±90 ms, GOOD ±170 ms (was ±65/±130). Random on-beat rate
   rises to ~60 % at 105 BPM and ~80 % at 142 BPM — the deliberate trade is a lower skill
   ceiling for a beat that a non-rhythm player can actually hit. Change:
   `Config.WINDOW_PERFECT_S` / `WINDOW_GOOD_S` and the boundary tests.
2. **Audible metronome**: `BeatConductor` plays a quiet click on every beat (−19 dB, pitch
   1.9) with a louder, higher accent on the downbeat (−15 dB, pitch 2.4), mixed under the
   stems. The stems alone were not legible. The click is driven by the same audio-derived
   beat emission as gameplay, so it is the reference, not a parallel timer.
3. **HUD beat dots**: radius 4/6 px with a white core and a 1.5 px halo on the active dot,
   so the current beat is readable without comparing sizes.
4. **Aim is sticky**: once the mouse has been used it stays authoritative until the right
   stick is moved (the old 1.2 s timeout silently reverted aim, which is why the arrow
   seemed to stop following the mouse).
5. **Homing follows the aim**: thrown items curve toward the compatible machine best aligned
   with the throw (dot ≥ 0.55), not simply the nearest one. Clean items only home to the
   chute when the throw points at it. This removes "it went to the wrong washer".
6. **Copy**: gate 4 `Lanza al cerrarse el anillo`; gate 6 `Golpéala para que no explote`
   (turbulence named as the threat, not "calmar").

## D040 — Playtest #4: pressure up, beat legible, item identity, broken machines
2026-11-25 · Owner feedback after the audio/copy pass.
1. **Difficulty up**: spawn cadence 6/5/4 s → **98 spawns per shift** (19/29/37/13).
2. **Gradual ramp**: belts accelerate continuously to **+35 %** by 06:00 (`MainLevel._apply_speed_ramp`
   on each beat), while the official phase marks stay frozen at 120/270/420 s and still own
   BPM, assignments and the base spawn interval. A full spawn-interval ramp is left for M9.
3. **Beat legibility**: the metronome click is now −9 dB (downbeat) / −12 dB, and the *chute*
   carries the beat — a swelling ring plus four quadrant arcs, one per beat of the bar. The
   active HUD dot also gained a white core and halo.
4. **Rewards made explicit**: grade popups read `PERFECTO +2 combo` / `BIEN +1 combo` and each
   grade has its own chime pitch. Previously the player could not know what a grade bought.
5. **Item identity**: the carried-item chip moved **above Pip** (never occluded by the item)
   at 16 px with a colour swatch (triangle/circle/square) and a pattern swatch (square/ring/
   dots), because "moteado" was hard to read on a small sprite.
6. **Broken path**: turbulence now starts in phase 2 (`AUTO_TURBULENCE_PHASE = 1`), so
   explosions and `AVERIADA` are reachable before the last phase. Explosion posts an
   `AVERIADA` chip and a HUD line; the auto-repair posts `REPARADA` with a green flash and a
   bell. Locked machines now read `ABRE EN FASE 2/3` instead of the ambiguous "out of service".
7. **Corner rescue**: a free item that has not moved for 3 s gets a 320 px/s nudge toward the
   room centre, so items that pile at the far end of a reversed belt cannot stay stuck.
8. **HUD smaller**: plaques 300×86 at 90 % instead of 312×94 at 97 %; holograms sit 64 px into
   the cabinet so the drum is never covered.

## D041 — Combo has a survival payoff, not only a score payoff
2026-11-25 · The owner asked the right question: "what does the combo do for me? Just score?"
It did only multiply points at the chute (`item.points × combo`), which feeds the rank but
never changes a decision during play. Adopted: **×4 adds +1 stability on delivery, ×8 adds
+2** (`ScoreRules.combo_stability_bonus`), so holding a combo through a bad stretch is a
survival tool, not a vanity number. The HUD caption now reads `COMBO · PUNTOS` and switches
to `COMBO · +ESTAB` (cyan) at ×4, and the first time the player reaches ×4 a single toast
explains it. Nothing else about the combo changed (build +2/+1, MISS resets, cap ×8).
Change: `ScoreRules` + `DeliveryChute` + `HUD._on_combo`.

## D042 — Combo is score only; a wrong load jams the machine; worlds have names
2026-11-25 · Owner corrections:
1. **No stability from combo.** D041 reverted: combo multiplies delivery points and nothing
   else; "I don't want to make the game easier". The HUD caption is a plain `COMBO · PUNTOS`.
2. **A wrong colour/pattern now goes in and breaks the machine.** `Compatibility` still
   decides a fit, but a mismatch is no longer bounced: the washer absorbs the item, jams
   (`WasherFSM.jam()` → `BROKEN` with the 6 s repair timer), ejects the whole load, applies
   `-12` once, plays the alarm + `¡ATASCADA!` chip and reports `LAVADORA ATASCADA`. This makes
   the match rule a real trap instead of a nudge. Locked washers still refuse without a cost.
3. **The fiction is celestial, not laundry.** Player-facing copy says planeta/astro, not ropa
   or pieza (tutorial, tips, objective). Each item carries a **real catalogue name** from
   `CelestialNames` (exoplanets for rocky, gas giants for gas, moons for moon, comets for the
   light one, galaxy cores for the unique one), drawn 10 px under the sprite: KEPLER-452b,
   TRAPPIST-1e, EUROPA, TITÁN, HALLEY, SAGITARIO A*…

## D043 — Dash is movement; stabilising is a 3 s hold; broken lasts 10 s
2026-11-25 · Owner change of technique.
1. `rhythm_strike`/Shift is now **dash only**: no grade, no washer interaction, no `struck`
   signal. `Player.do_dash()` replaces `do_strike()` (alias kept), and the strike arc/sound
   are gone.
2. Stabilising a turbulent washer is a **hold of the new `interact` action (E / gamepad X) for
   `Config.INTERACT_HOLD_S` = 3 s**, anywhere within `INTERACT_RANGE_PX` = 170 px of the
   cabinet. While the hold is active the explosion countdown is frozen, so arriving at the
   machine is the skill, not winning a sprint. The washer shows `MANTÉN E` / a countdown and
   grants `ESTABILIZADA` on success.
3. **Broken lasts 10 s** (`WasherFSM.REPAIR_COOLDOWN_S`), shown as `AVERIADA 9s…` on the holo;
   a jam still costs −12 and ejects the load.
4. **Metronome louder again**: −6 dB downbeat / −9 dB beat (was −9/−12).
5. Tutorial gate 6 is now `Mantén E para calmarla`; the director polls the machine state
   instead of listening for a strike, and its fail-forward completes the hold.

## D044 — Playtest #5: harsher losses, real destabilisation, frozen-item fix
2026-11-25 · Owner run found three concrete problems.
1. **Losing an item hurts again**: `STABILITY_FELL_OFF_BELT` is **−10** (was −3). The owner
   asked for the penalty to go "way up"; the E2E bot is expected to die faster, which is fine
   because it never repairs or stabilises.
2. **Washers never destabilised** because `MainLevel` called `set_requirement()`/`set_locked()`
   but never `set_phase()`, so the FSM stayed in phase 0 and the "phase >= 1 every N cycles"
   rule could not fire. Fixed: `_apply_washer_requirements` now forwards the phase. Cadence:
   phase 0 every **3rd** cycle, phase 1+ every **2nd**, at 50 % progress (plus MISS
   accumulation). This is the actual bug behind "I didn't see it on my run".
3. **Items got pinned between washers**: when a wrong item jammed a machine, `_absorb()` queued
   `freeze = true` and `_eject()` set `freeze = false` immediately, so the deferred true landed
   last and the item stayed frozen. Grabbing it showed a held item that could not move and
   throws bounced off the cabinet. Fixed by deferring the false too (`_eject`) and clearing
   freeze on `begin_hold`; regression test added.
4. **Beat circle checked**: `get_beat_phase()` is phase 0 exactly on the beat and
   `delta_to_nearest_beat()` returns 0 there (verified headless at 120 BPM). The formula was
   right; the cue was not. The ring now **brightens as it closes** and fires a white-hot
   **120 ms beat flash**, so the instant is unmistakable rather than inferred from the
   contraction.

## D045 — Amenazas rítmicas: el vacío muerde
2026-11-25 · El turno no tenía ninguna fuente de presión ajena al jugador: la victoria era
"llegar a 480 s con estabilidad > 0" y todo el daño dependía de decisiones propias, así que
un jugador competente no podía perder y el único reto era su propio récord.

1. **Una amenaza por compás como máximo**, anunciada en el compás (`measure_hit`) y resuelta
   en un beat (`beat_hit`). Aviso de 3/2/2 beats según dificultad; nunca menos de 2, porque a
   142 BPM un beat son 423 ms.
2. **Cuatro tipos** que se desbloquean por fase: fuga de vacío (fase 1), micrometeorito
   (2), arco de pelusa (3), bolsillo de gravedad (4). El bolsillo no hace daño: invierte los
   ejes un compás.
3. **El daño va a la estabilidad**, no a una vida aparte: −4/−6/−8 según dificultad, con
   i-frames de 1.2/1.0/0.8 s. El tejido cósmico ya era la única barra mortal; no añadimos
   una segunda.
4. **La esquiva se califica**: salir de la zona dentro de ±`WINDOW_PERFECT_S` del golpe paga
   +25 puntos (se compara el instante de salida con el beat, no la posición final).
5. **Justicia**: sin amenazas los primeros 30 s ni en el tutorial; el ducto queda libre en un
   radio de 90 px; dos amenazas consecutivas nunca a menos de 120 px; la agenda es pura
   (`HazardPlanner`) y reproducible por semilla.
6. **Colapso**: durante el colapso de vacío se planifica una segunda amenaza a mitad de
   compás. Es la única excepción a la regla 1 y dura lo que dura el colapso.

## D046 — Índice de Vacío: presión que no mata
2026-11-25 · Segunda barra (`VoidIndex`), 0–100. Sube sola a 0.30/0.45/0.60/0.75 por segundo
según la fase, escala con la dificultad y salta +8 por MISS y +6 por lavadora equivocada.
Baja −10 por entrega limpia y −4 por esquiva perfecta. Al llegar a 100 hay **colapso**
(amenazas al doble durante 8/10/12 s) y el índice vuelve a **55**, no a 0: la deuda sigue
visible. Nunca termina el turno. Se dibuja como una tira de 4 px en el borde inferior de la
cinta de objetivo, para no añadir otra placa.

## D047 — Dificultad: tres presets persistentes
2026-11-25 · `Config.Difficulty` (TRANQUILO/ESTÁNDAR/CAÓTICO) escala densidad de amenazas,
beats de aviso, daño, i-frames, intervalo de spawn, índice de vacío, ventanas rítmicas y
duración del colapso. ESTÁNDAR es ×1.0 en spawn y ventanas, así que la simulación de 480 s
sigue dando exactamente 98 apariciones y todas las medidas del repo siguen siendo válidas.
Se elige en Opciones → "Dificultad" y se guarda en `user://settings.cfg`.

## D048 — Récords: top 10 por dificultad, en su propio archivo
2026-11-25 · Las tres tablas viven en `user://records.cfg` y no en `settings.cfg`, porque
"Restablecer" borra los ajustes y no debe borrar los récords. Entrada:
puntos, rango, precisión, combo máximo, entregadas, semilla, fecha y dificultad. Orden:
puntos desc, luego precisión desc, luego el turno más antiguo primero. `best_score` y
`best_rank` se conservan por compatibilidad con el título.

## D049 — Escala tipográfica: un escalón arriba
2026-11-25 · La escala era 56/40/28/20/16/14/12/10 con 14 px por defecto, y el HUD usaba
12 px para seis elementos y 10 px para los nombres de objeto. En 720p eso está por debajo de
una lectura cómoda. Nueva escala: 56/40/28/**22**/**18**/**16**/**14**/**12**. Además la
jerarquía se corrigió: el reloj deja de ser lo más grande y el número de estabilidad sube a
22 px junto a la barra. Los tests que fijaban literales (14 px) ahora comparan contra
`UITheme.FONT_*`, y el presupuesto del chip del tutorial sube de 320 a 380 px con el motivo
escrito en el test.

## D050 — Las lavadoras escupen hacia el centro, no hacia la cinta
2026-11-25 · El dueño reportó que las lavadoras de abajo "no sueltan el objeto visiblemente,
parece que lo sueltan en la cinta". La causa era `EJECT_OFFSET = (0, 76)`: un desplazamiento
fijo hacia abajo. Las bocas sur están a 40 px de la cinta sur, así que cada item limpio caía
dentro de la cinta. Ahora `CosmicWasher.eject_direction()` apunta desde la boca al centro de
la sala y `eject_point()` se prueba contra `data/layout.json`: ningún punto de eyección puede
caer dentro de una cinta (regresión en `tests/unit/test_washer_eject.gd`).

## D051 — Reloj musical a prueba de audio muerto, y telegrafías legibles
2026-11-25 · Dos causas detrás de "no veo ninguna amenaza".

1. **El reloj se congelaba.** `BeatConductor._process` usaba la posición de reproducción
   siempre que `AudioStreamPlayer.playing` fuera true. Con un driver dummy, un dispositivo
   perdido o un stream pausado, esa posición no avanza: no hay beats, no hay compases y, por
   tanto, no hay amenazas. Ahora, si la posición no avanza durante **0.5 s**
   (`AUDIO_STALL_S`), el reloj pasa a free-run y `get_song_time()` deja de leer el audio para
   el resto del turno; un stem nuevo (`_reset_musical_clock`) puede recuperar el mando.
2. **La telegrafía era casi invisible**: `WARNING_ALPHA` 0.55 y `funk_plum` sobre suelo
   oscuro. Ahora 0.92, colores del extremo claro de la paleta (magenta/orange/yel/cyan), trazo
   de 2.5 px con subrayado oscuro de 5 px, y radios mayores (fuga 72, meteorito 56, arco 24,
   bolsillo 44). El catálogo se revisa con `.work/hazard_gallery.tscn` (gitignored).

## D052 — Cuatro canales de feedback por amenaza, y la barra de vacío siempre visible
2026-11-25 · Reporte del dueño: "¿se supone que las hazards hacen algo? no veo feedback de
nada". El daño existía (−6 en ESTÁNDAR), pero la única señal era el número de estabilidad.

- **Golpe**: flash naranja de pantalla (90 ms), chip `−N` flotando sobre Pip, hitstop
  (0.09 s meteorito / 0.05 s resto), sacudida de cámara 0.45 y impacto sonoro.
- **Esquiva perfecta**: chip `+25` cian, texto `¡ESQUIVA PERFECTA!`, whoosh agudo.
- **Esquiva normal**: whoosh suave. El silencio ya no significa "no pasó nada".
- La telegrafía sobrevive 0.75 s extra (`RESOLVE_GRACE_S`) para que el beat que resuelve el
  golpe nunca llegue cuando el dibujo ya se borró.
- La barra de vacío pasa a y=28 (bajo el texto del objetivo) y dibuja siempre su carril, para
  que el medidor se descubra antes de llenarse.

## D053 — Anclajes procedurales y telegrafía que no se reinicia
2026-11-25 · Dos observaciones del dueño.

1. **Los círculos se encogían y volvían a crecer.** Al golpear, `strike()` ponía `_elapsed=0`
   y `_draw` recalculaba el radio con ese progreso, así que el anillo saltaba de nuevo al
   tamaño inicial. Ahora el progreso del aviso se congela en 1 al golpear
   (`_warning_progress()`), y la fase activa dibuja un **anillo de impacto que se expande y se
   apaga** (`_draw_shockwave`). Encoge → golpea → onda expansiva.
2. **Anclajes procedurales.** Se eliminan los diez puntos fijos (memorizables). `plan()`
   muestrea una rejilla de 32 px dentro del área jugable y descarta todo punto que caiga
   sobre una cinta (+24 px), una lavadora o trituradora (+12 px), el ducto (90 px), el borde
   de la sala (40 px), a menos de 120 px de la amenaza anterior o a menos de **96 px del
   jugador** (`HAZARD_PLAYER_CLEARANCE_PX`). La geometría sale de `data/layout.json`, así que
   un cambio de layout mueve las amenazas con él. Sigue siendo determinista por semilla y
   posición del jugador, y no toca el conteo de spawns de la simulación.

## D054 — La fuga de vacío enseña su área, y las amenazas viven entre las lavadoras
2026-11-25 · Ajustes de lectura y espacio, tras el segundo playtest del dueño.

1. **Área de golpe visible en morado.** La fuga dibujaba solo un núcleo pequeño, así que el
   golpe parecía arbitrario. Ahora pinta el disco completo del radio de daño en `space_void` al
   45 % (el mismo recurso que el meteorito) y el anillo se cierra sobre él. El bolsillo de
   gravedad recibe un tinte cian del 12 % (no hace daño, pero su área también se lee).
2. **Margen del jugador a la mitad**: `HAZARD_PLAYER_CLEARANCE_PX` 96 → 48. Con 96 era
   imposible que una amenaza te alcanzara, porque aparecían demasiado lejos.
3. **Arena de las amenazas**: ya no se muestrea la sala entera, sino el rectángulo cuyos
   vértices son los centros de las cuatro lavadoras (`HazardPlanner.arena_rect()`). Las
   columnas laterales y las franjas detrás de las cintas quedan fuera: son espacio que el
   jugador casi nunca pisa, y el dueño las reportó como "spawneando donde no tiene sentido".

## D055 — El vacío es un pozo gravitatorio real (jugador y planetas)
2026-11-25 · El dueño pidió que el morado "chupe" con lógica física y que los planetas se
desvíen al pasar cerca. La fuga de vacío deja de ser un disco que golpea una vez.

1. **Duración**: la fuga queda activa **3 beats** (el resto de amenazas, 1 beat). Durante ese
   tiempo es un campo, no un instante.
2. **Jugador**: `well_force()` da una **velocidad de arrastre** de 220 px/s en el centro con
   caída lineal hasta 0 en 170 px. Se aplica como desplazamiento (`move_and_collide`) y no
   como suma a `velocity`: el rozamiento de marcha borraba el tirón en pocos frames (primera
   pasada de D055, reportada como "la gravedad no hace nada"). Dentro del radio de daño
   (72 px) la velocidad máxima baja al **55 %**: te arrastra y te frena, así que quedarse
   quieto es peor que salir.
3. **Daño sostenido**: además del golpe del beat, cada **0.5 s** dentro del radio vuelve a
   aplicar el daño. Los i-frames (1.0 s en ESTÁNDAR) evitan que sea un shredder; si te
   quedas, pierdes dos o tres veces.
4. **Planetas**: los `RigidBody2D` del grupo `items` reciben `apply_central_force` con 520
   px/s² × masa y la misma caída lineal. Un lanzamiento que cruce el pozo se curva y puede
   fallar el tiro; cuanto más cerca pasa, más se desvía. Los items en la mano no se ven
   afectados.
5. **Arte procedural** (Track B sigue cerrado, no se generan PNG): la fuga dibuja un disco de
   acreción con tres brazos en espiral, materia cayendo hacia el núcleo y anillo que se
   cierra; el meteorito cae con estela y roca poligonal; el arco es un relámpago en zigzag
   entre dos raíles; el bolsillo gira en dos anillos contrarrotatorios.
6. **Margen del jugador**: 24 px (96 → 48 → 24), porque a 96 y 48 había que perseguir las
   amenazas.

## D056 — Ajuste del pozo: menos tirón al jugador, más a los planetas
2026-11-25 · Primera pasada con las manos en el mando.
- Arrastre del jugador **220 → 155 px/s** (−30 %): 220 se sentía demasiado pegajoso.
- Fuerza sobre los planetas **520 → 780 px/s²** (+50 %): había que rozar el centro para notar
  la curva del tiro.
- Sin cambios en radio, caída lineal, freno al 55 % ni duración de 3 beats.

## D057 — El núcleo del vacío se traga los planetas (y cobra −3)
2026-11-25 · El desvío lateral gustó; el dueño preguntó si un planeta que pasa por el centro
debería ser tragado. Sí, con tres límites para que no sea una trampa invisible.

1. **Solo el núcleo**: radio de 30 px (frente a los 72 px del daño y los 170 del campo). El
   resto del pozo sigue desviando, no borrando.
2. **Solo si va rápido** (≥ 120 px/s): un item quieto en el suelo se arrastra, pero no se
   pierde; así el vacío castiga el tiro, no la exploración.
3. **El núcleo de galaxia no se traga**: es único y es la pieza de la Carga Final.
4. **Coste `STABILITY_VOID_SWALLOW = −3`**, deliberadamente menor que la trituradora (−10) y
   que la lavadora equivocada (−12): perder el tiro ya cuesta puntos y tiempo; el vacío añade
   riesgo, no una segunda sentencia. Feedback: chip `−3` en el pozo, texto
   `¡EL VACÍO SE LO TRAGÓ!`, impacto grave y el planeta desaparece.

## D058 — Solo vacío y meteorito; el meteorito entra por los ojos
2026-11-25 · El dueño pidió limitar el catálogo y rehacer el meteorito, que era el eslabón
débil visualmente.

1. **Catálogo recortado**: `HazardPlanner.enabled_kinds()` devuelve solo `VOID_VENT` y
   `METEOR`. El arco de pelusa y el bolsillo de gravedad siguen implementados y testeados,
   pero fuera de rotación; reactivarlos es una línea.
2. **Meteorito redibujado**: roca poligonal de dos tonos con contorno oscuro y rotación
   lenta, cayendo desde 320 px con tres estelas de fuego; la sombra del suelo crece con el
   aviso.
3. **Explosión**: en la fase activa (1 beat) dibuja quemadura en el suelo, humo, ocho
   estelas naranjas, ocho esquirlas amarillas con contorno, anillo expansivo y un flash
   crema que dura el 60 % de la ventana.
4. **Open Design no está disponible** en esta sesión (solo hay MCP de Atlassian, Unity y
   Godot) y Track B sigue cerrado: no se añaden PNG de terceros. Todo el arte de amenazas es
   procedural y palette-locked, igual que el resto de affordances del juego.

## D059 — Récords: top 10 por dificultad, en su propio archivo
2026-11-25 · Lo que el plan llamaba «3 leaderboards».

- **Tres tablas** (`TRANQUILO`/`ESTÁNDAR`/`CAÓTICO`), 10 filas cada una, en
  `user://records.json`. Archivo propio y no `settings.cfg` porque *Restablecer* borra los
  ajustes y no debe borrar el historial del jugador.
- **Orden total**: puntos desc, precisión desc, turno más antiguo primero, semilla. Así la
  tabla es estable entre guardados y máquinas.
- **Sin duplicados**: semilla + puntos identifican un turno, de modo que reabrir la pantalla
  final no inserta la misma partida dos veces.
- **Robustez**: un archivo corrupto, una versión distinta o filas con tipos raros se leen como
  tabla vacía o se descartan; nunca rompen la UI.
- **UI**: pantalla `RÉCORDS` desde el título (misma placa, mismo tipo, mismos tintes), línea
  `RÉCORD #n · <dificultad>` o `FUERA DEL TOP 10` en la pantalla final. El título pasa a seis
  filas y el menú sube 12 px para no chocar con la leyenda del pie.

## D060 — Mezcla: bus Loops, limiter en Master y ducking
2026-11-25 · El plan de audio de `docs/AUDIO.md` §4 estaba escrito pero no implementado.
- **Bus `Loops`** (−10 dB) para las máquinas y la cinta; el zumbido y el tambor dejan de
  competir en el bus de efectos.
- **Limiter en Master** (threshold −3 dB, ceiling −1 dB): cuatro lavadoras, una explosión y
  la alarma pueden coincidir y la mezcla no debe clipar. Idempotente.
- **Ducking**: la música baja 3 dB durante 120 ms en un PERFECT y 4 dB durante 150 ms en un
  impacto de amenaza. `Settings.duck_music()` restaura solo y nunca pisa el volumen del
  usuario.
- **Paneo**: el loop de cada lavadora pasa a `AudioStreamPlayer2D` (atenuación 0.35, distancia
  1400 px), así que las cuatro máquinas se separan en estéreo por posición.

## D061 — Octava compuerta del tutorial: esquiva
2026-11-25 · El tutorial enseñaba a lavar pero no el sistema nuevo. Se añade `dodge` al final:
un `Hazard` de vacío **inocuo** (nunca resuelve daño) se abre bajo Pip con 6 s de aviso; la
compuerta se concede al salir del radio. Las otras siete no cambian de orden ni de copia.

## D062 — Presets de exportación y plantillas
2026-11-25 · `export_presets.cfg` con **Linux** y **Windows Desktop**, PCK embebido en el
binario, `build/` ignorado por git. Se excluyen tests, `.work`, fuentes de arte, docs y GUT;
`art/palette.json` **sí** se incluye porque `EnvironmentPalette` lo lee en runtime (sin él el
build arrancaba con aviso y colores de reserva). Salidas: `build/linux/` (~75 MB) y
`build/windows/` (~110 MB). Plantillas 4.7.2 instaladas en el perfil del usuario.

## D063 — Lore canónico en `docs/LORE.md` (no vinculante para código)
2026-12-09 · El juego tenía sistemas, nombres y voz, pero ninguna explicación de *por qué*
se lava un planeta en un agujero negro. Se añade `docs/LORE.md` como biblia de ficción.

- **Jerarquía**: GDD manda en mecánica y números; este log manda en overrides; `LORE.md`
  manda en **nombre, tono y justificación diegética**. Ante conflicto, gana el GDD y se
  corrige el lore.
- **No vinculante**: el lore no introduce sistemas, flags, estados ni números. Ningún
  `.gd`, escena o test cambia por este documento.
- **Idea vertebral**: el espacio es un «Tejido» que se ensucia; lavar es borrar información
  sucia (de ahí el agujero negro) y entregar es devolver un mundo limpio convertido en
  estrella. El Tejido solo acepta trabajo a compás (si bemol, la nota real de los agujeros
  negros), lo que justifica el sistema rítmico sin inventar nada nuevo.
- **Nombres fijados**: Cooperativa de Higiene Cósmica (CHC), Sucursal Borde del Vacío,
  Central Térmica Cósmica (ya en GDD §2.1), Vesta (jefa de turno saliente), Pip = operario
  07, cláusula 4.2 del *Manual del Operario, tomo IV*.
- **Excepción de idioma**: `docs/LORE.md` se escribe en español porque fija las cadenas que
  el jugador lee (`TURNO CERRADO`, `DESGARRO UNIVERSAL`, `CLÁUSULA 4.2`). El resto de
  `docs/` sigue en inglés (AGENTS §A1).
- **Alcance del encargo**: solo documento. Llevar el lore a pantalla (captions de fase,
  líneas de Vesta, libro de turnos) es trabajo aparte, con sus tests.
- **Cambiar esto**: editar `docs/LORE.md` §10 (voz) y §9 (números) mantiene la coherencia;
  cualquier nombre nuevo se registra también en el glosario §11.

## D064 — El meteorito es un sprite (y deja de ser un polígono vectorial)
2026-12-09 · El aviso del meteorito dibujaba la roca con `draw_colored_polygon` en gris
`metal_1/metal_2`, con bordes suavizados por el rasterizador y sin relación con la paleta:
era el único elemento del juego que no parecía pixel art (captura del propietario). Ahora
la roca es la hoja `fx_meteor` (32×44, 4 fotogramas a 12 fps, pivote `(15, 30)`), autorada
en `pxlib` y validada por `tools/lint_sprites.py`.

- **Por qué un sprite y no un redibujado vectorial**: el pipeline de Track B exige píxeles
  exactos, alfa binaria y la paleta de 30 colores; `draw_*` no da ninguna de las tres. La
  hoja pasa las mismas nueve reglas que el resto del arte y se reconstruye byte a byte.
- **Qué se queda procedural**: la sombra, el anillo de puntería que se cierra, la cruz y la
  explosión de impacto. Los comparten todos los peligros (D045) y son telegrafía, no objeto.
- **Composición**: roca low-poly de nueve facetas planas (una `red_3` de luz, `red_2` de
  cuerpo, `red_1` de sombra), muesca en el flanco derecho, cráter con borde iluminado,
  grietas `hazard_orange` con núcleo `yel_2`, borde superior blanco-caliente donde sale la
  pluma y tres lenguas de fuego con chispas. 7 colores por fotograma (sin warnings).
- **Degradación**: si la hoja no está importada, `Hazard.gd` conserva el polígono plano como
  *fallback*, igual que el resto de nodos visuales (`ArtCatalog`/`SpriteSheet` → null).
- **Cambiar esto**: el tamaño/pivote viven en `art/contract.py`; el dibujo en
  `art/src/fx.py` (`meteor()`); el montaje en `Hazard.gd` (`_ensure_rock`, `_update_rock`).
  Rebuild: `python3 tools/make_art.py && python3 tools/lint_sprites.py`.
- **Open Design**: el MCP de Open Design no está expuesto en la sesión del agente (solo
  Unity/Godot/Vercel), así que se aplicó el Plan B de AGENTS §B7.2-5: arte autorado con el
  pipeline local determinista y revisión por `art/preview/`.

## D065 — Open Design conectado (Plan A) vía Docker + MCP stdio

2026-12-09 · `art/TOOLS.md` declaraba Plan B (AGENTS §B7.2-5) porque el MCP de Open Design
no estaba expuesto. Ya está: el daemon corre en local y el servidor MCP stdio está
registrado en la sesión del agente como `open-design` con 22 herramientas. Track A no
cambia nada: el pipeline determinista de `pxlib` sigue siendo el dueño de los píxeles.

- **Por qué Docker y no "desde fuente"**: AGENTS §B7.2 admite las dos; la imagen publicada
  `ghcr.io/nexu-io/od:latest` (0.27.2) evita instalar pnpm 10.33 + Node 24 y compilar el
  monorepo en esta máquina. El repo se clonó solo para leer los contratos del CLI/MCP.
- **Por qué red host con bind a loopback**: el servidor MCP stdio **no** manda
  `Authorization` y el daemon solo exime del `OD_API_TOKEN` a los pares de loopback
  (`apps/daemon/src/server.ts`, middleware de §3.K1). Con el mapeo de puertos del bridge
  las llamadas llegan desde la IP del gateway Docker y darían 401; con `--network host` y
  `OD_BIND_HOST=127.0.0.1` llegan como `127.0.0.1`, quedan exentas y no hay que desactivar
  la autenticación (`OD_DISABLE_API_AUTH`) ni repartir tokens. Nada escucha fuera de
  loopback (`ss -ltn` → `127.0.0.1:7456`).
- **Registro en el agente**: entrada `mcp["open-design"]` en
  `~/.config/opencode/opencode.json`, tipo `local`, comando
  `docker exec -i open-design node apps/daemon/dist/cli.js mcp --daemon-url http://127.0.0.1:7456`
  (mismo esquema que escribe `od mcp install opencode`: `type`, `command[]`, `enabled`).
  Backup de la config previa junto al archivo. Se eligió `docker exec` sobre instalar el
  CLI en el host para no duplicar versiones.
- **Datos**: volumen nombrado `open_design_data` → `/app/.od`, contenedor `--read-only`
  con `--tmpfs /tmp`, `--restart unless-stopped`. Si el contenedor no está, las
  herramientas MCP fallan con "daemon not reachable" y el resto del juego no se entera.
- **Verificación**: `/api/health` 200, `/api/version` 0.27.2, `tools/list` = 22,
  ida y vuelta `create_project → write_file → get_file → delete_project` OK.
- **Pendiente (Stage 1/G1)**: registrar `art/DESIGN.md` como design system y exportar el
  style board a `art/od/style_board.html`; no hay proveedor de imágenes configurado, así
  que Stage 3 (conceptos) sigue bloqueado hasta que el humano ponga uno (nunca en el repo).
- **Cambiar esto**: `docker stop open-design` y borrar la entrada `open-design` del
  `opencode.json` vuelve a Plan B sin tocar arte ni código. Los comandos exactos están en
  `art/TOOLS.md` → "Open Design daemon & MCP".

## D066 — La cinemática inicial: el lore en pantalla con arte del propio juego

2026-12-09 · `docs/LORE.md` §14 dejaba "si el lore debe entrar en pantalla" como decisión
humana pendiente, con la regla de que cada superficie es una tarea aparte y con su test. Esta
es la primera: una cinemática de apertura de 56 s y 7 planos (D067 la deja en **55 s y 8
planos**, y reescribe el texto), montada con los sprites que
el juego ya usa (`env_room`, las cuatro lavadoras, cintas y trituradoras desde
`data/layout.json`, `env_chute`, `char_pip`, `item_rocky/moon/sock`, `fx_clean_sparkle`,
`ui_logo`) y un bloque de subtítulos por plano.

- **Por qué datos + funciones puras**: el guion, los tiempos y la máquina de escribir viven
  en `scripts/logic/CinematicTimeline.gd`, sin escena, y `tests/unit/test_cinematic_timeline.gd`
  los fija (cortes exactos, duración = suma de planos, tipografía dentro del marco, voz en
  mayúsculas y sin exclamaciones según §10 del lore, el texto termina 0,5 s antes de cada
  corte). La escena (`scripts/ui/IntroCinematic.gd`) solo dibuja: una composición por plano,
  y un test comprueba que la lista de planos y la de composiciones son la misma.
- **Por qué `seek()` y ni un tween**: todo el fotograma es función de un reloj
  (`render_at(t)`), así que el arnés de capturas (`tools/screenshot.gd` +
  `--cinematic-seek=`) reproduce cualquier segundo exacto y los tests leen el fotograma sin
  esperar. Además el movimiento se apaga solo con `Settings.reduce_motion` (sin paneo, sin
  flotación y subtítulo completo de golpe).
- **Por qué una vez y con puerta trasera**: se guarda `Settings.intro_seen`; se reproduce en
  el primer arranque y nunca más interrumpe. Para verla otra vez, la fila **HISTORIA** del
  título (`history_requested` → `App.show_intro`). Saltar con ENTER/ESPACIO/ESC/clic emite
  `skipped` y también marca la bandera: una cinemática vista a medias ya se vio.
- **Por qué la fila 7 no rompe el título**: las filas pasan de 6 a 7 y `MENU_ROW_HEIGHT` de
  46 a 40; `test_menu_column_clears_the_footer_legend` mide la columna y falla si vuelve a
  chocar con la leyenda de controles.
- **Por qué no toca `BeatConductor`**: el título no corre el reloj del turno. Los anillos de
  pulso usan el tempo ambiente (105 BPM, el mismo stem de fase 1 que suena en el menú), no la
  ventana de evaluación rítmica; la cinemática nunca puede alterar la partida.
- **Qué NO cambia**: ningún sprite, ningún `data/layout.json`, ninguna constante del GDD. El
  texto es contenido: si se cambia una línea, se cambia en `CinematicTimeline.SHOTS` y el test
  de ancho/tipo avisa si no cabe.
- **Cambiar esto**: `--autostart=intro` abre directo en la cinemática; `--qa=intro` la lanza
  sobre `Main.tscn`. Para quitar la reproducción automática, borrar la rama
  `_should_play_intro()` de `App._ready` (la fila HISTORIA sigue funcionando).

## D067 — El guion de la cinemática se reescribe para que se entienda sin el lore

2026-12-09 · Revisión del propietario sobre D066: «exageradamente críptico e incomprensible,
por ejemplo lo de la cláusula, ¿cómo se supone que el jugador va a entenderlo?». Tenía razón:
el guion daba por sabido el documento de lore. `CLÁUSULA 4.2` se citaba como si el jugador
hubiera leído el manual, y frases como «el Tejido lo cobra» o «canta en si bemol» no decían
qué pasaba en pantalla. La copia se reescribió entera; el tono (burocracia muerta, mayúsculas,
sin sarcasmo) se queda.

- **Estructura nueva de cada plano**: un `headline` (22 px, negrita) que dice **la única idea**,
  y hasta **dos** `lines` (18 px) que la explican. Antes eran tres líneas del mismo tamaño y
  ninguna era la principal. La etiqueta de página pasó a `3/8 · EL LOCAL`: le dice al jugador
  que esto es una lista finita de ideas y no atmósfera.
- **Regla de redacción (la que arregla el problema)**: ningún término del lore puede aparecer
  antes de estar explicado en la misma frase. `«CLÁUSULA 4.2»` ahora va precedido de «un mundo
  por viaje», y el si bemol va pegado a «a compás / fuera de compás» y a las tres notas del
  HUD. Un test lo verifica sobre el texto real del guion.
- **Plano nuevo `beat` (el quinto)**: un anillo que se cierra en cada negra, el retículo del
  juego en el centro y las tres palabras que el HUD ya usa (`PERFECTO`, `BIEN`, `FUERA DE
  RITMO`). Es el plano que enseña la mecánica central, con cadenas que ya existen en la partida.
- **Humor**: sale de la logística, no del guiño. «JÚPITER ES UNA TOALLA. NADIE DISCUTE ESO.»
  o «EL UNIVERSO SE ENSUCIA. Y LO HACE MUY BIEN.» No hay cuarta pared: se borró «no
  preguntes», que era lo único que la rozaba.
- **Duración**: 8 planos, **55 s** (antes 56 s en 7). Cada uno dura 6–8 s y el texto termina
  0,5 s antes del corte; el test de tipografía garantiza que el titular acaba antes de que
  empiece el cuerpo.
- **Por qué no se añadió voz en off**: misma razón que D066 — no hay pista de voz grabada y el
  texto basta; una voz sintética habría empeorado la legibilidad.
- **Cambiar esto**: `CinematicTimeline.SHOTS` (texto y tiempos). Si un titular o una línea no
  cabe, `test_captions_fit_the_frame_and_the_voice_rules` falla con el ancho medido.

## D068 — La intro es una carta de Vesta, y la pasa el jugador

2026-12-09 · Petición del propietario sobre D067: «me gusta la idea de que sea una carta que
le manda Vesta, explicándole todo, y que las escenas no pasen solas, el jugador tiene que ir
cambiándolas a mano». Cambia el formato, no el contenido: la cinemática deja de ser un vídeo
y pasa a ser **el primer documento del juego**.

- **Qué es ahora**: una hoja de papel A4 con membrete de la CHC, sello `TURNO 07`, línea de
  corte, pestañas de página en el borde derecho y **una foto clavada con cinta** a la derecha.
  Ocho páginas, una idea por página, y en la última Vesta firma: `— VESTA. YA ME FUI.`
- **Nada avanza solo.** `ESPACIO`/`ENTER`/`→`/clic = pasar página, `←` = volver, `ESC` =
  cerrar la carta. En la última página, pasar la cierra (`finished`); `ESC` siempre emite
  `skipped`. `TURN_COOLDOWN_S = 0.22` evita que una pulsación larga o un doble clic salten dos
  páginas, y `SKIP_GRACE_S = 0.6` evita que el clic que abrió la carta se coma la página uno.
  El único reloj automático que queda es el de la máquina de escribir y el movimiento leve de
  las fotos: **no hay temporizador de página** y un test lo comprueba (`advance(12 s)` deja la
  página donde está).
- **Texturas nuevas, generadas en código**: `paper_texture()` dibuja la hoja a 260×148 px de
  arte (grano, dos dobleces) que se estira a 1040×592 (×4), con paleta estricta y un test que
  recorre cada píxel y falla si aparece un color fuera de `Palette`. El resto del utilería
  (sello, pestañas, línea de corte, cinta) son primitivas de `draw_*`, como el resto de la UI.
  Nada se añade a `assets/sprites/` ni a `art/`: Track B sigue siendo dueño de los sprites.
- **Las fotos son la escena real**, no capturas: cada página monta su composición con los
  sprites del juego dentro de un `SubViewport` propio con `Camera2D`, así la carta y la partida
  usan el mismo arte. El zoom de cámara se eligió para que `4 × zoom` sea entero (0.5, 0.75,
  1.0): 2, 3 o 4 px de pantalla por píxel de arte, sin shimmer.
- **Por qué `SubViewport` + `TextureRect` y no `SubViewportContainer`**: el contenedor no
  dibujaba nada en la ruta de captura offscreen (la foto salía vacía); el patrón
  `SubViewport` + `TextureRect` es el que ya usa el diorama del título y sí funciona.
  El orden de dibujo es explícito: papel 0, marco 1, foto 2, tinta 3, velo 40.
- **Copy acortada a la columna de la carta**: titular + 3 líneas de ≤45 caracteres. El ancho se
  mide con la fuente real en el test (`MAX_TEXT_W = 500`), así que una línea que no quepa falla
  en CI y no en pantalla.
- **Cambiar esto**: `CinematicTimeline.SHOTS` (texto) y `PHOTO` / `GRIME_WORLDS` /
  `GLOVE_CENTER` (encuadre). `--cinematic-page=N` abre la carta en la página N para capturas;
  `App` la sigue mostrando en el primer arranque y desde la fila **HISTORIA**.

## D069 — La carta empieza con Pip llegando al escritorio y recogiéndola

2026-12-09 · Petición del propietario sobre D068: «¿puedes hacer la animación de Pip agarrando
el papel antes de empezar a leerlo, llegando a un escritorio?». La carta ya no aparece sola:
hay un **preludio de 3 s** que la justifica y la sitúa en el mundo.

- **Qué se ve** (`PRELUDE_S = 3.0`): un escritorio dibujado con primitivas (pared, superficie,
  charco de lámpara en tres elipses planas, una pila de toallas y una taza), una nota doblada
  con membrete sobre la mesa, y Pip entrando corriendo desde la derecha (`run_side`) hasta
  pararse al lado. A los 1,7 s cambia a `throw_side`, el guante dibuja un anillo cian que crece
  hacia la nota, la nota se levanta 18 px (su sombra se queda en la mesa) y se desvanece; a los
  2,6 s Pip se retira y se funde. A los 3 s la carta toma la pantalla con un fundido de 0,35 s.
- **Todo es función del reloj del preludio** (`_prelude_t`): no hay tweens ni aleatoriedad, así
  que una llegada saltada y una vista dejan el mismo fotograma, y el arnés de capturas puede
  pedir un instante exacto con `--cinematic-prelude=<segundos>`.
- **El jugador no espera**: cualquier tecla (ESPACIO/ENTER/→/←/clic) o `ESC` salta el preludio
  y abre la página uno. `ESC` **no** cierra la carta durante el preludio: todavía no se ha leído
  nada y no sería un cierre intencionado. Con `reduce_motion` el preludio no existe (se entra
  directo a la página uno).
- **Sin arte nuevo**: el escritorio, la nota, el guante y el destello son `draw_*` con la paleta;
  Pip es el `char_pip` que ya existía. Nada toca `assets/sprites/` ni `art/`.
- **Nota sobre el tamaño del archivo**: `IntroCinematic.gd` pasa a ~1280 líneas (un constructor
  por página + el preludio). Se subió `max-file-lines` a 1350 en `.gdlintrc` con la razón
  escrita, como ya se hizo con `RoomDressing`; si crece más, el siguiente paso es mover los
  constructores de página a un `LetterScenes.gd`.
- **Cambiar esto**: `PRELUDE_S`, `PRELUDE_RUN_END_S`, `PRELUDE_GRAB_S`, `PRELUDE_EXIT_S`,
  `PIP_STOP_X`, `CARD_AT` y `CARD_SIZE` en `IntroCinematic.gd`.

## D070 — La mesa es un sprite (`env_desk`) y el escritorio deja de ser una superficie vacía

2026-12-09 · Revisión del propietario sobre D069: «pon una mesita, parece que estuviera en el
aire». La nota del preludio flotaba porque debajo solo había una elipse de luz dibujada con
`draw_*`; no había objeto que la sostuviera.

- **`env_desk`, sprite nuevo (48×32, pivote abajo-centro)**: chapa con juntas de treadplate,
  dos cajones con tirador y una pegatina teal de la CHC, con `sel-out` en `metal_0`, en el
  mismo lenguaje de placas que las lavadoras y el triturador. Se autoró con `pxlib` en
  `art/src/env.py` y pasa el contrato y el linter como cualquier hoja de Tier A
  (`lint_sprites` 31/31, 0 fallos). No se adaptó de los packs CC0 porque **ninguno tiene
  mobiliario cenital**: son tiles de plataformas lateral y se leerían como otra cosa.
- **Composición**: el sprite entra en el `Prelude` antes que la nota y que Pip, así que el
  orden del árbol es la profundidad y no hace falta tocar `z_index`. La nota queda **dentro de
  la cara superior** de la mesa y un test lo mide con el pivote y la escala reales
  (`test_the_letter_opens_with_pips_arrival`), así que no puede volver a flotar sin que falle.
- **Qué se quitó**: la pila de toallas y la taza que se dibujaban sueltas sobre la superficie
  ancha (eran justo lo que parecía colgado en el aire). Queda el charco de lámpara, ahora
  centrado en la mesa, para que la luz y el mueble coincidan.
- **Contrato**: `env_desk` se registra en `art/contract.py`, `art/MANIFEST.md` y
  `docs/PROVENANCE.md` (autoría propia, sin fuente externa). Rebuild:
  `python3 tools/make_art.py && python3 tools/lint_sprites.py && python3 tools/preview.py`.
- **Open Design**: el daemon sigue arriba y el servidor MCP responde (22 herramientas
  verificadas con un handshake stdio), pero esta sesión de OpenCode perdió el enlace y las
  herramientas ya no están expuestas; hay que reiniciar la sesión para recuperarlas. Aun así
  Open Design **no es una fuente de sprites** (es un espacio de diseño: HTML, boards,
  crítica); el sprite correcto tenía que salir del pipeline determinista del repo, como
  manda AGENTS §B7.3.

## D071 — La llegada tiene diálogo, la carta sube desde abajo y Pip no se mueve hasta leerla

2026-12-09 · Petición del propietario sobre D069/D070: «haz una caja de diálogo cuando llega al
libro, antes de recogerlo», «que el libro venga desde abajo», «el personaje no debe moverse
hasta que el libro esté leído» y, al cerrarlo, «Pues tocará ir» antes de salir de pantalla.

- **Estados explícitos**: `arrive → dialogue → opening → letter → closing → farewell → exit`.
  Nada avanza solo salvo la llegada y la subida/bajada del papel; el diálogo y las páginas los
  pasa el jugador. `forward()` hace una cosa por estado y `advance()` solo mueve los relojes de
  `arrive`, `opening`, `closing` y `exit`.
- **Diálogo antes de recoger nada**: `CinematicTimeline.DIALOGUE` guarda las cinco cajas y
  `IntroCinematic._build_dialogue()` dibuja una sola caja con placa `PIP`, texto a 18 px y
  «ESPACIO CONTINUAR». ESPACIO/ENTER/→/clic pasan una caja; la quinta (`Leamos...`) abre la
  carta. ESC salta la intro completa, como el resto de la pantalla.
- **Texto corregido, no copiado a ciegas**: «Ya he 648 hojas de vida» → «Ya he enviado 648
  hojas de vida»; «cúando» → «cuándo»; la interrogación/exclamación mezclada se separa en dos
  preguntas. El resto del chiste (648, `&%=$%`, La Hegemonía, Abelardus) se conserva.
- **El libro sube desde el fondo**: toda la carta vive ahora en `LetterLayer` (papel, tinta,
  foto, pestañas, sombra, hint) y `_book_t` mueve la capa de `y=720` a `y=0` en 0,65 s. Al
  cerrar la última página se invierte en 0,50 s; no hay fundido a negro que tape la subida.
- **Pip quieto**: `_render_prelude()` solo mueve a Pip en `arrive` y en `exit`. En `dialogue`,
  `opening`, `closing` y `farewell` su x es `PIP_STOP_X`; la salida (`PIP_LEAVE_X = -180`) no
  se alcanza hasta que el jugador pasa la caja «Pues tocará ir.». Un test compara la x antes y
  después del cierre.
- **Caja de despedida**: tras `closing` aparece la misma caja con `TIMELINE.FAREWELL`; el
  siguiente ESPACIO pone `exit`, Pip corre fuera y solo entonces se emite `finished`.
- **Reduce-motion**: conserva el diálogo (es texto, no adorno) pero salta subida, bajada y
  salida; `seek_page()` sigue siendo el atajo de QA.
- **Arnés**: `--cinematic-dialogue=N`, `--cinematic-opening=t` y `--cinematic-farewell`
  reproducen cajas y tránsitos exactos además de `--cinematic-prelude` / `--cinematic-page`.
- **Tamaño**: `IntroCinematic.gd` pasa a ~1 480 líneas; `max-file-lines` sube a 1 550 con la
  razón escrita. Si vuelve a crecer, toca mover constructores de página a `LetterScenes.gd`.
- **Cambiar esto**: `DIALOGUE_RECT`, `LETTER_RISE_S`, `LETTER_CLOSE_S`, `EXIT_S`, `PIP_LEAVE_X`
  en `IntroCinematic.gd`; las frases en `CinematicTimeline.DIALOGUE` / `FAREWELL`.

## D072 — La carta suena a empresa que te está haciendo un favor por obligarte

> D073 reescribe esta copia por completo (propaganda imperial). Esta entrada queda como
> registro del proceso, no como el texto vigente.

2026-12-09 · Revisión del propietario sobre el texto de la carta: «que no parezca escrito por
una IA» y «que se sienta que te están forzando al trabajo con alegría, como si fuera un honor».

- **Diagnóstico**: la versión anterior era correcta pero genérica — tres líneas de tamaño
  parecido, paralelismos limpios, abstracciones («el tejido lo cobra», «canta en si bemol») y
  remates que explicaban el chiste. Eso es justo el patrón que las guías de escritura
  identifican como señal de IA: énfasis abstracto, estructuras «no solo… sino también», regla
  de tres y conclusiones que subrayan su propia importancia
  ([Wikipedia:Signs of AI writing](https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing),
  [Vrid: 27 red flags](https://vrid.ai/blog/signs-of-ai-writing)).
- **Qué se hizo**: sustituir adjetivos por datos concretos (648 hojas, tres cintas, cuatro
  tambores, tres toneladas, cláusula 4.2, auditoría), mezclar frases largas y de cuatro
  palabras, usar registro administrativo y «usted», y dejar que la obligación se diga sola:
  «USTED FUE SELECCIONADO», «ES UN PUESTO DE HONOR», «ACERTAR ES OBLIGATORIO», «GRACIAS POR SU
  ENTUSIASMO», «LA 4.1 SE PERDIÓ EN UNA AUDITORÍA».
- **Lo que se eliminó**: «no solo… sino también», «sumérjase», «testimonio», «en constante
  evolución», «es más que», «descubra», «un viaje», «en el mundo de». Un test
  (`test_the_letter_copy_avoids_the_usual_ai_tic_list`) falla si vuelven.
- **También se arregló el test de ancho**: medía el titular con la fuente normal mientras la
  escena lo dibuja en negrita; por eso la página 4 («CADA TAMBOR ES UN AGUJERO NEGRO.») pasaba
  el test y se cortaba bajo la foto. Ahora mide `UITheme.font_bold()` y el titular nuevo
  («UN AGUJERO NEGRO DE BOLSILLO.») entra completo.
- **Tono**: la carta no pide permiso. La empresa llama «oportunidad» a la obligación, felicita
  a Pip por haber sido elegido y firma con «VESTA. YA ME FUI.». El jugador entiende que acepta
  porque no tiene plata, no porque sea un honor.
- **Cambiar esto**: `CinematicTimeline.SHOTS`; el test de tics y el de ancho fallan si el texto
  vuelve al registro genérico o se sale de la columna.

## D073 — La carta es un reglamento imperial, no una lista de eslóganes

2026-12-09 · Tercera revisión del propietario: «sigue pareciendo de IA; reescríbelo desde
cero y documenta cómo se hace que un texto suene natural». Tenía razón otra vez: cambiar
«honor» por «Imperio» no arreglaba el problema.

- **Qué era IA-like**: las ocho páginas eran listas de frases cortas y equilibradas, con un
  remate ingenioso por página. Eso es el patrón que las guías señalan como generado:
  regla de tres, paralelismos limpios, conclusiones que subrayan su propia importancia y
  cero textura de dominio ([Wikipedia:Signs of AI writing](https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing)).
- **Qué se hizo en su lugar**: escribir **el documento que un burócrata escribiría**, no el
  resumen bonito del documento. La carta es ahora el *Reglamento de Higiene Cósmica* (edición
  única autorizada): cada página es un artículo, con sintaxis legal, incisos, remisiones y
  consecuencias. El chiste sale de aplicar el reglamento a Júpiter, no de un chiste por línea.
- **Reglas de escritura aplicadas**: sustantivos concretos y números (`Anexo C`, `00:00`,
  `06:00`, `cláusula 4.2`, `tres cintas`, `cuatro tambores`); frases de longitud desigual
  (una de 14 palabras, otra de 5); voz de institución que no duda; redundancia administrativa
  («a los efectos», «no procede», «se sanciona»); nada de «no solo… sino también», «sumérjase»,
  «testimonio» ni finales que expliquen el chiste.
- **Cuatro líneas por página**: el cuerpo pasa de 3 a 4 líneas (`MAX_BODY_LINES = 4`) para que
  quepa un párrafo legal real, no una lista. Las cuatro líneas caben antes de la firma porque
  el último renglón queda en `y = 330` y la firma en `y = 344`.
- **Textos nuevos** (extracto):
  - `ART. 1.º — «SUCIEDAD»: RESIDUO ESTELAR O CIVIL ADHERIDO A UN MUNDO. SU ERRADICACIÓN CORRESPONDE AL OPERARIO DESIGNADO. EL IMPERIO MIRA.`
  - `ART. 2.º — PLANETAS, LUNAS Y COMETAS ENTRAN POR LA CINTA. JÚPITER ES UNA TOALLA (ANEXO C). LA CLASIFICACIÓN ES IRREVOCABLE. POR ORDEN IMPERIAL.`
  - `ART. 5.º — TODO TAMBOR CANTA EN SI BEMOL. A COMPÁS, LA CARGA PESA MENOS Y LAVA ANTES. FUERA DE COMPÁS, EL TEJIDO PRESENTA DENUNCIA IMPERIAL.`
  - `ART. 8.º — TURNO DE 00:00 A 06:00. A LAS SEIS, INSPECCIÓN. LO NO ENTREGADO SE DESGARRA. ES LA LEY: «DESGARRO UNIVERSAL». NO ES ACCIDENTE.`
- **Membrete y firma**: `COOPERATIVA IMPERIAL DE HIGIENE CÓSMICA` / `DIRECCIÓN IMPERIAL ·
  SUCURSAL BORDE DEL VACÍO`; firma `— VESTA. YA ME FUI. CUMPLA.` El sello `CHC / TURNO 07`
  se queda.
- **Tests**: el de tono exige `OPERARIO`, `IMPERIO`, `ORDEN`, `LEY` e `INSPECCIÓN`; el de
  tics de IA sigue; el de ancho mide la negrita real y las cuatro líneas nuevas caben.
- **Cambiar esto**: `CinematicTimeline.SHOTS` y los tres textos de cabecera en
  `IntroCinematic.gd`.

## D074 — La raya de INICIAR TURNO estaba dentro del texto

2026-12-09 · El propietario señaló que el subrayado de `INICIAR TURNO` aparecía en mitad de
las letras. La fila mide 40 px y la primera etiqueta usa 28 px; la raya estaba fija en
`y = 30`, así que caía sobre la parte baja de los glifos. Ahora se calcula desde la caja de
texto de cada fila (`(alto + tamaño)/2 + 2`) y queda dos píxeles debajo. Las filas de 20 px
conservan la raya a 32 px y las de 16 px a 30 px, sin cambiar el ritmo del menú.

- **Test**: `test_focus_underline_sits_below_the_row_text` mide la fila de 28 px y falla si la
  raya vuelve a subir.
- **Captura**: `docs/media/menu_title.png` actualizada.

## D075 — Feedback: un bus de cues, señales nuevas y el arreglo de la cámara invertida

2026-12-09 · El propietario no podía decir si jugaba bien o mal («it's hard to know whether
you're doing good, doing bad, or basically anything»). `docs/FEEDBACK_RESEARCH.md` ya tenía
el diagnóstico y el plan P0/P1; esta entrada registra cómo se implementó y qué se puede tocar.

- **`FeedbackBus` (autoload nuevo)**: `resolve(event, ctx)` es puro (sin árbol, sin RNG, sin
  leer `Settings`) y devuelve sonido, pitch, volumen, prioridad, cooldown, máscara de motion
  y duck. `play()` aplica la política con estado: 6 voces, robo por prioridad, guard de 40 ms
  para el mismo sonido, cooldowns por cue, ventana de actos de 10 s (un acto no puede repetirse
  antes) con un hold de 500 ms (≈1 beat) en el que ningún reward ni heartbeat se cuela, y
  guard de 120 ms para cues «grandes» (prioridad ≤ 1). La matriz vive en `POLICY`.
- **Ducking**: solo prioridad 0 (explosión) baja la música −4 dB / 250 ms. Se quitó el duck de
  `GameState.register_grade` (un PERFECT no debe bombear el stem, G8) y el de `HazardDirector`
  (una amenaza es peligro, no acto).
- **Señales nuevas en `GameState`** (la API vieja queda intacta):
  `grade_reported(grade, cause, combo)` una vez por tiro calificado, y
  `stability_impact(applied_delta, reason)` con el delta **aplicado** tras el clamp (no el
  pedido; un heal a 100 % no emite nada). `stability_changed` sigue alimentando la HUD.
- **Grado y entrega separados**: el grado usa `ui_click` con escalera (PERFECT 1.50, GOOD 1.19,
  MISS 0.70, −9/−13/−16 dB); `delivery_chime` queda solo para el chute. MISS no sacude ni hace
  zoom; el castigo es la turbulencia de la máquina. El popup dura 520 ms (sigue por debajo de
  un beat a 105 BPM) y PERFECT/GOOD/MISS se distinguen por forma (estrella/barra/cuadrado
  hueco) + texto + sonido, nunca solo por color.
- **Cámara invertida (G3)**: `DONE` (3) ya no hace hitstop ni shake; `BROKEN` (4) reproduce el
  acto `explosion` (shake 0.50 + hitstop 0.08 + flash + duck); `TURBULENT` (2) conserva su
  shake pequeño de 0.22. La explosión dejó de sonar en `CosmicWasher` y ahora la enruta
  `MainLevel` por el bus, para que prioridad, duck y supresión sean globales.
- **Combo**: ×4 y ×8 añaden una capa con un sample distinto al del grado (`washer_done` con
  pitch por semitono, cap quinta) y ×8 suma una segunda voz (`squelch_grab`); no suena en cada
  punto. La ruptura es el tick descendente del MISS. El combo no puede reutilizar `ui_click`:
  el guard de 40 ms se lo comería justo después del tick de grado.
- **Basura / atasco**: el shredder pone un chip local `−10` (leído de Config), 3 puffs y un
  thud, deduplicado 250 ms por boca. El atasco ya no reutiliza `washer_explode`: usa
  `turbulent_alarm` por el bus, conserva el chip `−12`, el buzz visual y el contador de
  reparación del holograma; el toast dice `ATASCADA: NO ERA SU COLOR · SE REPARA`.
- **Estabilidad legible**: cada hit/heal con razón conocida (`shredder`, `wrong_washer`,
  `washer_explosion`, `chute`, `hazard`, `void`) pinta un número con signo y una flecha
  (▲/▼) junto al rótulo de ESTABILIDAD; tras 1.1 s queda `NETO ±N` desde el inicio de fase.
  `cheat`, `qa` y razones desconocidas no dicen nada.
- **Bandas unificadas 60 / 35 / 20** en `Config.stability_band()`: la HUD, el borde y el
  heartbeat de `MainLevel` usan la misma función. Bajo 35 suena un tick cada 2 beats; bajo 20
  el borde late algo más rápido, sin estrobo.
- **Turbulencia**: el anillo del tambor muestra 8 ticks (uno por beat restante) y los segundos;
  a 4 y 2 beats restantes suena un tick de cuenta atrás.
- **Cómo cambiarlo**: la política de mezcla en `FeedbackBus.POLICY` y `resolve()`; los cortes
  de banda en `Config.STABILITY_*`; el mapeo de cámara en `MainLevel.CAMERA_FEEDBACK`; la
  duración y las formas del popup en `DiegeticLayer.GRADE_*`; el delta/trend en
  `HUD.STABILITY_DELTA_*`. Los tests `test_feedback_bus`, `test_washer_state_feedback`,
  `test_game_state`, `test_hud_layout` y `test_shredder` fijan el contrato.

## D076 — La intro se reproduce en cada arranque y el salto se ve

2026-12-09 · Petición del propietario: la cinemática debe abrir el juego **cada vez**, con una
opción de saltar visible. Hasta ahora `App._should_play_intro()` devolvía `false` en cuanto
`Settings.intro_seen` era verdadero, así que la carta solo interrumpía el primer arranque; y
la pista del escritorio decía `ESPACIO SALTAR LA INTRO` aunque ESPACIO pasa al diálogo, no
salta. Esta entrada sustituye la regla de D066.

- **Regla nueva**: cada arranque entra en `intro` aunque `intro_seen` sea `true`.
  `intro_seen` sigue existiendo como registro («se vio al menos una vez») y
  `mark_intro_seen()` no cambia: `finished` y `skipped` lo escriben. La decisión vive en
  `App._should_play_intro()`, que ya no lee `Settings.intro_seen`.
- **Solo el arranque**: `_should_play_intro()` se consulta únicamente en `_ready`. Volver al
  título (`show_title`, `quit_to_menu`, fin de turno) no lo vuelve a consultar, así que la
  intro no se repite dentro del mismo proceso; HISTORIA la reproduce a propósito. Las rutas de
  QA/captura (`--qa=`, `--out=`, `--autostart=shift|tutorial`) siguen sin intro y
  `--autostart=intro` sigue entrando directo.
- **Salto visible**: `PRELUDE_HINT` y `DIALOGUE_HINT` pasan a
  `ESPACIO CONTINUAR · ESC SALTAR` (el ancho de la caja de diálogo se ajustó para que quepa
  alineado a la derecha). ESPACIO sigue avanzando; ESC cierra la carta desde el primer
  segundo, con la gracia de 0.6 s (`SKIP_GRACE_S`) que ya evitaba que la pulsación de apertura
  saltara la intro. Las pistas de las páginas no cambian.
- **Costura de test**: `@export var play_boot_intro := true` en `App`. Los tests de flujo
  instancian `Main.tscn`, ponen `play_boot_intro = false` antes de `add_child` y arrancan en
  título sin tocar el default de producción ni depender de `OS.has_feature("headless")`. Un
  fallo al cargar `IntroCinematic.tscn` sigue cayendo al título.
- **Tests**: `test_every_boot_plays_the_intro_even_when_it_was_seen` fija la regla nueva;
  `test_the_intro_hands_over_to_the_title_and_is_remembered` y
  `test_escape_skips_the_intro_from_the_desk_phase` el salto y la bandera;
  `test_returning_to_the_title_does_not_replay_the_intro` la no repetición;
  `test_the_intro_hints_name_the_real_skip_key` la copia visible. El resto de
  `test_app_flow` usa la costura.
- **Cómo revertirlo**: devolver `_should_play_intro()` a `if Settings.intro_seen: return false`
  y las dos constantes de pista a su copia anterior; la costura puede quedarse (`false`
  reproduce el comportamiento viejo). Nada de la carta, sus páginas ni el resto del flujo
  cambia.

## D077 — Las dos actas de fin de turno: victoria y derrota

2026-12-09 · El propietario pidió que el turno no saltara del local a la pantalla de
resultados: faltaba el documento que la sucursal archiva al cerrar. La intro ya era la
regulación de Vesta; esta entrada añade **la segunda mitad del mismo documento**, un acta por
resultado, con el mismo papel, el mismo membrete y la misma voz. No es una mecánica nueva ni
lore nuevo: usa cifras que `GameState`/`MainLevel` ya emiten y nombres que ya están en
`docs/LORE.md` §8/§10 y en la regulación de D073.

- **Flujo**: `App._on_shift_finished()` calcula rango y récord como siempre y, en vez de
  `_show_end()`, llama a `_show_outro(result)`. El acta emite `finished` o `skipped`; ambos
  entran en `_on_outro_closed()`, que **libera el nodo del acta**, limpia `_screen` y recién
  entonces llama a `_show_end(last_result)`. El nivel no se descarga: el acta lo cubre, igual
  que ya hacía la pantalla final. `_outro_done` evita un doble disparo. Si falta la escena o
  `setup()`, el flujo cae a la pantalla final directa.
- **Duración y acts**: 12 s por resultado. Acto I 0–3.5 s (sala), acto II 3.5–6.5 s
  (consecuencia), acta 6.5–12 s (papel, seis líneas, sello, fundido desde 11.4 s). El sobre
  se levanta 0.65 s y las líneas aparecen una por una (0.36 s); el sello cae a 9.35 s, con dos
  segundos de silencio antes del fundido.
- **Reloj**: la victoria cierra siempre a las `06:00` (LORE §8). La derrota imprime la hora
  real del fallo: `MainLevel._on_shift_ended()` añade `shift_time` al `result` que ya emite
  (sin reescribir `GameState.end_shift` ni tocar las claves existentes), y
  `OutroTimeline.close_clock()` la pasa por `Config.clock_string()`. Un `shift_time` de 463 s
  imprime `05:47`.
- **Copia exacta** (`OutroTimeline.acta_lines`, seis líneas, ≤ 48 caracteres):
  - Victoria — `ACTA DE CIERRE` / `TURNO CERRADO`:
    `CIERRE A LAS 06:00.` · `SE ENTREGARON {delivered} MUNDOS LIMPIOS AL DUCTO.` ·
    `PRECISIÓN {accuracy}%. FALLOS {miss}.` · `ESTABILIDAD REGISTRADA: {stability}%.` ·
    `NO SE DECLARA DESGARRO.` · `EL PRÓXIMO TURNO ES A LAS 00:00.` Sello `CONFORME`.
  - Derrota — `ACTA DE SINIESTRO` / `DESGARRO UNIVERSAL`:
    `CIERRE A LAS {HH:MM}.` · `ESTABILIDAD REGISTRADA: 0%.` ·
    `SE DECLARA DESGARRO UNIVERSAL.` · `NO PROCEDE PRÓRROGA.` ·
    `LA CARGA NO ENTREGADA SE DESGARRA.` · `NO ES ACCIDENTE. ES LA LEY.` Sello
    `NO CONFORME` en naranja de peligro.
  - Pie: `OPERARIO 07 · PEDIDO {seed}`, solo si `seed > 0`. El acta habla en tercera
    persona y se dirige al operario, nunca al jugador; perder es un acta, no una humillación
    (LORE §10). Los números se recortan a 0–999 / 0–100% para que una partida patológica no
    rompa el ancho de la columna.
- **Salto**: desde el primer segundo, con `SKIP_GRACE_S = 0.8` para que la pulsación que
  terminó el turno no salte el documento que abrió. Después de la gracia, `ESC`, `ESPACIO` y
  `ENTER` saltan. La pista `ESC SALTAR · ESPACIO SALTAR` aparece abajo a la derecha solo
  pasada la gracia. El input vive en `_unhandled_input`; la escena no pausa el árbol.
- **Arquitectura**: `scripts/logic/OutroTimeline.gd` es puro (sin nodo, sin RNG, sin leer
  `Settings`): outcome, duraciones, curva de revelado, copia, reloj y formato de números.
  `scripts/ui/OutroCinematic.gd` es la imagen y es **función de un solo reloj**: `advance`,
  `seek(t)`, `skip()`, `is_done()`; cada frame se calcula desde `_t`, y `seek` reproduce
  cualquier frame para `tools/screenshot.gd` (`--outro=victory|defeat`, `--outro-time=T`).
  La sala se arma con `data/layout.json` y los sprites ya enviados; no hay arte ni audio
  nuevos. Los SFX son `AudioStreamPlayer` locales (`throw_whoosh`, `ui_click`, `washer_done`,
  `delivery_chime`, `washer_explode`, `turbulent_alarm`), con `ResourceLoader.exists` y
  volúmenes bajos. **No se llama a `FeedbackBus`**: la ventana de acto de 10 s de la
  explosión que cerró el turno suprimiría el sello.
- **Accesibilidad**: `Settings.reduce_motion` quita deriva de cámara, empujón del papel, humo
  y partículas; conserva papel, membrete, seis líneas, sello, placa y viñeta.
- **Tests**: `test_outro_timeline` (outcome, duraciones, gracia, seis líneas, sustituciones,
  `06:00` vs `shift_time`, checklist §9.4, ancho de línea, sin RNG) y `test_outro_cinematic`
  (instancia con ambos resultados, `advance`/`seek` puros, acta fuera del acto I, salto antes
  y después de la gracia, `finished`/`skipped` una vez, reduce-motion, sin `Timer`/RNG).
  `test_app_flow` fija el traspaso `outro → end`, el `shift_time` y el disparo único;
  `test_main_level` fija que el `result` emitido lleva `shift_time`.
- **Cómo cambiarlo**: la copia y los tiempos en `OutroTimeline`; el layout del papel y el
  sello en `OutroCinematic` (`LETTER`, `STAMP_RECT`); el traspaso en `App._show_outro` /
  `_on_outro_closed`; el `--qa=end` directo en `_qa_direct_end`. Nada de esto toca balance,
  puntaje, controles, spawns, HUD ni la intro.
