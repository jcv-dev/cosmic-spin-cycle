extends Node
## Global cue policy for reward and punishment feedback (docs/FEEDBACK_RESEARCH.md §4–§7).
##
## The bus is deliberately split in two halves:
##   * `resolve(event, ctx)` is **pure** — no tree, no RNG, no Settings read — so the plan for
##     a cue can be asserted in a headless test;
##   * `play(event, ctx)` owns the stateful policy: a six-voice pool, priority stealing, the
##     40 ms same-sound guard, per-cue cooldowns, the act window and music ducking.
##
## No new audio asset is introduced. Every sound below is one of the nine shipped OGGs in
## `assets/audio/sfx/`, loaded behind `ResourceLoader.exists()` so a missing import or a
## headless test checkout never crashes.
##
## Ownership (research §7.1): `Juice` keeps motion, `HUD` keeps numbers and the trend,
## `DiegeticLayer` keeps world text and particles. This bus only decides *what* is heard and
## *how much* motion one event is allowed to spend.

signal cue_played(plan: Dictionary)
signal cue_suppressed(event: StringName, reason: StringName)

## Priorities (research §4): 0 act, 1 danger/punishment, 2 major reward, 3 minor reward.
enum Priority { ACT = 0, DANGER = 1, MAJOR = 2, MINOR = 3, AMBIENCE = 4 }

## Motion channels a plan may spend. `motion == 0` is the testable "no shake" case.
enum Motion { NONE = 0, SHAKE = 1, HITSTOP = 2, ZOOM = 4, FLASH = 8 }

const VOICES := 6
## Mirrors `Config.COMBO_MAX` so `resolve()` stays tree-free; a test pins the equality.
const COMBO_MAX := 8
## Same sound id inside this window is the same physical event (research §7.2).
const SAME_SOUND_GUARD_MS := 40
const DEFAULT_COOLDOWN_MS := 80
## Two acts cannot land inside this window, whatever else happens (research §6.1).
const ACT_MIN_INTERVAL_MS := 10000
## After an act, give the freeze/boom one beat of room before any other cue starts.
const ACT_HOLD_MS := 500
## At most one "big" (act or danger) cue per this window (research §6.1).
const BIG_CUE_GUARD_MS := 120
## Delivery wins the bell tail; a grade tick waits this long after the chime (research §6.3).
const DELIVERY_HOLD_MS := 300
## The act level is the loudest thing the mix may say. Punishment is clamped under it.
const ACT_VOLUME_DB := -6.0
const ACT_DUCK_DB := -4.0
const ACT_DUCK_S := 0.25

## Suppression matrix as data, so the policy is inspectable rather than buried in `if`s.
const POLICY := {
	&"act_min_interval_ms": ACT_MIN_INTERVAL_MS,
	&"act_hold_ms": ACT_HOLD_MS,
	&"big_cue_guard_ms": BIG_CUE_GUARD_MS,
	&"same_sound_guard_ms": SAME_SOUND_GUARD_MS,
	&"delivery_hold_ms": DELIVERY_HOLD_MS,
	&"grade_cooldown_ms": 80,
	&"voices": VOICES,
}

## Only these files may be used (research §4: no new assets).
const SOUND_FILES := {
	&"delivery_chime": "delivery_chime.ogg",
	&"squelch_grab": "squelch_grab.ogg",
	&"throw_whoosh": "throw_whoosh.ogg",
	&"turbulent_alarm": "turbulent_alarm.ogg",
	&"ui_click": "ui_click.ogg",
	&"washer_done": "washer_done.ogg",
	&"washer_explode": "washer_explode.ogg",
}
const SFX_DIR := "res://assets/audio/sfx/"
const SOUND_NONE := &""

## Punish cues that must never be louder than the act level (research §6.1).
const PUNISH_EVENTS: Array[StringName] = [
	&"jam",
	&"shredder",
	&"heartbeat",
	&"danger_enter",
	&"stability_damage",
]

var played_count := 0
var suppressed_count := 0
var last_played_event := &""
var last_suppressed_reason := &""

var _voices: Array[Dictionary] = []
var _streams: Dictionary = {}
## Cue id -> time of its last accepted instance, for per-cue cooldowns.
var _last_cue_ms: Dictionary = {}
## Sound id -> time of its last accepted instance, for the same-sound guard.
var _last_sound_ms: Dictionary = {}
var _last_act_ms := -1
var _act_hold_until_ms := -1
var _last_big_ms := -1
var _last_delivery_ms := -1
var _test_clock_ms := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_voices()
	if GameState != null and GameState.has_signal("shift_ended"):
		GameState.shift_ended.connect(_on_shift_ended)


## Builds the plan for one event. Pure: only the arguments decide the result.
static func resolve(event: StringName, ctx: Dictionary = {}) -> Dictionary:
	var reduce_motion := bool(ctx.get(&"reduce_motion", false))
	var plan := _base_plan()
	match event:
		&"grade":
			_resolve_grade(plan, int(ctx.get(&"grade", RhythmEvaluator.Grade.PERFECT)))
		&"delivery":
			_apply(plan, &"delivery_chime", 1.0, -7.0, Priority.MAJOR, 120, Motion.ZOOM)
			plan[&"zoom"] = 0.012
		&"combo":
			# Combo owns a different sample from the grade tick: reusing `ui_click` made the
			# 40 ms same-sound guard swallow every milestone (D075 review fix).
			var combo := int(ctx.get(&"combo", 1))
			_apply(
				plan, &"washer_done", combo_pitch(combo), -24.0, Priority.MINOR, 240, Motion.NONE
			)
		&"combo_bell":
			# The ×8 layer is a second voice, distinct from both the grade tick and the
			# combo bell, so the 40 ms guard can never collapse the milestone stack.
			_apply(plan, &"squelch_grab", 1.60, -22.0, Priority.MINOR, 300, Motion.NONE)
		&"shredder":
			_apply(plan, &"throw_whoosh", 0.60, -15.0, Priority.DANGER, 250, Motion.NONE)
		&"jam":
			_apply(plan, &"turbulent_alarm", 1.0, -16.0, Priority.DANGER, 260, Motion.SHAKE)
			plan[&"shake"] = 0.25
			plan[&"shake_s"] = 0.26
		&"explosion":
			_apply(
				plan,
				&"washer_explode",
				1.0,
				ACT_VOLUME_DB,
				Priority.ACT,
				0,
				Motion.SHAKE | Motion.HITSTOP | Motion.FLASH
			)
			plan[&"shake"] = 0.50
			plan[&"shake_s"] = 0.30
			plan[&"hitstop"] = 0.08
			plan[&"flash"] = true
		&"heartbeat":
			_apply(plan, &"ui_click", 0.50, -20.0, Priority.MAJOR, 0, Motion.NONE)
		&"danger_enter":
			_apply(plan, &"ui_click", 0.58, -18.0, Priority.DANGER, 1000, Motion.NONE)
		&"turbulence_tick":
			_apply(plan, &"ui_click", 1.60, -22.0, Priority.MINOR, 120, Motion.NONE)
		&"stability_damage":
			_apply(plan, &"ui_click", 0.55, -20.0, Priority.MINOR, 140, Motion.NONE)
		&"stability_gain":
			_apply(plan, &"ui_click", 1.10, -22.0, Priority.MINOR, 140, Motion.NONE)
		_:
			pass
	if plan[&"priority"] == Priority.ACT:
		plan[&"duck_db"] = ACT_DUCK_DB
		plan[&"duck_s"] = ACT_DUCK_S
	if plan[&"priority"] > Priority.ACT:
		# Punishment and reward can never be louder than the act level.
		plan[&"volume_db"] = minf(float(plan[&"volume_db"]), ACT_VOLUME_DB)
	if reduce_motion:
		# Motion is the first thing cut; text and audio are untouchable.
		plan[&"motion"] = Motion.NONE
		plan[&"shake"] = 0.0
		plan[&"hitstop"] = 0.0
		plan[&"zoom"] = 0.0
		plan[&"flash"] = false
	return plan


## One semitone per combo step, capped at a perfect fifth (research §4.4 / §7.3).
static func combo_pitch(combo: int) -> float:
	return pow(2.0, float(mini(maxi(combo, 1), COMBO_MAX) - 1) / 12.0)


## Voice stealing in miniature (research §7.2):
## free -> same-priority oldest -> higher-priority-number (less important) oldest -> drop.
## Returns an index into `priorities`, or -1 when the incoming cue cannot be heard.
static func pick_voice(priorities: Array, ages_ms: Array, incoming_priority: int) -> int:
	if priorities.size() < VOICES:
		return priorities.size()
	var same := -1
	var same_age := -1
	var weaker := -1
	var weaker_priority := -1
	var weaker_age := -1
	for index in range(priorities.size()):
		var occupant := int(priorities[index])
		var age := int(ages_ms[index]) if index < ages_ms.size() else 0
		if occupant == incoming_priority and age > same_age:
			same = index
			same_age = age
		elif occupant > incoming_priority:
			if occupant > weaker_priority or (occupant == weaker_priority and age > weaker_age):
				weaker = index
				weaker_priority = occupant
				weaker_age = age
	if same >= 0:
		return same
	return weaker


## Runs a cue through the policy. Returns false when it was suppressed or dropped.
func play(event: StringName, ctx: Dictionary = {}) -> bool:
	var effective := ctx.duplicate()
	if not effective.has(&"reduce_motion"):
		# `resolve` stays pure; the live setting is injected here, never read inside it.
		var settings := get_node_or_null("/root/Settings")
		var reduce: Variant = settings.get("reduce_motion") if settings != null else false
		effective[&"reduce_motion"] = reduce is bool and reduce
	var plan := resolve(event, effective)
	if StringName(plan[&"sound"]) == SOUND_NONE:
		_suppress(event, &"unknown_event")
		return false
	var now := _now_ms()
	var reason := _suppression_reason(event, plan, now)
	if reason != &"":
		_suppress(event, reason)
		return false
	var slot := _choose_voice(plan, now)
	if slot < 0:
		_suppress(event, &"voice_pool")
		return false
	_commit(event, plan, now, slot)
	return true


## Clears timers, counters and voices. Keeps loaded streams (they never change at runtime).
func reset_state() -> void:
	played_count = 0
	suppressed_count = 0
	last_played_event = &""
	last_suppressed_reason = &""
	_last_cue_ms.clear()
	_last_sound_ms.clear()
	_last_act_ms = -1
	_act_hold_until_ms = -1
	_last_big_ms = -1
	_last_delivery_ms = -1
	for voice in _voices:
		var player: AudioStreamPlayer = voice.get(&"player")
		if player != null and is_instance_valid(player):
			player.stop()
		voice[&"event"] = &""
		voice[&"priority"] = Priority.AMBIENCE
		voice[&"until_ms"] = 0
		voice[&"started_ms"] = 0


## Tests drive the wall clock through this so guards are deterministic.
func set_test_clock(ms: int) -> void:
	_test_clock_ms = ms


func active_voice_count() -> int:
	var now := _now_ms()
	var count := 0
	for voice in _voices:
		if int(voice.get(&"until_ms", 0)) > now:
			count += 1
	return count


## Public, headless-safe probe for the resolved sample. Returns null when the id is not in
## `SOUND_FILES` or the OGG is missing from the import cache.
func stream_for(sound: StringName) -> AudioStream:
	return _stream_for(sound)


# --- plan construction ------------------------------------------------------


static func _base_plan() -> Dictionary:
	return {
		&"sound": SOUND_NONE,
		&"pitch": 1.0,
		&"volume_db": -80.0,
		&"priority": Priority.AMBIENCE,
		&"cooldown_ms": DEFAULT_COOLDOWN_MS,
		&"motion": Motion.NONE,
		&"shake": 0.0,
		&"shake_s": 0.25,
		&"hitstop": 0.0,
		&"zoom": 0.0,
		&"flash": false,
		&"duck_db": 0.0,
		&"duck_s": 0.0,
	}


static func _apply(
	plan: Dictionary,
	sound: StringName,
	pitch: float,
	volume_db: float,
	priority: int,
	cooldown_ms: int,
	motion: int
) -> void:
	plan[&"sound"] = sound
	plan[&"pitch"] = pitch
	plan[&"volume_db"] = volume_db
	plan[&"priority"] = priority
	plan[&"cooldown_ms"] = cooldown_ms
	plan[&"motion"] = motion


static func _resolve_grade(plan: Dictionary, grade: int) -> void:
	match grade:
		RhythmEvaluator.Grade.PERFECT:
			_apply(plan, &"ui_click", 1.50, -9.0, Priority.MAJOR, 80, Motion.SHAKE | Motion.ZOOM)
			plan[&"shake"] = 0.10
			plan[&"zoom"] = 0.01
		RhythmEvaluator.Grade.GOOD:
			# GOOD is cheap on purpose: if it matched PERFECT, PERFECT stops being information.
			_apply(plan, &"ui_click", 1.19, -13.0, Priority.MINOR, 80, Motion.NONE)
		_:
			# MISS is a quiet falling tick, never a buzzer, and it never moves the camera.
			_apply(plan, &"ui_click", 0.70, -16.0, Priority.DANGER, 120, Motion.NONE)


# --- stateful policy --------------------------------------------------------


func _suppression_reason(event: StringName, plan: Dictionary, now: int) -> StringName:
	var priority := int(plan[&"priority"])
	if priority == Priority.ACT:
		if _last_act_ms >= 0 and now - _last_act_ms < ACT_MIN_INTERVAL_MS:
			return &"act_window"
	elif now >= 0 and now < _act_hold_until_ms:
		return &"act_hold"
	if event == &"grade" and _last_delivery_ms >= 0:
		if now - _last_delivery_ms < DELIVERY_HOLD_MS:
			return &"delivery_hold"
	var sound := StringName(plan[&"sound"])
	if _last_sound_ms.has(sound) and now - int(_last_sound_ms[sound]) < SAME_SOUND_GUARD_MS:
		return &"same_sound"
	if _last_cue_ms.has(event):
		var cooldown := int(plan[&"cooldown_ms"])
		if now - int(_last_cue_ms[event]) < cooldown:
			return &"cooldown"
	if priority <= Priority.DANGER and _last_big_ms >= 0:
		if now - _last_big_ms < BIG_CUE_GUARD_MS:
			return &"big_cue_guard"
	return &""


func _choose_voice(plan: Dictionary, now: int) -> int:
	var free := _free_voice(now)
	if free >= 0:
		return free
	var priorities: Array = []
	var ages: Array = []
	for voice in _voices:
		priorities.append(int(voice.get(&"priority", Priority.AMBIENCE)))
		ages.append(now - int(voice.get(&"started_ms", now)))
	return pick_voice(priorities, ages, int(plan[&"priority"]))


func _free_voice(now: int) -> int:
	for index in range(_voices.size()):
		if int(_voices[index].get(&"until_ms", 0)) <= now:
			return index
	return -1


func _commit(event: StringName, plan: Dictionary, now: int, slot: int) -> void:
	var priority := int(plan[&"priority"])
	var sound := StringName(plan[&"sound"])
	_last_cue_ms[event] = now
	_last_sound_ms[sound] = now
	if priority == Priority.ACT:
		_last_act_ms = now
		_act_hold_until_ms = now + ACT_HOLD_MS
	if priority <= Priority.DANGER:
		_last_big_ms = now
	if event == &"delivery":
		_last_delivery_ms = now
	played_count += 1
	last_played_event = event
	var voice := _voices[slot]
	var player: AudioStreamPlayer = voice.get(&"player")
	voice[&"event"] = event
	voice[&"priority"] = priority
	voice[&"started_ms"] = now
	voice[&"until_ms"] = now + _voice_duration_ms(plan)
	if player != null and is_instance_valid(player):
		player.stop()
		var stream := _stream_for(sound)
		if stream != null:
			player.stream = stream
			player.pitch_scale = float(plan[&"pitch"])
			player.volume_db = float(plan[&"volume_db"])
			player.play()
	_apply_motion(plan)
	_apply_duck(plan)
	cue_played.emit(plan)


func _voice_duration_ms(plan: Dictionary) -> int:
	var stream := _stream_for(StringName(plan[&"sound"]))
	var length_ms := 120
	if stream != null:
		var pitch := maxf(float(plan[&"pitch"]), 0.01)
		length_ms = maxi(int(stream.get_length() * 1000.0 / pitch), 40)
	return maxi(length_ms, DEFAULT_COOLDOWN_MS)


func _apply_motion(plan: Dictionary) -> void:
	var mask := int(plan[&"motion"])
	if mask == Motion.NONE:
		return
	var juice := get_node_or_null("/root/Juice")
	if juice == null:
		return
	if mask & Motion.SHAKE:
		juice.call("shake", float(plan[&"shake"]), float(plan[&"shake_s"]))
	if mask & Motion.HITSTOP:
		juice.call("hitstop", float(plan[&"hitstop"]))
	if mask & Motion.ZOOM:
		juice.call("punch_zoom", float(plan[&"zoom"]), 0.10)
	if mask & Motion.FLASH:
		juice.call("flash", Palette.HAZARD_ORANGE, 0.10)


func _apply_duck(plan: Dictionary) -> void:
	var duck_db := float(plan[&"duck_db"])
	if duck_db >= 0.0:
		return
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		settings.call("duck_music", duck_db, float(plan[&"duck_s"]))


func _suppress(event: StringName, reason: StringName) -> void:
	suppressed_count += 1
	last_suppressed_reason = reason
	cue_suppressed.emit(event, reason)


func _now_ms() -> int:
	if _test_clock_ms >= 0:
		return _test_clock_ms
	return Time.get_ticks_msec()


# --- audio ------------------------------------------------------------------


func _build_voices() -> void:
	_voices.clear()
	for index in range(VOICES):
		var player := AudioStreamPlayer.new()
		player.name = "Voice%d" % index
		if AudioServer.get_bus_index("SFX") >= 0:
			player.bus = "SFX"
		add_child(player)
		(
			_voices
			. append(
				{
					&"player": player,
					&"event": &"",
					&"priority": Priority.AMBIENCE,
					&"started_ms": 0,
					&"until_ms": 0,
				}
			)
		)


func _stream_for(sound: StringName) -> AudioStream:
	if _streams.has(sound):
		return _streams[sound] as AudioStream
	var file := String(SOUND_FILES.get(sound, ""))
	if file == "":
		return null
	var path := SFX_DIR + file
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	_streams[sound] = stream
	return stream


func _on_shift_ended(_result: Dictionary) -> void:
	reset_state()
