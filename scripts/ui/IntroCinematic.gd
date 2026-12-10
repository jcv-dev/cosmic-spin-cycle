extends Control
## Vesta's letter — "Lavandería al Borde del Vacío" (docs/LORE.md §1–§8, D068).
##
## Not a film. A shift note the player reads at their own pace: eight pages, each one a
## pinned photograph of the real game art next to a column of Vesta's manual prose, closed
## with her signature. **Nothing advances on its own.** `forward` turns the page, `back`
## turns it back, `skip` closes the letter. There is no automatic clock anywhere in this
## file except the typewriter and the idle motion of the photographs.
##
## The words and the typing curve are `CinematicTimeline` (pure, tested); this file is the
## picture: the generated paper, the photograph frame with its own `Camera2D`, the page tabs
## and the turn animation. Everything is a function of the page state (`_page`, `_page_time`,
## `_turn_t`), so `seek_page(n)` reproduces a page exactly for the shot harness and the tests.
##
## Inputs: ESPACIO/ENTER/→/click = forward, ← = back, ESC = close the letter. On the last
## page, forward emits `finished`; ESC always emits `skipped`. `SKIP_GRACE_S` keeps the press
## that opened the letter from also turning page one.

signal finished
signal skipped

const TIMELINE := preload("res://scripts/logic/CinematicTimeline.gd")

## One stage group per shot id. The order must match `CinematicTimeline.SHOTS`; a test
## asserts the two lists are identical so content and picture can never drift apart.
const COMPOSITION_IDS: Array[StringName] = [
	&"fabric", &"grime", &"branch", &"note", &"beat", &"operator", &"delivery", &"turn"
]

## The pinned photograph: which world point the camera centres on, and its zoom. Zoom is
## also the world→screen factor, so ×4 art scale stays an integer (0.5→2, 0.75→3, 1.0→4
## screen px per art px): photographs must not shimmer either.
const PHOTO: Dictionary = {
	&"fabric": [Vector2(640.0, 330.0), 0.5],
	&"grime": [Vector2(640.0, 344.0), 0.75],
	&"branch": [Vector2(640.0, 350.0), 0.5],
	&"note": [Vector2(640.0, 330.0), 0.75],
	&"beat": [Vector2(640.0, 300.0), 1.0],
	&"operator": [Vector2(640.0, 410.0), 1.0],
	&"delivery": [Vector2(640.0, 436.0), 1.0],
	&"turn": [Vector2(640.0, 300.0), 0.75],
}

## The sheet. 1040×592 px, drawn from a 260×148 art texture so the paper is pixel art too.
const LETTER := Rect2(120.0, 64.0, 1040.0, 592.0)
const PAPER_ART := Vector2i(260, 148)
const TEXT_X := 160.0
const TEXT_W := 500.0
const PAGE_Y := 160.0
const HEADLINE_Y := 186.0
const BODY_Y := 226.0
const LINE_STEP := 26.0
const SIGN_Y := 344.0
const PHOTO_RECT := Rect2(708.0, 166.0, 412.0, 366.0)
const PHOTO_INSET := 2
const TEAR_Y := 566.0
const HINT_POS := Vector2(160.0, 596.0)
const TABS_X := 1128.0
const TABS_Y := 190.0
const TABS_STEP := 16.0

## The rhythm shot: ring, reticle and grade row. One set of constants so the ring can never
## grow into the words.
const BEAT_CENTER := Vector2(640.0, 246.0)
const BEAT_RING_MAX := 196.0
const BEAT_RING_MIN := 92.0
const BEAT_GRADES_Y := 462.0
## The operator shot: where the held world sits and how wide the glove ring is.
## The three worlds of shot 2 (sheet, variant, pivot position, art size, zoom). The rim the
## dust collects on is `art_size × ART_SCALE × zoom / 2`, so the drawer and the sprites cannot
## drift apart.
const GRIME_WORLDS: Array[Dictionary] = [
	{
		"id": &"item_rocky",
		"variant": &"red_solid",
		"at": Vector2(500.0, 360.0),
		"art": 16.0,
		"zoom": 2.0
	},
	{
		"id": &"item_moon",
		"variant": &"blue_ringed",
		"at": Vector2(640.0, 340.0),
		"art": 16.0,
		"zoom": 2.5
	},
	{
		"id": &"item_sock",
		"variant": &"yellow_spotted",
		"at": Vector2(780.0, 360.0),
		"art": 16.0,
		"zoom": 2.5
	},
]
const GLOVE_CENTER := Vector2(760.0, 348.0)
const GLOVE_RADIUS := 96.0
## The arrival (D069/D071): Pip walks to the desk, reads five dialogue boxes, then the
## letter rises from the bottom of the frame. After the last page the job is his: one more
## box, then he leaves the screen. The only automatic clock is the arrival itself.
const PRELUDE_FADE_IN_S := 0.30
const PRELUDE_RUN_END_S := 1.70
const LETTER_RISE_S := 0.65
const LETTER_CLOSE_S := 0.50
const EXIT_S := 1.80
const PRELUDE_HINT := "ESPACIO CONTINUAR · ESC SALTAR"
const DIALOGUE_HINT := "ESPACIO CONTINUAR · ESC SALTAR"
const DIALOGUE_SPEAKER := "PIP"
const DIALOGUE_RECT := Rect2(210.0, 546.0, 860.0, 148.0)
## Pip's walk-in, in screen px. He comes from off-frame right and stops at the desk.
const PIP_ENTRY_X := 1420.0
const PIP_STOP_X := 764.0
const PIP_LEAVE_X := -180.0
const PIP_FEET_Y := 644.0
const PIP_ZOOM := 2.5
## The folded note he picks up, on the desk.
const DESK_AT := Vector2(560.0, 520.0)
const CARD_AT := Vector2(560.0, 446.0)
const CARD_SIZE := Vector2(84.0, 46.0)
const CARD_LIFT := 18.0
const DESK_TOP_Y := 372.0
## Menu ambient tempo (the phase-1 stem the title screen plays).
const AMBIENT_BPM := 105.0
## The first press cannot skip: the click that started the letter must not eat page one.
const SKIP_GRACE_S := 0.6
## One press = one page, never two (key repeat and double clicks included).
const TURN_COOLDOWN_S := 0.22
## Page-turn slide duration.
const TURN_S := 0.28
## How far the incoming photograph slides up from.
const TURN_SLIDE_PX := 26.0
## The opening veil is the only automatic fade in the whole letter.
const OPEN_FADE_S := 0.45
## Seconds of page-local motion (dust settling, the new star climbing).
const PAGE_MOTION_S := 3.0
## Seconds of page-local motion that marks the page as "read enough" for QA.
const QA_TYPED_TIME := 40.0
const HINT_FORWARD := "ESPACIO PASAR PÁGINA · ← VOLVER · ESC SALTAR"
const HINT_LAST := "ESPACIO CERRAR LA CARTA · ← VOLVER · ESC SALTAR"
const SIGNATURE := "— VESTA. YA ME FUI. CUMPLA."
const LETTERHEAD := "COOPERATIVA IMPERIAL DE HIGIENE CÓSMICA"
const LETTERHEAD_SUB := "DIRECCIÓN IMPERIAL · SUCURSAL BORDE DEL VACÍO"

var _page := 0
var _page_time := 0.0
var _time := 0.0
var _turn_t := 1.0
var _turn_dir := 1
var _done := false
var _reduce_motion := false
var _stage: Node2D
var _actors: Dictionary = {}
var _motes: Array[Dictionary] = []
var _drawers: Array[CanvasItem] = []
var _camera: Camera2D
var _photo: TextureRect
var _paper: TextureRect
var _kicker: Label
var _headline: Label
var _lines: Array[Label] = []
var _signature: Label
var _hint: Label
var _tabs: Control
var _veil: ColorRect
var _prelude_stage: Node2D
var _pip: AnimatedSprite2D
var _card: Control
var _prelude_hint: Label
var _phase: StringName = &"arrive"
var _prelude_t := 0.0
var _book_t := 1.0
var _exit_t := 0.0
var _dialogue_index := 0
var _dialogue_layer: Control
var _dialogue_text: Label
var _dialogue_name: Label
var _dialogue_hint: Label
var _letter_layer: Control
## How many children were added before the letter, so the prelude can toggle as a block.
var _prelude_children := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reduce_motion = Settings.reduce_motion
	_seed_motes()
	_build_desk()
	_build_dialogue()
	_prelude_children = get_child_count()
	_build_letter()
	_build_photo()
	UITheme.wire_audio(self)
	if _reduce_motion:
		_begin_dialogue()
	_seek_from_cli()
	render()


func _process(delta: float) -> void:
	advance(delta)


## One step of the letter's clock. Public so tests can step it without a viewport frame.
func advance(delta: float) -> void:
	if _done:
		return
	_time += delta
	match _phase:
		&"arrive":
			_prelude_t += delta
			if _prelude_t >= PRELUDE_RUN_END_S:
				_begin_dialogue()
		&"opening":
			_book_t = minf(1.0, _book_t + delta / LETTER_RISE_S)
			if _book_t >= 1.0:
				_enter_letter()
		&"letter":
			_page_time += delta
		&"closing":
			_book_t = maxf(0.0, _book_t - delta / LETTER_CLOSE_S)
			if _book_t <= 0.0:
				_begin_farewell()
		&"exit":
			_exit_t += delta
			if _exit_t >= EXIT_S:
				_finish()
		_:
			pass
	_turn_t = minf(1.0, _turn_t + delta / TURN_S)
	render()


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed("ui_cancel"):
		if _time < SKIP_GRACE_S:
			return
		get_viewport().set_input_as_handled()
		skip()
		return
	if event.is_action_pressed("ui_left"):
		back()
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_right"):
		forward()
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			forward()


# --- Public API (App, tests and the shot harness) ---------------------------


## Current page index (0-based).
func current_page() -> int:
	return _page


## Seconds on the current page.
func page_clock() -> float:
	return _page_time


func is_done() -> bool:
	return _done


## Next page, or the end of the letter on the last one.
func forward() -> void:
	if _done:
		return
	match _phase:
		&"arrive":
			_begin_dialogue()
		&"dialogue":
			_advance_dialogue()
		&"farewell":
			_begin_exit()
		&"letter":
			if _page_time < TURN_COOLDOWN_S:
				return
			if _page >= TIMELINE.page_count() - 1:
				_begin_closing()
				return
			_turn(1)
		_:
			pass


## Previous page. Page one has no back, so ← does nothing there.
func back() -> void:
	if _done or _phase != &"letter":
		return
	if _page_time < TURN_COOLDOWN_S:
		return
	if _page <= 0:
		return
	_turn(-1)


## Closes the letter early.
func skip() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	skipped.emit()


## Jumps straight to a page, fully typed (QA, screenshots, tests).
func seek_page(index: int) -> void:
	if _phase != &"letter":
		_enter_letter()
	_page = clampi(index, 0, TIMELINE.page_count() - 1)
	_page_time = QA_TYPED_TIME
	_turn_t = 1.0
	render()


## `arrive` while Pip walks in, `dialogue` while he reads the offer, `opening` while the
## sheet rises, `letter` once the pages are readable, `closing` when he finishes, `farewell`
## for his last line and `exit` while he walks off screen.
func phase() -> StringName:
	return _phase


## Index of the visible arrival dialogue box.
func dialogue_index() -> int:
	return _dialogue_index


## Text of the visible arrival dialogue box (the farewell has its own phase).
func dialogue_line() -> String:
	return TIMELINE.dialogue_line(_dialogue_index)


## True once the letter's last page has been closed and Pip has not left yet.
func is_reading_done() -> bool:
	return _phase == &"farewell" or _phase == &"exit"


## The prelude clock, in seconds since the desk appeared.
func prelude_clock() -> float:
	return _prelude_t


## Leaves the arrival animation and starts reading page one (idempotent).
func _begin_dialogue() -> void:
	_phase = &"dialogue"
	_prelude_t = PRELUDE_RUN_END_S
	_dialogue_index = 0
	render()


func _advance_dialogue() -> void:
	if _dialogue_index + 1 < TIMELINE.dialogue_count():
		_dialogue_index += 1
		render()
		return
	_begin_opening()


func _begin_opening() -> void:
	_phase = &"opening"
	_book_t = 0.0
	_page = 0
	_page_time = 0.0
	_turn_t = 1.0
	_turn_dir = 1
	_card.visible = false
	if _reduce_motion:
		_enter_letter()
		return
	render()


func _enter_letter() -> void:
	if _phase == &"letter":
		return
	_phase = &"letter"
	_book_t = 1.0
	_page = 0
	_page_time = 0.0
	_turn_t = 1.0
	_turn_dir = 1
	_card.visible = false
	render()


func _begin_closing() -> void:
	_phase = &"closing"
	_book_t = 1.0
	if _reduce_motion:
		_begin_farewell()
		return
	render()


func _begin_farewell() -> void:
	_phase = &"farewell"
	_book_t = 0.0
	_dialogue_index = 0
	render()


func _begin_exit() -> void:
	_phase = &"exit"
	_exit_t = 0.0
	if _reduce_motion:
		_finish()
		return
	render()


## Stage group of a shot id, or null when the id is unknown.
func stage_group(id: StringName) -> Node2D:
	return _actors.get(id) as Node2D


func _finish() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	finished.emit()


func _turn(direction: int) -> void:
	_page = clampi(_page + direction, 0, TIMELINE.page_count() - 1)
	_page_time = 0.0
	_turn_t = 0.0 if not _reduce_motion else 1.0
	_turn_dir = direction
	render()


# --- Frame ------------------------------------------------------------------


## Draws the current frame: the desk stage, the dialogue box, or the rising letter.
func render() -> void:
	var letter_visible := _phase in [&"opening", &"letter", &"closing"]
	_set_letter_visible(letter_visible)
	var prelude_visible := _phase != &"letter"
	if _prelude_stage != null:
		_prelude_stage.visible = prelude_visible
	if _card != null:
		_card.visible = prelude_visible and (_phase == &"arrive" or _phase == &"dialogue")
	if _prelude_hint != null:
		_prelude_hint.visible = _phase == &"arrive"
	_render_dialogue()
	if letter_visible:
		_render_photo()
		_render_captions()
		_render_hint()
	if _hint != null:
		_hint.visible = _phase == &"letter"
	if _phase != &"letter":
		_render_prelude()
	if _letter_layer != null:
		_letter_layer.position = Vector2(0.0, _letter_offset())
	if _tabs != null:
		_tabs.queue_redraw()
	for drawer: CanvasItem in _drawers:
		drawer.queue_redraw()
	if _veil != null:
		if _phase == &"arrive":
			_veil.modulate.a = clampf(1.0 - _prelude_t / PRELUDE_FADE_IN_S, 0.0, 1.0)
		else:
			_veil.modulate.a = 0.0


## The sheet starts below the frame and slides to its resting place (and back on close).
func _letter_offset() -> float:
	if _phase == &"letter":
		return 0.0
	if _phase == &"opening" or _phase == &"closing":
		return (1.0 - _ease_out(_book_t)) * 720.0
	return 720.0


## Shows or hides everything that belongs to the letter (the prelude nodes are the ones
## built before `_prelude_children`).
func _set_letter_visible(value: bool) -> void:
	var children := get_children()
	for index in range(_prelude_children, children.size()):
		var node := children[index] as CanvasItem
		if node != null and node != _veil:
			node.visible = value


## Pip walks in, waits at the desk and, once the letter is closed, walks off. The exit is
## not reachable from `arrive` or `letter`: the character does not move until the read is
## over (D071).
func _render_prelude() -> void:
	if _pip == null:
		return
	var x := PIP_STOP_X
	var alpha := 1.0
	var face_left := true
	var anim: StringName = &"idle_side"
	if _phase == &"arrive":
		var walk := clampf(_prelude_t / PRELUDE_RUN_END_S, 0.0, 1.0)
		x = lerpf(PIP_ENTRY_X, PIP_STOP_X, _ease_out(walk))
		anim = &"run_side"
	elif _phase == &"exit":
		x = lerpf(PIP_STOP_X, PIP_LEAVE_X, clampf(_exit_t / EXIT_S, 0.0, 1.0))
		anim = &"run_side"
	_pip.position = Vector2(roundf(x), PIP_FEET_Y)
	_pip.flip_h = face_left
	_pip.modulate.a = alpha
	_play_if(anim)
	if _prelude_hint != null:
		_prelude_hint.modulate.a = 0.75 + 0.25 * absf(sin(_time * 2.0 * PI / 2.0))


## Switches Pip's animation only when it actually changes (avoids restarting the loop).
func _play_if(anim: StringName) -> void:
	if _pip == null or _pip.sprite_frames == null:
		return
	if not _pip.sprite_frames.has_animation(anim) or _pip.animation == anim:
		return
	_pip.play(anim)


func _render_photo() -> void:
	var id := TIMELINE.id_of(_page)
	_show_group(id)
	if _camera != null:
		var setup: Array = PHOTO.get(id, [Vector2(640.0, 360.0), 1.0])
		_camera.position = setup[0]
		_camera.zoom = Vector2.ONE * float(setup[1])
	if _photo != null:
		# The incoming photograph slides up and settles; reduce-motion just swaps it.
		var slide := (1.0 - _ease_out(_turn_t)) * TURN_SLIDE_PX * float(_turn_dir)
		_photo.position = PHOTO_RECT.position + Vector2(PHOTO_INSET, PHOTO_INSET + slide)
		_photo.modulate.a = _turn_t if not _reduce_motion else 1.0


func _render_captions() -> void:
	if _kicker != null:
		_kicker.text = TIMELINE.kicker_of(_page)
	var typed_slots := TIMELINE.full_slots_of(_page, _page_time, _reduce_motion)
	_render_slot(_headline, 0, typed_slots, Palette.SPACE_HAZE)
	for index in range(_lines.size()):
		_render_slot(_lines[index], index + 1, typed_slots, Palette.METAL_0)
	if _signature != null:
		# Vesta signs once the last page is read, not while it is still typing.
		_signature.visible = (
			TIMELINE.has_signature(_page) and TIMELINE.typed_out(_page, _page_time, _reduce_motion)
		)


## One caption slot: the typed substring, hidden while empty, dimmed until it finishes.
func _render_slot(label: Label, slot: int, typed_slots: int, ink: Color) -> void:
	if label == null:
		return
	var text := TIMELINE.typed_slot_of(_page, slot, _page_time, _reduce_motion)
	label.text = text
	label.visible = text != ""
	var settled := slot < typed_slots or _reduce_motion
	label.add_theme_color_override("font_color", ink if settled else Color(ink, 0.55))


func _render_hint() -> void:
	if _hint == null:
		return
	var last := _page >= TIMELINE.page_count() - 1
	_hint.text = HINT_LAST if last else HINT_FORWARD
	var typed := TIMELINE.typed_out(_page, _page_time, _reduce_motion)
	if typed:
		var beat := 60.0 / AMBIENT_BPM
		_hint.modulate.a = 0.75 + 0.25 * absf(sin(_time / (beat * 2.0) * PI))
	else:
		_hint.modulate.a = 0.45


## One dialogue box at a time: the arrival's five lines, then Pip's single farewell line.
func _render_dialogue() -> void:
	if _dialogue_layer == null:
		return
	var open := _phase == &"dialogue" or _phase == &"farewell"
	_dialogue_layer.visible = open
	if not open:
		return
	if _phase == &"farewell":
		_dialogue_text.text = TIMELINE.farewell_line()
	else:
		_dialogue_text.text = TIMELINE.dialogue_line(_dialogue_index)
	_dialogue_name.text = DIALOGUE_SPEAKER
	_dialogue_hint.text = DIALOGUE_HINT
	_dialogue_hint.modulate.a = 0.65 + 0.35 * absf(sin(_time * 2.0 * PI / 1.6))


func _ease_out(value: float) -> float:
	return 1.0 - pow(1.0 - clampf(value, 0.0, 1.0), 3.0)


# --- Build: desk, paper, text column ----------------------------------------


func _build_desk() -> void:
	var background := ColorRect.new()
	background.name = "Background"
	background.color = Palette.SPACE_VOID
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var dust := Control.new()
	dust.name = "Dust"
	dust.set_anchors_preset(Control.PRESET_FULL_RECT)
	dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dust)
	dust.draw.connect(_draw_dust.bind(dust))
	_drawers.append(dust)

	var desk := Control.new()
	desk.name = "Desk"
	desk.set_anchors_preset(Control.PRESET_FULL_RECT)
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk.draw.connect(_draw_desk.bind(desk))
	add_child(desk)
	_drawers.append(desk)

	_prelude_stage = Node2D.new()
	_prelude_stage.name = "Prelude"
	_prelude_stage.z_index = 2
	add_child(_prelude_stage)

	# The desk, then the note on it, then Pip: siblings draw in tree order, so the note lies
	# on the table and Pip stands in front of both. No z_index fiddling needed.
	_still(&"env_desk", &"idle", DESK_AT, 1.0, _prelude_stage)

	_card = Control.new()
	_card.name = "Note"
	_card.position = CARD_AT - CARD_SIZE * 0.5
	_card.size = CARD_SIZE
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card.bind(_card))
	_prelude_stage.add_child(_card)
	_drawers.append(_card)

	_pip = _animated(
		&"char_pip", &"run_side", Vector2(PIP_ENTRY_X, PIP_FEET_Y), PIP_ZOOM, _prelude_stage
	)
	if _pip != null:
		_pip.name = "Pip"

	_prelude_hint = _add_label(
		PRELUDE_HINT, "PreludeHint", Vector2(96.0, 690.0), UITheme.FONT_SMALL, Palette.METAL_1
	)
	_prelude_hint.z_index = 4


## The arrival dialogue: one box per line, advanced by the player. It sits above the desk
## but below the veil, so the letter can rise over it without a second overlay.
func _build_dialogue() -> void:
	_dialogue_layer = Control.new()
	_dialogue_layer.name = "Dialogue"
	_dialogue_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialogue_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.z_index = 20
	_dialogue_layer.visible = false
	add_child(_dialogue_layer)

	var panel := UITheme.panel(DIALOGUE_RECT, true)
	panel.name = "Box"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.add_child(panel)

	var accent := ColorRect.new()
	accent.name = "SpeakerTick"
	accent.color = Palette.FUNK_CYAN
	accent.position = DIALOGUE_RECT.position + Vector2(0.0, 18.0)
	accent.size = Vector2(4.0, 38.0)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.add_child(accent)

	_dialogue_name = UITheme.label(DIALOGUE_SPEAKER, UITheme.FONT_LABEL, Palette.FUNK_CYAN, true)
	_dialogue_name.name = "Speaker"
	_dialogue_name.position = DIALOGUE_RECT.position + Vector2(24.0, 16.0)
	_dialogue_layer.add_child(_dialogue_name)

	_dialogue_text = UITheme.label("", UITheme.FONT_BODY, Palette.METAL_4)
	_dialogue_text.name = "Text"
	_dialogue_text.position = DIALOGUE_RECT.position + Vector2(24.0, 38.0)
	_dialogue_text.size = Vector2(DIALOGUE_RECT.size.x - 48.0, 76.0)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_layer.add_child(_dialogue_text)

	_dialogue_hint = UITheme.label(DIALOGUE_HINT, UITheme.FONT_SMALL, Palette.METAL_1)
	_dialogue_hint.name = "ContinueHint"
	_dialogue_hint.position = (DIALOGUE_RECT.position + DIALOGUE_RECT.size - Vector2(300.0, 26.0))
	_dialogue_hint.size = Vector2(276.0, 18.0)
	_dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dialogue_layer.add_child(_dialogue_hint)


func _build_letter() -> void:
	_letter_layer = Control.new()
	_letter_layer.name = "LetterLayer"
	_letter_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter_layer.z_index = 5
	add_child(_letter_layer)

	var shadow := ColorRect.new()
	shadow.name = "LetterShadow"
	shadow.color = Color(Palette.SPACE_VOID, 0.85)
	shadow.position = LETTER.position + Vector2(8.0, 8.0)
	shadow.size = LETTER.size
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter_layer.add_child(shadow)
	_build_letter_body()


func _build_letter_body() -> void:
	_paper = TextureRect.new()
	_paper.name = "Paper"
	_paper.texture = paper_texture()
	_paper.position = LETTER.position
	_paper.size = LETTER.size
	_paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper.stretch_mode = TextureRect.STRETCH_SCALE
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.z_index = 0
	_letter_layer.add_child(_paper)

	_add_letter_label(
		LETTERHEAD, "Letterhead", Vector2(TEXT_X, 92.0), UITheme.FONT_SMALL, Palette.METAL_1
	)
	_add_letter_label(
		LETTERHEAD_SUB, "LetterheadSub", Vector2(TEXT_X, 112.0), UITheme.FONT_MICRO, Palette.METAL_1
	)

	var rule := ColorRect.new()
	rule.name = "LetterheadRule"
	rule.color = Palette.FUNK_TEAL
	rule.position = Vector2(TEXT_X, 140.0)
	rule.size = Vector2(952.0, 2.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.z_index = 3
	_letter_layer.add_child(rule)

	var stamp := Control.new()
	stamp.name = "Stamp"
	stamp.position = Vector2(1008.0, 84.0)
	stamp.size = Vector2(112.0, 56.0)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.z_index = 3
	_letter_layer.add_child(stamp)
	stamp.draw.connect(_draw_stamp.bind(stamp))
	_drawers.append(stamp)

	_kicker = _add_letter_label(
		"", "Kicker", Vector2(TEXT_X, PAGE_Y), UITheme.FONT_SMALL, Palette.METAL_1
	)
	_headline = _add_letter_label(
		"", "Headline", Vector2(TEXT_X, HEADLINE_Y), UITheme.FONT_H2, Palette.SPACE_HAZE, true
	)
	_headline.size = Vector2(TEXT_W, 28.0)

	for index in range(TIMELINE.MAX_BODY_LINES):
		var line := _add_letter_label(
			"",
			"Line%d" % index,
			Vector2(TEXT_X, BODY_Y + float(index) * LINE_STEP),
			UITheme.FONT_BODY,
			Palette.METAL_0
		)
		line.size = Vector2(TEXT_W, LINE_STEP)
		_lines.append(line)

	_signature = _add_letter_label(
		SIGNATURE, "Signature", Vector2(TEXT_X, SIGN_Y), UITheme.FONT_H2, Palette.FUNK_TEAL, true
	)
	_signature.visible = false

	_build_photo_frame()
	_build_tabs()

	var tear := Control.new()
	tear.name = "TearLine"
	tear.position = Vector2(TEXT_X, TEAR_Y)
	tear.size = Vector2(952.0, 4.0)
	tear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tear.z_index = 3
	_letter_layer.add_child(tear)
	tear.draw.connect(_draw_tear.bind(tear))
	_drawers.append(tear)

	_hint = _add_letter_label(
		HINT_FORWARD, "SkipHint", HINT_POS, UITheme.FONT_SMALL, Palette.METAL_1
	)

	_veil = ColorRect.new()
	_veil.name = "Veil"
	_veil.color = Palette.SPACE_VOID
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.modulate.a = 1.0
	_veil.z_index = 40
	add_child(_veil)


func _add_letter_label(
	text: String, node_name: String, at: Vector2, size: int, ink: Color, bold: bool = false
) -> Label:
	var node := UITheme.label(text, size, ink, bold)
	node.name = node_name
	node.position = at
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.z_index = 3
	_letter_layer.add_child(node)
	return node


func _add_label(
	text: String, node_name: String, at: Vector2, size: int, ink: Color, bold: bool = false
) -> Label:
	var node := UITheme.label(text, size, ink, bold)
	node.name = node_name
	node.position = at
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.z_index = 3
	add_child(node)
	return node


func _build_photo_frame() -> void:
	var frame := ColorRect.new()
	frame.name = "PhotoFrame"
	frame.z_index = 1
	frame.color = Palette.METAL_1
	frame.position = PHOTO_RECT.position
	frame.size = PHOTO_RECT.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter_layer.add_child(frame)

	# The pin: a strip of CHC tape across the top edge of the photograph.
	var tape := ColorRect.new()
	tape.name = "PhotoTape"
	tape.color = Palette.FUNK_TEAL
	tape.position = PHOTO_RECT.position + Vector2(176.0, -6.0)
	tape.size = Vector2(60.0, 10.0)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tape.z_index = 3
	_letter_layer.add_child(tape)


## Eight page tabs down the right edge of the sheet: the physical page counter.
func _build_tabs() -> void:
	_tabs = Control.new()
	_tabs.name = "PageTabs"
	_tabs.position = Vector2(TABS_X, TABS_Y)
	_tabs.size = Vector2(12.0, TABS_STEP * float(TIMELINE.page_count()))
	_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs.z_index = 3
	_letter_layer.add_child(_tabs)
	_tabs.draw.connect(_draw_tabs.bind(_tabs))
	_drawers.append(_tabs)


# --- Build: photograph -------------------------------------------------------


func _build_photo() -> void:
	# Same proven pattern as the title diorama: a SubViewport owned by the screen and a
	# TextureRect that displays its texture. A SubViewportContainer draws nothing in the
	# offscreen capture path, so the sheet would show an empty frame.
	var inner := PHOTO_RECT.size - Vector2(PHOTO_INSET, PHOTO_INSET) * 2.0
	var viewport := SubViewport.new()
	viewport.name = "PhotoViewport"
	viewport.size = Vector2i(inner)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	add_child(viewport)

	_photo = TextureRect.new()
	_photo.name = "Photo"
	_photo.texture = viewport.get_texture()
	_photo.position = PHOTO_RECT.position + Vector2(PHOTO_INSET, PHOTO_INSET)
	_photo.size = inner
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_SCALE
	_photo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.z_index = 2
	_letter_layer.add_child(_photo)

	_stage = Node2D.new()
	_stage.name = "Stage"
	viewport.add_child(_stage)

	var backdrop := ColorRect.new()
	backdrop.name = "PhotoBackdrop"
	backdrop.color = Palette.SPACE_VOID
	backdrop.size = Vector2(1280.0, 720.0)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(backdrop)

	_camera = Camera2D.new()
	_camera.name = "PhotoCamera"
	_camera.zoom = Vector2.ONE
	_stage.add_child(_camera)
	_camera.make_current()

	for id: StringName in COMPOSITION_IDS:
		var group := Node2D.new()
		# The group keeps the timeline id verbatim: tests and `stage_group()` agree on it.
		group.name = String(id)
		group.visible = false
		_stage.add_child(group)
		_actors[id] = group
		match id:
			&"fabric":
				_build_fabric(group)
			&"grime":
				_build_grime(group)
			&"branch":
				_build_branch(group)
			&"note":
				_build_note(group)
			&"beat":
				_build_beat(group)
			&"operator":
				_build_operator(group)
			&"delivery":
				_build_delivery(group)
			&"turn":
				_build_turn(group)


func _show_group(id: StringName) -> void:
	for key: StringName in _actors.keys():
		var group := _actors[key] as Node2D
		if group != null:
			group.visible = key == id
	_animate(id)


## Per-shot motion, derived from the clock so a page replays identically.
func _animate(id: StringName) -> void:
	match id:
		&"grime":
			_float_items(id, 0.7)
			_dim_worlds(id)
		&"operator":
			_bob(_actors.get(id) as Node2D, 2.4, 4.0 if not _reduce_motion else 0.0)
		&"delivery":
			_rise_sparkles(id)
		&"turn":
			_bob(_actors.get(id) as Node2D, 5.5, 3.0 if not _reduce_motion else 0.0)
		_:
			pass


func _float_items(id: StringName, amplitude: float) -> void:
	var group := _actors.get(id) as Node2D
	if group == null:
		return
	var index := 0
	for child in group.get_children():
		var sprite := child as AnimatedSprite2D
		if sprite == null or not sprite.has_meta(&"base_y"):
			continue
		var base := float(sprite.get_meta(&"base_y"))
		if _reduce_motion:
			sprite.position.y = base
		else:
			sprite.position.y = base + sin(_time * 0.8 + float(index) * 1.1) * amplitude
		index += 1


func _dim_worlds(id: StringName) -> void:
	var group := _actors.get(id) as Node2D
	if group == null:
		return
	var faded := Color.WHITE.lerp(Color(0.62, 0.66, 0.80), _page_progress())
	for child in group.get_children():
		var sprite := child as AnimatedSprite2D
		if sprite != null and sprite.has_meta(&"base_y"):
			sprite.modulate = faded


func _rise_sparkles(id: StringName) -> void:
	var group := _actors.get(id) as Node2D
	if group == null:
		return
	var index := 0
	for child in group.get_children():
		var sprite := child as AnimatedSprite2D
		if sprite == null or not sprite.has_meta(&"base_y"):
			continue
		var base := float(sprite.get_meta(&"base_y"))
		var rise := fposmod(_page_time * 0.5 + float(index) * 0.45, 2.6)
		sprite.position.y = base - rise * 34.0
		sprite.modulate.a = clampf(1.0 - rise / 2.6, 0.0, 1.0)
		index += 1


func _bob(group: Node2D, period: float, amplitude: float) -> void:
	if group != null:
		group.position.y = roundf(sin(TAU * _time / period) * amplitude)


func _page_progress() -> float:
	return clampf(_page_time / PAGE_MOTION_S, 0.0, 1.0)


# --- Build: compositions -----------------------------------------------------


## Shot 1: the room behind a mesh of causal threads — space is not empty, it is woven.
func _build_fabric(group: Node2D) -> void:
	var room := _still(&"env_room", &"bg", Vector2(640.0, 360.0), 1.0, group)
	if room != null:
		room.modulate = Color(0.74, 0.80, 0.98)
	var threads := Node2D.new()
	threads.name = "Threads"
	group.add_child(threads)
	threads.draw.connect(_draw_threads.bind(threads))
	_drawers.append(threads)
	var dust := Node2D.new()
	dust.name = "Dust"
	group.add_child(dust)
	dust.draw.connect(_draw_dust.bind(dust))
	_drawers.append(dust)


## Shot 2: three worlds as laundry, with the dust settling on them.
func _build_grime(group: Node2D) -> void:
	for world: Dictionary in GRIME_WORLDS:
		_item(
			group,
			String(world["id"]),
			StringName(world["variant"]),
			world["at"],
			float(world["zoom"])
		)
	var grime := Node2D.new()
	grime.name = "Grime"
	group.add_child(grime)
	grime.draw.connect(_draw_grime.bind(grime))
	_drawers.append(grime)


## Shot 3: the branch itself — every washer, both belts, the shredders, the chute and Pip,
## placed from `data/layout.json` so the photograph is the level the player will work in.
func _build_branch(group: Node2D) -> void:
	_still(&"env_room", &"bg", Vector2(640.0, 360.0), 1.0, group)
	var layout := RoomBuilder.layout()
	for washer: Dictionary in layout.get("washers", []):
		var rect := RoomBuilder.rect_world(washer)
		var at := rect.position + Vector2(rect.size.x * 0.5, rect.size.y)
		var sprite := _animated(&"mach_washer", &"washing", at, 1.0, group)
		if sprite != null:
			sprite.modulate = Color(0.92, 0.95, 1.0)
	for shredder: Dictionary in layout.get("shredders", []):
		var rect := RoomBuilder.rect_world(shredder)
		_still(&"env_shredder", &"idle", rect.get_center(), 1.0, group)
	for belt: Dictionary in layout.get("belts", []):
		_belt_tiles(group, belt)
	var chute := RoomBuilder.layout_rect("chute")
	_animated(&"env_chute", &"open", chute.get_center(), 1.0, group)
	_animated(&"char_pip", &"idle_down", RoomBuilder.player_spawn(), 1.0, group)


## Shot 4: the drum at rest and its tuning; the rings are the machine humming.
func _build_note(group: Node2D) -> void:
	# Siblings draw in tree order: the rings are added first so the drum covers their inner
	# arc, and they still read around the machine (a negative z_index would sink them behind
	# the black backdrop instead).
	var rings := Node2D.new()
	rings.name = "PulseRings"
	group.add_child(rings)
	rings.draw.connect(_draw_rings.bind(rings))
	_drawers.append(rings)
	_animated(&"mach_washer", &"idle", Vector2(640.0, 470.0), 2.0, group)


## Shot 5: the house note as one ring closing on the beat, with the three grade words the
## HUD already uses. This is the shot that teaches the mechanic; nothing here is new copy.
func _build_beat(group: Node2D) -> void:
	var ring := Node2D.new()
	ring.name = "BeatRing"
	group.add_child(ring)
	ring.draw.connect(_draw_beat.bind(ring))
	_drawers.append(ring)
	_still(&"ui_reticle", &"aim", BEAT_CENTER, 2.0, group)
	var grades := [
		["PERFECTO", 452.0, Palette.FUNK_MAGENTA],
		["BIEN", 596.0, Palette.FUNK_CYAN],
		["FUERA DE RITMO", 664.0, Palette.METAL_1],
	]
	for entry: Array in grades:
		var label := UITheme.label(String(entry[0]), UITheme.FONT_BODY, entry[2] as Color, true)
		label.position = Vector2(float(entry[1]), BEAT_GRADES_Y)
		group.add_child(label)


## Shot 6: the operator, one planet in the glove and no room for a second.
func _build_operator(group: Node2D) -> void:
	# Zoom 2.5 (10 screen px per art px, still integer): at 3 the baked legs read as a dark
	# plinth, at 2 Pip has no presence.
	var pip := _animated(&"char_pip", &"throw_side", Vector2(540.0, 512.0), 2.5, group)
	if pip != null:
		pip.flip_h = true
	_item(group, &"item_rocky", &"blue_solid", GLOVE_CENTER, 2.5)
	var glove := Node2D.new()
	glove.name = "GloveRing"
	group.add_child(glove)
	glove.draw.connect(_draw_glove.bind(glove))
	_drawers.append(glove)


## Shot 7: the pneumatic hatch, the sparkles and the new star leaving the room.
func _build_delivery(group: Node2D) -> void:
	_animated(&"env_chute", &"accept", Vector2(640.0, 470.0), 2.0, group)
	for index in range(3):
		var sparkle := _animated(
			&"fx_clean_sparkle", &"play", Vector2(566.0 + float(index) * 74.0, 372.0), 2.0, group
		)
		if sparkle != null:
			sparkle.set_meta(&"base_y", 372.0)
	var star := Node2D.new()
	star.name = "NewStar"
	group.add_child(star)
	star.draw.connect(_draw_star.bind(star))
	_drawers.append(star)


## Shot 8: the end card. The room goes; only the wordmark and the handover are left.
func _build_turn(group: Node2D) -> void:
	var logo := _still(&"ui_logo", &"logo", Vector2(640.0, 300.0), 0.5, group)
	if logo != null:
		logo.modulate = Color(1.0, 1.0, 1.0, 0.92)
	var dust := Node2D.new()
	dust.name = "Dust"
	group.add_child(dust)
	dust.draw.connect(_draw_dust.bind(dust))
	_drawers.append(dust)


# --- Build: sprite helpers --------------------------------------------------


## AnimatedSprite2D configured by the frozen sheet contract (scale ×4 × `extra`).
## `extra` must keep 4×extra a whole number of screen px per art px, or pixels shimmer.
func _animated(
	id: String, anim: StringName, at: Vector2, extra: float, parent: Node2D
) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.name = "%s_%s" % [id, anim]
	sprite.position = at
	parent.add_child(sprite)
	if not SpriteSheet.configure(sprite, id, anim):
		sprite.queue_free()
		return null
	sprite.scale *= extra
	return sprite


## Static first frame of `anim`, as a plain Sprite2D (no animation cost).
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


## Item sprite whose y is remembered so the float animation is stateless.
func _item(
	parent: Node2D, id: String, variant: StringName, at: Vector2, extra: float
) -> AnimatedSprite2D:
	var sprite := _animated(id, variant, at, extra, parent)
	if sprite != null:
		sprite.set_meta(&"base_y", at.y)
	return sprite


## Belt tile run: `env_belt` is 16×16 art px and seamless, so the strip is a loop of cells.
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
		_still(&"env_belt", &"scroll", at, 1.0, parent)
		offset += tile


# --- Drawing ----------------------------------------------------------------


func _seed_motes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261209
	for _mote_index in range(96):
		(
			_motes
			. append(
				{
					"at": Vector2(rng.randf_range(0.0, 1280.0), rng.randf_range(0.0, 720.0)),
					"alpha": rng.randf_range(0.10, 0.40),
					"size": 2.0 if rng.randf() > 0.82 else 1.0,
				}
			)
		)


func _draw_dust(node: CanvasItem) -> void:
	for mote: Dictionary in _motes:
		var at: Vector2 = mote["at"]
		var size: float = mote["size"]
		node.draw_rect(Rect2(at, Vector2(size, size)), Color(Palette.METAL_3, mote["alpha"]))


## The fabric: a mesh of causal threads, tightening while the page is open.
func _draw_threads(node: Node2D) -> void:
	var progress := _page_progress()
	var step := 64.0
	var ink := Color(Palette.FUNK_TEAL, 0.10 + 0.16 * progress)
	for x in range(0, 1281, int(step)):
		node.draw_line(Vector2(float(x), 0.0), Vector2(float(x), 720.0), ink, 1.0)
	for y in range(0, 721, int(step)):
		node.draw_line(Vector2(0.0, float(y)), Vector2(1280.0, float(y)), ink, 1.0)
	var taut := 360.0 + sin(TAU * _time / 6.0) * 26.0
	node.draw_line(Vector2(0.0, taut), Vector2(1280.0, taut), Color(Palette.FUNK_CYAN, 0.34), 2.0)


## Dust settling on the three worlds: a rim of 2×2 dither that thickens, never a cloud
## over the sprite (the body loses its colour instead — see `_dim_worlds`).
func _draw_grime(node: Node2D) -> void:
	var progress := _page_progress()
	for index in range(GRIME_WORLDS.size()):
		var world: Dictionary = GRIME_WORLDS[index]
		var center: Vector2 = world["at"]
		var radius := _world_radius(world)
		var motes := int(lerpf(6.0, 22.0, progress))
		for mote in range(motes):
			var angle := TAU * float(mote) / float(maxi(motes, 1)) + float(index)
			var at := center + Vector2(cos(angle), sin(angle)) * (radius + 6.0)
			var ink := Color(Palette.SPACE_HAZE, 0.30 + 0.45 * progress)
			node.draw_rect(Rect2(at, Vector2(4.0, 4.0)), ink)


## Rim radius of a world in world px: half its art size, scaled exactly like the sprite.
static func _world_radius(world: Dictionary) -> float:
	return float(world["art"]) * float(Config.ART_SCALE) * float(world["zoom"]) * 0.5


## Three pulse rings closing on the drum on every beat — the house note made visible.
func _draw_rings(node: Node2D) -> void:
	var beat := 60.0 / AMBIENT_BPM
	var phase := fposmod(_time, beat) / beat
	var center := Vector2(640.0, 350.0)
	for index in range(3):
		var age := fposmod(phase + float(index) / 3.0, 1.0)
		var radius := 70.0 + (1.0 - age) * 210.0
		var alpha := 0.10 + 0.26 * (1.0 - age)
		node.draw_arc(center, radius, 0.0, TAU, 64, Color(Palette.FUNK_CYAN, alpha), 2.0)


## One ring closing on the quarter note, landing cyan, with the grade ticks under it.
func _draw_beat(node: Node2D) -> void:
	var beat := 60.0 / AMBIENT_BPM
	var phase := fposmod(_time, beat) / beat
	var radius := lerpf(BEAT_RING_MAX, BEAT_RING_MIN, phase)
	node.draw_arc(BEAT_CENTER, radius, 0.0, TAU, 96, Color(Palette.FUNK_CYAN, 0.55), 3.0)
	node.draw_arc(BEAT_CENTER, radius - 12.0, 0.0, TAU, 96, Color(Palette.FUNK_TEAL, 0.28), 2.0)
	var landed := clampf(1.0 - phase / 0.12, 0.0, 1.0)
	if landed > 0.0:
		node.draw_arc(
			BEAT_CENTER, BEAT_RING_MIN, 0.0, TAU, 64, Color(Palette.FUNK_CYAN, 0.8 * landed), 3.0
		)
	for x in [452.0, 596.0, 664.0]:
		var tick := Rect2(Vector2(float(x), BEAT_GRADES_Y - 14.0), Vector2(2.0, 8.0))
		node.draw_rect(tick, Color(Palette.METAL_1, 0.8))


## Gravity glove: a cyan ring of dots around the hand that is holding a world.
func _draw_glove(node: Node2D) -> void:
	var spin := TAU * _time / 3.0
	for index in range(12):
		var angle := spin + TAU * float(index) / 12.0
		var at := GLOVE_CENTER + Vector2(cos(angle), sin(angle)) * GLOVE_RADIUS
		node.draw_rect(Rect2(at, Vector2(4.0, 4.0)), Color(Palette.FUNK_CYAN, 0.55))


## The delivered world, now a star, climbing out of the hatch.
func _draw_star(node: Node2D) -> void:
	var progress := _page_progress()
	var at := Vector2(640.0, 372.0 - progress * 190.0)
	var alpha := clampf(progress * 2.4, 0.0, 1.0)
	var ink := Color(Palette.CLEAN_GREEN, 0.85 * alpha)
	var core := Color(Palette.METAL_4, 0.9 * alpha)
	node.draw_line(at + Vector2(-96.0, 0.0), at + Vector2(96.0, 0.0), ink, 2.0)
	node.draw_line(at + Vector2(0.0, -96.0), at + Vector2(0.0, 96.0), ink, 2.0)
	node.draw_arc(at, 22.0 + 8.0 * sin(TAU * _time / 2.0), 0.0, TAU, 32, ink, 2.0)
	node.draw_rect(Rect2(at - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), core)


## The desk Pip works at: a wall line, a lit surface and two props. Everything is drawn in
## palette primitives, so the prelude needs no new art files.
func _draw_desk(node: Control) -> void:
	var width := 1280.0
	node.draw_rect(Rect2(0.0, DESK_TOP_Y - 6.0, width, 6.0), Palette.SPACE_MID)
	node.draw_rect(Rect2(0.0, DESK_TOP_Y, width, 720.0 - DESK_TOP_Y), Palette.SPACE_DEEP)
	node.draw_rect(Rect2(0.0, DESK_TOP_Y, width, 2.0), Palette.METAL_0)
	# The lamp pool sits on the desk sprite, so the light and the table agree.
	for step in range(3):
		var rx := 300.0 - float(step) * 84.0
		var ry := 108.0 - float(step) * 28.0
		var ink := Color(Palette.SPACE_MID, 0.20 + 0.14 * float(step))
		node.draw_colored_polygon(_ellipse(DESK_AT + Vector2(0.0, -46.0), rx, ry), ink)


## The folded note on the desk. It stays there for the whole dialogue; the letter itself
## rises from the bottom of the frame, so the note never has to lift.
func _draw_card(node: Control) -> void:
	node.draw_rect(Rect2(Vector2(8.0, 10.0), node.size), Color(Palette.SPACE_VOID, 0.55))
	var body := Rect2(Vector2.ZERO, node.size)
	node.draw_rect(body, Palette.METAL_4)
	node.draw_rect(
		Rect2(body.position + Vector2(1.0, 1.0), body.size), Palette.SPACE_VOID, false, 2.0
	)
	# The fold, and the CHC tick in the corner: it is letterhead already.
	node.draw_rect(
		Rect2(body.position + Vector2(node.size.x * 0.5, 0.0), Vector2(2.0, node.size.y)),
		Palette.METAL_3
	)
	node.draw_rect(
		Rect2(body.position + Vector2(10.0, 10.0), Vector2(2.0, 12.0)), Palette.FUNK_TEAL
	)
	for row in range(3):
		var line := Rect2(
			body.position + Vector2(18.0, 28.0 + float(row) * 12.0), Vector2(28.0, 2.0)
		)
		node.draw_rect(line, Palette.METAL_2)


## A flat ellipse as a polygon (no gradients, no shaders).
static func _ellipse(center: Vector2, rx: float, ry: float, steps: int = 28) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step in range(steps):
		var angle := TAU * float(step) / float(steps)
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	return points


func _draw_stamp(node: Control) -> void:
	node.draw_rect(Rect2(Vector2.ZERO, node.size), Palette.FUNK_TEAL, false, 2.0)
	var font := UITheme.font_bold()
	node.draw_string(
		font,
		Vector2(16.0, 30.0),
		"CHC",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		UITheme.FONT_H2,
		Palette.FUNK_TEAL
	)
	node.draw_string(
		font,
		Vector2(16.0, 46.0),
		"TURNO 07",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		UITheme.FONT_MICRO,
		Palette.FUNK_TEAL
	)


func _draw_tabs(node: Control) -> void:
	for index in range(TIMELINE.page_count()):
		var ink := Palette.METAL_0
		if index < _page:
			ink = Palette.METAL_1
		elif index == _page:
			ink = Palette.FUNK_CYAN
		var at := Vector2(0.0, float(index) * TABS_STEP)
		node.draw_rect(Rect2(at, Vector2(8.0, 10.0)), ink)


func _draw_tear(node: Control) -> void:
	var x := 0.0
	while x < node.size.x:
		node.draw_rect(Rect2(Vector2(x, 0.0), Vector2(8.0, 2.0)), Color(Palette.METAL_1, 0.75))
		x += 16.0


## The letter's paper, generated at 260×148 art px: flat `metal_4`, a sparse paper grain, two
## fold creases and a folded corner. No art files, no Track B edits — the same approach as
## `RoomDressing.overlay_texture`.
static func paper_texture() -> Texture2D:
	var image := Image.create(PAPER_ART.x, PAPER_ART.y, false, Image.FORMAT_RGBA8)
	image.fill(Palette.METAL_4)
	for y in range(PAPER_ART.y):
		for x in range(PAPER_ART.x):
			if (x + y * 3) % 11 == 0:
				image.set_pixel(x, y, Palette.METAL_3)
	var crease_y := int(PAPER_ART.y / 2)
	var crease_x := int(PAPER_ART.x / 2)
	for x in range(PAPER_ART.x):
		image.set_pixel(x, crease_y, Palette.METAL_3)
	for y in range(PAPER_ART.y):
		image.set_pixel(crease_x, y, Palette.METAL_3)
	return ImageTexture.create_from_image(image)


# --- Dev harness ------------------------------------------------------------


## Dev harness: `--cinematic-prelude=`, `--cinematic-dialogue=N`, `--cinematic-page=N`
## `--cinematic-opening=t` and `--cinematic-farewell` reproduce an exact frame for the
## screenshot harness.
func _seek_from_cli() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--cinematic-prelude="):
			_phase = &"arrive"
			_prelude_t = maxf(float(argument.trim_prefix("--cinematic-prelude=")), 0.0)
			_time = _prelude_t
			set_process(false)
			render()
			continue
		if argument.begins_with("--cinematic-dialogue="):
			_begin_dialogue()
			_dialogue_index = clampi(
				int(argument.trim_prefix("--cinematic-dialogue=")) - 1,
				0,
				TIMELINE.dialogue_count() - 1
			)
			set_process(false)
			render()
			continue
		if argument.begins_with("--cinematic-opening="):
			_phase = &"opening"
			_book_t = clampf(float(argument.trim_prefix("--cinematic-opening=")), 0.0, 1.0)
			_page = 0
			_page_time = 0.0
			_card.visible = false
			set_process(false)
			render()
			continue
		if argument == "--cinematic-farewell":
			_begin_farewell()
			set_process(false)
			render()
			continue
		if argument.begins_with("--cinematic-page="):
			seek_page(int(argument.trim_prefix("--cinematic-page=")) - 1)
			set_process(false)
