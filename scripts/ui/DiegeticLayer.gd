extends Node2D
## World-space affordances: the pulse ring, the aim reticle, the contextual prompt, the
## held-item chip, the grade popup and the turbulence path (docs/UX_BIBLE.md §6, docs/HUD.md).
##
## This layer is what replaced the deleted instruction strip. It answers "when do I press",
## "where does this go" and "what is this piece" *at the object*, instead of in a corner, and
## it draws everything procedurally: no textures, no child nodes, no shader.
##
## Defensive by contract: the washers and the chute are owned by other workstreams and may not
## exist yet, so every foreign read goes through `has_method` / `get` and the layer must look
## and behave correctly with zero washers.

## Pulse ring geometry (world px). It starts wide at the beat and contracts toward the next.
const RING_MIN := 42.0
const RING_MAX := 70.0
const RING_WIDTH := 3.0
const RING_WIDTH_PERFECT := 5.0
const RING_ALPHA := 0.22
## Bright, short-lived flash exactly on the beat: the contraction alone was too subtle.
const RING_FLASH_S := 0.12
const RING_FLASH_RADIUS := 96.0
const RING_ALPHA_PERFECT := 0.70
const RING_IDLE_ALPHA := 0.28

## Aim reticle (docs/UX_BIBLE.md §6.3). The reticle is a destination indicator, not a cursor.
const AIM_DISTANCE := 96.0
const RETICLE_RADIUS := 12.0
const BRACKET_RADIUS := 20.0
const TARGET_MIN_PROJ := 16.0
const TARGET_MAX_PROJ := 260.0
const TARGET_MAX_PERP := 64.0
const TRACER_ALPHA := 0.30
const TRACER_WIDTH := 2.0
const WORLD_TEXT_SIZE := 12
const LABEL_DY := -28.0

const STATE_NONE := &"none"
const STATE_WASHER_OK := &"washer_ok"
const STATE_WASHER_NO := &"washer_no"
const STATE_CHUTE := &"chute"

## Contextual prompt + held-item chip (docs/UX_BIBLE.md §6.5, §6.6).
## 24 px above Pip's silhouette top (the 24 art px sprite is 96 world px tall).
const PROMPT_DY := -120.0
const PROMPT_KIND_NONE := &"none"
const PROMPT_KIND_THROW := &"throw"
const PROMPT_KIND_GRAB := &"grab"
const PROMPT_KIND_STRIKE := &"strike"
const ITEM_CHIP_DY := 30.0
const ITEM_TAG_DY := -22.0
const NOW_DY := 30.0
const ITEM_CHIP_MAX_CHARS := 26

## Grade popup + turbulence path (docs/UX_BIBLE.md §6.7, §8).
## 520 ms is still shorter than one beat at 105 BPM (571 ms), so a popup can never cover two
## judgements; the extra 140 ms over the old 380 ms is what makes it readable in play.
const GRADE_POPUP_S := 0.52
const GRADE_DY := -150.0
const GRADE_RISE := 12.0
const GRADE_FONT_PERFECT := 40
const GRADE_FONT_GOOD := 32
const GRADE_FONT_MISS := 28
const SPARK_COUNT := 8
const GRADE_MARKER_HALF := 7.0
const GRADE_MARKER_GAP := 12.0
const TURBULENCE_ALPHA := 0.55
const TURBULENCE_PULSE_HZ := 1.8
const TURBULENCE_DASH := 8.0
const TURBULENCE_GAP := 6.0

const WASHER_TURBULENT := 2
const COMPAT_SCRIPT := "res://scripts/logic/Compatibility.gd"

const RESCAN_INTERVAL := 0.5
const GROUP_DIEGETIC := &"diegetic"

var _player: Node2D = null
var _chute: Node = null
var _washers: Array[Node] = []
var _items: Array[Node] = []
var _font: Font = null
var _font_bold: Font = null
var _rescan_left := 0.0
var _now := 0.0
var _ring_radius := RING_MAX
var _ring_width := RING_WIDTH
var _ring_alpha := RING_ALPHA
var _last_beat := -1
var _beat_flash_left := 0.0
var _dirty := true
var _aim := Vector2.DOWN
var _held: Node = null
var _target: Node = null
var _reticle_state := STATE_NONE
var _chute_ok := true
var _compat: Script = null
var _prompt := ""
var _prompt_kind := PROMPT_KIND_NONE
var _gamepad_seen := false
var _gamepad_forced := -1
var _grade := -1
var _grade_left := 0.0
var _grade_origin := Vector2.ZERO
var _turbulent: Node = null
var _turbulent_mouth := Vector2.ZERO


func _ready() -> void:
	add_to_group(GROUP_DIEGETIC)
	_font = Fonts.pixel_font()
	_font_bold = Fonts.pixel_font_bold()
	_rescan()
	_update(0.0)
	queue_redraw()


func _process(delta: float) -> void:
	advance(delta)


## Split from `_process` so tests can step the layer without a frame loop.
func advance(delta: float) -> void:
	_now += delta
	_rescan_left -= delta
	if _rescan_left <= 0.0:
		_rescan_left = RESCAN_INTERVAL
		_rescan()
	_update(delta)
	if _dirty or _ring_is_animating():
		_dirty = false
		queue_redraw()


## Force a cache refresh and a repaint (tests, and callers that cannot wait 0.5 s).
func refresh_now() -> void:
	_rescan()
	_update(0.0)
	_dirty = false
	queue_redraw()


func _update(delta: float) -> void:
	_aim = _player_aim()
	_update_held()
	_update_target()
	_update_prompt()
	_update_turbulence()
	_update_grade(delta)
	_update_ring()


# --- Cached world lookup ----------------------------------------------------


## Groups are the only contract available while the core loop lands; re-read them every
## `RESCAN_INTERVAL` instead of every frame (docs/UX_BIBLE.md §14).
func _rescan() -> void:
	var tree := get_tree()
	if tree == null:
		return
	_player = tree.get_first_node_in_group(Config.GROUP_PLAYER) as Node2D
	_chute = tree.get_first_node_in_group(Config.GROUP_CHUTE)
	_washers.clear()
	for node in tree.get_nodes_in_group(Config.GROUP_WASHERS):
		_washers.append(node)
	_items.clear()
	for node in tree.get_nodes_in_group(Config.GROUP_ITEMS):
		_items.append(node)
	_dirty = true


func _player_position() -> Vector2:
	return _player.global_position if _player != null else Vector2.ZERO


func _player_aim() -> Vector2:
	if _player == null:
		return Vector2.DOWN
	if _player.has_method("get_aim_direction"):
		var reported: Variant = _player.call("get_aim_direction")
		if reported is Vector2 and (reported as Vector2).length() > 0.01:
			return (reported as Vector2).normalized()
	var stored: Variant = _player.get("aim_direction")
	if stored is Vector2 and (stored as Vector2).length() > 0.01:
		return (stored as Vector2).normalized()
	return Vector2.DOWN


# --- Target state -----------------------------------------------------------


func _update_held() -> void:
	var next: Node = null
	if _player != null:
		var value: Variant = _player.get("held_item")
		if value is Node and is_instance_valid(value as Node):
			next = value as Node
	if next != _held:
		_held = next
		_dirty = true


## Picks the single best destination under the aim ray: a washer, or the chute when the player
## carries something. Sets both the state and the label the reticle draws.
func _update_target() -> void:
	var previous := _reticle_state
	var previous_target := _target
	var origin := _player_position()
	_target = null
	_chute_ok = false
	_reticle_state = STATE_NONE
	if _player == null or _held == null:
		_dirty = _dirty or previous != _reticle_state or previous_target != _target
		return
	var best_score := -1.0
	for washer in _washers:
		if not is_instance_valid(washer):
			continue
		var score := _target_score(washer, _aim, origin)
		if score < 0.0:
			continue
		if best_score < 0.0 or score < best_score:
			best_score = score
			_target = washer
	if _chute != null and is_instance_valid(_chute):
		var chute_score := _target_score(_chute, _aim, origin)
		if chute_score >= 0.0 and (best_score < 0.0 or chute_score < best_score):
			best_score = chute_score
			_target = _chute
	if _target == null:
		_reticle_state = STATE_NONE
	elif _target == _chute:
		_chute_ok = bool(_held.get("is_clean"))
		_reticle_state = STATE_CHUTE
	elif _washer_accepts(_target):
		_reticle_state = STATE_WASHER_OK
	else:
		_reticle_state = STATE_WASHER_NO
	if previous != _reticle_state or previous_target != _target:
		_dirty = true


func _target_score(candidate: Node, aim: Vector2, origin: Vector2) -> float:
	var rel := _mouth_of(candidate) - origin
	var projection := rel.dot(aim)
	if projection < TARGET_MIN_PROJ or projection > TARGET_MAX_PROJ:
		return -1.0
	var perpendicular := absf(rel.cross(aim))
	if perpendicular > TARGET_MAX_PERP:
		return -1.0
	return perpendicular + absf(projection - AIM_DISTANCE) * 0.25


func _mouth_of(node: Node) -> Vector2:
	if node == null or not is_instance_valid(node):
		return Vector2.ZERO
	if node.has_method("get_mouth_world"):
		var value: Variant = node.call("get_mouth_world")
		if value is Vector2:
			return value as Vector2
	var body := node as Node2D
	return body.global_position if body != null else Vector2.ZERO


func _washer_accepts(washer: Node) -> bool:
	if washer.has_method("is_locked") and bool(washer.call("is_locked")):
		return false
	var requirement: StringName = &""
	if washer.has_method("get_requirement"):
		requirement = StringName(str(washer.call("get_requirement")))
	return _item_fits(_held, requirement)


## Uses the shared rule when it is available and mirrors it locally when it is not, so the
## reticle never lies about compatibility while the core loop lands.
func _item_fits(item: Node, requirement: StringName) -> bool:
	if item == null:
		return false
	var item_id := _property_name(item, "item_id")
	var color := _property_name(item, "color")
	var pattern := _property_name(item, "pattern")
	var script := _compat_script()
	if script != null:
		return bool(script.call("item_fits", item_id, color, pattern, requirement))
	if item_id == &"galaxy_core" or requirement == &"wild":
		return true
	return color == requirement or pattern == requirement


func _compat_script() -> Script:
	if _compat != null:
		return _compat
	if not ResourceLoader.exists(COMPAT_SCRIPT):
		return null
	_compat = load(COMPAT_SCRIPT) as Script
	return _compat


static func _property_name(node: Node, property: String, fallback: StringName = &"") -> StringName:
	var value: Variant = node.get(property)
	if value == null:
		return fallback
	return StringName(str(value))


# --- Contextual prompt ------------------------------------------------------


## Last-input-device tracking: the prompt switches to Ⓐ / Ⓧ only when a pad is connected and
## actually produced the most recent event (docs/UX_BIBLE.md §6.5).
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_gamepad_seen = true
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.5:
			_gamepad_seen = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_gamepad_seen = false


## Overrides device detection (tests, and the design-time sandbox).
func set_gamepad_hint(enabled: bool) -> void:
	_gamepad_forced = 1 if enabled else 0
	_prompt_kind = PROMPT_KIND_NONE
	_update_prompt()
	_dirty = true


func _use_gamepad() -> bool:
	if _gamepad_forced >= 0:
		return _gamepad_forced == 1
	return _gamepad_seen and not Input.get_connected_joypads().is_empty()


## One prompt at a time, priority: you are carrying → throw; an item is close → grab; a
## turbulent washer is close → strike (docs/UX_BIBLE.md §6.5).
func _update_prompt() -> void:
	var kind := PROMPT_KIND_NONE
	if _held != null:
		kind = PROMPT_KIND_THROW
	elif _nearest_item(Config.GRAB_RADIUS) != null:
		kind = PROMPT_KIND_GRAB
	elif _nearest_turbulent(Config.INTERACT_RANGE_PX) != null:
		kind = PROMPT_KIND_STRIKE
	if kind == _prompt_kind:
		return
	_prompt_kind = kind
	_prompt = _prompt_for(kind)
	_dirty = true


func _prompt_for(kind: StringName) -> String:
	var action := "Ⓐ" if _use_gamepad() else "ESPACIO"
	var hold := "MANTÉN Ⓧ" if _use_gamepad() else "MANTÉN E"
	match kind:
		PROMPT_KIND_THROW:
			return "%s · %s" % [action, tr("LANZAR")]
		PROMPT_KIND_GRAB:
			return "%s · %s" % [action, tr("AGARRAR")]
		PROMPT_KIND_STRIKE:
			return hold
		_:
			return ""


func _nearest_item(radius: float) -> Node:
	if _player == null:
		return null
	var origin := _player.global_position
	var best: Node = null
	var best_distance := radius
	for item in _items:
		if not is_instance_valid(item) or item == _held:
			continue
		if bool(item.get("is_held")):
			continue
		var body := item as Node2D
		if body == null:
			continue
		var distance := origin.distance_to(body.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = item
	return best


func _nearest_turbulent(radius: float) -> Node:
	if _player == null:
		return null
	var origin := _player.global_position
	for washer in _washers:
		if not is_instance_valid(washer):
			continue
		if _washer_state(washer) != WASHER_TURBULENT:
			continue
		if origin.distance_to(_mouth_of(washer)) <= radius:
			return washer
	return null


func _washer_state(washer: Node) -> int:
	if not washer.has_method("get_state"):
		return -1
	var value: Variant = washer.call("get_state")
	return int(value) if value != null else -1


func _item_points(item: Node) -> int:
	if item == null:
		return 0
	var data: Variant = item.get("data")
	if data is Object and (data as Object).get("points") != null:
		return int((data as Object).get("points"))
	var direct: Variant = item.get("points")
	return int(direct) if direct != null else 0


## `ROJO · LISO · 100` — the single most important teaching object (docs/UX_BIBLE.md §6.6).
func _item_chip_text(item: Node) -> String:
	if item == null:
		return ""
	var text := (
		"%s · %s"
		% [
			HudGlyphs.color_text(_property_name(item, "color")),
			HudGlyphs.pattern_text(_property_name(item, "pattern")),
		]
	)
	var points := _item_points(item)
	if points > 0:
		text = "%s · %d" % [text, points]
	return text.left(ITEM_CHIP_MAX_CHARS)


# --- Grade popup + turbulence -----------------------------------------------


## The grade lives where the action happened, not in the middle of the screen. The sound is
## owned by `FeedbackBus` (one global mix, with priority and suppression), not by this layer.
func show_grade(grade: int) -> void:
	_grade = grade
	_grade_left = GRADE_POPUP_S
	_grade_origin = _player_position()
	_dirty = true


func _update_grade(delta: float) -> void:
	if _grade_left <= 0.0:
		return
	_grade_left = maxf(_grade_left - delta, 0.0)
	_dirty = true


func _update_turbulence() -> void:
	var next := _nearest_turbulent(INF)
	var mouth := _mouth_of(next) if next != null else Vector2.ZERO
	if next == _turbulent and mouth == _turbulent_mouth:
		return
	_turbulent = next
	_turbulent_mouth = mouth
	_dirty = true


## The grade names the reward, not just the judgement: a player who does not know what a
## PERFECT buys cannot learn to chase it.
func _grade_text() -> String:
	match _grade:
		RhythmEvaluator.Grade.GOOD:
			return tr("BIEN  +1 combo")
		RhythmEvaluator.Grade.MISS:
			return tr("FUERA DE RITMO")
		_:
			return tr("PERFECTO  +2 combo")


func _grade_font_size() -> int:
	match _grade:
		RhythmEvaluator.Grade.GOOD:
			return GRADE_FONT_GOOD
		RhythmEvaluator.Grade.MISS:
			return GRADE_FONT_MISS
		_:
			return GRADE_FONT_PERFECT


# --- Beat ring --------------------------------------------------------------


## Radius 42→70: wide at the beat, contracting toward the next one, so the ring *arrives* at
## the beat you should press on. Reduce-motion keeps a fixed radius and moves alpha instead.
func _update_ring() -> void:
	if not BeatConductor.is_playing:
		_ring_radius = (RING_MIN + RING_MAX) * 0.5
		_ring_alpha = RING_IDLE_ALPHA
		_ring_width = RING_WIDTH
		return
	var progress := clampf(BeatConductor.get_beat_phase(), 0.0, 1.0)
	var perfect := (
		BeatConductor.delta_to_nearest_beat(BeatConductor.get_song_time())
		<= Config.WINDOW_PERFECT_S
	)
	if Settings.reduce_motion:
		_ring_radius = (RING_MIN + RING_MAX) * 0.5
		_ring_alpha = lerpf(RING_IDLE_ALPHA, RING_ALPHA_PERFECT, 1.0 - progress)
	else:
		_ring_radius = clampf(lerpf(RING_MAX, RING_MIN, progress), RING_MIN, RING_MAX)
		# The ring brightens as it closes, so the eye is pulled to the beat.
		_ring_alpha = lerpf(RING_ALPHA * 0.6, RING_ALPHA_PERFECT, progress)
	_ring_width = RING_WIDTH_PERFECT if perfect else RING_WIDTH
	if perfect:
		_ring_alpha = maxf(_ring_alpha, RING_ALPHA_PERFECT)
	var beat := BeatConductor.get_beat_index()
	if beat != _last_beat:
		_last_beat = beat
		_beat_flash_left = RING_FLASH_S
	_beat_flash_left = maxf(_beat_flash_left - get_process_delta_time(), 0.0)


func _ring_is_animating() -> bool:
	if _player == null or not BeatConductor.is_playing:
		return false
	if Settings.reduce_motion:
		var beat := BeatConductor.get_beat_index()
		if beat == _last_beat:
			return false
		_last_beat = beat
		return true
	return true


# --- Painting ---------------------------------------------------------------


func _draw() -> void:
	if _player == null:
		return
	var origin := (_player.global_position).round()
	var reticle := (origin + _aim * AIM_DISTANCE).round()
	_draw_turbulence(to_local(origin))
	if _target != null and is_instance_valid(_target):
		if _reticle_state == STATE_WASHER_OK or (_reticle_state == STATE_CHUTE and _chute_ok):
			var tracer := Palette.FUNK_CYAN
			tracer.a = TRACER_ALPHA
			draw_line(to_local(origin), to_local(_mouth_of(_target)), tracer, TRACER_WIDTH, false)
	_draw_ring(to_local(origin))
	_draw_reticle(to_local(reticle))
	_draw_held_chip(to_local(origin))
	_draw_prompt(to_local(origin + Vector2(0.0, PROMPT_DY)))
	_draw_now(to_local(origin + Vector2(0.0, NOW_DY)))
	_draw_grade(to_local(origin))


func _draw_reticle(center: Vector2) -> void:
	match _reticle_state:
		STATE_WASHER_OK:
			HudGlyphs.draw_cross(self, center, RETICLE_RADIUS, Palette.FUNK_CYAN, 2.0)
			HudGlyphs.draw_brackets(self, center, BRACKET_RADIUS, Palette.FUNK_CYAN, 2.0)
			if _prompt_kind != PROMPT_KIND_THROW:
				_draw_text_chip(tr("LANZAR"), center + Vector2(0.0, LABEL_DY), Palette.FUNK_CYAN)
		STATE_WASHER_NO:
			HudGlyphs.draw_cross(self, center, RETICLE_RADIUS, Palette.RED_3, 2.0)
			HudGlyphs.draw_reject(self, center, RETICLE_RADIUS + 6.0, Palette.RED_3, 2.0)
			_draw_text_chip(tr("NO"), center + Vector2(0.0, LABEL_DY), Palette.RED_3)
		STATE_CHUTE:
			if _chute_ok:
				HudGlyphs.draw_cross(self, center, RETICLE_RADIUS, Palette.CLEAN_GREEN, 2.0)
				HudGlyphs.draw_chevron(
					self, center + Vector2(0.0, 8.0), 6.0, Palette.CLEAN_GREEN, 2.0
				)
				_draw_text_chip(
					tr("ENTREGAR"), center + Vector2(0.0, LABEL_DY), Palette.CLEAN_GREEN
				)
			else:
				HudGlyphs.draw_cross(self, center, RETICLE_RADIUS, Palette.HAZARD_ORANGE, 2.0)
				_draw_text_chip(
					tr("LAVA PRIMERO"), center + Vector2(0.0, LABEL_DY), Palette.HAZARD_ORANGE
				)
		_:
			var idle := Palette.METAL_2
			idle.a = 0.6
			HudGlyphs.draw_cross(self, center, RETICLE_RADIUS, idle, 1.0)


## One dashed orange line from the turbulent washer to Pip: a "come here", never a full-screen
## flash (docs/UX_BIBLE.md §6.7).
func _draw_turbulence(origin: Vector2) -> void:
	if _turbulent == null or not is_instance_valid(_turbulent):
		return
	var ink := Palette.HAZARD_ORANGE
	ink.a = TURBULENCE_ALPHA
	if not Settings.reduce_motion:
		ink.a *= 0.65 + 0.35 * absf(sin(_now * TURBULENCE_PULSE_HZ * TAU))
	HudGlyphs.draw_dashed_line(
		self, to_local(_turbulent_mouth), origin, ink, TURBULENCE_DASH, TURBULENCE_GAP, 2.0
	)


func _draw_grade(origin: Vector2) -> void:
	if _grade_left <= 0.0 or _grade < 0:
		return
	var progress := clampf(1.0 - _grade_left / GRADE_POPUP_S, 0.0, 1.0)
	var ink := Palette.grade_color(_grade)
	ink.a = 1.0 - clampf((progress - 0.55) / 0.45, 0.0, 1.0)
	var size := _grade_font_size()
	var text := _grade_text()
	var width := _font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var rise := 0.0 if Settings.reduce_motion else -GRADE_RISE * progress
	var anchor := origin + Vector2(0.0, GRADE_DY + rise)
	var scale := 1.0
	if not Settings.reduce_motion:
		scale = lerpf(1.3, 1.0, clampf(progress / 0.3, 0.0, 1.0))
	draw_set_transform(anchor, 0.0, Vector2(scale, scale))
	var plate := Rect2(
		Vector2(-width * 0.5 - 10.0, -float(size) * 0.82), Vector2(width + 20.0, float(size) * 1.05)
	)
	HudGlyphs.draw_chip(self, plate, 0.72, Color(Palette.METAL_0, 0.55))
	_draw_grade_marker(plate, ink)
	draw_string(
		_font_bold, Vector2(-width * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink
	)
	if _grade == RhythmEvaluator.Grade.PERFECT and not Settings.reduce_motion:
		_draw_sparks(anchor, progress, width)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Shape channel: PERFECT gets a four-point star, GOOD a flat bar, MISS a hollow square.
## The three grades differ by shape + text + sound, never by colour alone (research §1.6).
func _draw_grade_marker(plate: Rect2, ink: Color) -> void:
	var center := Vector2(plate.position.x - GRADE_MARKER_GAP, 0.0)
	match _grade:
		RhythmEvaluator.Grade.PERFECT:
			var h := GRADE_MARKER_HALF
			draw_colored_polygon(
				PackedVector2Array(
					[
						center + Vector2(0.0, -h * 1.5),
						center + Vector2(h * 0.4, -h * 0.4),
						center + Vector2(h * 1.5, 0.0),
						center + Vector2(h * 0.4, h * 0.4),
						center + Vector2(0.0, h * 1.5),
						center + Vector2(-h * 0.4, h * 0.4),
						center + Vector2(-h * 1.5, 0.0),
						center + Vector2(-h * 0.4, -h * 0.4),
					]
				),
				ink
			)
		RhythmEvaluator.Grade.GOOD:
			draw_rect(
				Rect2(
					center + Vector2(-GRADE_MARKER_HALF, -2.0),
					Vector2(GRADE_MARKER_HALF * 2.0, 4.0)
				),
				ink
			)
		_:
			draw_rect(
				Rect2(
					center - Vector2(GRADE_MARKER_HALF, GRADE_MARKER_HALF),
					Vector2.ONE * GRADE_MARKER_HALF * 2.0
				),
				ink,
				false,
				2.0
			)


## Deterministic spark fan: no RNG, no allocation, same shape every time.
func _draw_sparks(anchor: Vector2, progress: float, width: float) -> void:
	var ink := Palette.FUNK_MAGENTA
	ink.a = (1.0 - progress) * 0.9
	var radius := width * 0.5 + 10.0
	for index in range(SPARK_COUNT):
		var direction := Vector2.from_angle(TAU * float(index) / float(SPARK_COUNT) + 0.18)
		var inner := anchor + direction * (radius + 16.0 * progress)
		var outer := anchor + direction * (radius + 26.0 + 22.0 * progress)
		draw_line(inner, outer, ink, 2.0)


func _draw_prompt(center: Vector2) -> void:
	if _prompt == "" or _grade_left > 0.0:
		return
	_draw_text_chip(_prompt, center, Palette.METAL_4)


## The chip sits ABOVE Pip at a fixed spot: under the item it could be covered by the item
## itself (owner: "the object can cover the text that tells you if it's liso or moteado"),
## and the pattern must be readable at a glance.
func _draw_held_chip(origin: Vector2) -> void:
	if _held == null:
		return
	var text := _item_chip_text(_held)
	if text == "":
		return
	var clean := bool(_held.get("is_clean"))
	var ink := Palette.CLEAN_GREEN if clean else Palette.METAL_4
	var font := _font_bold
	var size := 16
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var chip := Rect2(
		(origin + Vector2(-width * 0.5 - 34.0, -118.0)).round(), Vector2(width + 68.0, 28.0).round()
	)
	HudGlyphs.draw_chip(self, chip, 0.9, Color(ink, 0.55))
	draw_string(
		font, chip.position + Vector2(34.0, 20.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink
	)
	# Colour swatch (triangle/circle/square) and pattern swatch (square/ring/dots).
	var color_name := _property_name(_held, "color")
	var pattern := _property_name(_held, "pattern")
	var body := HudGlyphs.body_color(color_name)
	var swatch := chip.position + Vector2(17.0, 14.0)
	match color_name:
		&"red":
			HudGlyphs.draw_triangle(self, swatch, 8.0, body)
		&"blue":
			draw_circle(swatch, 8.0, body)
		&"yellow":
			HudGlyphs.draw_square(self, swatch, 8.0, body)
		_:
			HudGlyphs.draw_diamond(self, swatch, 8.0, body)
	var pat := chip.position + Vector2(chip.size.x - 17.0, 14.0)
	match pattern:
		&"solid":
			HudGlyphs.draw_square(self, pat, 7.0, Palette.METAL_4)
		&"ringed":
			draw_arc(pat, 8.0, 0.0, TAU, 16, Palette.METAL_4, 2.0, true)
		&"spotted":
			for offset in [Vector2(-4, -4), Vector2(4, -4), Vector2(0, 4)]:
				draw_circle(pat + offset, 2.2, Palette.METAL_4)
		_:
			HudGlyphs.draw_diamond(self, pat, 7.0, Palette.METAL_4)
	if clean:
		_draw_text_chip(tr("LIMPIA"), origin + Vector2(0.0, -140.0), Palette.CLEAN_GREEN)


func _held_anchor(origin: Vector2) -> Vector2:
	if _player != null and _player.has_method("get_hold_position"):
		var value: Variant = _player.call("get_hold_position")
		if value is Vector2:
			return to_local(value as Vector2)
	return origin + _aim * Config.HOLD_DISTANCE


## `¡AHORA!` only while the player actually holds something and the PERFECT window is open.
func _draw_now(center: Vector2) -> void:
	if _held == null or not BeatConductor.is_playing:
		return
	var delta := BeatConductor.delta_to_nearest_beat(BeatConductor.get_song_time())
	if delta > Config.WINDOW_PERFECT_S:
		return
	_draw_text_chip(tr("¡AHORA!"), center, Palette.FUNK_CYAN)


## A flat world-space chip: `space_void` fill, 1 px border, Silkscreen Bold 12.
func _draw_text_chip(text: String, center: Vector2, ink: Color) -> void:
	if text == "":
		return
	var width := _font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, WORLD_TEXT_SIZE).x
	var chip := Rect2(
		(center - Vector2(width * 0.5, 9.0)).round(), Vector2(width + 12.0, 18.0).round()
	)
	HudGlyphs.draw_chip(self, chip, 0.86, Color(Palette.METAL_0, 0.6))
	draw_string(
		_font_bold,
		chip.position + Vector2(6.0, 13.0),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		WORLD_TEXT_SIZE,
		ink
	)


func _draw_ring(origin: Vector2) -> void:
	var ink := Palette.FUNK_CYAN
	ink.a = clampf(_ring_alpha, 0.0, 1.0)
	draw_arc(origin, _ring_radius, 0.0, TAU, HudGlyphs.RING_SEGMENTS, ink, _ring_width, false)
	# A bright bead on the ring's edge: the eye catches a moving dot faster than a circle.
	draw_circle(origin + Vector2(0.0, -_ring_radius), 4.0, Color(ink, minf(1.0, ink.a + 0.35)))
	# Beat flash: a white-hot ring that expands and fades in 120 ms. This is the "now".
	if _beat_flash_left > 0.0 and not Settings.reduce_motion:
		var t := _beat_flash_left / RING_FLASH_S
		var radius := lerpf(RING_FLASH_RADIUS, _ring_radius, t)
		draw_arc(
			origin,
			radius,
			0.0,
			TAU,
			HudGlyphs.RING_SEGMENTS,
			Color(Palette.METAL_4, t),
			2.0 + 3.0 * t,
			true
		)


# --- Test surface -----------------------------------------------------------


func has_player() -> bool:
	return _player != null and is_instance_valid(_player)


func ring_radius() -> float:
	return _ring_radius


func ring_width() -> float:
	return _ring_width


func ring_alpha() -> float:
	return _ring_alpha


func grade_text() -> String:
	return _grade_text() if _grade_left > 0.0 else ""


func is_grade_active() -> bool:
	return _grade_left > 0.0


func turbulence_target() -> Node:
	if _turbulent != null and is_instance_valid(_turbulent):
		return _turbulent
	return null


func prompt_text() -> String:
	return _prompt


func item_chip_text() -> String:
	return _item_chip_text(_held)


func reticle_state() -> StringName:
	return _reticle_state


func target() -> Node:
	return _target if _target != null and is_instance_valid(_target) else null


func state_readout() -> Dictionary:
	return {
		"has_player": has_player(),
		"reticle": _reticle_state,
		"chute_ok": _chute_ok,
		"has_target": target() != null,
		"has_held": _held != null,
		"prompt": _prompt,
		"prompt_kind": _prompt_kind,
		"grade": grade_text(),
		"has_turbulence": turbulence_target() != null,
		"ring_radius": _ring_radius,
		"ring_width": _ring_width,
		"ring_alpha": _ring_alpha,
		"washers": _washers.size(),
		"items": _items.size(),
		"has_chute": _chute != null and is_instance_valid(_chute),
	}
