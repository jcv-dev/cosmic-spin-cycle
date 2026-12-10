# Feedback clarity & end-of-shift cinematics — research and spec

**Owner complaint:** *"Right now in the game it's hard to know whether you're doing good,
doing bad, or basically anything."*

**Scope.** Docs only. This file specifies (a) a feedback pass that makes reward and punishment
legible through sound, world VFX, HUD and screen, and (b) two short end-of-shift cinematics
(victory / defeat) built from elements that already exist in the build. No code, scene, test or
asset is changed here.

**Method.** 25 sources consulted, plus a line-by-line pass over the implementation. Every number
in §4–§7 is taken from `Config` / the owning script, or derived from those numbers and labelled
**[derived]**. Nothing invents a mechanic, a character or a lore fact. §11 records which sources
were read in full and which only at abstract/landing-page level.

---

## 1. Executive summary

Twelve principles, each with the source that carries it.

1. **Juice has an optimum, not a maximum.** In the largest study to date (N = 3018), *both*
   no-juice and extreme-juice conditions reduced play time, player experience, intrinsic
   motivation and in-game performance relative to medium and high [4]. A feedback pass is a
   budget problem, not an effects problem.
2. **Reward is legible before it is loud.** A rising pitch reads as progress without the player
   looking at a counter; one to two semitones per success, capped around an octave, then a
   *different* layer at milestones [11]. Raising pitch forever turns shrill.
3. **Punishment is information.** The player must be able to name the cause and the fix within
   one beat; a fair failure is one the player can attribute to their own decision [13][15].
4. **Losses loom larger than gains, even for virtual gold.** Players showed a strong loss
   aversion in a purpose-built adventure game [16]. Price a loss in the currency the player
   just earned, show it where it happened, and show the way back.
5. **Competence is a basic need, not a score.** Autonomy, competence and relatedness drive
   intrinsic motivation [17]; a HUD that only reports an absolute number answers "what", never
   "am I getting better".
6. **No critical cue travels on one channel, and colour is never one of them alone** [6][8].
   Our washers already carry glyph + word + colour (`docs/HUD.md` §4); feedback must too.
7. **Cut motion first.** Screen shake, hitstop and flashes are the cheapest things to remove and
   the first things a player turns off; platform guidelines require both a disable path and a
   flash-rate limit [7][9].
8. **Hitstop sells weight, but it desynchronises rhythm.** It is a designed freeze, not lag
   [25] — and in a beat game a freeze is a lie about time. Never on a grading result.
9. **The mix is a hierarchy.** Virtual voices, priorities and voice stealing exist precisely so
   that a hundred events do not become one noise [10]; duck the music for acts, not for every
   success [12].
10. **At 4× pixel art the camera may translate, never rotate or scale off-integer** [5][24].
11. **Feedback and copy share one budget.** In *Papers, Please*, a rule introduced in the
    bulletin while an NPC is talking is simply not read [20]. Never speak while another message
    speaks.
12. **Text that does not read as AI is specific, unequal and unafraid to leave things out**
    [18][19][20]. Concreteness beats significance; unequal sentence lengths beat the rule of
    three; a document beats a summary of a document.

---

## 2. Evidence table

| # | Source | Finding (as stated) | Concrete implication for this game |
|---|---|---|---|
| 1 | Swink, *Game Feel* [1] | Feel = "real-time control of virtual objects in a simulated space, with interactions emphasized by polish". | Polish is the emphasis layer on top of control; the control layer (throw, dash) is already tuned in `docs/FEEL.md` — this pass is the emphasis layer only. |
| 2 | Nijman, *The Art of Screenshake* [2] | Small, cheap tricks (shake, freeze frames, recoil, sound) change perceived quality more than new content; the talk's own Q&A concedes shake needs an off switch. | One 40 ms layer per event, not five. Every motion cue ships with `reduce_motion`. |
| 3 | Jonasson & Purho, *Juice It or Lose It* [3] | The same 30-line game is made to feel better by adding feedback incrementally, in front of the audience. | Build the pass event by event, in a sandbox scene, and judge each addition alone. |
| 4 | Kao, *The effects of juiciness in an action RPG* [4] | Medium and High beat **both** None and Extreme on play time, experience, motivation and performance. | Set a per-10-second intensity budget (§6) and delete cues that only duplicate another channel. |
| 5 | Eiserloh, *Juicing Your Cameras With Math* [5] | Trauma model: `amplitude = trauma²`, additive trauma clamped to 1, offsets applied to the render transform (as summarised in `docs/GAME_FEEL_RESEARCH.md` §3). | `Juice.gd` already implements this (trauma², 6 px cap, whole-pixel offsets); keep it and spend the remaining headroom on *meaning*, not amplitude. |
| 6 | XAG 103 [6] | Critical audio must also be visual and vice versa; "Color alone should never be used to represent information"; haptics only in addition to another cue. | Every judgement keeps text + shape + sound; MISS must not be colour-only. |
| 7 | XAG 117 [7] | Covers visual elements that blink, scroll or auto-update, and motion-sickness triggers. | No strobe on turbulence (already true: `docs/HUD.md` §3.6 forbids it); keep the reduce-motion kill switch honest. |
| 8 | Game Accessibility Guidelines [8] | Reference list: no essential information by colour alone; important audio replicated in text/visuals. | The HUD's three-channel stability (value + diamond + bar) is the model; feedback must copy it. |
| 9 | Steamworks accessibility features [9] | "Camera comfort": players can adjust or disable screen shake, camera bob, motion blur. | Ship a shake scale, not a boolean, if time allows; `reduce_motion` stays the floor. |
| 10 | Audiokinetic, virtual voices [10] | Voices below a volume threshold go virtual and stop processing; priorities decide who gets a physical voice. | A 6-voice pool with priority + stealing replaces the current "one player per system" approach. |
| 11 | Cotorano, combo pitch ladder [11] | 1–2 semitones per hit; stop at ~an octave or 8–12 hits; add a different layer at milestones; reset with a quiet falling sound, "do not make the break sound punishing". | The ×1–×8 ladder is one semitone per step, capped; ×4 and ×8 add a layer instead of more pitch; MISS resets with a *quiet* tick, not a buzzer. |
| 12 | sfxmaker, ducking for games [12] | Distinguishes continuous sidechain compression from event-triggered ducking; over-ducking pumps the music. | Duck for acts (explosion, defeat) at −4 dB / 250 ms; stop ducking on every PERFECT (60+ per run). |
| 13 | Clark, *Finding the beat in Crypt of the NecroDancer* [13] | Rhythm accuracy collapses under stress; the designer removed strict windows and added autocalibration so a player is not told "MISS" when they felt on-beat. | MISS must never be the loudest thing on screen; the punishment is the *machine's* turbulence, not a verdict on the player. |
| 14 | *Building fair rhythm-game judgement windows* [14] | One authoritative clock (audio position) drives judgement; windows are data; signed error is kept for calibration feedback. | `BeatConductor.get_song_time()` is that clock, and `RhythmEvaluator` is pure — the feedback layer must not introduce a second timer. |
| 15 | Juul, *The Art of Failure* [15] | Failure is the medium's core paradox: players pursue games that make them unhappy, and the pain is meaningful. | A defeat screen is an ending, not an insult; it should read as a closed file. |
| 16 | Tomé et al., *Risking Treasure* [16] | Players exhibited a strong bias toward avoiding losses even for temporary, virtual gold. | −10 stability will be felt harder than +3; show the +3 as recovery, and never stack two losses without a visible way back. |
| 17 | Self-Determination Theory [17] | Autonomy, competence and relatedness are basic psychological needs; satisfaction of competence sustains intrinsic motivation. | Add a *trend* (delta since last event, and a per-phase verdict) so competence is readable, not inferred. |
| 18 | Wikipedia, *Signs of AI writing* [18] | Regression to the mean; undue emphasis on significance; present-participle analysis tails; negative parallelism ("not just X but also Y"); rule of three; a listed AI vocabulary. | §9 turns each into a greppable rule and a test idea. |
| 19 | Orwell, *Politics and the English Language* [19] | Staleness of imagery and lack of precision; six rules, including "if it is possible to cut a word out, always cut it out" and "never use the passive where you can use the active". | The acta copy is active, concrete and short; every line must survive deletion of one word. |
| 20 | Alexander, *Designing the bleak genius of Papers, Please* [20] | Pope deliberately reduced dialogue, kept things ambiguous and unresolved; a new rule announced while an NPC talks is ignored by players. | Two implications: the acta says less than the player expects; and the HUD must suppress its toast while a cinematic line or act cue is running. |
| 21 | Chicoine / Kurvitz interview [21] | "At least 33 % of the experience is auditory"; the important thing in performance is "not to be disingenuous"; the script is "deliberate, carefully weighed words". | Audio is a first-class channel, not decoration; the cinematic may use silence as deliberately as sound. |
| 22 | Godot demo projects [22] | MIT-licensed catalogue; one mechanic per project folder, with a README and browser exports. | Borrow the *structure* (one sandbox per mechanic) for a `FeedbackSandbox`; do not borrow art or feedback density. |
| 23 | Phantom Camera [23] | MIT Godot 4 camera addon; noise is an emittable transform separate from follow/damping. | The pattern worth copying: noise as a separate, switchable layer on top of a stable base — which is what `CameraRig` + `Juice.get_shake_offset()` already do. |
| 24 | Godot, *Multiple resolutions* [24] | Documents stretch modes and integer scaling, the mechanism that keeps pixel art crisp. | Never zoom the camera by a non-integer factor; `Juice.punch_zoom` caps at 0.05 and must stay a *render* effect. |
| 25 | Infil, *Fighting Game Glossary: Hitstop* [25] | Hitstop frames sit outside startup/active/recovery; the freeze is the signal, not lag. | Use hitstop only where the world is allowed to lie about time (explosion), never on a graded input. |

---

## 3. Current-state audit

### 3.1 What already works (and should not be rebuilt)

| System | Where | Why it works |
|---|---|---|
| Impact layer with hard caps | `scripts/autoload/Juice.gd:17-21` (`MAX_TRAUMA` 1, `MAX_SHAKE_PX` 6, `MAX_HITSTOP_S` 0.09), `:136-149` | Trauma², whole-pixel offsets, additive trauma clamped, no roll, release on reduce-motion. Exactly the Eiserloh model [5]. |
| Hitstop cannot stack | `Juice.gd:74-83` | A second call while active is ignored, so two explosions cannot make a 180 ms freeze. |
| Grade popup at the action | `scripts/ui/DiegeticLayer.gd:55-61`, `:437-459`, `:626-660` | Text lives where the eye already is; 380 ms; scale/rise removed under `reduce_motion`. |
| Grade text names the reward | `DiegeticLayer.gd:494-501` — `PERFECTO  +2 combo` | Rare and valuable: the judgement says what it *buys*, not only what it *is*. Keep this. |
| Destination affordances | `DiegeticLayer.gd` reticle / prompt / chip; `docs/HUD.md` §3 | Answers "where does this go" at the object; four reticle states with colour + shape + word. |
| Three-channel stability | `docs/HUD.md` §1.2; `scripts/ui/HUD.gd:418-470` | Value + diamond + bar colour: survives a desaturated screenshot [6][8]. |
| Positional washer audio | `scripts/entities/CosmicWasher.gd:1003-1046` | `AudioStreamPlayer2D`, `Loops` bus, attenuation 0.35 — pans by room position for free. |
| Hazard feedback is complete | `scripts/environment/HazardDirector.gd:355-388` | Damage number, flash, hitstop, shake, SFX, plus a *reward* for a graded dodge (`+25`, `FUNK_CYAN`). This is the model the rest of the game should follow. |
| Delivery already pays twice | `scripts/environment/DeliveryChute.gd:164-176` | `+3` stability chip, chime, points, beacon; `+points` float in the HUD. |
| Music ducking exists | `scripts/autoload/Settings.gd:136-139`; used at `GameState.gd:103` | The mechanism is there; only the policy is wrong (§3.2 G8). |

### 3.2 The gaps that make good and bad play hard to read

**G1 — Nothing reacts to the combo.** `combo_changed` is connected only by the HUD
(`HUD.gd:344`); no audio, world or screen cue exists at ×2…×8. The number changes and the world
does not. `ENABLE_SUPERNOVA` is declared at `Config.gd:240` and **read nowhere** — the reward
A6 #9 describes does not exist in the build.

**G2 — Reward and judgement share one sample.** The grade sound is
`res://assets/audio/sfx/delivery_chime.ogg` (`DiegeticLayer.gd:462-472`) — the same 1.6 s gong
the chute plays on delivery (`DeliveryChute.gd:414`). Pitch is the only separator (1.35 / 1.0 /
0.7 at `:452-458`), and MISS is the *quietest* of the three (−16 dB vs −11 dB). The failure cue
is therefore the softest event in the mix.

**G3 — Camera punctuation is inverted.** `MainLevel._on_washer_state_changed`
(`scripts/main/MainLevel.gd:449-459`) gives state **3** a 0.5 trauma shake plus an 80 ms
hitstop, and state **4** nothing. In `WasherFSM.State` (`scripts/logic/WasherFSM.gd:33`) 3 is
`DONE` and 4 is `BROKEN`. The machine finishing a wash kicks the camera; the machine exploding
does not.

**G4 — MISS shakes the camera.** `MainLevel.gd:496` calls `Juice.shake(0.06)` on MISS, 60 % of
the 0.10 PERFECT shake at `:493`. A miss and a perfect differ by 2.4 px of camera; the player
learns that both are "an event".

**G5 — The shredder is silent.** `Shredder.consume()` (`scripts/environment/Shredder.gd:79-83`)
applies −10 stability, bumps the counter, emits `item_consumed` and frees the body. No chip, no
particle, no SFX at the mouth. `MainLevel.gd:478-483` shows a *one-time* toast for the whole
shift. After the first loss, a −10 is invisible.

**G6 — The biggest failure sound is spent on a recoverable mistake.** A wrong-washer jam plays
`washer_explode` (`CosmicWasher.gd:357`) at `JAM_DB = −11`. The explosion itself is at −6
(`:72`, `:547`). Two very different outcomes share a sample, so the explosion loses its identity.

**G7 — The danger thresholds disagree.** The bar turns yellow at 60 and orange at 35
(`docs/HUD.md` §1.2), but `set_danger` only fires below 35 (band 1) and below 25 (band 2)
(`MainLevel.gd:633-646`). Between 60 and 35 the player is losing and the screen says nothing.

**G8 — The music ducks on every PERFECT.** `GameState.register_grade` calls
`Settings.duck_music(-3.0, 0.12)` (`GameState.gd:103`). A clean run lands 60+ perfects; the
stem is modulated constantly, and the duck is doing the work a reward cue should do [12].

**G9 — There is no trend.** Stability is an instantaneous number. Nothing shows "you were at 72,
you are at 48, you have lost 24 in the last phase". Competence cannot be read from a snapshot
[17].

**G10 — Turbulence has no deadline.** The limit is `min(5.0 s, 8 × T_beat)` (`Config.gd:69-70`),
i.e. 3.4–4.6 s; the path pulses at 1.8 Hz but nothing shows the beats left.

**G11 — The run has no acts.** The first summary of the shift is the end screen
(`scripts/ui/EndScreen.gd:15-16`, `:408-424`). Eight minutes read as one flat stretch with four
unannounced tempo changes, so the player cannot say "phase 3 went badly".

**G12 — The end-of-shift surfaces do not exist.** `docs/LORE.md:313-318` lists "captions de fase,
actas del final, libro de turnos" as pending; both outcomes cut straight to a plaque.

**G13 — The combo is coloured, not explained.** `HUD.md` §1.2 turns it magenta at ≥×4; colour is
the only signal that ×4 matters — the single-channel failure XAG 103 warns about [6].

---

## 4. Reward specification

**Global rules.** Audio is the primary carrier; world VFX confirms *where*; HUD confirms *how
much*; the screen (camera/flash) is reserved for acts. No new assets in P0/P1: all cues below are
built from the nine shipped OGGs in `assets/audio/sfx/sfx.json`. Priority: 0 = act, 1 = danger,
2 = major reward, 3 = minor reward, 4 = ambience. "Cooldown" is per cue id, measured from the
start of the previous instance.

### 4.1 PERFECT throw / strike

| Layer | Cue | Value |
|---|---|---|
| Audio | `ui_click` (0.09 s) | pitch **1.50** (+7 st), −9 dB, priority 2, cooldown 80 ms |
| Audio layer | `washer_done` (0.70 s) | pitch **1.26** (+3 st), −14 dB, only if no `delivery_chime` played in the last 300 ms |
| World | 8 magenta sparks at the item (existing `SPARK_COUNT = 8`) | 240 ms, 1-frame `funk_magenta` rim on Pip |
| HUD | popup `PERFECTO  +2 combo` (existing) | 380 ms, 40 px |
| Screen | `Juice.shake(0.10, 0.25)` + `punch_zoom(0.01, 0.08)` (existing) | no hitstop, no flash |

Rationale: the sample is 90 ms, so the cue ends before the next beat even at 142 BPM (423 ms).
The `washer_done` layer is what makes a perfect feel *finished* rather than *clicked*; gating it
on the delivery chime prevents the two bell tails from beating against each other.

### 4.2 GOOD throw / strike

| Layer | Cue | Value |
|---|---|---|
| Audio | `ui_click` | pitch **1.19** (+3 st), −13 dB, priority 3, cooldown 80 ms |
| World | 6 cyan sparks (existing) | 200 ms |
| HUD | popup `BIEN  +1 combo` (existing) | 380 ms, 32 px |
| Screen | none | — |

GOOD must be *cheap*. If GOOD is as loud as PERFECT, PERFECT stops being information.

### 4.3 Clean delivery at the chute

| Layer | Cue | Value |
|---|---|---|
| Audio | `delivery_chime` | −7 dB, priority 2, cooldown 120 ms |
| World | chute ring expands; `+3` chip in `clean_green` (existing, `DeliveryChute.gd:170-172`) | 420 ms |
| HUD | `flash_reward(points)` (existing) + stability diamond ticks up | 600 ms |
| Screen | `punch_zoom(0.012, 0.10)` (existing) | 1 frame iris |

Delivery is the *only* event that keeps the long gong. This is the separation that fixes G2.

### 4.4 Combo milestones (×4 and ×8)

| Milestone | Cue | Value |
|---|---|---|
| ×4 | Add a second voice an octave below the grade tick for 300 ms; HUD combo label flashes `funk_magenta` for 240 ms | no pitch change |
| ×8 | Same layer plus one `washer_done` at −18 dB under it; HUD combo holds the flash for 400 ms | cap |

Escalation without numbing: pitch cannot encode two dimensions on one voice, so **grade owns the
tick** (GOOD +3 st, PERFECT +7 st) and **combo owns a quieter second blip** — `ui_click` at
−22 dB, 40 ms, `pitch_scale = 2^(min(combo-1, 7)/12)` (§7.3). The cap is a fifth because the
0.09 s transient collapses into a click above ~1.6× and a run can hold ×8 for minutes [11].
Milestones add a *layer*, never more pitch [11].

### 4.5 Supernova (blocked: not implemented)

`Config.ENABLE_SUPERNOVA` is declared and never read (§3.2 G1). The fiction and the rule exist
(`docs/LORE.md` §6, A6 #9: three consecutive throws ≥ GOOD finish every `WASHING` washer, 20 s
cooldown). Proposed cue, once the mechanic exists:

| Layer | Cue | Value |
|---|---|---|
| Audio | four `washer_done` instances, root / major third / fifth / octave at 0.50 / 0.63 / 0.75 / 1.00, staggered 60 ms | 900 ms total, −12 dB each, priority 2 |
| World | all four drums flare once, 1 frame each, in `clean_green` | 120 ms |
| HUD | combo holds at ×8; ribbon swaps to `SUPERNOVA · 20 S` for 2 s | — |
| Screen | `shake(0.18)`, no hitstop | 300 ms |

The chord is built from one sample on purpose: no new asset, and the four machines "sing
together", which is exactly what LORE §6 says the moment is.

### 4.6 Victory (act)

| Layer | Cue | Value |
|---|---|---|
| Audio | `delivery_chime` at pitch 1.0, −6 dB, then 1.2 s of music-only | priority 0 |
| World | chute beacon at full, four drums idle in phase | — |
| HUD | clock freezes at `06:00`; ribbon `TURNO CERRADO` | 1.6 s |
| Screen | cut to cinematic (§9.6), no shake | — |

---

## 5. Punishment specification

Punishment exists to answer three questions in one beat: **what did I do**, **what did it cost**,
**what do I do now**. If a cue cannot answer all three, it is noise.

### 5.1 MISS (no item lost)

| Layer | Cue | Value |
|---|---|---|
| Audio | `ui_click` at pitch **0.70**, −16 dB | 90 ms, priority 1, cooldown 120 ms |
| World | Pip rim 1 frame `metal_1`; the pulse ring drops to `RING_IDLE_ALPHA` for 120 ms | no particles |
| HUD | popup `FUERA DE RITMO` (existing) | 380 ms, 28 px |
| Screen | **none** — remove `Juice.shake(0.06)` (`MainLevel.gd:496`) | — |
| Consequence | the receiving washer gains `MISS_TURBULENCE_GAIN` +15 %; within 250 ms its ring pulses `hazard_orange` once | that pulse is the *cause* link |

A MISS is not the punishment; the turbulence it feeds is. The cue's job is to point at the
machine, not to scold [13]. Falling pitch, quiet level, no camera: the "combo broke" sound the
pitch-ladder guidance recommends is a quiet falling tone, not an error buzzer [11].

### 5.2 Item lost to the shredder (−10)

| Layer | Cue | Value |
|---|---|---|
| Audio | `throw_whoosh` at pitch 0.60, −15 dB | 450 ms, priority 1, 250 ms dedupe |
| World | 3 `metal_*` puffs at the shredder mouth; `PIEZA PERDIDA` chip −10 in `hazard_orange` | 400 ms |
| HUD | stability bar loses one segment with a 120 ms white tick on the lost segment; delta `−10` floats from the plaque | 600 ms |
| Screen | none | — |

This is G5: the cost is applied by a node that draws nothing (`Shredder.gd:79-83`), so the only
witness is the corner plaque. Put the number at the mouth.

### 5.3 Wrong washer (−12, jam)

| Layer | Cue | Value |
|---|---|---|
| Audio | one `turbulent_alarm` beep at −16 dB (not `washer_explode`) | 260 ms, priority 1 |
| World | `¡ATASCADA!` text (existing), hazard porthole flash (existing), ejected load | 520 ms |
| HUD | `−12` chip (existing) + `LAVADORA ATASCADA: NO ERA SU COLOR` toast (existing) | — |
| Screen | `shake(0.25)`, **no hitstop** — the world must keep running so the player can re-grab | 260 ms |
| Recovery | `LAVADORA AVERIADA: SE REPARA SOLA` (existing, `CosmicWasher.gd:551`) + remaining seconds | — |

Reserving `washer_explode` for the explosion (G6) is the cheapest legibility win here: the jam is
recoverable and must not sound terminal.

### 5.4 Explosion (−25, washer BROKEN)

| Layer | Cue | Value |
|---|---|---|
| Audio | `washer_explode`, −6 dB, priority 0 (steals) | 1.1 s, no cooldown |
| World | 12 orange/yellow sparks (existing `WasherFX.make_explosion`), porthole hazard flash | 520 ms |
| HUD | `−25` chip + `LAVADORA AVERIADA` (existing) | — |
| Screen | `shake(0.50)` + **`hitstop(0.08)`** + 1-frame `hazard_orange` flash | 520 ms total |
| After | 1 beat of silence: no other cue may start until the next beat | — |

Move the 0.5/0.08 pair here from state 3 (G3). One act per run should own the freeze; if two
machines explode on the same beat, `Juice.hitstop` already refuses the second (`Juice.gd:74-83`).

### 5.5 Turbulence

| Layer | Cue | Value |
|---|---|---|
| Audio | `turbulent_alarm` on the beat, 2 repeats (existing `ALARM_BEEPS = 2`) | −9 dB |
| Audio | countdown ticks: `ui_click` at pitch 1.6, −22 dB, on beats 4 and 2 before the limit | 90 ms |
| World | dashed path to Pip (existing), porthole `hazard_orange` | 1.8 Hz pulse |
| HUD | 8-beat ring around the washer's progress ring, draining per beat | — |
| Screen | none (no strobe, `docs/HUD.md` §3.6) | — |

### 5.6 Stability damage from hazards (existing, keep)

`HazardDirector._hit` (`:355-378`) already delivers flash + hitstop + shake + number + SFX, and
`_reward_dodge` (`:379-388`) pays +25 for a graded dodge. Two changes: cap haptics at the
300 ms/second ceiling (`docs/GAME_FEEL_RESEARCH.md` §4), and keep the damage number from
overlapping a washer's `−12`/`−25` chip in the same 300 ms window.

### 5.7 Low stability (< 35)

| Layer | Cue | Value |
|---|---|---|
| HUD | pulsing border (existing `set_danger`) + a `−N` delta arrow beside the bar | continuous |
| Audio | heartbeat: `ui_click` at pitch 0.50, −20 dB, every 2 beats | 90 ms, priority 2 |
| Screen | none; the border is enough | — |

Gate the heartbeat off while an act cue is running, and off above 35. Unify the band edges
(G7): 60 = yellow, 35 = orange, 20 = heartbeat.

### 5.8 Defeat (act)

| Layer | Cue | Value |
|---|---|---|
| Audio | music stops on the beat; `washer_explode` tail only | — |
| World | all drums stop; the chute closes; the clock freezes at the failure time | — |
| HUD | stability reads `0`; the plaque desaturates | 400 ms |
| Screen | 180 ms fade to the cinematic (no shake) | — |
| Copy | the acta (§9.5) — a document, not a verdict | — |

No mockery, no second person, no exclamation mark. The player lost to entropy and a clock; the
CHC files it.

---

## 6. Balance and pacing

### 6.1 Ratio and cadence

| Band | Target | Why |
|---|---|---|
| Reward : punishment cues per 30 s | **3 : 1** in phases 1–2, **2 : 1** in phases 3–4 | Spawn intervals drop 3.5 → 1.7 s (`Config.SPAWN_INTERVAL_S`), so misses get cheaper to *make* but not cheaper to *hear*; the ratio must fall or phase 4 becomes a scolding. |
| Act-level cues (priority 0) | ≤ 1 per 10 s, ≤ 2 per 30 s | An explosion is the loudest thing the game can say [4]. |
| Clear cues (priority ≤ 2) | ≤ 6 per 10 s | Above this, events start masking each other in the `SFX` bus. |
| Subtle cues (priority 3–4) | unlimited, but ≤ 1 per 120 ms | The 40 ms guard plus the 120 ms floor keeps `ui_click` ticks from turning into a buzz. |
| Punishment clusters | ≤ 2 in any 2-beat window; a third aggregates as `−12 ×2` | Stacking is what makes punishment exhausting rather than informative. |

### 6.2 Intensity budget per event

| Event | Motion | Audio | Text | Total |
|---|---|---|---|---|
| PERFECT | 1 (shake 0.10) | 2 (tick + bell) | 1 (popup) | 4 |
| Delivery | 1 (zoom) | 2 (chime) | 1 (+points) | 4 |
| Wrong washer | 1 (shake) | 1 (alarm) | 2 (chip + toast) | 4 |
| Explosion | 3 (shake + hitstop + flash) | 1 | 1 | 5 |

Nothing exceeds 5 of 8 channels; only the explosion reaches 5, and nothing else may fire in its beat.

### 6.3 Suppression rules (what must never co-fire)

| Pair | Rule | Why |
|---|---|---|
| Grade tick + delivery chime | Delivery wins; grade tick suppressed for 300 ms | Both are bell tails; stacked they read as one longer event and blur which one paid |
| Explosion + anything | Explosion suppresses everything for 1 beat | A hitstop plus another cue reads as one event [25] |
| Belt-reversal warning + turbulence alarm | Warning muted while any alarm is active | Same asset (`turbulent_alarm.ogg`, `MainLevel.gd:730-742`); today they can overlap |
| Phase banner + feedback toast | Banner wins; toast deferred 1.6 s | A rule announced while another message speaks is not read [20] |
| Grade popup + contextual prompt | Prompt suppressed (already, `docs/HUD.md` §3.3) | One thing at a time — keep it, and extend the rule to the toast |
| Heartbeat + act cue | Heartbeat paused during any priority-0 cue | The mix must not have two pulses |
| Two damage numbers (hazard + washer) | Second is offset 18 px and delayed 120 ms, or aggregated | They currently overlap in the same window |

---

## 7. Implementation guidance

### 7.1 Signal flow and ownership

```
GameState (state + signals; no audio policy)
  ├─ combo_changed / score_changed / stability_changed ──► HUD (numbers + trend)
  ├─ feedback(text, kind) ────────────────────────────────► HUD toast (suppressed by §6.3)
  └─ grade_reported(grade, cause, at)  [new, thin] ───────► FeedbackBus
                                                              ├─► SFX voices (pooled)
                                                              ├─► Juice (motion, gated)
                                                              └─► DiegeticLayer (sparks/rim)
CosmicWasher / Shredder / DeliveryChute / HazardDirector
  └─ emit domain events (loaded, exploded, consumed, delivered, hit)
        └─ FeedbackBus.resolve(event, context) -> CuePlan -> play
```

**Ownership.** `Juice` keeps motion only (unchanged). `HUD` keeps numbers and the trend; it must
not decide *whether* something is good. `DiegeticLayer` keeps world-space text and particles.
`CosmicWasher` keeps its loop and its three one-shots, but routes *grade/alarm* one-shots
through `FeedbackBus` so priority is global. `MainLevel` keeps phase/act cues only.

**Why a bus.** Today each system owns its own `AudioStreamPlayer` (`CosmicWasher.gd:1017-1046`,
`DeliveryChute.gd:414`, `MainLevel.gd:730-742`, `DiegeticLayer.gd:462-472`). Four independent
pools cannot enforce the suppression table in §6.3, and none of them knows that the explosion
should steal.

### 7.2 New file (small, testable): `scripts/autoload/FeedbackBus.gd`

- `const VOICES := 6`, `const SAME_SOUND_GUARD_MS := 40`, `const DEFAULT_COOLDOWN_MS := 80`.
- `resolve(event: StringName, ctx: Dictionary) -> Dictionary` — **pure**, returns
  `{sound, pitch, volume_db, priority, cooldown_ms, motion}`; no node access, so it is unit-testable.
- `play(plan)` — picks a voice: free → same-priority oldest → higher-priority oldest **if**
  `plan.priority < occupant.priority` → drop. This is the Wwise virtual-voice rule in miniature
  [10].
- `_last_played[id]` for the guards; `_active_act_until_ms` for the act-window suppression.
- Ducking: `Settings.duck_music(-4.0, 0.25)` only from `resolve()` when `priority == 0`.
  Remove the call in `GameState.gd:103` (G8).
- `reduce_motion` and a new `cue_level` (`full | reduced | text_only`) gate channels, never the
  text.

### 7.3 Pitch ladder

```gdscript
# one semitone per combo step, capped at a perfect fifth
static func combo_pitch(combo: int) -> float:
    return pow(2.0, float(mini(maxi(combo, 1), 8) - 1) / 12.0)
```

At ×1 → 1.000, ×4 → 1.189, ×8 → 1.498. The cap exists because the `ui_click` source is a
switch transient whose body collapses into a click above ~1.6× **[derived from the 0.09 s
sample: at 1.6× the whole sound is 56 ms, and only the attack survives]**.

### 7.4 Cooldowns and guards

| Cue | Cooldown | Guard |
|---|---|---|
| Grade tick | 80 ms | one per grade event; never twice for one press |
| Combo layer | 240 ms | once per milestone, latched until the combo drops below it |
| Shredder loss | 250 ms | per mouth, not global (three belts can lose at once) |
| Heartbeat | 2 beats | global, paused by priority 0 |
| Damage chip | 120 ms | per source; aggregated if a second arrives inside the window |

### 7.5 Accessibility

| Setting | Effect | Status |
|---|---|---|
| `Settings.reduce_motion` (exists) | shake 0, hitstop 0, flash 0, sparks ×0.35, no zoom; pitch/volume/text unchanged | already honoured by `Juice`; extend to `FeedbackBus` |
| `cue_level` (proposed) | `text_only` keeps popups + chips + HUD delta and mutes SFX one-shots | new, 3 values |
| Shake scale (proposed, P2) | 0–100 % continuous, multiplies trauma | matches platform "camera comfort" guidance [9] |

Colour is never the only channel: every new chip carries a number and a word; every new rim is
paired with a sound [6][8].

### 7.6 Headless testability

- `tests/unit/test_feedback_bus.gd`: `resolve()` is pure, so assert
  (a) `MISS` returns `motion == 0`;
  (b) `EXPLOSION` returns `priority == 0` and a plan that steals;
  (c) `combo_pitch(8) <= 1.5` and monotonic;
  (d) two `GRADE` events 20 ms apart produce one play;
  (e) `reduce_motion` zeroes `motion` but not `volume_db`;
  (f) an act cue blocks the heartbeat.
- `tests/unit/test_washer_state_feedback.gd`: assert `BROKEN` (4) maps to the act cue and `DONE`
  (3) does not — this is the regression test for G3.
- `tests/integration/test_feedback_census.gd`: run the 480 s autobot, count cues per event class,
  assert the §6.1 ratios and that no act cue fires twice inside 10 s.

### 7.7 Mapping each recommendation to a file

| Recommendation | File | Type |
|---|---|---|
| Voice pool, priority, suppression, ducking policy | `scripts/autoload/FeedbackBus.gd` | new, ~180 lines |
| Register the bus | `project.godot` (autoload) | config |
| Grade tick / delivery split, MISS no-shake | `scripts/ui/DiegeticLayer.gd:446-472` | edit |
| Remove per-perfect duck | `scripts/autoload/GameState.gd:103` | edit |
| Fix state 3/4 camera mapping | `scripts/main/MainLevel.gd:449-459` | edit |
| Shredder chip + puff + thud | `scripts/environment/Shredder.gd:79-83` | edit |
| Jam stops using `washer_explode` | `scripts/entities/CosmicWasher.gd:357` | edit |
| Danger band unification (60/35/20) | `scripts/main/MainLevel.gd:633-646`, `docs/HUD.md` §1.2 | edit + doc |
| Trend arrow + delta in plaque B | `scripts/ui/HUD.gd` (`_build_plaque_b`) | edit |
| Act cinematic | `scripts/ui/OutroCinematic.gd` + `scripts/logic/OutroTimeline.gd` | new, mirrors the intro |
| Cinematic copy | `scripts/logic/OutroTimeline.gd` (`ACTA_WIN` / `ACTA_LOSS`) | new |
| Cue rehearsal scene | `scenes/dev/FeedbackSandbox.tscn` | new, dev-only |

The cinematic pair should follow `IntroCinematic`'s composition approach: a pure `Timeline` data
file, a scene that is a **function of one clock** (`_t`), a `seek(t)` for the screenshot harness,
and no random values (see `scripts/ui/IntroCinematic.gd:1-20` and
`scripts/logic/CinematicTimeline.gd:1-12`).

---

## 8. Open-source / production references

| Project | License | Pattern worth borrowing | What not to copy |
|---|---|---|---|
| Godot demo projects [22] | MIT | One mechanic per project, each with a README and a browser export — use the same shape for `FeedbackSandbox` (one room, one event per key). | The demos are not a feedback-density reference; they demonstrate a mechanic, not a mix. Do not import their placeholder art or their default resolutions into a 1280×720 / 4× project. |
| Phantom Camera [23] | MIT | Noise emitted as a transform layer *on top of* follow/damping — the same separation this project already has between `CameraRig` (follow) and `Juice` (shake). | Its rotation and 3D framing features; the camera here must never rotate (§3.1, [5][24]). |
| Godot `AudioStreamPlayer` / bus system | MIT (engine) | `pitch_scale`, `max_polyphony`, per-bus volume — enough to build the pool without a middleware dependency. | Do not add Wwise/FMOD: the budget and the min-spec (dual-core, 4 GB) do not justify it. |
| *Crypt of the NecroDancer* (design reference, not code) [13] | commercial | Remove accuracy punishment where accuracy is not the challenge; give the player the benefit of the doubt. | Its full 100 % leeway: this game's windows are ±90/±170 ms by design (`Config.gd:52-53`), and the beat *is* the challenge. |
| *Papers, Please* (design reference) [20] | commercial | Bureaucratic diegesis: the interface *is* the fiction; text is a form, not a caption. | Its moral-choice density; this game has no branching and should not fake one. |

No third-party code is proposed. If the implementer wants a ready-made camera-noise addon, the
only candidate that matches the constraints is Phantom Camera (MIT), and it would still need the
no-rotation rule enforced.

---

## 9. Cinematic voice guide

### 9.1 What the two cinematics are

Two 10–14 s closers, one per outcome, built only from what already exists: the room plate, the
four washers, the chute, the clock, the stability plaque, Pip, and the CHC document language of
the intro — paper, letterhead, stamp, perforation, tabs (`docs/SCREENS.md`).

They are **the second half of the same document**: the intro is Vesta's regulation; the closer is
the acta the branch files when the shift ends. Same paper, same stamp, same voice, opposite
outcome. Nothing new is introduced, including characters: Vesta has left, Pip does not speak, and
no inspector appears.

### 9.2 Sourced rules for text that does not read as AI

| # | Rule | Source |
|---|---|---|
| V1 | No clause about significance, legacy or "broader trends"; no "marks a", "represents a", "underscores". | [18] §"Undue emphasis on significance" |
| V2 | No present-participle analysis tail ("…, consolidating the shift", "…, ensuring stability"). | [18] §"Superficial analyses" |
| V3 | No rule of three (three adjectives, three parallel clauses, three-item lists for rhythm). | [18] §"Rule of three" |
| V4 | No negative parallelism: "no solo… sino", "not just… but also", "más que", "rather than". | [18] §"Negative parallelisms" |
| V5 | Avoid the listed AI vocabulary in Spanish: *crucial, fundamental, vibrante, panorama, testimonio, meticuloso, robusto, clave, vital, inquebrantable*. | [18] §"AI vocabulary" |
| V6 | Prefer the concrete noun and the number to the adjective; a date, a count, a clause number beats a mood. | [19] ("staleness of imagery… lack of precision") |
| V7 | Cut every word that can be cut; active voice; short word over long word. | [19] rules ii, iii, iv |
| V8 | Say less than the reader expects; leave one thing unresolved. | [20] ("reduce the amount of dialog… rely on the player's imagination") |
| V9 | Do not explain the joke, and do not explain the mechanic twice. | [18] §"Superficial analyses", [20] |
| V10 | Never sound insincere: the institution means what it says, even when what it says is absurd. | [21] ("the most important thing is not to be disingenuous") |

LORE §10 adds the house constraints, which are not negotiable: uppercase, short sentences, no
double exclamation, cosmic scale treated as logistics, no sarcasm from Pip, no fourth wall, no
prophecy, no violence, and **losing is an acta, not a humiliation** (`docs/LORE.md:204-221`).
LORE §13 forbids filling the deliberate gaps: not the Void, not Vesta, not why Pip stays.

### 9.3 Do / don't

| Do | Don't |
|---|---|
| Name the number: `41 MUNDOS`, `72%`, `03:22`, `CLÁUSULA 4.2`. | `UN TURNO EXCEPCIONAL`. |
| Use the form's own verbs: `SE REGISTRA`, `SE DECLARA`, `NO PROCEDE`, `SE ADJUNTA`. | `¡INCREÍBLE!`, `HAS DEMOSTRADO…`, `TU ESFUERZO…`. |
| Let the consequence stand without comment: `NO HUBO DESGARRO.` | `¡LO LOGRASTE! EL UNIVERSO ESTÁ A SALVO.` |
| Keep one line that is shorter than the rest. | Three lines of equal length ending in three parallel clauses. |
| Address the operator in third person (`EL OPERARIO 07`). | Address the player in second person (`HAS PERDIDO`). |
| End on logistics: the next shift, the next order number. | End on a moral or a lesson. |

### 9.4 Banned-tic checklist (greppable)

Any hit fails review. Each item is a `grep` the implementer can run on `OutroTimeline.gd`:

- [ ] `¡` and `!` — none. Allowed punctuation: `·`, `.`, `:`, `%` only; no em dash in copy.
- [ ] `no solo`, `sino también`, `más que`, `en lugar de` — none.
- [ ] `crucial|fundamental|vibrante|panorama|testimonio|meticulos|robusto|clave|vital` — none.
- [ ] Three consecutive lines within ±2 characters of the same length — none.
- [ ] A line ending in a gerund (`-ando`, `-iendo`) — none.
- [ ] `\bTÚ\b`, `\bTU\b`, `\bHAS\b`, `\bPUEDES\b` — none (the acta is third person).
- [ ] Any named entity not in `docs/LORE.md` §3–§8 — none.
- [ ] Any explanation of what the Void is, who Vesta is, or why Pip stays — none (LORE §13).
- [ ] Any line that would still make sense with the shift's numbers removed — rewrite it.

### 9.5 Example lines (proposals — the implementer chooses)

Numbers in braces are runtime substitutions from the `result` dictionary (`GameState.gd:163-179`);
the sample value is what the demo `preview_result` produces.

**Victory — `ACTA DE CIERRE` (10 lines, pick 6–8):**

1. `TURNO 07. CIERRE A LAS 06:00.`
2. `SE ENTREGARON {41} MUNDOS LIMPIOS AL DUCTO.`
3. `ESTABILIDAD REGISTRADA: {72}%.`
4. `PRECISIÓN {93}%. FALLOS {5}.`
5. `NO SE DECLARA DESGARRO.`
6. `LAS PUERTAS ABREN. EL PÚBLICO RECOGE.`
7. `{41} ESTRELLAS NUEVAS EN EL LIBRO.`
8. `EL LIBRO DE TURNOS QUEDA FIRMADO.`
9. `NÚMERO DE PEDIDO: {7001}.`
10. `EL PRÓXIMO TURNO ES A LAS 00:00.`

**Defeat — `ACTA DE SINIESTRO` (10 lines, pick 6–8):**

1. `TURNO 07. CIERRE A LAS {03:22}.`
2. `ESTABILIDAD REGISTRADA: 0%.`
3. `SE DECLARA DESGARRO UNIVERSAL.`
4. `NO PROCEDE PRÓRROGA.`
5. `LA CARGA NO ENTREGADA SE DESGARRA.`
6. `NO ES ACCIDENTE.` *(Art. 8 of the regulation, D073; the same fact is in LORE §8)*
7. `TRES CINTAS DETENIDAS. CUATRO TAMBORES PARADOS.`
8. `EL OPERARIO 07 QUEDA A DISPOSICIÓN DE LA CHC.`
9. `NÚMERO DE PEDIDO: {7001}.`
10. `VESTA YA SE HABÍA IDO.`

Check against §9.4: no exclamations, no second person, no gerunds, no AI vocabulary. Line lengths
vary — victory 29 / 43 / 30 / 28 / 23 / 37 / 34 / 33 / 25 / 32 characters; defeat 31 / 27 / 30 /
20 / 34 / 16 / 47 / 45 / 25 / 22 — so no two consecutive lines share a shape. Line 6 of the
defeat set is the one canon sentence, quoted exactly and attributed to the regulation; it is the
driest line in the set and the only one that needs no number.

### 9.6 Shot list (existing elements only)

**Victory — 12 s, 3 shots.**

| Shot | Duration | Content | Text |
|---|---|---|---|
| 1 | 0–3.5 s | Room plate, clock at `06:00`, four drums idle, chute beacon at full. | `TURNO 07. CIERRE A LAS 06:00.` |
| 2 | 3.5–8 s | Chute opens; a delivered item sprite rises and dissolves into the chute glow, drawn with palette primitives the way the intro's photographs are (`docs/SCREENS.md`, "Intro: Vesta's letter"); stability plaque ticks to its final value. | `SE ENTREGARON {41} MUNDOS LIMPIOS.` / `NO SE DECLARA DESGARRO.` |
| 3 | 8–12 s | The acta itself: paper, letterhead, `TURNO 07` stamp, 4 lines, signature block empty because Vesta left. | 3 lines + `EL PRÓXIMO TURNO ES A LAS 00:00.` |

**Defeat — 12 s, 3 shots.**

| Shot | Duration | Content | Text |
|---|---|---|---|
| 1 | 0–3 s | Room plate, clock frozen at the failure time, stability at `0`, plaque desaturated. | `TURNO 07. CIERRE A LAS {03:22}.` |
| 2 | 3–7 s | Drums stop one by one (1 beat apart); the chute closes; the west wall lamp goes out. | `LA CARGA NO ENTREGADA SE DESGARRA.` |
| 3 | 7–12 s | The same acta sheet, stamped once, hard, on the beat; the stamp is the only loud thing in the shot. | `SE DECLARA DESGARRO UNIVERSAL.` / `NO PROCEDE PRÓRROGA.` |

Both are skippable from frame 0 (the intro's rule, `docs/SCREENS.md`), both end on the end screen
that already exists, and both must be a pure function of a clock so the screenshot harness can
capture any frame.

---

## 10. Prioritized plan

### P0 — one implementation session (≈ 1 day)

Scope: make the loudest misreadings impossible. No new assets, no new scenes except the bus.

| # | Task | Acceptance criteria | Headless test |
|---|---|---|---|
| P0.1 | Add `FeedbackBus` with `resolve()` pure and a 6-voice pool. | `resolve()` callable with no tree; 6 voices; priority steal; 40 ms same-sound guard. | `test_feedback_bus.gd` (a)–(f) §7.6 |
| P0.2 | Split grade tick from delivery chime (tick = `ui_click`; delivery keeps `delivery_chime`). | A delivery and a grade in the same 300 ms produce exactly one chime. | `test_feedback_bus.gd` guard case |
| P0.3 | MISS: no shake, no zoom; pitch 0.70 tick; washer turbulence pulse within 250 ms. | `Juice.trauma == 0` after a MISS; washer ring pulses once. | `test_washer_state_feedback.gd` |
| P0.4 | Fix the DONE/BROKEN camera mapping. | `BROKEN` → shake ≥ 0.5 + hitstop > 0; `DONE` → no hitstop. | same file, regression case |
| P0.5 | Shredder: `−10` chip + 3 puffs + thud at the mouth, 250 ms dedupe. | One chip per consumed item, never two chips 50 ms apart. | `test_feedback_census.gd` (count) |
| P0.6 | Remove `duck_music` from `register_grade`; duck only on priority 0. | No duck on a PERFECT; duck on an explosion. | `test_feedback_bus.gd` duck case |

P0 is deliberately audio + one camera fix + one node's feedback. It changes no balance number.

### P1 — the legibility pass (2–3 sessions)

- P1.1 Combo pitch ladder + ×4/×8 layers (audio only).
- P1.2 Stability trend: delta arrow, per-phase loss count, unified bands 60/35/20.
- P1.3 Turbulence countdown ring (8 beats) and the two remaining-beat ticks.
- P1.4 Wrong-washer jam stops using `washer_explode`; recovery timer shown.
- P1.5 Implement Supernova behind `ENABLE_SUPERNOVA` (A6 #9), then its cue.
- P1.6 Suppression matrix as data in `FeedbackBus` + `test_feedback_census.gd` ratios.
- Acceptance: the autobot run produces no more than 2 punishment cues per 2 beats and no act cue
  inside 10 s of another; a newcomer can answer "am I winning" from the HUD alone.

### P2 — the cinematics and the polish

- P2.1 `OutroTimeline` + `OutroCinematic` (victory and defeat), pure clock, skippable, `seek()`.
- P2.2 Copy review against §9.4, one chosen line set per outcome, `en` stub keys.
- P2.3 Shake scale + `cue_level` in Options; captures in `docs/media/` for both closers,
  matching the intro's convention. Optional: one new 90 ms grade-tick sample if the pitched
  `ui_click` does not survive playtest — the only asset request here, and not needed for P0/P1.

---

## 11. Sources

Accessed **2026-12-09**. Full text: 1–3, 6, 8, 10–23, 25. Abstract or landing page only (paywall,
PDF-only or JS body): 4, 5, 7, 9, 24 — claims from those are limited to what the page states.

1. Swink, *Game Feel: A Game Designer's Guide to Virtual Sensation*, Morgan Kaufmann 2008 — <https://books.google.com/books/about/Game_Feel.html?id=3oFjDwAAQBAJ> (definition also at <https://en.wikipedia.org/wiki/Game_feel>).
2. Nijman (Vlambeer), *The Art of Screenshake*, INDIGO 2013 — <https://www.youtube.com/watch?v=AJdEqssNZ-U> (commentary: <https://www.thememorycard.org/p/vlambeer-art-of-screenshake>).
3. Jonasson & Purho, *Juice It or Lose It*, GDC 2012 — <https://gdcvault.com/play/1016487/Juice-It-or-Lose> (video: <https://www.youtube.com/watch?v=Fy0aCDmgnxg>).
4. Kao, "The effects of juiciness in an action RPG", *Entertainment Computing* 34 (2020) 100359, CC BY 4.0 — <https://doi.org/10.1016/j.entcom.2020.100359> (abstract via <https://api.semanticscholar.org/graph/v1/paper/DOI:10.1016/j.entcom.2020.100359>).
5. Eiserloh, *Math for Game Programmers: Juicing Your Cameras With Math*, GDC 2016 — <https://gdcvault.com/play/1023557/Math-for-Game-Programmers-Juicing> (slides: <http://www.mathforgameprogrammers.com/gdc2016/GDC2016_Eiserloh_Squirrel_JuicingYourCameras.pdf>).
6. Microsoft, *XAG 103: Additional channels for visual and audio cues* — <https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/103>.
7. Microsoft, *XAG 117* (blinking/moving elements, motion sickness) — <https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/117>.
8. *Game Accessibility Guidelines* — <https://gameaccessibilityguidelines.com/>.
9. Valve, *Accessibility Features*, Steamworks — <https://partner.steamgames.com/doc/accessibility_features>.
10. Audiokinetic, *Understanding virtual voices*, Wwise docs — <https://www.audiokinetic.com/library/edge/?source=SDK&id=concept_virtualvoices.html>.
11. Cotorano Audio, *Combo Feedback Sound: Rise in Pitch per Hit, Then Cap at an Octave* (2026-05-31) — <https://bgm.cotorano.com/blog/combo-feedback-rising-pitch-cap/>.
12. sfxmaker, *How to Design Audio Ducking and Sidechain Compression for Games* — <https://sfxmaker.org/blog/how-to-design-audio-ducking-and-sidechain-compression-for-games.html>.
13. Clark, *Game Design Deep Dive: Finding the beat in Crypt of the NecroDancer*, Game Developer 2014-09-17 — <https://www.gamedeveloper.com/audio/game-design-deep-dive-finding-the-beat-in-i-crypt-of-the-necrodancer-i->.
14. SkyWalker, *Building Fair Rhythm-Game Judgement Windows in JavaScript*, DEV 2026-08-01 — <https://dev.to/skywalker_2de7de5f97df567/building-fair-rhythm-game-judgement-windows-in-javascript-1og9>.
15. Juul, *The Art of Failure*, MIT Press 2013 — <https://www.jesperjuul.net/artoffailure/>.
16. Tomé et al., "Risking Treasure: Testing Loss Aversion in an Adventure Game", CHI PLAY '20 — <https://dl.acm.org/doi/abs/10.1145/3410404.3414250> (record: <https://eprints.qut.edu.au/265144/>).
17. *Basic Psychological Needs*, selfdeterminationtheory.org — <https://selfdeterminationtheory.org/topics/application-basic-psychological-needs/>.
18. Wikipedia, *Signs of AI writing* — <https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing>.
19. Orwell, "Politics and the English Language", *Horizon* 1946 — <https://www.orwellfoundation.com/the-orwell-foundation/orwell/essays-and-other-works/politics-and-the-english-language/>.
20. Alexander, *Designing the bleak genius of Papers, Please*, Game Developer 2013-09-03 — <https://www.gamedeveloper.com/design/designing-the-bleak-genius-of-i-papers-please-i->.
21. Chicoine, *Interview: Disco Elysium Creator Talks Voice Actor Casting* (Kurvitz), Voquent 2019-10-14 — <https://www.voquent.com/blog/interview-disco-elysium-creator-talks-voice-actor-casting/>.
22. Godot Engine, *godot-demo-projects* (MIT) — <https://github.com/godotengine/godot-demo-projects>; 2D catalogue <https://github.com/godotengine/godot-demo-projects/tree/master/2d>.
23. Ramokz, *Phantom Camera* (MIT) — <https://godotengine.org/asset-library/asset/1822>; noise docs <https://phantom-camera.dev/phantom-camera-noise>.
24. Godot docs, *Multiple resolutions* — <https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html>.
25. Infil, *The Fighting Game Glossary* — "Hitstop" — <https://glossary.infil.net/?t=Hitstop>.
