extends Node2D
## Main level assembly and the shift spine (M0–M6).
##
## Builds the static room, environment, washers/chute, player, spawner and UI from the
## frozen contracts and drives the 480 s clock + phase changes. Every optional system is
## loaded behind a `ResourceLoader.exists()` guard so the level always boots, even while a
## workstream is mid-flight.
##
## Screen flow is owned by `App.gd`; this node never changes scenes. It announces the end
## of a shift through `shift_finished` and the tutorial through `tutorial_completed`.

signal shift_finished(result: Dictionary)
signal tutorial_completed

const HUD_SCENE := "res://scenes/ui/HUD.tscn"
const DEBUG_OVERLAY_SCENE := "res://scenes/ui/DebugOverlay.tscn"
const BELT_SCENE := "res://scenes/environment/ConveyorBelt.tscn"
const SHREDDER_SCENE := "res://scenes/environment/Shredder.tscn"
const WASHER_SCENE := "res://scenes/entities/CosmicWasher.tscn"
const CHUTE_SCENE := "res://scenes/environment/DeliveryChute.tscn"
const SPAWN_DIRECTOR_SCRIPT := "res://scripts/components/SpawnDirector.gd"
const WASHER_ASSIGNMENTS := "res://scripts/logic/WasherAssignments.gd"
const MUSIC_MANIFEST := "res://assets/audio/music.json"
const MUSIC_DIR := "res://assets/audio/music/"
const REQUIREMENT_FALLBACK := {
	&"washer_nw": &"red",
	&"washer_ne": &"blue",
	&"washer_sw": &"solid",
	&"washer_se": &"spotted",
}
const LOCKED_IN_PHASE_ONE: Array[StringName] = [&"washer_sw", &"washer_se"]

## Washer state ordinals are frozen (`WasherFSM.State`); these names keep the camera map
## readable and are the regression surface for D075.
const STATE_TURBULENT := 2
const STATE_DONE := 3
const STATE_BROKEN := 4
## Camera punctuation per washer state (docs/FEEDBACK_RESEARCH.md §3.2 G3, §5.4):
## TURBULENT = the existing small shake; DONE = nothing; BROKEN = the act cue.
## A finished load is good news, not an explosion; the inversion was G3.
const CAMERA_FEEDBACK := {
	STATE_TURBULENT: {&"event": &"", &"shake": 0.22},
	STATE_DONE: {&"event": &"", &"shake": 0.0},
	STATE_BROKEN: {&"event": &"explosion", &"shake": 0.50, &"hitstop": 0.08},
}
## Stability reasons that carry a directional cue. QA/cheat never speak (research §5).
const KNOWN_STABILITY_REASONS: Array[StringName] = [
	&"shredder",
	&"wrong_washer",
	&"washer_explosion",
	&"chute",
	&"hazard",
	&"void",
]
const SILENT_STABILITY_REASONS: Array[StringName] = [&"cheat", &"qa"]

## "shift" runs the 480 s clock and the seeded spawner; "tutorial" runs the same systems
## with scripted items and no clock end (docs/UX_BIBLE.md §7).
@export var mode: StringName = &"shift"
@export var clock_running := true
@export var hud_enabled := true

var shift_time := 0.0
var phase_index := 0
var run_seed := 0

var _ended := false
var _belts: Dictionary = {}
var _washers: Dictionary = {}
var _spawner: Node
var _chute: Node
var _player: Node
var _camera: Camera2D
var _hud: Control
var _ui_layer: CanvasLayer
var _entities: Node2D
var _items: Node2D
var _environment: Node2D
var _stems: Array = []
var _spawn_turn := 0
var _warning_sfx: AudioStreamPlayer
var _ready_done := false
var _pending_warp := -1.0
var _starter_spawned := false
var _finished_emitted := false
var _last_stability_band := -1
var _last_combo_milestone := 0
var _belt_hint_shown := false
var _belt_hum: AudioStreamPlayer
var _spawn_sfx: AudioStreamPlayer
var _shredder_hint_shown := false
var _hazards: HazardDirector


func _ready() -> void:
	run_seed = Settings.db_seed
	if mode == &"tutorial":
		run_seed = Config.TUTORIAL_SEED
	GameState.reset(run_seed)
	run_seed = GameState.seed_value
	GameState.shift_ended.connect(_on_shift_ended)
	if not GameState.stability_impact.is_connected(_on_stability_impact):
		GameState.stability_impact.connect(_on_stability_impact)

	_build_camera()
	RoomBuilder.build(self)
	_environment = _layer("Environment")
	_items = _layer("Items")
	_items.y_sort_enabled = true
	_items.z_index = 5
	_entities = _layer("Entities")
	_entities.y_sort_enabled = true

	_build_environment()
	_build_washers()
	_build_chute()
	_build_player()
	_build_diegetic()
	_build_spawner()
	_build_hazards()
	_build_ui()
	_build_warning_audio()
	_build_ambience()
	_setup_music()
	BeatConductor.beat_hit.connect(_on_beat)
	BeatConductor.start(Config.PHASE_BPM[0])
	_apply_phase(0, true)
	_set_objective_for_carry()
	if _hud != null and _hud.has_method("set_tutorial_mode"):
		_hud.call("set_tutorial_mode", mode == &"tutorial")
	_ready_done = true
	if _pending_warp >= 0.0:
		var pending := _pending_warp
		_pending_warp = -1.0
		warp_to(pending)
	print(
		(
			"LEVEL_READY seed=%d phase=%d belts=%d player=%s spawner=%s washers=%d chute=%s mode=%s"
			% [
				run_seed,
				phase_index,
				_belts.size(),
				str(_player != null),
				str(_spawner != null),
				_washers.size(),
				str(_chute != null),
				mode,
			]
		)
	)


func _exit_tree() -> void:
	# The level owns the music it attached to the autoload; don't leak it into tests or a
	# subsequent shift/reload.
	BeatConductor.stop()
	BeatConductor.set_stream(null, 0.0)


func _process(delta: float) -> void:
	if _ended:
		return
	if clock_running:
		shift_time += delta
	if _hud != null:
		_hud.set_shift_time(shift_time)
	if _hazards != null:
		_hazards.advance_shift_time(shift_time)
	if clock_running and mode != &"tutorial":
		var next_phase := Config.phase_index_at(shift_time)
		if next_phase != phase_index:
			_apply_phase(next_phase, false)
		if shift_time >= Config.SHIFT_DURATION_S:
			_finish(GameState.stability > 0.0, "shift_complete")
	if _spawner != null and _spawner.has_method("advance_to"):
		_spawner.call("advance_to", shift_time)
	if mode == &"shift":
		_maybe_spawn_starter_item()
		_maybe_show_belt_hint()
	_refresh_low_stability()


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not (event is InputEventKey) or not event.pressed:
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_F1:
		warp_to(minf(shift_time + 60.0, Config.SHIFT_DURATION_S))
	elif key == KEY_F2:
		GameState.add_stability(25.0, "cheat")
	elif key == KEY_F3:
		GameState.add_score(500)
	elif key == KEY_F4 and _player != null:
		spawn_item(
			Config.STARTER_ITEM_ID,
			Config.STARTER_ITEM_COLOR,
			Config.STARTER_ITEM_PATTERN,
			(_player as Node2D).global_position + Vector2(0, -96),
			false
		)


func _layer(node_name: String) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	add_child(node)
	return node


# --- Camera -----------------------------------------------------------------


func _build_camera() -> void:
	if ResourceLoader.exists("res://scripts/main/CameraRig.gd"):
		var rig_script := load("res://scripts/main/CameraRig.gd") as Script
		var rig := rig_script.new() as Camera2D
		if rig != null:
			rig.name = "Camera2D"
			rig.position = Vector2(640, 360)
			add_child(rig)
			_camera = rig
			return
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.position = Vector2(640, 360)
	camera.enabled = true
	add_child(camera)
	_camera = camera


# --- Environment ------------------------------------------------------------


func _build_environment() -> void:
	var layout := RoomBuilder.layout()
	for belt in layout.get("belts", []):
		var node := _instantiate_scene(BELT_SCENE)
		if node == null:
			continue
		var belt_id := StringName(belt.get("id", ""))
		node.name = String(belt_id).to_pascal_case()
		var flow: Array = belt.get("flow", [1, 0])
		var flow_vector := Vector2(float(flow[0]), float(flow[1]))
		if node.has_method("configure"):
			node.call("configure", belt_id, RoomBuilder.art_rect(belt), flow_vector)
		else:
			_configure_area_fallback(node, RoomBuilder.rect_world(belt))
			node.set("belt_id", belt_id)
			node.set("flow_direction", flow_vector)
		node.set("active", false)
		node.z_index = -5
		_environment.add_child(node)
		if node.has_signal("reverse_warning"):
			node.connect("reverse_warning", _on_belt_warning)
		_belts[belt_id] = node
	for shredder in layout.get("shredders", []):
		var node := _instantiate_scene(SHREDDER_SCENE)
		if node == null:
			continue
		var shredder_id := StringName(shredder.get("id", ""))
		node.name = String(shredder_id).to_pascal_case()
		if node.has_method("configure"):
			node.call("configure", shredder_id, RoomBuilder.art_rect(shredder))
		else:
			_configure_area_fallback(node, RoomBuilder.rect_world(shredder))
		node.z_index = 6
		if node.has_signal("item_consumed"):
			node.connect("item_consumed", _on_shredder_consumed)
		_environment.add_child(node)


## Washers sit in the four inner corners (layout.json). They live in the y-sorted Entities
## layer so Pip can walk behind a machine without breaking depth.
func _build_washers() -> void:
	if not ResourceLoader.exists(WASHER_SCENE):
		return
	var packed := load(WASHER_SCENE) as PackedScene
	if packed == null:
		return
	var layout := RoomBuilder.layout()
	for entry in layout.get("washers", []):
		var node := packed.instantiate()
		if node == null:
			continue
		var washer_id := StringName(entry.get("id", ""))
		node.name = String(washer_id).to_pascal_case()
		var mouth: Array = entry.get("mouth", [])
		var mouth_point := Vector2(
			float(entry.get("x", 0)) + float(entry.get("w", 48)) * 0.5,
			float(entry.get("y", 0)) + float(entry.get("h", 48))
		)
		if mouth.size() == 2:
			mouth_point = Vector2(float(mouth[0]), float(mouth[1]))
		if node.has_method("configure"):
			node.call(
				"configure",
				washer_id,
				RoomBuilder.art_rect(entry),
				mouth_point,
				_requirement_for(washer_id)
			)
		if node.has_method("set_locked"):
			node.call("set_locked", _is_locked(washer_id))
		if node.has_signal("state_changed"):
			node.connect("state_changed", _on_washer_state_changed)
		_entities.add_child(node)
		_washers[washer_id] = node


func _build_chute() -> void:
	var node := _instantiate_scene(CHUTE_SCENE)
	if node == null:
		return
	var layout := RoomBuilder.layout()
	var entry: Dictionary = layout.get("chute", {})
	node.name = "DeliveryChute"
	if node.has_method("configure"):
		# `configure` takes ART pixels and applies ART_SCALE itself; passing world pixels here
		# put the chute at (2560, 1440), off-screen, which is why delivery felt impossible.
		var center_art: Array = entry.get("center", [160, 90])
		node.call(
			"configure",
			RoomBuilder.art_rect(entry),
			Vector2(float(center_art[0]), float(center_art[1]))
		)
	if node.has_signal("delivered"):
		node.connect("delivered", _on_chute_delivered)
	if node.has_signal("dirty_rejected"):
		node.connect("dirty_rejected", _on_chute_dirty)
	_entities.add_child(node)
	_chute = node


## World-space affordances (beat ring, reticle, context prompt) shipped by the HUD
## workstream. Optional: the level is fully playable without them.
func _build_diegetic() -> void:
	var node := _instantiate_scene("res://scenes/ui/DiegeticLayer.tscn")
	if node == null:
		return
	node.name = "DiegeticLayer"
	_entities.add_child(node)


func _instantiate_scene(scene_path: String) -> Node:
	if not ResourceLoader.exists(scene_path):
		return null
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return null
	return packed.instantiate()


## Fallback for a scene that does not implement `configure()`: centre it on the rect and
## resize its first rectangle or circle shape.
func _configure_area_fallback(node: Node, rect: Rect2) -> void:
	if node is Node2D:
		(node as Node2D).position = rect.get_center()
	if not (node is Area2D):
		return
	for child in node.get_children():
		if not (child is CollisionShape2D):
			continue
		var shape := (child as CollisionShape2D).shape
		if shape is RectangleShape2D:
			var box := shape.duplicate() as RectangleShape2D
			box.size = rect.size
			(child as CollisionShape2D).shape = box
			(child as CollisionShape2D).position = Vector2.ZERO
		elif shape is CircleShape2D:
			var circle := shape.duplicate() as CircleShape2D
			circle.radius = minf(rect.size.x, rect.size.y) * 0.5
			(child as CollisionShape2D).shape = circle
			(child as CollisionShape2D).position = Vector2.ZERO


# --- Player -----------------------------------------------------------------


func _build_player() -> void:
	if not ResourceLoader.exists(Config.SCENE_PLAYER):
		return
	var packed := load(Config.SCENE_PLAYER) as PackedScene
	if packed == null:
		return
	var player := packed.instantiate() as Node2D
	player.position = RoomBuilder.player_spawn()
	_entities.add_child(player)
	_player = player
	if _camera != null and _camera.has_method("setup"):
		_camera.call("setup", player)
	_wire_player()


func _wire_player() -> void:
	if _player == null:
		return
	if _player.has_signal("grabbed"):
		_player.connect("grabbed", _on_player_grabbed)
	if _player.has_signal("thrown"):
		_player.connect("thrown", _on_player_thrown)
	if _player.has_signal("aim_changed"):
		_player.connect("aim_changed", _on_player_aim_changed)


func _on_player_grabbed(_item: Node) -> void:
	_update_carry_hints()
	_set_objective_for_carry()


func _on_player_thrown(_item: Node, grade: int) -> void:
	_update_carry_hints()
	_show_grade(grade)
	_set_objective_for_carry()


func _on_player_aim_changed(_direction: Vector2) -> void:
	pass


func _update_carry_hints() -> void:
	var item: Node = _player.get("held_item") if _player != null else null
	for washer_id in _washers:
		var washer: Node = _washers[washer_id]
		if washer.has_method("set_carry_hint"):
			washer.call("set_carry_hint", item)
	if _chute != null and _chute.has_method("set_carry_hint"):
		var clean := item != null and bool(item.get("is_clean"))
		_chute.call("set_carry_hint", item if clean else null)


func _set_objective_for_carry() -> void:
	if _hud == null or not _hud.has_method("set_objective"):
		return
	var item: Node = _player.get("held_item") if _player != null else null
	if item == null:
		_hud.call("set_objective", tr("LAVA Y ENTREGA HASTA LAS 06:00"))
		return
	if bool(item.get("is_clean")):
		_hud.call("set_objective", tr("LLEVA EL PLANETA LIMPIO AL DUCTO"))
		return
	var color := StringName(item.get("color"))
	var pattern := StringName(item.get("pattern"))
	_hud.call(
		"set_objective",
		"%s %s · %s" % [tr("LAVADORA"), _color_label(color), _pattern_label(pattern)]
	)


func _color_label(color: StringName) -> String:
	match color:
		&"red":
			return tr("ROJA")
		&"blue":
			return tr("AZUL")
		&"yellow":
			return tr("AMARILLA")
		_:
			return tr("CUALQUIERA")


func _pattern_label(pattern: StringName) -> String:
	match pattern:
		&"solid":
			return tr("LISA")
		&"ringed":
			return tr("ANILLADA")
		&"spotted":
			return tr("MOTEADA")
		_:
			return tr("CUALQUIERA")


# --- Washer/chute events ----------------------------------------------------


## Camera punctuation per washer state. Pure so the DONE/BROKEN inversion can be pinned
## without booting the room (docs/FEEDBACK_RESEARCH.md §5.4).
static func camera_feedback_for_state(state: int) -> Dictionary:
	return (CAMERA_FEEDBACK.get(state, {&"event": &"", &"shake": 0.0}) as Dictionary).duplicate()


func _on_washer_state_changed(_old_state: int, new_state: int) -> void:
	# DONE is good news and must not freeze the world; BROKEN is the act and owns the
	# shake + hitstop (research §5.4). TURBULENT keeps its existing small shake.
	var plan := camera_feedback_for_state(new_state)
	var event := StringName(plan.get(&"event", &""))
	if event != &"":
		FeedbackBus.play(event)
		return
	var shake := float(plan.get(&"shake", 0.0))
	if shake > 0.0:
		Juice.shake(shake)


func _on_chute_delivered(_item: Node, points: int) -> void:
	# The zoom and the chime belong to the same `delivery` plan in FeedbackBus.
	if _hud != null and _hud.has_method("flash_reward"):
		_hud.call("flash_reward", points)
	GameState.emit_feedback("+%d" % points, &"success")


## First contact: the belts are how laundry arrives. One line, once per shift.
func _maybe_show_belt_hint() -> void:
	if _belt_hint_shown or shift_time < 2.0 or _items.get_child_count() == 0:
		return
	_belt_hint_shown = true
	GameState.emit_feedback(tr("LA CINTA TRAE PLANETAS SUCIOS"), &"info")


## First contact: a lost item costs stability. The shredder teaches it once.
func _on_shredder_consumed(_item: Node) -> void:
	if _shredder_hint_shown:
		return
	_shredder_hint_shown = true
	GameState.emit_feedback(tr("NO DEJES CAER LOS PLANETAS"), &"danger")


func _on_chute_dirty(_item: Node) -> void:
	GameState.emit_feedback(tr("LAVA PRIMERO"), &"danger")


func _show_grade(grade: int) -> void:
	if _hud != null and _hud.has_method("show_grade"):
		_hud.call("show_grade", grade)
	# The grade tick owns the judgement; the combo owns a separate, quieter layer.
	FeedbackBus.play(&"grade", {&"grade": grade, &"combo": GameState.combo})
	if grade == RhythmEvaluator.Grade.MISS:
		_pulse_receiving_washer()
	_maybe_play_combo_milestone()


## ×4 and ×8 add a layer instead of more pitch; nothing fires on every point (research §4.4).
func _maybe_play_combo_milestone() -> void:
	var combo := GameState.combo
	if combo < 4:
		_last_combo_milestone = 0
		return
	var milestone := 8 if combo >= 8 else 4
	if milestone <= _last_combo_milestone:
		return
	_last_combo_milestone = milestone
	FeedbackBus.play(&"combo", {&"combo": combo})
	if milestone >= 8:
		FeedbackBus.play(&"combo_bell")


## A MISS is not the punishment; the machine's turbulence is. Point at the machine that
## received the throw with one short orange ring pulse (research §5.1).
func _pulse_receiving_washer() -> void:
	var washer := _nearest_washer_to(_player_position())
	if washer != null and washer.has_method("pulse_miss"):
		washer.call("pulse_miss")


func _player_position() -> Vector2:
	if _player is Node2D:
		return (_player as Node2D).global_position
	return Vector2(640.0, 360.0)


func _nearest_washer_to(point: Vector2) -> Node:
	var best: Node = null
	var best_distance := INF
	for washer_id in _washers:
		var washer: Node = _washers[washer_id]
		if washer == null or not is_instance_valid(washer) or not (washer is Node2D):
			continue
		var distance := (washer as Node2D).global_position.distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best = washer
	return best


## Stability ledger: the HUD shows the signed delta and trend for every known reason.
## `void` has no other sound of its own, so it also gets a quiet directional tick.
func _on_stability_impact(applied_delta: float, reason: StringName) -> void:
	if reason == &"" or SILENT_STABILITY_REASONS.has(reason):
		return
	if not KNOWN_STABILITY_REASONS.has(reason):
		return
	if reason == &"void":
		var event := &"stability_gain" if applied_delta > 0.0 else &"stability_damage"
		FeedbackBus.play(event, {&"magnitude": absf(applied_delta)})


# --- Spawning ---------------------------------------------------------------


func _build_spawner() -> void:
	if mode == &"tutorial" or not ResourceLoader.exists(SPAWN_DIRECTOR_SCRIPT):
		return
	var script := load(SPAWN_DIRECTOR_SCRIPT) as Script
	if script == null:
		return
	var node := Node.new()
	node.name = "SpawnDirector"
	node.set_script(script)
	if ResourceLoader.exists(Config.SCENE_LAUNDRY_ITEM):
		node.set("item_scene", load(Config.SCENE_LAUNDRY_ITEM))
	node.set("items_parent_path", NodePath("../Items"))
	node.set("position_resolver", Callable(self, "_resolve_spawn_position"))
	add_child(node)
	_spawner = node
	if node.has_signal("item_spawned"):
		node.connect("item_spawned", _on_item_spawned)
	if node.has_method("start"):
		node.call("start", run_seed)


## First 20 s onboarding (docs/UX_BIBLE.md §2): one dirty item on the floor, close enough
## that the first useful action is a grab, not a walk across the room.
func _maybe_spawn_starter_item() -> void:
	if _starter_spawned or shift_time < Config.STARTER_ITEM_AT_S:
		return
	if _player == null:
		return
	_starter_spawned = true
	var position := (_player as Node2D).global_position + Vector2(96, -24)
	var item := spawn_item(
		Config.STARTER_ITEM_ID,
		Config.STARTER_ITEM_COLOR,
		Config.STARTER_ITEM_PATTERN,
		position,
		false
	)
	if item == null:
		return
	GameState.emit_feedback(tr("AGARRA EL PLANETA"), &"info")


## Public factory used by the tutorial, cheats and QA scripts.
func spawn_item(
	item_id: StringName,
	color: StringName,
	pattern: StringName,
	position: Vector2,
	clean: bool = false
) -> Node:
	if not ResourceLoader.exists(Config.SCENE_LAUNDRY_ITEM):
		return null
	var packed := load(Config.SCENE_LAUNDRY_ITEM) as PackedScene
	if packed == null:
		return null
	var item := packed.instantiate()
	if item == null:
		return null
	if item.has_method("setup"):
		item.call("setup", item_id, color, pattern, clean)
	item.position = position
	_items.add_child(item)
	return item


func clear_items() -> void:
	for child in _items.get_children():
		child.queue_free()


## Deterministic belt choice for the current phase: cycles the belts active in that phase.
func _resolve_spawn_position(event: Dictionary, _phase: PhaseData) -> Vector2:
	var layout := RoomBuilder.layout()
	var phase := int(event.get("phase", 0))
	var candidates: Array = []
	for belt in layout.get("belts", []):
		if _belt_active_in_phase(belt, phase):
			candidates.append(belt)
	if candidates.is_empty():
		candidates = layout.get("belts", [])
	if candidates.is_empty():
		return Vector2(336, 72)
	var entry: Dictionary = candidates[_spawn_turn % candidates.size()]
	_spawn_turn += 1
	return RoomBuilder.point_world(entry.get("spawn", [84, 18]))


## JSON numbers arrive as floats; compare phase ids as ints.
func _belt_active_in_phase(belt: Dictionary, index: int) -> bool:
	for phase_value in belt.get("active_phases", []):
		if int(phase_value) == index:
			return true
	return false


# --- UI ---------------------------------------------------------------------


## Hazards and the void meter (D045/D046). Tutorial shifts run without them: the onboarding
## teaches the wash loop before the floor starts leaking.
func _build_hazards() -> void:
	if _player == null or _entities == null:
		return
	_hazards = HazardDirector.new()
	_hazards.name = "HazardDirector"
	add_child(_hazards)
	_hazards.setup(_player, _entities, run_seed, Settings.difficulty)
	_hazards.set_enabled(mode == &"shift")
	_hazards.void_changed.connect(_on_void_changed)


func _on_void_changed(value: float, collapsing: bool) -> void:
	if _hud != null and _hud.has_method("set_void"):
		_hud.call("set_void", value, collapsing)


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UI"
	_ui_layer.layer = 10
	add_child(_ui_layer)
	if hud_enabled and ResourceLoader.exists(HUD_SCENE):
		var hud_packed := load(HUD_SCENE) as PackedScene
		_hud = hud_packed.instantiate() as Control
		_ui_layer.add_child(_hud)
	if ResourceLoader.exists(DEBUG_OVERLAY_SCENE):
		var overlay_packed := load(DEBUG_OVERLAY_SCENE) as PackedScene
		if overlay_packed != null:
			_ui_layer.add_child(overlay_packed.instantiate())


func _refresh_low_stability() -> void:
	# Unified bands (docs/FEEDBACK_RESEARCH.md §5.7): 60 / 35 / 20. The HUD owns the
	# colour and the border; the level only reports the band and adds the danger cue.
	var band := Config.stability_band(GameState.stability)
	if band == _last_stability_band:
		return
	var previous := _last_stability_band
	_last_stability_band = band
	if _hud != null and _hud.has_method("set_danger_band"):
		_hud.call("set_danger_band", band)
	elif band >= 2 and _hud != null and _hud.has_method("set_danger"):
		_hud.call("set_danger", true)
	if band >= 2 and band > previous:
		FeedbackBus.play(&"danger_enter")


# --- Phase + clock ----------------------------------------------------------


func _apply_phase(index: int, initial: bool) -> void:
	phase_index = clampi(index, 0, Config.PHASE_BPM.size() - 1)
	GameState.set_phase(phase_index)
	if not initial and clock_running:
		BeatConductor.set_bpm(Config.PHASE_BPM[phase_index])
	_activate_belts(phase_index)
	_apply_washer_requirements()
	if _hazards != null:
		_hazards.set_phase(phase_index)
	if _hud != null:
		_hud.set_phase(phase_index, Config.PHASE_BPM[phase_index])
	if _spawner != null and _spawner.has_method("on_phase_changed"):
		_spawner.call("on_phase_changed", phase_index)
	_apply_stem(phase_index)
	if _camera != null and _camera.has_method("set_phase_colors"):
		_camera.call("set_phase_colors", _phase_requirements())
	print(
		(
			"PHASE %d clock=%s bpm=%d"
			% [phase_index + 1, Config.clock_string(shift_time), Config.PHASE_BPM[phase_index]]
		)
	)


func _phase_requirements() -> Array:
	var colors: Array = []
	for washer_id in _washers:
		var requirement := _requirement_for(washer_id)
		colors.append(requirement)
	return colors


func _apply_washer_requirements() -> void:
	for washer_id in _washers:
		var washer: Node = _washers[washer_id]
		if washer.has_method("set_phase"):
			# Without this the FSM stayed in phase 0 forever, so auto-turbulence (phase >= 1)
			# never fired — the owner never saw a washer destabilise.
			washer.call("set_phase", phase_index)
		if washer.has_method("set_requirement"):
			washer.call("set_requirement", _requirement_for(washer_id))
		if washer.has_method("set_locked"):
			washer.call("set_locked", _is_locked(washer_id))


func _requirement_for(washer_id: StringName) -> StringName:
	if ResourceLoader.exists(WASHER_ASSIGNMENTS):
		var script := load(WASHER_ASSIGNMENTS) as Script
		if script != null and script.has_method("requirement_for"):
			return StringName(script.call("requirement_for", phase_index, washer_id))
	return StringName(REQUIREMENT_FALLBACK.get(washer_id, &"red"))


func _is_locked(washer_id: StringName) -> bool:
	if ResourceLoader.exists(WASHER_ASSIGNMENTS):
		var script := load(WASHER_ASSIGNMENTS) as Script
		if script != null and script.has_method("is_locked"):
			return bool(script.call("is_locked", phase_index, washer_id))
	return phase_index == 0 and LOCKED_IN_PHASE_ONE.has(washer_id)


func _activate_belts(index: int) -> void:
	var layout := RoomBuilder.layout()
	for belt in layout.get("belts", []):
		var belt_id := StringName(belt.get("id", ""))
		if not _belts.has(belt_id):
			continue
		var node: Node = _belts[belt_id]
		var active := _belt_active_in_phase(belt, index)
		var flow: Array = belt.get("flow", [1, 0])
		var base_flow := Vector2(float(flow[0]), float(flow[1]))
		if node.has_method("set_flow_direction"):
			node.call("set_flow_direction", base_flow)
		else:
			node.set("flow_direction", base_flow)
		if node.has_method("set_active"):
			node.call("set_active", active)
		else:
			node.set("active", active)


func _build_warning_audio() -> void:
	var path := "res://assets/audio/sfx/turbulent_alarm.ogg"
	if not ResourceLoader.exists(path):
		return
	_warning_sfx = AudioStreamPlayer.new()
	_warning_sfx.name = "WarningSfx"
	_warning_sfx.stream = load(path) as AudioStream
	_warning_sfx.volume_db = -7.0
	if AudioServer.get_bus_index("SFX") >= 0:
		_warning_sfx.bus = "SFX"
	add_child(_warning_sfx)


## Belt loop + the "something arrived" clunk. The owner's note: the belts were silent, so
## new laundry appeared without any feedback.
func _build_ambience() -> void:
	var hum_path := "res://assets/audio/sfx/belt_hum.ogg"
	if ResourceLoader.exists(hum_path):
		var stream := load(hum_path) as AudioStream
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		_belt_hum = AudioStreamPlayer.new()
		_belt_hum.name = "BeltHum"
		_belt_hum.stream = stream
		_belt_hum.volume_db = -24.0
		if AudioServer.get_bus_index("Loops") >= 0:
			_belt_hum.bus = "Loops"
		elif AudioServer.get_bus_index("SFX") >= 0:
			_belt_hum.bus = "SFX"
		add_child(_belt_hum)
		_belt_hum.play()
	var click_path := "res://assets/audio/sfx/ui_click.ogg"
	if ResourceLoader.exists(click_path):
		_spawn_sfx = AudioStreamPlayer.new()
		_spawn_sfx.name = "SpawnSfx"
		_spawn_sfx.stream = load(click_path) as AudioStream
		_spawn_sfx.volume_db = -13.0
		if AudioServer.get_bus_index("SFX") >= 0:
			_spawn_sfx.bus = "SFX"
		add_child(_spawn_sfx)


func _on_item_spawned(_item: Node) -> void:
	if _spawn_sfx == null or _spawn_sfx.stream == null:
		return
	_spawn_sfx.pitch_scale = 0.55
	_spawn_sfx.play()


## The shift gets faster from the first minute instead of stepping only at phase cuts:
## belts accelerate up to +35 % by 06:00. Phase boundaries still change BPM, assignments
## and the spawn interval, at the frozen 120/270/420 s marks.
func _apply_speed_ramp() -> void:
	var progress := clampf(shift_time / Config.SHIFT_DURATION_S, 0.0, 1.0)
	var scale := 1.0 + 0.35 * progress
	for belt_id in _belts:
		var belt: Node = _belts[belt_id]
		if belt != null and is_instance_valid(belt):
			belt.set("belt_speed", Config.BELT_SPEED * scale)


func _on_belt_warning(beats_left: int) -> void:
	if _warning_sfx == null or beats_left != Config.BELT_REVERSE_WARNING_BEATS:
		return
	_warning_sfx.play()


func _on_beat(beat: int) -> void:
	if _ended:
		return
	_apply_speed_ramp()
	# Sustained, low-cost danger cue: one quiet tick every two beats below 35 %, never on
	# top of an act (the bus holds it off). The HUD border is the visual twin.
	if Config.stability_band(GameState.stability) >= 2 and beat % 2 == 0:
		FeedbackBus.play(&"heartbeat")
	var measure := int(beat / Config.BEATS_PER_MEASURE)
	for belt_id in _belts:
		var node: Node = _belts[belt_id]
		if node == null or not is_instance_valid(node):
			continue
		var active := bool(node.get("active")) if node.get("active") != null else false
		if not active:
			continue
		if node.has_method("on_beat"):
			node.call("on_beat", beat, measure, phase_index)


func _setup_music() -> void:
	if not FileAccess.file_exists(MUSIC_MANIFEST):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MUSIC_MANIFEST))
	if not (parsed is Dictionary):
		return
	_stems = (parsed as Dictionary).get("stems", [])
	if not _stems.is_empty():
		_apply_stem(0)


func _apply_stem(index: int) -> void:
	if index < 0 or index >= _stems.size():
		return
	if not BeatConductor.has_method("set_stream"):
		return
	var stem: Dictionary = _stems[index]
	var path := MUSIC_DIR + String(stem.get("file", ""))
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	BeatConductor.set_stream(stream, float(stem.get("first_beat_offset_s", 0.0)))


func _finish(victory: bool, reason: String) -> void:
	if _ended:
		return
	if _hazards != null:
		_hazards.set_enabled(false)
	GameState.end_shift(victory, reason)
	_on_shift_ended(GameState.get_end_result())


func _on_shift_ended(result: Dictionary) -> void:
	_ended = true
	# The acta prints the real failure time. Add the key here instead of rewriting
	# `GameState.end_shift`, so every existing result key and consumer stays untouched.
	if not result.has("shift_time"):
		result["shift_time"] = shift_time
	BeatConductor.stop()
	if _spawner != null and _spawner.has_method("stop"):
		_spawner.call("stop")
	if _finished_emitted:
		return
	_finished_emitted = true
	shift_finished.emit(result)


# --- Public API -------------------------------------------------------------


## Debug/QA hook: jump the shift clock and immediately consume spawns/phase changes.
func set_shift_time(t: float) -> void:
	shift_time = clampf(t, 0.0, Config.SHIFT_DURATION_S)
	_process(0.0)


## QA/cheat warp: jump to `t` without replaying every past spawn, then continue live.
## Used by screenshots and the F1 debug cheat; tests use set_shift_time for replay.
func warp_to(t: float) -> void:
	if not _ready_done:
		_pending_warp = t
		return
	shift_time = clampf(t, 0.0, Config.SHIFT_DURATION_S)
	_apply_phase(Config.phase_index_at(shift_time), false)
	if _spawner != null and _spawner.has_method("seek"):
		_spawner.call("seek", shift_time)
		print("WARP seek items=%d time=%s" % [_items.get_child_count(), str(_spawner.get("time"))])
	if _hud != null:
		_hud.set_shift_time(shift_time)
	_starter_spawned = true


func is_ended() -> bool:
	return _ended


func get_shift_time() -> float:
	return shift_time


func get_phase_index() -> int:
	return phase_index


func get_seed() -> int:
	return run_seed


func get_mode() -> StringName:
	return mode


func is_tutorial() -> bool:
	return mode == &"tutorial"


func get_player() -> Node:
	return _player


func get_washers() -> Array:
	return _washers.values()


func get_washer(id: StringName) -> Node:
	return _washers.get(id, null)


func get_chute() -> Node:
	return _chute


func get_hud() -> Control:
	return _hud


func get_camera() -> Camera2D:
	return _camera


func get_items_layer() -> Node2D:
	return _items


## Ends the tutorial from the director (kept here so the tutorial never needs to know how
## persistence works).
func complete_tutorial() -> void:
	Settings.mark_tutorial_completed()
	tutorial_completed.emit()
