extends Control
## The two actas that close a shift (D077): `ACTA DE CIERRE` after a closed shift and
## `ACTA DE SINIESTRO` after a Universal Tear.
##
## The scene is the second half of the intro document: the same generated paper, the same
## CHC letterhead, the same stamp language, but the room is the real one built from
## `data/layout.json` and the shipped sprites. It is **a function of one clock**: `advance`
## moves `_t`, `seek(t)` reproduces any frame exactly, and the director never rolls a die.
## `finished` / `skipped` fire once. `SKIP_GRACE_S` keeps the press that ended the shift
## from also skipping the acta; after the grace, ESC, SPACE and ENTER all skip.
##
## The words are `OutroTimeline` (pure, tested); this file only builds the picture and
## reads the reveal curve. Audio is local and optional: no FeedbackBus call, because the
## shift-ending explosion would still own its 10 s act window.

signal finished
signal skipped

const TIMELINE := preload("res://scripts/logic/OutroTimeline.gd")
const INTRO := preload("res://scripts/ui/IntroCinematic.gd")

## The intro's sheet, verbatim: 260×148 art px at ×4, 1040×592 at (120,64).
const LETTER := Rect2(120.0, 64.0, 1040.0, 592.0)
const TEXT_X := 160.0
const TEXT_W := 620.0
const DOC_Y := 156.0
const HEADLINE_Y := 194.0
const BODY_Y := 246.0
const LINE_STEP := 34.0
const FOOTER_Y := 596.0
const RULE_Y := 140.0
const LETTERHEAD_Y := 92.0
const LETTERHEAD_SUB_Y := 112.0
const STAMP_RECT := Rect2(812.0, 430.0, 236.0, 92.0)
const HINT_POS := Vector2(940.0, 690.0)
const HINT_W := 300.0
const PLAQUE := Rect2(48.0, 32.0, 320.0, 108.0)
const PLAQUE_CLOCK_Y := 52.0
const PLAQUE_STABILITY_Y := 94.0
const PLAQUE_BAR := Rect2(72.0, 116.0, 240.0, 10.0)
const PLATE_RULE_Y := 540.0

## Whole-pixel camera drift: the room breathes, the art never rotates or sub-pixels.
const DRIFT_X_PX := 3.0
const DRIFT_Y_PX := 2.0
const DRIFT_X_HZ := 0.37
const DRIFT_Y_HZ := 0.29

## Victory prop paths: three clean worlds rise out of the chute and dissolve. Offsets are
## art-safe whole pixels; the delays stagger the three paths.
const VICTORY_ITEMS: Array[Dictionary] = [
	{"id": "item_rocky", "variant": &"red_solid", "dx": -70.0, "delay": 0.0},
	{"id": "item_sock", "variant": &"blue_solid", "dx": 8.0, "delay": 0.28},
	{"id": "item_moon", "variant": &"yellow_solid", "dx": 74.0, "delay": 0.56},
]
const ITEM_RISE_PX := 214.0
const ITEM_RISE_S := 2.4
const CHUTE_CENTER := Vector2(640.0, 360.0)
const SPARKLE_PER_ITEM := 5
const VICTORY_BURST_S := 0.55

## Defeat staging. Drums stop one each beat from `ACT_ONE_END_S`; the lamp is the last
## thing to go out before the sheet rises.
const DRUM_SETTLE_PX := 2.0
const LAMP_AT := Vector2(74.0, 96.0)
const LAMP_OUT_S := 6.2
const CRACK_START_S := 0.6
const CRACK_END_S := 3.4
const CRACK_ORIGIN := Vector2(96.0, 196.0)
const CRACK_SEGMENTS: Array[Array] = [
	[Vector2(0.0, 0.0), Vector2(18.0, 22.0)],
	[Vector2(18.0, 22.0), Vector2(10.0, 48.0)],
	[Vector2(10.0, 48.0), Vector2(34.0, 64.0)],
	[Vector2(34.0, 64.0), Vector2(28.0, 104.0)],
	[Vector2(28.0, 104.0), Vector2(54.0, 124.0)],
	[Vector2(54.0, 124.0), Vector2(46.0, 168.0)],
	[Vector2(18.0, 22.0), Vector2(44.0, 30.0)],
	[Vector2(10.0, 48.0), Vector2(-14.0, 70.0)],
	[Vector2(28.0, 104.0), Vector2(6.0, 136.0)],
]
const SMOKE_PUFFS: Array[Vector2] = [
	Vector2(-4.0, 58.0), Vector2(30.0, 88.0), Vector2(-18.0, 128.0)
]
const SMOKE_S := 1.4
const EXPLOSION_S := 0.6
const FLASH_S := 0.4

## Audio marks, all existing samples. Modest volumes keep the room louder than the acta.
const SFX_DIR := "res://assets/audio/sfx/"
const SFX_WOOSH := "throw_whoosh"
const SFX_CLICK := "ui_click"
const SFX_DONE := "washer_done"
const SFX_CHIME := "delivery_chime"
const SFX_EXPLODE := "washer_explode"
const SFX_ALARM := "turbulent_alarm"

const PREVIEW_DEFEAT: Dictionary = {
	"victory": false,
	"reason": "stability",
	"score": 9200,
	"accuracy": 0.71,
	"miss": 19,
	"delivered": 23,
	"stability": 0.0,
	"shift_time": 463.0,
	"seed": 7001,
}

@export var preview_result: Dictionary = {
	"victory": true,
	"reason": "shift_complete",
	"score": 18450,
	"accuracy": 0.93,
	"miss": 5,
	"delivered": 41,
	"stability": 72.0,
	"shift_time": 480.0,
	"seed": 7001,
}

var _result: Dictionary = {}
var _outcome := TIMELINE.OUTCOME_VICTORY
var _duration := TIMELINE.VICTORY_S
var _t := 0.0
var _done := false
var _built := false
var _reduce_motion := false

var _stage: Node2D
var _acta: Control
var _paper: TextureRect
var _doc_title: Label
var _headline: Label
var _lines: Array[Label] = []
var _footer: Label
var _stamp: Control
var _hint: Label
var _veil: ColorRect
var _flash: ColorRect
var _vignette: Control
var _plaque: Control
var _clock: Label
var _stability: Label
var _bar: Control
var _bar_ratio := 1.0
var _fx: Node2D
var _washers: Array[Dictionary] = []
var _chute: Sprite2D
var _pip: Sprite2D
var _victory_sprites: Array[Sprite2D] = []
var _burst: Sprite2D
var _explosion: Sprite2D
var _puffs: Array[Sprite2D] = []
var _audio: Dictionary = {}
var _audio_marks: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.theme()
	_reduce_motion = Settings.reduce_motion
	if _result.is_empty():
		_result = preview_result.duplicate(true)
	_apply_cli()
	_outcome = TIMELINE.outcome_for(_result)
	_duration = TIMELINE.duration_for(_outcome)
	_build()
	_render()
	if _has_cli_time():
		set_process(false)


func _process(delta: float) -> void:
	advance(delta)


# --- Public API (App, tests and the shot harness) ---------------------------


## Fills the acta. Safe before the node enters the tree and safe while shown; an outcome
## change rebuilds the room so the right tableau is behind the paper.
func setup(result: Dictionary) -> void:
	_result = result.duplicate(true)
	_outcome = TIMELINE.outcome_for(_result)
	_duration = TIMELINE.duration_for(_outcome)
	if _built:
		_rebuild()
	else:
		_render()


## One step of the clock. Public so tests never need a viewport frame.
func advance(delta: float) -> void:
	if _done:
		return
	var before := _t
	_t = minf(_t + maxf(delta, 0.0), _duration)
	_audio_between(before, _t)
	_render()
	if _t >= _duration:
		_finish()


## Reproduces the frame at `t` exactly (screenshots, tests). Never emits `finished`.
func seek(t: float) -> void:
	_t = clampf(t, 0.0, _duration)
	_render()


func skip() -> void:
	if _done or _t < TIMELINE.SKIP_GRACE_S:
		return
	_done = true
	set_process(false)
	skipped.emit()


func is_done() -> bool:
	return _done


func clock() -> float:
	return _t


func outcome() -> StringName:
	return _outcome


func duration() -> float:
	return _duration


## The acta node, so a test can assert that the sheet is not visible in act one.
func acta_layer() -> Control:
	return _acta


func _finish() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if not _is_skip_event(event):
		return
	if _t < TIMELINE.SKIP_GRACE_S:
		return
	get_viewport().set_input_as_handled()
	skip()


## ESC, SPACE and ENTER all skip after the grace. Actions cover the input map; the key
## fallback keeps the rule true for raw key events in tests and embedded runs.
static func _is_skip_event(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		return true
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and key.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	return false


# --- Build ------------------------------------------------------------------


func _rebuild() -> void:
	# `setup()` may be called while the scene is already on screen. Free the tableau
	# immediately (children first) so a rebuild never leaves a duplicate acta behind.
	for child in get_children():
		remove_child(child)
		child.free()
	_stage = null
	_acta = null
	_paper = null
	_doc_title = null
	_headline = null
	_lines.clear()
	_footer = null
	_stamp = null
	_hint = null
	_veil = null
	_flash = null
	_vignette = null
	_plaque = null
	_clock = null
	_stability = null
	_bar = null
	_fx = null
	_washers.clear()
	_chute = null
	_pip = null
	_victory_sprites.clear()
	_burst = null
	_explosion = null
	_puffs.clear()
	_built = false
	_build()
	_render()


func _build() -> void:
	_built = true
	var background := ColorRect.new()
	background.name = "Background"
	background.color = Palette.SPACE_VOID
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	_stage = Node2D.new()
	_stage.name = "Room"
	_stage.z_index = 1
	add_child(_stage)
	_build_room()

	if _outcome == TIMELINE.OUTCOME_DEFEAT:
		var cold := ColorRect.new()
		cold.name = "ColdRoom"
		cold.color = Color(Palette.SPACE_VOID, 0.34)
		cold.set_anchors_preset(Control.PRESET_FULL_RECT)
		cold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cold.z_index = 2
		add_child(cold)

	_fx = Node2D.new()
	_fx.name = "RoomEffects"
	_fx.z_index = 3
	_fx.draw.connect(_draw_room_effects.bind(_fx))
	add_child(_fx)

	_build_plaque()
	_build_vignette()
	_build_acta()
	_build_flash()
	_build_audio()
	_build_hint()

	_veil = ColorRect.new()
	_veil.name = "Veil"
	_veil.color = Palette.SPACE_VOID
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.z_index = 100
	add_child(_veil)


func _build_room() -> void:
	var room := _still("env_room", &"bg", Vector2(640.0, 360.0), 1.0, _stage)
	if room != null and _outcome == TIMELINE.OUTCOME_DEFEAT:
		room.modulate = Color(0.68, 0.72, 0.84)

	var layout := RoomBuilder.layout()
	for belt: Dictionary in layout.get("belts", []):
		_belt_tiles(_stage, belt)
	for shredder: Dictionary in layout.get("shredders", []):
		var rect := RoomBuilder.rect_world(shredder)
		_still("env_shredder", &"idle", rect.get_center(), 1.0, _stage)

	var washers: Array = layout.get("washers", [])
	for index in range(washers.size()):
		var washer: Dictionary = washers[index]
		var rect := RoomBuilder.rect_world(washer)
		var at := rect.position + Vector2(rect.size.x * 0.5, rect.size.y)
		var broken := _outcome == TIMELINE.OUTCOME_DEFEAT and index == 0
		var anim: StringName = &"broken" if broken else &"idle"
		var sprite := _still("mach_washer", anim, at, 1.0, _stage)
		if sprite == null:
			continue
		if broken:
			_set_frame(sprite, "mach_washer", anim, 1)
		var stop_at := (
			TIMELINE.ACT_ONE_END_S + float(index) * TIMELINE.DRUM_STOP_STEP_S
			if _outcome == TIMELINE.OUTCOME_DEFEAT
			else INF
		)
		_washers.append({"sprite": sprite, "base": at, "stop": stop_at, "broken": broken})

	var chute := RoomBuilder.layout_rect("chute")
	_chute = _still("env_chute", &"closed", chute.get_center(), 1.0, _stage)
	_pip = _still(
		"char_pip",
		&"idle_down",
		RoomBuilder.player_spawn(),
		0.75 if _outcome == TIMELINE.OUTCOME_DEFEAT else 1.0,
		_stage
	)
	if _pip != null and _outcome == TIMELINE.OUTCOME_DEFEAT:
		_pip.modulate = Color(0.72, 0.76, 0.88)

	if _outcome == TIMELINE.OUTCOME_VICTORY:
		for entry: Dictionary in VICTORY_ITEMS:
			var sprite := _still(
				String(entry["id"]), StringName(entry["variant"]), CHUTE_CENTER, 1.0, _stage
			)
			if sprite != null:
				sprite.visible = false
				_victory_sprites.append(sprite)
		_burst = _still("fx_burst_perfect", &"play", CHUTE_CENTER, 1.0, _stage)
		if _burst != null:
			_burst.visible = false
	else:
		var broken_rect := RoomBuilder.rect_world(washers[0])
		_explosion = _still("fx_explosion", &"play", broken_rect.get_center(), 1.0, _stage)
		if _explosion != null:
			_explosion.visible = false
		for at: Vector2 in SMOKE_PUFFS:
			var puff := _still("fx_miss_puff", &"play", CRACK_ORIGIN + at, 1.0, _stage)
			if puff != null:
				puff.visible = false
				_puffs.append(puff)


func _build_plaque() -> void:
	_plaque = Control.new()
	_plaque.name = "Plaque"
	_plaque.z_index = 10
	_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plaque)

	var panel := UITheme.panel(PLAQUE, true)
	panel.name = "Panel"
	_plaque.add_child(panel)

	var caption := UITheme.label("TURNO 07 · RELOJ", UITheme.FONT_MICRO, Palette.METAL_1)
	caption.name = "Caption"
	caption.position = PLAQUE.position + Vector2(24.0, 10.0)
	_plaque.add_child(caption)

	_clock = UITheme.label("", UITheme.FONT_H1, Palette.METAL_4, true)
	_clock.name = "Clock"
	_clock.position = PLAQUE.position + Vector2(24.0, PLAQUE_CLOCK_Y - PLAQUE.position.y)
	_plaque.add_child(_clock)

	_stability = UITheme.label("", UITheme.FONT_SMALL, Palette.METAL_2)
	_stability.name = "Stability"
	_stability.position = (PLAQUE.position + Vector2(24.0, PLAQUE_STABILITY_Y - PLAQUE.position.y))
	_plaque.add_child(_stability)

	_bar = Control.new()
	_bar.name = "StabilityBar"
	_bar.position = PLAQUE_BAR.position
	_bar.size = PLAQUE_BAR.size
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_stability_bar.bind(_bar))
	_plaque.add_child(_bar)


func _build_vignette() -> void:
	_vignette = Control.new()
	_vignette.name = "Vignette"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.z_index = 20
	_vignette.draw.connect(_draw_vignette.bind(_vignette))
	add_child(_vignette)


func _build_acta() -> void:
	_acta = Control.new()
	_acta.name = "Acta"
	_acta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_acta.z_index = 30
	_acta.visible = false
	add_child(_acta)

	var shadow := ColorRect.new()
	shadow.name = "ActaShadow"
	shadow.color = Color(Palette.SPACE_VOID, 0.85)
	shadow.position = LETTER.position + Vector2(8.0, 8.0)
	shadow.size = LETTER.size
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_acta.add_child(shadow)

	_paper = TextureRect.new()
	_paper.name = "Paper"
	_paper.texture = INTRO.paper_texture()
	_paper.position = LETTER.position
	_paper.size = LETTER.size
	_paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper.stretch_mode = TextureRect.STRETCH_SCALE
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_acta.add_child(_paper)

	_add_acta_label(
		TIMELINE.LETTERHEAD,
		"Letterhead",
		Vector2(TEXT_X, LETTERHEAD_Y),
		UITheme.FONT_SMALL,
		Palette.METAL_1
	)
	_add_acta_label(
		TIMELINE.LETTERHEAD_SUB,
		"LetterheadSub",
		Vector2(TEXT_X, LETTERHEAD_SUB_Y),
		UITheme.FONT_MICRO,
		Palette.METAL_1
	)

	var rule := ColorRect.new()
	rule.name = "LetterheadRule"
	rule.color = Palette.FUNK_TEAL
	rule.position = Vector2(TEXT_X, RULE_Y)
	rule.size = Vector2(952.0, 2.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_acta.add_child(rule)

	_doc_title = _add_acta_label(
		"", "DocTitle", Vector2(TEXT_X, DOC_Y), UITheme.FONT_H1, Palette.METAL_0, true
	)
	_doc_title.size = Vector2(TEXT_W, 34.0)
	_headline = _add_acta_label(
		"", "Headline", Vector2(TEXT_X, HEADLINE_Y), UITheme.FONT_H2, Palette.SPACE_HAZE, true
	)
	_headline.size = Vector2(TEXT_W, 28.0)

	for index in range(TIMELINE.ACTA_LINE_COUNT):
		var line := _add_acta_label(
			"",
			"Line%d" % index,
			Vector2(TEXT_X, BODY_Y + float(index) * LINE_STEP),
			UITheme.FONT_BODY,
			Palette.SPACE_MID
		)
		line.size = Vector2(TEXT_W, LINE_STEP)
		_lines.append(line)

	_stamp = Control.new()
	_stamp.name = "Stamp"
	_stamp.position = STAMP_RECT.position
	_stamp.size = STAMP_RECT.size
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.draw.connect(_draw_stamp.bind(_stamp))
	_acta.add_child(_stamp)

	var plate_rule := ColorRect.new()
	plate_rule.name = "Perforation"
	plate_rule.color = Color(Palette.METAL_1, 0.55)
	plate_rule.position = Vector2(TEXT_X, PLATE_RULE_Y)
	plate_rule.size = Vector2(952.0, 2.0)
	plate_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_acta.add_child(plate_rule)

	_footer = _add_acta_label(
		"", "Footer", Vector2(TEXT_X, FOOTER_Y), UITheme.FONT_MICRO, Palette.METAL_1
	)


func _build_flash() -> void:
	_flash = ColorRect.new()
	_flash.name = "Flash"
	# The last second of the shift reads orange-red, not a clean hazard label.
	_flash.color = Palette.RED_2.lerp(Palette.HAZARD_ORANGE, 0.55)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.z_index = 50
	_flash.visible = false
	add_child(_flash)


func _build_hint() -> void:
	_hint = UITheme.label(TIMELINE.SKIP_HINT, UITheme.FONT_SMALL, Palette.METAL_1)
	_hint.name = "SkipHint"
	_hint.position = HINT_POS
	_hint.size = Vector2(HINT_W, 18.0)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.z_index = 60
	_hint.visible = false
	add_child(_hint)


func _build_audio() -> void:
	for id: String in [SFX_WOOSH, SFX_CLICK, SFX_DONE, SFX_CHIME, SFX_EXPLODE, SFX_ALARM]:
		var path := SFX_DIR + id + ".ogg"
		if not ResourceLoader.exists(path):
			continue
		var player := AudioStreamPlayer.new()
		player.name = "Sfx_%s" % id
		player.stream = load(path) as AudioStream
		player.volume_db = -18.0
		add_child(player)
		_audio[StringName(id)] = player


# --- Build helpers ----------------------------------------------------------


func _add_acta_label(
	text: String, node_name: String, at: Vector2, size: int, ink: Color, bold: bool = false
) -> Label:
	var node := UITheme.label(text, size, ink, bold)
	node.name = node_name
	node.position = at
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_acta.add_child(node)
	return node


func _still(id: String, anim: StringName, at: Vector2, extra: float, parent: Node2D) -> Sprite2D:
	var texture := SpriteSheet.frame_texture(id, anim, 0)
	if texture == null:
		return null
	var sprite := Sprite2D.new()
	sprite.name = "%s_%s" % [id, anim]
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -SpriteSheet.pivot(id)
	sprite.scale = Vector2.ONE * float(SpriteSheet.art_scale(id)) * extra
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = at
	parent.add_child(sprite)
	return sprite


## Swaps a still's frame without leaving the pixel grid (the sheet is already ×4).
func _set_frame(sprite: Sprite2D, id: String, anim: StringName, frame: int) -> void:
	if sprite == null:
		return
	var texture := SpriteSheet.frame_texture(id, anim, frame)
	if texture != null:
		sprite.texture = texture


func _belt_tiles(parent: Node2D, belt: Dictionary) -> void:
	var rect := RoomBuilder.rect_world(belt)
	var tile := 16.0 * float(Config.ART_SCALE)
	var horizontal := rect.size.x >= rect.size.y
	var length := rect.size.x if horizontal else rect.size.y
	var offset := 0.0
	while offset + tile <= length + 0.5:
		var at := rect.position + Vector2(tile * 0.5, tile * 0.5)
		if horizontal:
			at.x += offset
		else:
			at.y += offset
		_still("env_belt", &"scroll", at, 1.0, parent)
		offset += tile


# --- Frame ------------------------------------------------------------------


func _render() -> void:
	if not _built:
		return
	_stage.position = _drift()
	for index in range(_washers.size()):
		_render_washer(index)
	_render_chute()
	_render_victory_props()
	_render_defeat_props()
	_render_plaque()
	_render_acta()
	if _fx != null:
		_fx.queue_redraw()
	if _vignette != null:
		_vignette.queue_redraw()
	if _bar != null:
		_bar.queue_redraw()
	if _hint != null:
		_hint.visible = _t >= TIMELINE.SKIP_GRACE_S and not _done
	if _flash != null:
		_flash.visible = _outcome == TIMELINE.OUTCOME_DEFEAT and _t < FLASH_S
		_flash.modulate.a = _flash_alpha()
	if _veil != null:
		_veil.modulate.a = TIMELINE.fade_alpha(_t)


## Whole-pixel drift only. Reduce-motion pins the room perfectly still.
func _drift() -> Vector2:
	if _reduce_motion:
		return Vector2.ZERO
	return Vector2(
		roundf(sin(_t * TAU * DRIFT_X_HZ) * DRIFT_X_PX),
		roundf(sin(_t * TAU * DRIFT_Y_HZ + 1.3) * DRIFT_Y_PX)
	)


func _render_washer(index: int) -> void:
	var entry: Dictionary = _washers[index]
	var sprite := entry["sprite"] as Sprite2D
	if sprite == null:
		return
	var stop := float(entry["stop"])
	var stopped := _outcome == TIMELINE.OUTCOME_DEFEAT and _t >= stop
	var base: Vector2 = entry["base"]
	sprite.position = Vector2(base.x, base.y + (DRUM_SETTLE_PX if stopped else 0.0))
	if bool(entry["broken"]):
		return
	if _outcome == TIMELINE.OUTCOME_VICTORY:
		var frame := int(floor(_t * 2.0 + float(index))) % 2
		_set_frame(sprite, "mach_washer", &"idle", frame)
		sprite.modulate = Color.WHITE
	elif stopped:
		sprite.modulate = Color(0.55, 0.59, 0.74)
	else:
		sprite.modulate = Color(0.74, 0.78, 0.90)


func _render_chute() -> void:
	if _chute == null:
		return
	if _outcome == TIMELINE.OUTCOME_DEFEAT:
		_set_frame(_chute, "env_chute", &"closed", 0)
		return
	if _t < TIMELINE.ACT_ONE_END_S:
		_set_frame(_chute, "env_chute", &"closed", 0)
	elif _t < TIMELINE.ACT_ONE_END_S + 0.55:
		var frame := clampi(int((_t - TIMELINE.ACT_ONE_END_S) / 0.18), 0, 2)
		_set_frame(_chute, "env_chute", &"opening", frame)
	else:
		_set_frame(_chute, "env_chute", &"open", 0)


func _render_victory_props() -> void:
	if _outcome != TIMELINE.OUTCOME_VICTORY:
		return
	for index in range(_victory_sprites.size()):
		var sprite := _victory_sprites[index]
		var entry: Dictionary = VICTORY_ITEMS[index]
		var start := TIMELINE.ACT_ONE_END_S + float(entry["delay"])
		var progress := clampf((_t - start) / ITEM_RISE_S, 0.0, 1.0)
		sprite.visible = progress > 0.0 and progress < 1.0
		if not sprite.visible:
			continue
		sprite.position = _item_position(index, progress)
		sprite.modulate.a = 1.0 - progress * progress
	if _burst != null:
		var burst := clampf((_t - TIMELINE.ACT_ONE_END_S) / VICTORY_BURST_S, 0.0, 1.0)
		_burst.visible = burst > 0.0 and burst < 1.0
		_set_frame(_burst, "fx_burst_perfect", &"play", clampi(int(burst * 3.0), 0, 3))


func _item_position(index: int, progress: float) -> Vector2:
	var entry: Dictionary = VICTORY_ITEMS[index]
	return CHUTE_CENTER + Vector2(float(entry["dx"]), -12.0) - Vector2(0.0, progress * ITEM_RISE_PX)


func _render_defeat_props() -> void:
	if _outcome != TIMELINE.OUTCOME_DEFEAT:
		return
	if _explosion != null:
		var progress := clampf(_t / EXPLOSION_S, 0.0, 1.0)
		_explosion.visible = _t < EXPLOSION_S
		_set_frame(_explosion, "fx_explosion", &"play", clampi(int(progress * 5.0), 0, 5))
	for index in range(_puffs.size()):
		var puff := _puffs[index]
		var start := SMOKE_S + float(index) * 0.22
		var progress := clampf((_t - start) / 2.6, 0.0, 1.0)
		puff.visible = _t >= start and _t < TIMELINE.ACT_TWO_END_S + 0.2
		puff.position = CRACK_ORIGIN + SMOKE_PUFFS[index] - Vector2(0.0, progress * 34.0)
		puff.modulate.a = (1.0 - progress) * 0.8


func _render_plaque() -> void:
	if _clock == null or _stability == null:
		return
	_clock.text = TIMELINE.close_clock(_outcome, _result)
	if _outcome == TIMELINE.OUTCOME_DEFEAT:
		_stability.text = "ESTABILIDAD 0%"
		_bar_ratio = 0.0
	else:
		var stability := clampi(int(round(float(_result.get("stability", 0.0)))), 0, 100)
		_stability.text = "ESTABILIDAD %d%%" % stability
		_bar_ratio = float(stability) / 100.0


func _render_acta() -> void:
	if _acta == null:
		return
	_acta.visible = TIMELINE.acta_visible(_t)
	if not _acta.visible:
		return
	var offset := (1.0 - _ease_out(TIMELINE.acta_rise(_t))) * 720.0
	var nudge := _stamp_nudge()
	_acta.position = Vector2(0.0, roundf(offset) + nudge)
	_doc_title.text = TIMELINE.doc_title(_outcome)
	_headline.text = TIMELINE.headline(_outcome)
	var body := TIMELINE.acta_lines(_outcome, _result)
	for index in range(_lines.size()):
		var label := _lines[index]
		var alpha := TIMELINE.line_alpha(_t, index)
		label.text = body[index] if index < body.size() else ""
		label.visible = alpha > 0.0
		label.modulate.a = alpha
	_footer.text = TIMELINE.footer(_result)
	_footer.visible = _t >= TIMELINE.ACTA_TEXT_START_S and _footer.text != ""
	var stamp_alpha := TIMELINE.stamp_alpha(_t)
	_stamp.visible = stamp_alpha > 0.0
	_stamp.modulate.a = stamp_alpha
	if _stamp != null:
		_stamp.queue_redraw()


## Two whole-pixel jolts after the stamp lands; reduce-motion keeps the paper still.
func _stamp_nudge() -> int:
	if _reduce_motion or _t < TIMELINE.STAMP_S:
		return 0
	var age := _t - TIMELINE.STAMP_S
	if age < 0.06:
		return 2
	if age < 0.12:
		return -1
	return 0


static func _ease_out(value: float) -> float:
	return 1.0 - pow(1.0 - clampf(value, 0.0, 1.0), 3.0)


func _flash_alpha() -> float:
	return clampf(1.0 - _t / FLASH_S, 0.0, 1.0)


# --- Drawing ----------------------------------------------------------------


func _draw_stability_bar(node: Control) -> void:
	var ink := Palette.CLEAN_GREEN
	if _bar_ratio < 0.6:
		ink = Palette.YEL_3
	if _bar_ratio < 0.35:
		ink = Palette.HAZARD_ORANGE
	UITheme.draw_segments(
		node, Rect2(Vector2.ZERO, node.size), _bar_ratio, 12, ink, Palette.SPACE_MID, 2.0
	)


func _draw_vignette(node: Control) -> void:
	var size := node.size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	for band in range(5):
		var alpha := 0.035 + 0.026 * float(band)
		var inset := 30.0 + float(band) * 22.0
		var ink := Color(Palette.SPACE_VOID, alpha)
		node.draw_rect(Rect2(0.0, 0.0, size.x, inset), ink)
		node.draw_rect(Rect2(0.0, size.y - inset, size.x, inset), ink)
		node.draw_rect(Rect2(0.0, 0.0, inset, size.y), ink)
		node.draw_rect(Rect2(size.x - inset, 0.0, inset, size.y), ink)


func _draw_room_effects(node: Node2D) -> void:
	if _outcome == TIMELINE.OUTCOME_VICTORY:
		_draw_victory_effects(node)
	else:
		_draw_defeat_effects(node)


func _draw_victory_effects(node: Node2D) -> void:
	var pulse := 0.55 + (0.20 * absf(sin(TAU * _t / 1.8)) if not _reduce_motion else 0.0)
	node.draw_arc(CHUTE_CENTER, 44.0, 0.0, TAU, 48, Color(Palette.FUNK_CYAN, pulse), 2.0)
	node.draw_arc(CHUTE_CENTER, 58.0, 0.0, TAU, 48, Color(Palette.FUNK_TEAL, pulse * 0.55), 1.0)
	# The burst and the sparkle dots are particles: reduce-motion keeps the beacon ring
	# and the item silhouettes, never the debris.
	if _reduce_motion:
		return
	if _t >= TIMELINE.ACT_ONE_END_S:
		var burst := clampf((_t - TIMELINE.ACT_ONE_END_S) / VICTORY_BURST_S, 0.0, 1.0)
		if burst < 1.0:
			var radius := 30.0 + burst * 92.0
			node.draw_arc(
				CHUTE_CENTER,
				radius,
				0.0,
				TAU,
				64,
				Color(Palette.FUNK_MAGENTA, (1.0 - burst) * 0.85),
				3.0
			)
	for index in range(_victory_sprites.size()):
		if not _victory_sprites[index].visible:
			continue
		var entry: Dictionary = VICTORY_ITEMS[index]
		var start := TIMELINE.ACT_ONE_END_S + float(entry["delay"])
		var progress := clampf((_t - start) / ITEM_RISE_S, 0.0, 1.0)
		var at := _item_position(index, progress)
		for spark in range(SPARKLE_PER_ITEM):
			var angle := TAU * float(spark) / float(SPARKLE_PER_ITEM) + float(index)
			var offset := Vector2(cos(angle), sin(angle)) * (14.0 + progress * 22.0)
			var alpha := (1.0 - progress) * 0.9
			node.draw_rect(Rect2(at + offset, Vector2(3.0, 3.0)), Color(Palette.CLEAN_GREEN, alpha))
	if _t < TIMELINE.ACT_ONE_END_S:
		for step in range(3):
			var radius := 82.0 + float(step) * 16.0 + 6.0 * sin(TAU * _t / 2.4)
			node.draw_arc(
				CHUTE_CENTER,
				radius,
				0.0,
				TAU,
				48,
				Color(Palette.FUNK_CYAN, 0.10 + 0.04 * float(step)),
				1.0
			)


func _draw_defeat_effects(node: Node2D) -> void:
	_draw_crack(node)
	_draw_wall_lamp(node)
	if _reduce_motion:
		return
	for index in range(SMOKE_PUFFS.size()):
		var start := SMOKE_S + float(index) * 0.22
		if _t < start or _t >= TIMELINE.ACT_TWO_END_S:
			continue
		var progress := clampf((_t - start) / 2.6, 0.0, 1.0)
		var at := CRACK_ORIGIN + SMOKE_PUFFS[index] - Vector2(0.0, progress * 34.0)
		for mote in range(4):
			var offset := Vector2(float(mote * 7 - 10), float((mote % 2) * 5))
			node.draw_rect(
				Rect2(at + offset, Vector2(3.0, 3.0)),
				Color(Palette.METAL_1, (1.0 - progress) * 0.45)
			)


func _draw_crack(node: Node2D) -> void:
	var progress := clampf((_t - CRACK_START_S) / (CRACK_END_S - CRACK_START_S), 0.0, 1.0)
	if progress <= 0.0:
		return
	var shown := ceili(progress * float(CRACK_SEGMENTS.size()))
	for index in range(shown):
		var segment: Array = CRACK_SEGMENTS[index]
		var from: Vector2 = CRACK_ORIGIN + (segment[0] as Vector2)
		var to: Vector2 = CRACK_ORIGIN + (segment[1] as Vector2)
		node.draw_line(from, to, Palette.SPACE_VOID, 4.0)
		node.draw_line(from, to, Palette.METAL_0, 2.0)
		if index % 3 == 0:
			node.draw_line(from, to, Color(Palette.HAZARD_ORANGE, 0.55), 1.0)


func _draw_wall_lamp(node: Node2D) -> void:
	var lit := 0.0
	if _t < LAMP_OUT_S:
		lit = 1.0 - clampf((_t - (LAMP_OUT_S - 0.25)) / 0.25, 0.0, 1.0)
	node.draw_rect(Rect2(LAMP_AT, Vector2(10.0, 4.0)), Palette.METAL_1)
	node.draw_rect(Rect2(LAMP_AT + Vector2(2.0, 4.0), Vector2(6.0, 8.0)), Palette.METAL_2)
	if lit > 0.0:
		node.draw_rect(
			Rect2(LAMP_AT + Vector2(-18.0, 12.0), Vector2(46.0, 12.0)),
			Color(Palette.YEL_3, 0.10 * lit)
		)
		node.draw_rect(
			Rect2(LAMP_AT + Vector2(-10.0, 12.0), Vector2(30.0, 6.0)),
			Color(Palette.YEL_3, 0.18 * lit)
		)


func _draw_stamp(node: Control) -> void:
	var ink := Palette.FUNK_TEAL if _outcome == TIMELINE.OUTCOME_VICTORY else Palette.HAZARD_ORANGE
	node.draw_rect(Rect2(Vector2.ZERO, node.size), Color(ink, 0.08))
	node.draw_rect(Rect2(Vector2.ZERO, node.size), ink, false, 4.0)
	node.draw_rect(Rect2(Vector2(6.0, 6.0), node.size - Vector2(12.0, 12.0)), ink, false, 1.0)
	var font := UITheme.font_bold()
	var text := TIMELINE.stamp_text(_outcome)
	# `NO CONFORME` is wider than `CONFORME`: shrink until the word fits inside the frame
	# instead of letting the border eat the final letter.
	var stamp_size := UITheme.FONT_H1
	while (
		stamp_size > UITheme.FONT_BODY
		and (
			font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, stamp_size).x
			> node.size.x - 28.0
		)
	):
		stamp_size -= 2
	node.draw_string(
		font, Vector2(0.0, 46.0), text, HORIZONTAL_ALIGNMENT_CENTER, node.size.x, stamp_size, ink
	)
	node.draw_string(
		font,
		Vector2(0.0, 70.0),
		"CHC · TURNO 07",
		HORIZONTAL_ALIGNMENT_CENTER,
		node.size.x,
		UITheme.FONT_MICRO,
		Color(ink, 0.85)
	)


# --- Audio ------------------------------------------------------------------


func _audio_between(before: float, after: float) -> void:
	if after <= before:
		return
	_play_mark(&"explode", 0.0)
	_play_mark(&"alarm", TIMELINE.ACT_ONE_END_S)
	_play_mark(&"chime", TIMELINE.ACT_ONE_END_S + 0.2)
	_play_mark(&"paper", TIMELINE.ACT_TWO_END_S)
	_play_mark(&"stamp", TIMELINE.STAMP_S)


func _play_mark(mark: StringName, at: float) -> void:
	if _audio_marks.get(mark, false):
		return
	if _t < at:
		return
	_audio_marks[mark] = true
	if _outcome == TIMELINE.OUTCOME_VICTORY:
		if mark == &"explode" or mark == &"alarm":
			return
	else:
		if mark == &"chime" or mark == &"stamp":
			return
	match mark:
		&"paper":
			_play(SFX_WOOSH, -13.0, 0.74)
		&"stamp":
			_play(SFX_CLICK, -7.0, 0.70)
			_play(SFX_DONE, -18.0, 0.86)
		&"chime":
			_play(SFX_CHIME, -12.0, 1.0)
		&"explode":
			_play(SFX_EXPLODE, -17.0, 0.92)
		&"alarm":
			_play(SFX_ALARM, -21.0, 0.90)


func _play(id: String, volume_db: float, pitch: float) -> void:
	var player := _audio.get(StringName(id)) as AudioStreamPlayer
	if player == null or player.stream == null:
		return
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


# --- CLI --------------------------------------------------------------------


func _apply_cli() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--outro="):
			var value := argument.trim_prefix("--outro=")
			if value == "defeat":
				_result = PREVIEW_DEFEAT.duplicate(true)
			elif value == "victory":
				_result = preview_result.duplicate(true)
			_outcome = TIMELINE.outcome_for(_result)
			_duration = TIMELINE.duration_for(_outcome)
			continue
		if argument.begins_with("--outro-time="):
			var at := float(argument.trim_prefix("--outro-time="))
			seek(at)


func _has_cli_time() -> bool:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--outro-time="):
			return true
	return false
