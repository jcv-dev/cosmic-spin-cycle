extends GutTest
## App-level screen flow: title → shift → end → restart/menu, with no dead ends.
##
## The intro plays on every launch (D076), so tests about the title/shift disable it through
## the `play_boot_intro` seam before the node enters the tree. The intro's own tests keep the
## production default.

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const IntroScript := preload("res://scripts/ui/IntroCinematic.gd")
const OutroTimeline := preload("res://scripts/logic/OutroTimeline.gd")


func before_each() -> void:
	Settings.tutorial_completed = true
	Settings.tutorial_skipped = false
	Settings.first_run_done = true
	# The flag is only a record now; it must not keep the intro off the boot.
	Settings.intro_seen = true


func after_each() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	BeatConductor.stop()
	BeatConductor.set_stream(null, 0.0)


## Boots the real Main scene with the intro disabled unless the test is about the intro.
func _boot(play_intro: bool = false) -> Node:
	var app := MAIN_SCENE.instantiate()
	app.set("play_boot_intro", play_intro)
	add_child_autofree(app)
	return app


func test_boot_lands_on_the_title() -> void:
	var app := _boot()
	await wait_frames(2)
	assert_eq(String(app.get("current_screen")), "title")
	assert_not_null(app.get_node_or_null("UI"))
	assert_null(app.get("level"), "no level is running on the title")


func test_start_shift_builds_a_level_and_pauses() -> void:
	var app := _boot()
	await app.call("start_shift", false)
	assert_eq(String(app.get("current_screen")), "shift")
	assert_not_null(app.get("level"), "a level exists after starting a shift")
	app.call("pause_game")
	await wait_frames(1)
	assert_true(bool(app.get("is_paused")))
	assert_true(get_tree().paused, "pause freezes the tree")
	app.call("resume_game")
	await wait_frames(1)
	assert_false(get_tree().paused)
	assert_eq(String(app.get("current_screen")), "shift")


func test_end_screen_has_no_dead_end() -> void:
	var app := _boot()
	await app.call("start_shift", false)
	var level := app.get("level") as Node
	assert_not_null(level)
	GameState.add_stability(-500.0, "test")
	await wait_frames(2)
	assert_eq(String(app.get("current_screen")), "outro", "the acta closes the shift first")
	var outro := app.get_node_or_null("UI/OutroCinematic")
	assert_not_null(outro, "the acta is on screen")
	outro.call("advance", OutroTimeline.SKIP_GRACE_S + 0.1)
	outro.call("skip")
	await wait_frames(2)
	assert_eq(String(app.get("current_screen")), "end")
	var end_screen := app.get_node_or_null("UI/EndFallback")
	if end_screen == null:
		end_screen = app.get_node_or_null("UI/EndScreen")
	assert_not_null(end_screen, "the end screen is shown")
	assert_null(app.get_node_or_null("UI/OutroCinematic"), "the acta is released before the ledger")
	app.call("quit_to_menu")
	await wait_frames(12)
	assert_eq(String(app.get("current_screen")), "title")
	assert_null(app.get("level"), "the level is released when returning to the title")


func test_a_defeat_shift_always_stops_at_the_acta_before_the_end_screen() -> void:
	var app := _boot()
	await app.call("start_shift", false)
	GameState.add_stability(-500.0, "test")
	await wait_frames(2)
	assert_eq(String(app.get("current_screen")), "outro")
	assert_not_null(app.get("level"), "the room is not unloaded; the acta covers it")
	var outro := app.get_node_or_null("UI/OutroCinematic")
	assert_eq(String(outro.call("outcome")), "defeat")
	assert_false(bool(outro.call("is_done")), "the acta started on its own clock")


func test_a_victory_shift_shows_the_conforme_acta() -> void:
	var app := _boot()
	await app.call("start_shift", false)
	var level := app.get("level") as Node
	level.call("set_shift_time", 480.0)
	level.call("_finish", true, "shift_complete")
	await wait_frames(2)
	assert_eq(String(app.get("current_screen")), "outro")
	var outro := app.get_node_or_null("UI/OutroCinematic")
	assert_eq(String(outro.call("outcome")), "victory")
	outro.call("seek", 9.5)
	assert_eq((outro.get_node("Acta/DocTitle") as Label).text, "ACTA DE CIERRE")


func test_shift_time_survives_the_app_handoff_and_reaches_the_defeat_acta() -> void:
	var app := _boot()
	await app.call("start_shift", false)
	var level := app.get("level") as Node
	level.call("set_shift_time", 463.0)
	GameState.add_stability(-500.0, "test")
	await wait_frames(2)
	var result: Dictionary = app.get("last_result")
	assert_almost_eq(float(result.get("shift_time", -1.0)), 463.0, 0.01)
	var outro := app.get_node_or_null("UI/OutroCinematic")
	outro.call("seek", 9.5)
	assert_eq((outro.get_node("Plaque/Clock") as Label).text, "05:47")


func test_the_outro_handoff_fires_once_even_if_the_signal_repeats() -> void:
	var app := _boot()
	await app.call("start_shift", false)
	GameState.add_stability(-500.0, "test")
	await wait_frames(2)
	app.call("_on_outro_closed")
	app.call("_on_outro_closed")
	await wait_frames(2)
	assert_eq(String(app.get("current_screen")), "end")
	var ends := 0
	for child in (app.get_node("UI") as CanvasLayer).get_children():
		if String(child.name).begins_with("End"):
			ends += 1
	assert_eq(ends, 1, "one shift produces one end screen")


func test_first_launch_plays_the_intro_before_the_title() -> void:
	Settings.intro_seen = false
	var app := _boot(true)
	await wait_frames(2)
	assert_eq(String(app.get("current_screen")), "intro", "the letter opens the first launch too")
	assert_false(Settings.intro_seen, "the flag is only set when the reel ends")
	assert_not_null(app.get_node_or_null("UI/IntroCinematic"), "the cinematic is on screen")


func test_every_boot_plays_the_intro_even_when_it_was_seen() -> void:
	Settings.intro_seen = true
	var app := _boot(true)
	await wait_frames(2)
	assert_eq(
		String(app.get("current_screen")),
		"intro",
		"intro_seen is a record, not a boot gate: every launch opens with the letter"
	)
	assert_not_null(app.get_node_or_null("UI/IntroCinematic"), "the cinematic is on screen")
	assert_true(Settings.intro_seen, "booting does not clear the record")


func test_the_intro_hands_over_to_the_title_and_is_remembered() -> void:
	Settings.intro_seen = false
	var app := _boot(true)
	await wait_frames(2)
	var intro := app.get_node_or_null("UI/IntroCinematic")
	assert_not_null(intro, "the cinematic must be running")
	intro.call("skip")
	await wait_frames(4)
	assert_eq(String(app.get("current_screen")), "title", "skipping lands on the title")
	assert_true(Settings.intro_seen, "a skipped intro is still a seen intro")


func test_returning_to_the_title_does_not_replay_the_intro() -> void:
	var app := _boot(true)
	await wait_frames(2)
	var intro := app.get_node_or_null("UI/IntroCinematic")
	assert_not_null(intro, "the boot starts on the letter")
	intro.call("skip")
	await wait_frames(4)
	assert_eq(String(app.get("current_screen")), "title")
	# Coming back to the title is not a launch: the boot gate must not fire again.
	app.call("show_title", true)
	await wait_frames(4)
	assert_eq(String(app.get("current_screen")), "title")
	assert_null(
		app.get_node_or_null("UI/IntroCinematic"),
		"only a new process launch replays the intro; HISTORIA is the explicit replay"
	)


func test_the_title_history_row_replays_the_intro() -> void:
	var app := _boot()
	await wait_frames(2)
	var title := app.get_node_or_null("UI/TitleScreen")
	assert_not_null(title, "the title must be up")
	title.emit_signal("history_requested")
	await wait_frames(3)
	assert_eq(String(app.get("current_screen")), "intro", "HISTORIA replays the cinematic")


func test_closing_the_last_page_and_leaving_hands_over_to_the_title() -> void:
	var app := _boot(true)
	await wait_frames(2)
	var intro := app.get_node_or_null("UI/IntroCinematic")
	assert_not_null(intro, "the letter must be running")
	intro.call("seek_page", CinematicTimeline.page_count() - 1)
	intro.call("advance", 1.0)
	intro.call("forward")
	intro.call("advance", IntroScript.LETTER_CLOSE_S + 0.1)
	intro.call("forward")
	intro.call("advance", IntroScript.EXIT_S + 0.1)
	await wait_frames(4)
	assert_eq(String(app.get("current_screen")), "title", "the last page closes the letter")
	assert_true(Settings.intro_seen, "reading the letter to the end marks it seen")


func test_the_intro_hints_name_the_real_skip_key() -> void:
	assert_string_contains(
		String(IntroScript.PRELUDE_HINT), "ESC", "the desk hint names the real skip key"
	)
	assert_string_contains(String(IntroScript.PRELUDE_HINT), "ESPACIO CONTINUAR")
	assert_string_contains(
		String(IntroScript.DIALOGUE_HINT), "ESC", "the dialogue hint names the real skip key"
	)
	assert_string_contains(String(IntroScript.DIALOGUE_HINT), "ESPACIO CONTINUAR")
	var app := _boot(true)
	await wait_frames(2)
	var prelude_hint := app.get_node_or_null("UI/IntroCinematic/PreludeHint") as Label
	assert_not_null(prelude_hint, "the desk hint is visible while Pip arrives")
	assert_string_contains(prelude_hint.text, "ESC")
	var intro := app.get_node_or_null("UI/IntroCinematic")
	intro.call("advance", IntroScript.PRELUDE_RUN_END_S + 0.01)
	var dialogue_hint := app.get_node_or_null("UI/IntroCinematic/Dialogue/ContinueHint") as Label
	assert_not_null(dialogue_hint, "the dialogue hint is visible while Pip talks")
	assert_string_contains(dialogue_hint.text, "ESC")


func test_escape_skips_the_intro_from_the_desk_phase() -> void:
	var app := _boot(true)
	await wait_frames(2)
	var intro := app.get_node_or_null("UI/IntroCinematic")
	assert_not_null(intro)
	intro.call("advance", IntroScript.SKIP_GRACE_S + 0.1)
	assert_eq(String(intro.call("phase")), "arrive", "ESC must work before the letter opens")
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	intro.call("_unhandled_input", event)
	await wait_frames(4)
	assert_eq(String(app.get("current_screen")), "title", "ESC at the desk returns to the title")
	assert_true(Settings.intro_seen, "the skip is recorded")
