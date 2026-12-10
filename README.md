# Cosmic Spin Cycle

**Repositorio GitHub:** https://github.com/jcv-dev/cosmic-spin-cycle

*Lavandería al Borde del Vacío* — a 2D pixel-art rhythm-arcade game for PC (Windows + Linux),
built with **Godot 4.7**.

You are Pip, the night-shift interdimensional janitor of an orbital laundromat. Catch dirty
celestial laundry off the conveyor belts, read its colour and pattern, and hurl it into the
right black-hole washing machine **on the beat** before the doors open at 06:00.

![Title screen](docs/media/menu_title.png)
![Gameplay HUD and washers](docs/media/game_hud.png)

## What is playable (M0–M6)

**The loop is complete:** a title screen opens the shift, a first-run prompt offers the
tutorial, dirty laundry rides three belts, four washing machines sit in the corners with
their requirement holograms, and clean items go into the central delivery chute.

- **Menu & flow** — a living-diorama title with seven entries (Iniciar turno · Tutorial ·
  Historia · Calibración de audio · Récords · Opciones · Salir), the intro letter on every
  launch (skippable with ESC), first-run tutorial prompt, pause overlay with controls,
  options (volumes, calibration, fullscreen, reduce motion, HUD scale, haptics), and a shift
  that closes with an acta (ACTA DE CIERRE / ACTA DE SINIESTRO, skippable) before the
  victory/defeat end screen with rank S/A/B/C, stats, seed and instant restart.
- **Tutorial** — seven gated steps on the real level (~2:30, hard cap 4:00): move → grab →
  throw → throw on beat → match the washer → strike a turbulent machine → deliver. Skippable
  at any time (ESC), soft-skippable per step (TAB), replayable from the title, completion
  persisted in `user://settings.cfg`.
- **Washers & chute** — colour/pattern requirements shown as glyph + label holograms, 3-slot
  loads, beat reductions, turbulence + rhythm-strike resolution, explosions (−25), clean
  ejection, and a central chute that pays points × combo and +3 stability.

- **Rhythm engine** — audio-locked beat clock, PERFECT/GOOD/MISS windows (±65/±130 ms),
  four tempo stems (105/118/130/142 BPM), a 10-second tap calibration wizard and a live
  beat-debug overlay.
- **Pip** — 8-way movement, magnetic grab/throw with grade-scaled impulses, a collision-safe
  120 px dash, a beat-graded rhythm strike, and five distinct item behaviours (heavy rocky,
  fast/skittish sock, boomerang moon, bouncy gas giant, gravity-field galaxy core).
- **The floor** — three conveyor belts with a pure 16-measure reversal schedule in phase 3,
  three vacuum shredders (−8 % stability each), deterministic phase-driven spawning
  (19/29/37/13 = 98 items over 480 s, retuned across four playtests), the 480 s shift spine and a functional HUD.
- **Challenge** — beat-synced hazards (void vent + meteorite), a non-lethal void index that
  collapses into double hazards, and three difficulty presets stored in `settings.cfg`.
- **HUD & affordances** — two corner plaques + a mission ribbon (no bottom instruction
  strip), segmented stability with numeric value and glyph, beat dots, a two-beat pulse ring
  around Pip, a four-state aim reticle (`LANZAR` / `NO` / `ENTREGAR`), contextual prompts and
  grade feedback at the event.
- **Game feel** — graded throws with afterimages, shadow-height arcs, landing dust, trauma
  shake quantised to 4 px, wall-clock hitstop, rumble, input buffering and a fixed camera with
  kick/zoom punches; all of it gated by *Reduce motion*.
- **Environment** — layered room (parallax backdrop, floor decals, dressing, 2D light pools,
  steam/dust/embers, foreground pipes and vignette) and a living menu diorama.
- **Assets** — 29 CC0-sourced/adapted pixel-art sheets (176 frames), four CC0 music stems,
  nine CC0 SFX and the OFL Silkscreen font. No new raster assets were added in M4–M6: the
  environment and all affordances are procedural. See [`docs/PROVENANCE.md`](docs/PROVENANCE.md).

**Still open:** Windows export presets, the balance simulation and the two GDD §8.2 A/B
questions (M9). See [`docs/PROGRESS.md`](docs/PROGRESS.md) for the honest gap list.

## Cómo jugar (ES)

**Objetivo.** Eres Pip, el turno nocturno de una lavandería orbital. Recoge la ropa sucia de
las cintas, léela (color **y** patrón), llévala a la lavadora compatible y entrega lo limpio
en la tapa verde antes de las **06:00** (480 s). Si la estabilidad del tejido cósmico llega a
0, el turno termina en derrota.

**Bucle de una partida.**
1. **Agarra** un objeto sucio (`Espacio` / clic izquierdo).
2. **Apunta** con el ratón: la retícula avisa `LANZAR`, `NO` o `ENTREGAR`.
3. **Lanza a tiempo**: cuanto más cerca del beat, mejor nota (PERFECTO / BIEN / MISS). Las
   notas suben el combo (×1 a ×8), que multiplica los puntos al entregar.
4. **Llena** una lavadora (3 huecos) o golpéala a ritmo para arrancar el ciclo.
5. **Entrega** el objeto limpio en la tapa verde del centro: puntos × combo y +3 de
   estabilidad.
6. **Esquiva** las amenazas del vacío: se anuncian en un compás y golpean en un beat.

**Controles.**

| Acción | Teclado / ratón | Mando |
|---|---|---|
| Mover | WASD / flechas | stick izquierdo |
| Apuntar | ratón | stick derecho |
| Agarrar / lanzar | `Espacio` / clic izquierdo | A |
| Dash | `Shift` / clic derecho | B |
| Estabilizar lavadora (mantener 3 s) | `E` | X |
| Pausa / volver | `Esc` | Start |

**Sistemas que conviene conocer.**
- **Carta de Vesta**: cada vez que abres el juego, Vesta te deja una carta de ocho páginas
  contando de dónde sale la lavandería y qué se juega esa noche. Se pasa con `Espacio`, se
  vuelve con `←` y se salta con `Esc` (la pista está en pantalla); se relee desde
  **HISTORIA** en el título.
- **Dificultad** (Opciones → Dificultad): TRANQUILO, ESTÁNDAR o CAÓTICO. Cambia densidad de
  amenazas, daño, i-frames, velocidad de cintas, índice de vacío y tolerancia rítmica.
- **Récords** (menú principal → RÉCORDS): top 10 por dificultad, guardado en tu equipo.
- **Calibración de audio**: si los beats no coinciden con lo que oyes, usa el asistente de
  10 s del menú; resta tu latencia del sistema.
- **Tutorial**: 8 pasos sobre el nivel real, omitible con `Esc` y repetible desde el título.

**Cómo ejecutarlo.**
- **Con los binarios de la entrega**: `linux/cosmic-spin-cycle.x86_64` (dar permiso de
  ejecución) o `windows/cosmic-spin-cycle.exe`. No requieren instalar nada.
- **Desde el código** (Godot 4.7.2): `godot --path . --import` la primera vez y luego
  `godot --path .` o `./tools/play.sh`.

## Cómo jugar (quick start, EN)

Wash and deliver before 06:00 without stability reaching zero. Grab with `Space`, aim with the
mouse, throw on the beat for a better grade, fill a matching washer, and deliver clean items
to the green hatch. Dodge the telegraphed void hazards. Difficulty and the top-10 records live
in the menu; audio latency can be calibrated in 10 seconds from the options screen.

## Run

```bash
godot --path .                     # play
./tools/dev.sh check               # import + tests + lint + format
./tools/verify_milestones.sh       # every gate, including art/audio/sim
./tools/dev.sh sim                 # headless 480 s spawn report
./tools/dev.sh shot                # screenshot the current level
```

On a headless box, point Godot user dirs at a writable path:

```bash
export XDG_DATA_HOME="$PWD/.work/xdg/data" XDG_CACHE_HOME="$PWD/.work/xdg/cache" \
       XDG_CONFIG_HOME="$PWD/.work/xdg/config"
```

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | WASD / arrows | left stick |
| Aim | mouse | right stick |
| Grab / throw | Space / left click | A / south |
| Dash (movement) | Shift / right click | B / east |
| Stabilise washer (hold 3 s) | E | X / west |
| Pause / back | Esc | Start |
| Beat debug overlay | F10 | Back |
| Debug cheats | F1 +60 s · F2 +stability · F3 +score · F4 spawn item | — |

## Verify

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
gdlint scripts tests tools && gdformat --check scripts tests tools
python3 tools/lint_sprites.py && python3 tools/verify_audio.py
godot --headless --path . -s tools/sim_run.gd -- --seed=1234
```

Current state: **668 tests / 10,214 asserts green**, 29/29 sprite sheets pass the contract
linter, 16/16 audio checks pass, and the 480 s simulation reports exactly 98 spawns. The
in-game frame is ~12.8 ms median on this llvmpipe box ([`docs/ENVIRONMENT.md`](docs/ENVIRONMENT.md)).

## Entrega final

**Autores del GDD:** Juan Pablo Ante Suárez — 2140132 y Juan Camilo Valencia — 2259459.
**Implementación:** Juan Pablo Ante Suárez — 2140132.

Binarios listos en `build/linux/cosmic-spin-cycle.x86_64` (75 MB) y
`build/windows/cosmic-spin-cycle.exe` (110 MB); se regeneran con
`godot --headless --path . --export-release "Linux" build/linux/cosmic-spin-cycle.x86_64`
(y el preset `"Windows Desktop"`).

La lista de verificación de la rúbrica (repositorio público, commits del equipo, nivel
completo, audio, demo y sustentación) está en [`docs/DELIVERY.md`](docs/DELIVERY.md).

## Documentation

| File | Contents |
|---|---|
| [`docs/UX_BIBLE.md`](docs/UX_BIBLE.md) | art direction, screen specs, HUD, tutorial, feedback matrix |
| [`docs/UX_RESEARCH.md`](docs/UX_RESEARCH.md) | 21-source evidence pass behind the UX decisions |
| [`docs/SCREENS.md`](docs/SCREENS.md) | screen inventory, focus order, signals |
| [`docs/HUD.md`](docs/HUD.md) | HUD layout, diegetic layer, glyph table |
| [`docs/TUTORIAL.md`](docs/TUTORIAL.md) | seven gates, skip rules, persistence |
| [`docs/M4_WASHERS.md`](docs/M4_WASHERS.md) | washer FSM, assignments, feedback rules |
| [`docs/ENVIRONMENT.md`](docs/ENVIRONMENT.md) | layers, light budget, particles, FPS |
| [`docs/FEEL.md`](docs/FEEL.md) | movement/impact tunables and before/after numbers |
| [`docs/CONTRACTS.md`](docs/CONTRACTS.md) | frozen APIs, ownership, data layout, test policy |
| [`docs/DECISIONS.md`](docs/DECISIONS.md) | every deviation/default, numbered |
| [`docs/PROGRESS.md`](docs/PROGRESS.md) | milestone status, measurements, known issues |
| [`docs/GDD_TRACEABILITY.md`](docs/GDD_TRACEABILITY.md) | GDD & rubric → code → test matrix |
| [`docs/GDD_ADDENDUM.md`](docs/GDD_ADDENDUM.md) | M9 systems that extend the GDD (§9–§13) |
| [`docs/PROVENANCE.md`](docs/PROVENANCE.md) | every third-party asset, licence and transform |
| [`docs/AUDIO.md`](docs/AUDIO.md) | stems, bus plan, measurements |
| [`docs/CALIBRATION.md`](docs/CALIBRATION.md) | latency protocol and wizard |
| [`docs/HANDOFF.md`](docs/HANDOFF.md) | Track A/B integration anchors |
| [`docs/QA_CHECKLIST.md`](docs/QA_CHECKLIST.md) | human playtest checklist |
| [`docs/COMMITS.md`](docs/COMMITS.md) | commit policy (many small green commits) |

## Licensing

Code is MIT ([`LICENSE`](LICENSE)). Art, music, SFX and fonts are CC0 / OFL and are credited
in [`docs/PROVENANCE.md`](docs/PROVENANCE.md). No ads, IAP, telemetry, violence or mature
themes. The public GitHub remote is not configured in this checkout yet — the owner must
create the repository and push.

## Credits

GDD: *Cosmic Spin Cycle*, Juan Pablo Ante Suárez y Juan Camilo Valencia (Univalle). Music: HoliznaCC0
(*BASSIC*, CC0). SFX: rubberduck *100 CC0 SFX* and bretbernhoft *General Household Sound
Effects* (CC0). Art: adapted from Kenney CC0 packs (Planets, Roguelike/RPG, Pixel Platformer
Industrial Expansion), with authored fallbacks documented in PROVENANCE. Font: Silkscreen
(OFL 1.1, Jason Kottke / The Silkscreen Project Authors). Test framework: GUT (MIT).

![Sprite contact sheet](docs/media/sprites_contact.png)
