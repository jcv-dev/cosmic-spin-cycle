extends Node
## Application shell: owns the screen flow and the lifetime of a shift.
##
## Title → (first-run prompt) → shift or tutorial → pause / options → end → title.
## The game world lives in a child `MainLevel`; every other screen is a Control instanced
## in `UI` (a CanvasLayer above the world). Screens are pure presentation: they emit
## intent signals, this node decides.
##
## Screens are optional at runtime (`ResourceLoader.exists` guards) so the project always
## boots even while a screen is being authored by another workstream.

signal screen_changed(screen: StringName)

const TITLE_SCENE := "res://scenes/ui/TitleScreen.tscn"
const INTRO_SCENE := "res://scenes/ui/IntroCinematic.tscn"
const OUTRO_SCENE := "res://scenes/ui/OutroCinematic.tscn"
const FIRST_RUN_SCENE := "res://scenes/ui/FirstRunPrompt.tscn"
const PAUSE_SCENE := "res://scenes/ui/PauseOverlay.tscn"
const END_SCENE := "res://scenes/ui/EndScreen.tscn"
const OPTIONS_SCENE := "res://scenes/ui/OptionsScreen.tscn"
const RECORDS_SCENE := "res://scenes/ui/RecordsScreen.tscn"
const CALIBRATION_SCENE := "res://scenes/ui/CalibrationModal.tscn"
const TUTORIAL_SCENE := "res://scenes/main/Tutorial.tscn"
const SCORE_RULES := "res://scripts/logic/ScoreRules.gd"
const MUSIC_MANIFEST := "res://assets/audio/music.json"
const MUSIC_DIR := "res://assets/audio/music/"

## The intro plays on every launch. Tests that are about the title/shift set this false before
## `add_child`, so they never have to wait through the letter; production keeps the default.
@export var play_boot_intro := true

var level: Node = null
var is_paused := false
var current_screen: StringName = &""
var run_seed := 0
var last_result: Dictionary = {}

var _ui: CanvasLayer
var _fade: ColorRect
var _screen: Control = null
var _options: Control = null
var _calibration: Control = null
var _prompt: Control = null
var _ambient: AudioStreamPlayer
var _fade_tween: Tween
var _busy := false
## Two guards for the acta handoff: the scene signals once, and `--qa=end` keeps the
## direct EndScreen route the capture tooling already uses.
var _outro_done := false
var _qa_direct_end := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui = CanvasLayer.new()
	_ui.name = "UI"
	_ui.layer = 20
	add_child(_ui)
	_build_fade()
	_setup_ambient()
	Settings.settings_changed.connect(_on_settings_changed)
	var boot := _boot_screen()
	_arm_qa_hook()
	if boot == &"shift" or boot == &"tutorial":
		start_shift(boot == &"tutorial")
	elif boot == &"intro" or _should_play_intro():
		show_intro()
	else:
		show_title(true)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or event.is_echo():
		return
	if is_paused:
		if _options != null:
			_close_options()
		else:
			resume_game()
		get_viewport().set_input_as_handled()
		return
	if _options != null:
		_close_options()
		get_viewport().set_input_as_handled()
		return
	if current_screen != &"shift" and current_screen != &"tutorial":
		return
	if level == null or bool(level.call("is_ended")):
		return
	_toggle_pause()
	get_viewport().set_input_as_handled()


# --- Public flow ------------------------------------------------------------


## The intro cinematic: every boot, or any time from HISTORIA. Skippable from the first
## second; either ending lands on the title.
func show_intro() -> void:
	if _busy:
		return
	_busy = true
	await _unload_level()
	_clear_screens()
	_play_ambient()
	var intro := _instance(INTRO_SCENE)
	if intro == null:
		# No cinematic authored: never hold the boot hostage.
		Settings.mark_intro_seen()
		_busy = false
		show_title(true)
		return
	_screen = intro
	_ui.add_child(intro)
	_connect_screen(intro, {"finished": _on_intro_closed, "skipped": _on_intro_closed})
	_screen_name(&"intro")
	_busy = false


func _on_intro_closed() -> void:
	Settings.mark_intro_seen()
	show_title(false)


## The intro plays on every launch, but never in a QA or screenshot run. `intro_seen` is only
## a record of having watched it; it no longer decides whether the boot plays the letter.
## Called once from `_ready`, so returning to the title in the same process does not replay it.
func _should_play_intro() -> bool:
	if not play_boot_intro:
		return false
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--qa=") or argument.begins_with("--out="):
			return false
	return true


func show_title(instant: bool = false) -> void:
	if _busy:
		return
	_busy = true
	await _unload_level()
	_clear_screens()
	_play_ambient()
	var title := _instance(TITLE_SCENE)
	if title == null:
		title = FallbackScreens.title(self)
	_screen = title
	_ui.add_child(title)
	_connect_screen(
		title,
		{
			"start_requested": _on_title_start,
			"tutorial_requested": _on_title_tutorial,
			"history_requested": show_intro,
			"options_requested": _on_title_options,
			"calibration_requested": _on_title_calibration,
			"records_requested": _open_records,
			"quit_requested": _on_title_quit,
		}
	)
	_screen_name(&"title")
	_focus_first(title)
	_busy = false
	if instant:
		_set_fade(0.0)
	else:
		_fade_in(0.22)


## Starts a shift, or the tutorial when `with_tutorial` is true.
func start_shift(with_tutorial: bool = false) -> void:
	if _busy:
		return
	_busy = true
	_stop_ambient()
	_clear_screens()
	await _unload_level()
	_qa_direct_end = false
	run_seed = Settings.db_seed
	GameState.reset(run_seed)
	run_seed = GameState.seed_value
	var node := _spawn_level(with_tutorial)
	if node == null:
		_busy = false
		show_title()
		return
	level = node
	_screen_name(&"tutorial" if with_tutorial else &"shift")
	_busy = false
	_fade_in(0.18)


func restart_shift() -> void:
	start_shift(current_screen == &"tutorial")


func quit_to_menu() -> void:
	show_title()


# --- Screen wiring ----------------------------------------------------------


func _on_title_start() -> void:
	if Settings.needs_first_run_prompt():
		_show_first_run_prompt()
	else:
		start_shift(false)


func _on_title_tutorial() -> void:
	start_shift(true)


func _on_title_options() -> void:
	_open_options(false)


func _on_title_calibration() -> void:
	_open_calibration()


func _on_title_quit() -> void:
	get_tree().quit()


func _show_first_run_prompt() -> void:
	_prompt = _instance(FIRST_RUN_SCENE)
	if _prompt == null:
		# No prompt authored yet: go straight to the shift but remember the choice.
		Settings.mark_first_run_done()
		start_shift(false)
		return
	_ui.add_child(_prompt)
	_focus_first(_prompt)
	_connect_screen(
		_prompt,
		{
			"tutorial_selected": _on_prompt_tutorial,
			"skip_selected": _on_prompt_skip,
			"closed": _on_prompt_closed,
		}
	)


func _on_prompt_tutorial() -> void:
	_dismiss_prompt()
	start_shift(true)


func _on_prompt_skip() -> void:
	_dismiss_prompt()
	start_shift(false)


func _on_prompt_closed() -> void:
	_dismiss_prompt()


func _dismiss_prompt() -> void:
	if _prompt != null and is_instance_valid(_prompt):
		_prompt.queue_free()
	_prompt = null


func _spawn_level(with_tutorial: bool) -> Node:
	var path := TUTORIAL_SCENE if with_tutorial else Config.SCENE_MAIN_LEVEL
	var packed := _load_scene(path)
	if packed == null and with_tutorial:
		packed = _load_scene(Config.SCENE_MAIN_LEVEL)
	if packed == null:
		push_error("APP: cannot load level scene")
		return null
	var node := packed.instantiate()
	if node.get("mode") != null:
		node.set("mode", &"tutorial" if with_tutorial else &"shift")
	add_child(node)
	if node.has_signal("shift_finished"):
		node.connect("shift_finished", _on_shift_finished)
	if node.has_signal("tutorial_completed"):
		node.connect("tutorial_completed", _on_tutorial_completed)
	if node.has_signal("tutorial_skipped"):
		node.connect("tutorial_skipped", _on_tutorial_skipped)
	return node


func _on_shift_finished(result: Dictionary) -> void:
	last_result = result.duplicate(true)
	last_result["rank"] = _rank_for(last_result)
	Settings.record_result(int(result.get("score", 0)), String(last_result.get("rank", "C")))
	var record := Leaderboard.submit(last_result, Settings.difficulty)
	last_result["record_position"] = int(record.get("position", -1))
	last_result["record_difficulty"] = Settings.difficulty
	if _qa_direct_end:
		_show_end(last_result)
	else:
		_show_outro(last_result)


## The acta closes every shift, win or lose, before the end screen. Missing scene or
## missing `setup` degrades to the old direct route instead of trapping the player.
func _show_outro(result: Dictionary) -> void:
	_outro_done = false
	var outro := _instance(OUTRO_SCENE)
	if outro == null or not outro.has_method("setup"):
		if outro != null:
			outro.queue_free()
		_show_end(result)
		return
	outro.call("setup", result)
	_screen = outro
	_ui.add_child(outro)
	_connect_screen(outro, {"finished": _on_outro_closed, "skipped": _on_outro_closed})
	_screen_name(&"outro")


## `finished` and `skipped` both land here; the scene only emits a terminal signal once,
## and this guard makes a double connection harmless. The outro is freed before the end
## screen is shown, so no stale acta sits over the ledger.
func _on_outro_closed() -> void:
	if _outro_done:
		return
	_outro_done = true
	var closing := _screen
	_screen = null
	if closing != null and is_instance_valid(closing):
		_ui.remove_child(closing)
		closing.queue_free()
	current_screen = &""
	_show_end(last_result)


func _on_tutorial_completed() -> void:
	Settings.mark_tutorial_completed()
	show_title()


func _on_tutorial_skipped() -> void:
	Settings.mark_tutorial_skipped()
	show_title()


func _show_end(result: Dictionary) -> void:
	var screen := _instance(END_SCENE)
	if screen == null:
		screen = FallbackScreens.end(self, result)
	if screen.has_method("setup"):
		screen.call("setup", result)
	_ui.add_child(screen)
	_screen = screen
	_focus_first(screen)
	_screen_name(&"end")
	_connect_screen(
		screen,
		{
			"retry_requested": _on_end_retry,
			"new_seed_requested": _on_end_new_seed,
			"menu_requested": quit_to_menu,
		}
	)


func _on_end_retry() -> void:
	restart_shift()


func _on_end_new_seed() -> void:
	Settings.db_seed = 0
	restart_shift()


func _rank_for(result: Dictionary) -> String:
	var accuracy := float(result.get("accuracy", 0.0))
	var victory := bool(result.get("victory", false))
	if ResourceLoader.exists(SCORE_RULES):
		var rules := load(SCORE_RULES) as Script
		if rules != null and rules.has_method("rank"):
			var ratio := float(result.get("score_ratio", 0.0))
			return String(rules.call("rank", ratio, accuracy, victory))
	if not victory:
		return "C"
	if accuracy >= Config.RANK_S_ACCURACY and int(result.get("score", 0)) >= 12000:
		return "S"
	if int(result.get("score", 0)) >= 8000:
		return "A"
	if int(result.get("score", 0)) >= 4000:
		return "B"
	return "C"


# --- Pause and options ------------------------------------------------------


func _toggle_pause() -> void:
	if is_paused:
		resume_game()
	else:
		pause_game()


func pause_game() -> void:
	if is_paused or level == null:
		return
	is_paused = true
	get_tree().paused = true
	var overlay := _instance(PAUSE_SCENE)
	if overlay == null:
		overlay = FallbackScreens.pause(self)
	_ui.add_child(overlay)
	_screen = overlay
	_focus_first(overlay)
	_connect_screen(
		overlay,
		{
			"resume_requested": resume_game,
			"restart_requested": _on_pause_restart,
			"options_requested": _on_pause_options,
			"menu_requested": _on_pause_menu,
		}
	)
	_screen_name(&"pause")


func _on_pause_restart() -> void:
	resume_game()
	restart_shift()


func _on_pause_options() -> void:
	_open_options(true)


func _on_pause_menu() -> void:
	resume_game()
	quit_to_menu()


func resume_game() -> void:
	if not is_paused:
		return
	get_tree().paused = false
	is_paused = false
	_close_options()
	if _screen != null and is_instance_valid(_screen) and current_screen == &"pause":
		_screen.queue_free()
		_screen = null
	current_screen = &"tutorial" if _is_tutorial() else &"shift"
	screen_changed.emit(current_screen)


func _open_options(_from_pause: bool) -> void:
	if _options != null:
		return
	var options := _instance(OPTIONS_SCENE)
	if options == null:
		return
	_options = options
	options.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.add_child(options)
	_connect_screen(
		options,
		{
			"closed": _close_options,
			"calibration_requested": _open_calibration,
		}
	)
	if options.has_method("focus_first"):
		options.call_deferred("focus_first")


## Records hang off the title; ESC or VOLVER returns there (no dead ends).
func _open_records() -> void:
	if current_screen == &"records":
		return
	var screen := _instance(RECORDS_SCENE)
	if screen == null:
		return
	_ui.add_child(screen)
	# Defensive: a CanvasLayer parent gives no rect, so pin the overlay to the viewport.
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen = screen
	_screen_name(&"records")
	_connect_screen(screen, {"close_requested": quit_to_menu})
	_focus_first(screen)


func _close_options() -> void:
	if _options == null:
		return
	_options.queue_free()
	_options = null


func _open_calibration() -> void:
	if _calibration != null:
		return
	var modal := _instance(CALIBRATION_SCENE)
	if modal == null:
		return
	modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.add_child(modal)
	_calibration = modal
	if modal.has_method("open"):
		modal.call("open", -1, false)
	_connect_screen(modal, {"closed": _close_calibration})


func _close_calibration() -> void:
	if _calibration == null:
		return
	_calibration.queue_free()
	_calibration = null


# --- Level lifetime ---------------------------------------------------------


func _unload_level() -> void:
	if level == null:
		return
	var dying := level
	level = null
	dying.process_mode = Node.PROCESS_MODE_DISABLED
	dying.queue_free()
	await get_tree().process_frame


func _is_tutorial() -> bool:
	return current_screen == &"tutorial"


# --- Infrastructure ---------------------------------------------------------


func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Fade"
	layer.layer = 40
	add_child(layer)
	_fade = ColorRect.new()
	_fade.name = "FadeRect"
	_fade.color = Palette.SPACE_VOID
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)


func _set_fade(value: float) -> void:
	if _fade != null:
		_fade.modulate.a = clampf(value, 0.0, 1.0)


func _fade_in(duration: float) -> void:
	if _fade == null:
		return
	if Settings.reduce_motion:
		_set_fade(0.0)
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "modulate:a", 0.0, duration).from(1.0)


func _clear_screens() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	_dismiss_prompt()
	_close_options()
	for child in _ui.get_children():
		if child is Control and child != _fade:
			child.queue_free()
	current_screen = &""
	get_tree().paused = false
	is_paused = false


## Gives keyboard/gamepad focus to the screen's declared default, or the first button.
func _focus_first(screen: Control) -> void:
	if screen.has_method("focus_first"):
		screen.call_deferred("focus_first")
		return
	var first := _find_first_button(screen)
	if first != null:
		first.call_deferred("grab_focus")


func _find_first_button(node: Node) -> BaseButton:
	for child in node.get_children():
		var button := child as BaseButton
		if button != null and button.focus_mode != Control.FOCUS_NONE:
			return button
		var nested := _find_first_button(child)
		if nested != null:
			return nested
	return null


func _screen_name(value: StringName) -> void:
	current_screen = value
	screen_changed.emit(value)


func _instance(path: String) -> Control:
	var packed := _load_scene(path)
	if packed == null:
		return null
	return packed.instantiate() as Control


func _load_scene(path: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as PackedScene


## Connects only the signals a screen actually declares, so partially authored screens
## never crash the flow.
func _connect_screen(screen: Node, handlers: Dictionary) -> void:
	for signal_name in handlers:
		if screen.has_signal(StringName(signal_name)):
			screen.connect(StringName(signal_name), handlers[signal_name])


func _setup_ambient() -> void:
	if not FileAccess.file_exists(MUSIC_MANIFEST):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MUSIC_MANIFEST))
	if not (parsed is Dictionary):
		return
	var stems: Array = (parsed as Dictionary).get("stems", [])
	if stems.is_empty():
		return
	var path := MUSIC_DIR + String(stems[0].get("file", ""))
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_ambient = AudioStreamPlayer.new()
	_ambient.name = "MenuAmbience"
	_ambient.stream = stream
	_ambient.volume_db = -16.0
	if AudioServer.get_bus_index("Music") >= 0:
		_ambient.bus = "Music"
	add_child(_ambient)


func _play_ambient() -> void:
	if _ambient != null and not _ambient.playing:
		_ambient.play()


func _stop_ambient() -> void:
	if _ambient != null and _ambient.playing:
		_ambient.stop()


func _on_settings_changed() -> void:
	if _ambient != null:
		_ambient.volume_db = -16.0


## Dev-only: `--qa=pause|end|firstrun|tutorial_end` drives a screen for screenshots.
func _arm_qa_hook() -> void:
	for argument in OS.get_cmdline_user_args():
		if not argument.begins_with("--qa="):
			continue
		var mode := argument.trim_prefix("--qa=")
		_qa_after(1.2, mode)


func _qa_after(delay: float, mode: String) -> void:
	await get_tree().create_timer(delay, true).timeout
	match mode:
		"pause":
			pause_game()
		"end":
			_qa_direct_end = true
			GameState.add_stability(-500.0, "qa")
		"outro_win":
			_show_qa_outro(true)
		"outro_loss":
			_show_qa_outro(false)
		"firstrun":
			Settings.tutorial_completed = false
			Settings.tutorial_skipped = false
			Settings.first_run_done = false
			_show_first_run_prompt()
		"tutorial_end":
			Settings.mark_tutorial_completed()
			show_title(true)
		"intro":
			show_intro()
		_:
			pass


## Dev-only: a capture can open one acta without playing a shift.
func _show_qa_outro(victory: bool) -> void:
	_clear_screens()
	last_result = {
		"victory": victory,
		"reason": "shift_complete" if victory else "stability",
		"score": 18450 if victory else 9200,
		"accuracy": 0.93 if victory else 0.71,
		"miss": 5 if victory else 19,
		"delivered": 41 if victory else 23,
		"stability": 72.0 if victory else 0.0,
		"shift_time": 480.0 if victory else 463.0,
		"seed": 7001,
	}
	_show_outro(last_result)


func _boot_screen() -> StringName:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--autostart="):
			var value := argument.trim_prefix("--autostart=")
			if value == "shift" or value == "tutorial" or value == "intro":
				return StringName(value)
	return &"title"
