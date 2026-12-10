# Screens — Cosmic Spin Cycle (M6)

The player-facing screens that are **not** the HUD. Design source of truth:
`docs/UX_BIBLE.md` §12; the design system is `scripts/ui/UITheme.gd`; the flow owner is
`scripts/main/App.gd` (this workstream does not edit either file).

Screens are pure presentation: they never read gameplay state, they emit intent signals and
`App` decides. The measured rules from `docs/UX_RESEARCH.md` §9/§13 are applied here: a 12 px
type floor, a 2 px `funk_cyan` + 1 px `space_void` focus ring, `metal_1` panel borders, and a
≤ 250 ms cancellable transition budget. Every screen sets `theme = UITheme.theme()`, calls `UITheme.wire_audio(self)`
after building, gives keyboard/gamepad focus a visible state, and moves the focus on mouse
hover.

## Inventory

| Screen | Scene | Script | Size | Focus order | Signals |
|---|---|---|---|---|---|
| Intro | `scenes/ui/IntroCinematic.tscn` | `scripts/ui/IntroCinematic.gd` (+ `scripts/logic/CinematicTimeline.gd`) | full rect, letterboxed 1280×720 | ESPACIO/ENTER/→ advance the dialogue and pages; ← goes back a page; ESC skips (0.6 s grace) and the on-screen hint names it | `finished`, `skipped` |
| Title | `scenes/ui/TitleScreen.tscn` | `scripts/ui/TitleScreen.gd` | full rect | INICIAR TURNO (28 px) → TUTORIAL (20) → HISTORIA (20) → CALIBRACIÓN DE AUDIO (16) → RÉCORDS (16) → OPCIONES (16) → SALIR (16) | `start_requested`, `tutorial_requested`, `history_requested`, `options_requested`, `calibration_requested`, `records_requested`, `quit_requested` |
| First run | `scenes/ui/FirstRunPrompt.tscn` | `scripts/ui/FirstRunPrompt.gd` | full rect + 640×280 plaque | HACER EL TUTORIAL (default) → EMPEZAR EL TURNO | `tutorial_selected`, `skip_selected`, `closed` |
| Pause | `scenes/ui/PauseOverlay.tscn` | `scripts/ui/PauseOverlay.gd` | full rect + 560×470 plaque | REANUDAR → REINICIAR → OPCIONES → MENÚ | `resume_requested`, `restart_requested`, `options_requested`, `menu_requested` |
| Options | `scenes/ui/OptionsScreen.tscn` | `scripts/ui/OptionsScreen.gd` | full rect + 780×540 plaque | MAESTRO → MÚSICA → EFECTOS → CALIBRAR AUDIO → PANTALLA COMPLETA → REDUCIR MOVIMIENTO → ESCALA DEL HUD → VIBRACIÓN → RESTABLECER → VOLVER | `closed`, `calibration_requested` |
| Outro | `scenes/ui/OutroCinematic.tscn` | `scripts/ui/OutroCinematic.gd` (+ `scripts/logic/OutroTimeline.gd`) | full rect 1280×720 | ESC / ESPACIO / ENTER skip after a 0.8 s grace; the hint names both keys in the bottom-right | `finished`, `skipped` |
| End | `scenes/ui/EndScreen.tscn` | `scripts/ui/EndScreen.gd` | full rect + 720×560 plaque | REPETIR (default) → MENÚ → NUEVA SEMILLA | `retry_requested`, `new_seed_requested`, `menu_requested` |

Every screen exposes `focus_first()`; `App` calls it after instancing. Options also exposes
`open(from_pause: bool)` and End exposes `setup(result: Dictionary)` (`App` calls it before
adding the node, which is supported). Pause and Options run with `PROCESS_MODE_ALWAYS`
because the tree is paused behind them.

## Visual rules that are asserted in tests

| Rule | Where it lives | Test |
|---|---|---|
| Focus = 2 px `funk_cyan` ring + 1 px `space_void` gap (10.9:1 on `space_deep`) | `_focus_ring()` in each screen; menu rows keep the §12.1 caret + underline on top of it | `test_*_carry_the_measured_ring`, `test_focused_row_draws_the_measured_ring` |
| No text below 12 px; captions 14 px; menu rows 20–28 px | `FONT_SMALL` / `FONT_LABEL` / per-row sizes | `test_no_text_below_the_type_floor` (all five suites) |
| Panels, action buttons and slider tracks use `metal_1` borders, never `metal_0` (2.34:1 fails 3:1) | `_panel()` / `_style_action()` / `_bar_box()` per screen | `test_panel_border_uses_metal_1`, `test_buttons_carry_the_measured_ring` |
| Title hierarchy from presentation, not omission: one 28 px primary, two 20 px secondary, two dimmed 16 px tertiary rows | `MENU_SIZES` / `MENU_INKS` | `test_type_tiers_descend_from_primary_to_tertiary` |
| Options shows ≤ 5 rows per column (4 + 4) plus a 2-button footer, one linear focus order | two fixed columns + footer row | `test_no_column_shows_more_than_five_rows` |
| End: four primary stats first, ENTREGADAS and SEMILLA inline as a footnote; rank 96 px | `LEDGER_SLOTS` | `test_four_primary_stats_are_bigger_than_the_secondary_pair`, `test_secondary_stats_sit_inline_with_their_caption` |

Focus ring, verified at 1:1 by sampling the captures: `funk_cyan` 2 px (y = 489–490 on the end
screen's REPETIR button), then exactly one `space_void` pixel (y = 491), then the control's own
border. Structural dividers and the rank ladder's inactive letters use `metal_1` / dimmed
`metal_2` so no line or letter falls under the contrast floor.

## Input behaviour

| Key | Title | First run | Pause | Options | End |
|---|---|---|---|---|---|
| ↑ / ↓ | move focus (wraps) | stay on the pair | move focus (wraps) | move focus (wraps) | — |
| ← / → | move focus | move focus | move focus | change the focused value (slider, toggle) | move focus between buttons |
| ENTER / Ⓐ | activate | activate | activate | toggle the focused row | activate |
| ESC | focus SALIR (never quits by accident) | emit `closed` | `App` resumes (ESC is owned by `App`) | emit `closed` | emit `menu_requested` |

First run persists the choice: `EMPEZAR EL TURNO` writes `Settings.mark_first_run_done()` from
the prompt itself (the bible requires the prompt never to nag again), and the tutorial's own
completion writes `tutorial_completed` + `first_run_done` through `App`.

No screen has a "press any key" gate and nothing auto-advances: the first frame of the title is
interactive with INICIAR TURNO already focused (`_ready` calls `focus_first()`), and the only
animation in any of these screens is the end screen's 240 ms rank scale-in, which any key or
pad button cancels immediately.

Options is the only screen that writes settings: it writes `Settings` and calls
`Settings.save_settings()` + `Settings.apply()` on every change (no Apply button).

## Settings keys used

`master_volume_db`, `music_volume_db`, `sfx_volume_db` (−30…+6 dB, step 1), `fullscreen`,
`reduce_motion`, `haptics`, `ui_scale` (1.0 / 1.25), `user_calibration_offset`
(read-only readout), `best_score`, `best_rank` (title plaque, hidden when `best_score <= 0`),
and `db_seed` is never touched by these screens. `reset_to_defaults()` is what RESTABLECER
calls.

## Screenshots

All captured at 1280×720 with `tools/screenshot.gd`:

```bash
godot --headless --path . --import
godot --path . -s tools/screenshot.gd --audio-driver Dummy --display-driver wayland \
  --rendering-method gl_compatibility -- \
  --scene=res://scenes/ui/TitleScreen.tscn --out=res://docs/media/menu_title.png --frames=20
```

The title is captured from `res://scenes/main/Main.tscn` instead (frames=40) so the real boot
flow fills `Settings`: the standalone harness boots autoloads late, and a screen that reads
`Settings` in `_ready` would otherwise show the "no record yet" state.

- `docs/media/menu_title.png` — captured from `res://scenes/main/Main.tscn` so the real boot
  flow, `Settings` and the menu ambience are in play. The MEJOR TURNO plaque only appears
  when `settings.cfg` already holds a run; the capture has one seeded.
- `docs/media/menu_first_run.png`, `menu_pause.png`, `menu_options.png`, `menu_end.png` —
  captured from their own scene at 1280×720. First run and pause show their dimmer over the
  void when instanced alone; in game they dim the title or the paused room. The end screen
  falls back to `@export var preview_result` demo data when `setup()` was not called, which
  is what makes its capture reproducible without playing a shift.

## Verified inside `App`

An ad-hoc probe (dev-only, not committed) instanced `res://scenes/main/Main.tscn` headlessly
and confirmed the integration contract end to end:

- every launch → `current_screen == &"intro"` (`IntroCinematic`), even when
  `Settings.intro_seen` is already true; `finished`/`skipped` →
  `current_screen == &"title"` and the flag is recorded; `history_requested` on the title
  replays it;
- returning to the title later in the same process stays on `&"title"`: the intro only runs
  from the boot gate, a new launch, or HISTORIA;
- boot with the intro disabled (`App.play_boot_intro = false`, or a `--qa=`/`--out=` run) →
  `current_screen == &"title"`, `TitleScreen` instanced, focus on `StartButton`;
- `_on_title_start()` on a fresh install → `FirstRunPrompt`, focus on `TutorialButton`,
  `tutorial_selected` → `current_screen == &"tutorial"`;
- `start_shift(false)` → `pause_game()` → `PauseOverlay`, focus on `ResumeButton`,
  `options_requested` → `OptionsScreen` over the paused tree, `closed` → `resume_game()`
  returns to `&"shift"`;
- `_on_shift_finished(result)` → `OutroCinematic` (`current_screen == &"outro"`); either
  terminal signal frees the acta and then `_show_end(last_result)` → `EndScreen` with the
  given rank/seed and focus on `RetryButton`; the level stays loaded under both;
- `--qa=end` still bypasses the acta (`_qa_direct_end`) so the existing end-screen capture
  keeps working; `--qa=outro_win` / `outro_loss` open an acta alone.

## Notes and deviations

- `UITheme.slider()` declares a 220 px minimum width; the options two-column layout needs a
  350 px full-width track, so the row sets its own geometry and keeps `UITheme.slider()` for
  range/step and the shared grabber styling. Reported rather than edited (UITheme is frozen).
- Sliders have no focus stylebox in the engine theme, so a focused slider draws the
  `UITheme.draw_focus_bracket()` in a 2 px cyan frame — the same language as the rest of the
  focus system.
- The five owner title items are kept (the research proposed three); the hierarchy comes from
  size and ink instead, so nothing the owner asked for was removed.
- `CALIBRACIÓN DE AUDIO` is 19 characters, above the ≤ 14-character button guideline: it is the
  owner's wording, it fits the 512 px row at 20 px, and renaming it to `CALIBRAR AUDIO` would
  change the owner's copy. `HACER EL TUTORIAL` and `EMPEZAR EL TURNO` are fixed by the brief.
- The end screen adds a small `ESCALA  S A B C` ladder under the rank letter (the rank is
  otherwise unexplained) and a `PERFECTOS / BIEN / FALLOS` line under the ledger; both read
  from the `result` dictionary and are the only copy beyond §12.5.
- The title's mission chip (`OBJETIVO · LAVA Y ENTREGA HASTA LAS 06:00`) is the one addition
  to §12.1: the owner's complaint was that the goal was invisible, and the title is the first
  place it can be stated.
- `App` never calls `OptionsScreen.open(from_pause)`: it instances the screen and calls
  `focus_first()`. The screen therefore also derives "opened from pause" from
  `get_tree().paused`, so the caption is right either way. If `App` later calls `open()`, the
  flag wins.
- The title's diorama is a static composition built from `data/layout.json` and the shipped
  sprites (no `Diorama.tscn` exists yet); it instances only the machinery on the right half
  of the room so nothing is cut in half by the menu plate. When `Diorama.tscn` lands, that
  node should replace `TitleScreen._build_props()`.

## Shift end: the acta then the ledger (`M9`, D077)

A shift never jumps from the room to the end screen. `App._on_shift_finished()` computes the
rank and the record, then shows `OutroCinematic`; `finished`/`skipped` free the acta and only
then `_show_end()` builds the existing `EndScreen`. The level is not unloaded: the acta covers
the room, exactly as the end screen already did. A missing scene or a scene without `setup()`
falls back to the direct `EndScreen`, and `--qa=end` keeps that direct route for the capture
tooling. `--qa=outro_win` / `--qa=outro_loss` open one acta without playing a shift.

Both outcomes run **12 s**, skippable from the first second (0.8 s grace so the press that
ended the shift cannot also skip the document). The hint `ESC SALTAR · ESPACIO SALTAR` appears
after the grace in the bottom-right. The scene is a function of one clock (`advance` / `seek`),
uses only shipped sprites, never rotates pixel art, and reads no RNG; `seek(t)` reproduces any
frame for the screenshot harness.

| Outcome | Act I (0–3.5 s) | Act II (3.5–6.5 s) | The acta (6.5–12 s) |
|---|---|---|---|
| Victory | room at 06:00, four idle drums, chute beacon lit, clock/stability plaque | chute opens, three clean worlds rise and dissolve, `fx_burst_perfect` | `ACTA DE CIERRE` / `TURNO CERRADO`, six lines, `CONFORME` stamp, `OPERARIO 07 · PEDIDO {seed}` |
| Defeat | orange flash and explosion tail, colder room, one `broken` washer, west-wall crack and smoke, clock frozen, stability 0 | drums settle one beat apart, belts stop, wall lamp out, chute closed | `ACTA DE SINIESTRO` / `DESGARRO UNIVERSAL`, six lines, `NO CONFORME` stamp in hazard orange |

The acta sheet is the intro's generated paper at the same `(120,64)` / `1040×592`; the text
column is wider because there is no pinned photograph. The stamp sits at the lower right,
clear of the six lines. `Settings.reduce_motion` removes the camera drift, paper nudge, smoke
and particles but keeps the sheet, every text line, the stamp and the vignette.

| Rule | Where it lives | Test |
|---|---|---|
| Both outcomes close a shift through the acta before `EndScreen` | `App._show_outro`, `_on_outro_closed` | `test_end_screen_has_no_dead_end`, `test_a_defeat_shift_always_stops_at_the_acta_before_the_end_screen`, `test_a_victory_shift_shows_the_conforme_acta` |
| The real failure time survives the handoff | `MainLevel._on_shift_ended` → `result.shift_time` → `OutroTimeline.close_clock` | `test_the_emitted_result_carries_the_shift_time`, `test_shift_time_survives_the_app_handoff_and_reaches_the_defeat_acta` |
| The acta is a pure function of one clock | `OutroTimeline` reveal curve, `OutroCinematic.advance/seek` | `test_advance_and_seek_reproduce_the_same_frame`, `test_seek_is_idempotent_and_never_finishes` |
| Skip needs the grace and fires once | `SKIP_GRACE_S`, `OutroCinematic.skip` | `test_skip_before_the_grace_does_nothing`, `test_skip_after_the_grace_emits_skipped_exactly_once`, `test_escape_space_and_enter_all_skip_after_the_grace` |
| Copy stays inside LORE §10 and the §9.4 checklist | `OutroTimeline.acta_lines` | `test_the_copy_passes_the_banned_tic_checklist`, `test_every_line_fits_the_48_character_budget` |

Review stills (1280×720, rendered from the scene with the real room):

```bash
godot --path . -s tools/screenshot.gd --resolution 1280x720 --audio-driver Dummy \
  --display-driver wayland --rendering-method gl_compatibility -- \
  --scene=res://scenes/ui/OutroCinematic.tscn --out=res://docs/media/outro_victory_room.png \
  --frames=4 --outro=victory --outro-time=2.0
# acta: --outro=victory --outro-time=9.5 → outro_victory_acta.png
# defeat: --outro=defeat --outro-time=2.0 / 9.5 → outro_defeat_dark.png / outro_defeat_acta.png
```

## Intro: Vesta's letter (`M9`, D066 → D068)

The letter plays on **every launch** (D076), not only the first: `Settings.intro_seen` records
that it has been watched but no longer gates the boot. It is skippable with `ESC` from the
first second (0.6 s grace so the press that opened it does not skip it), and the desk hint and
the dialogue box both read `ESPACIO CONTINUAR · ESC SALTAR`; on the pages the hint stays
`ESPACIO PASAR PÁGINA · ← VOLVER · ESC SALTAR`. Returning to the title in the same process
does not replay it; HISTORIA is the explicit replay. Tests that are about the title/shift set
`App.play_boot_intro = false` before `add_child`.

It opens with a **1.7 s arrival** (D069/D071): the `env_desk` sprite with the folded note on
its top face and Pip running in from the right. When he reaches the desk, five dialogue boxes
appear one at a time (Space/Enter/→/click advances; `ESC` skips the intro). The last line,
“Leamos...”, makes the sheet rise from the bottom of the frame into its resting position; Pip
stays at the desk while the letter is read and only leaves after the closing line, “Pues tocará
ir.”, which appears when the last page is closed.

Not a cutscene and not a film: **the first document of the game**. A CHC sheet (1040×592 at
×4, paper generated in code) with a letterhead, the `TURNO 07` stamp, a perforated tear line,
page tabs down the right edge and one pinned photograph per page. Eight pages, one idea each,
signed by Vesta on the last one. **The player turns the pages**; nothing has a page timer.

| Page | Label | Photograph | The idea |
|---|---|---|---|
| 1/8 | LA SUCIEDAD | the room behind a mesh of causal threads | the universe gets dirty |
| 2/8 | LA ROPA | three worlds as laundry with dust settling | worlds are the laundry |
| 3/8 | EL LOCAL | the whole level from `data/layout.json` | the branch at the edge of the void |
| 4/8 | LA MÁQUINA | a drum and its tuning rings | black holes wash by erasing |
| 5/8 | EL RITMO | one ring closing on the beat, the reticle, the three grades | work is thrown on the beat |
| 6/8 | EL EQUIPO | Pip with one world in the glove | one item per trip |
| 7/8 | LA DEVOLUCIÓN | the chute and a new star leaving | clean goes back up as a star |
| 8/8 | EL TURNO | the wordmark | 00:00–06:00, or the Universal Tear |

| Rule | Where it lives | Test |
|---|---|---|
| Every launch opens on the letter and ESC skips it; the hint names the key | `App._should_play_intro`, `PRELUDE_HINT`, `DIALOGUE_HINT` | `test_every_boot_plays_the_intro_even_when_it_was_seen`, `test_the_intro_hints_name_the_real_skip_key`, `test_escape_skips_the_intro_from_the_desk_phase` |
| Pages never advance on their own | `IntroCinematic.advance` | `test_pages_never_advance_on_their_own` |
| The letter opens with Pip's arrival, not with the pages | `PRELUDE_RUN_END_S`, `_render_prelude` | `test_the_letter_opens_with_pips_arrival`, `test_the_arrival_is_a_pure_function_of_its_clock` |
| One dialogue box per press, then the sheet rises from the bottom | `CinematicTimeline.DIALOGUE`, `_advance_dialogue`, `LETTER_RISE_S` | `test_the_dialogue_advances_one_box_per_press_and_the_book_rises` |
| Pip does not move until the last page is closed | `_render_prelude` (`arrive`/`exit` only) | `test_pip_does_not_move_until_the_letter_is_closed` |
| Closing the last page shows the farewell, not the title | `_begin_closing`, `TIMELINE.FAREWELL` | `test_closing_the_last_page_moves_to_the_farewell_not_the_title` |
| One press = one page (cooldown, grace window) | `TURN_COOLDOWN_S`, `SKIP_GRACE_S` | `test_the_cooldown_stops_one_press_from_turning_two_pages`, `test_escape_closes_the_letter_early` |
| The paper is palette-locked pixel art | `IntroCinematic.paper_texture()` | `test_the_generated_paper_only_uses_palette_colours` |
| Every page shows exactly one photograph | `COMPOSITION_IDS` ↔ `SHOTS` | `test_every_page_shows_exactly_one_photograph`, `test_shot_ids_match_the_composition_ids_in_the_scene` |
| The photograph camera keeps art pixels whole | `PHOTO` zoom values | `test_the_photograph_camera_uses_the_declared_focus_and_zoom` |
| Copy fits the letter column at `FONT_H2`/`FONT_BODY` | `MAX_TEXT_W` | `test_captions_fit_the_letter_column_and_the_voice_rules` |
| No measure is named before the page explains it | `SHOTS` copy | `test_the_copy_never_names_a_measure_before_explaining_it` |
| Reduce-motion: no typewriter, no page slide | `Settings.reduce_motion` | `test_reduce_motion_shows_the_whole_page_immediately` |

Captures for review live in `docs/media/intro_00a.png` / `intro_00b.png` (the walk-in and the
first dialogue box), `intro_opening.png` (the sheet mid-rise), `intro_dialogue.png` (the long
line 4) and `intro_farewell.png`, plus `docs/media/intro_01.png` … `intro_08.png` (one per
page). All are rendered at ×1 from the real scene:

```bash
godot --path . -s tools/screenshot.gd --resolution 1280x720 --audio-driver Dummy \
  --display-driver wayland --rendering-method gl_compatibility -- \
  --scene=res://scenes/ui/IntroCinematic.tscn --cinematic-page=5 \
  --out=res://docs/media/intro_05.png --frames=4
# the arrival and dialogue: --cinematic-prelude=1.20 / --cinematic-dialogue=4
# the sheet rising: --cinematic-opening=0.45
# the farewell: --cinematic-farewell
```
