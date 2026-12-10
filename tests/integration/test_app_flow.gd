extends GutTest
## App-level screen flow: title → shift → end → restart/menu, with no dead ends.

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const IntroScript := preload("res://scripts/ui/IntroCinematic.gd")


func before_each() -> void:
	Settings.tutorial_completed = true
	Settings.tutorial_skipped = false
	Settings.first_run_done = true
	# These tests are about the flow after the intro; the intro has its own pair below.
	Settings.intro_seen = true


func after_each() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	BeatConductor.stop()
	BeatConductor.set_stream(null, 0.0)


func test_boot_lands_on_the_title() -> void:
	var app := MAIN_SCENE.instantiate()
	add_child_autofree(app)
	await wait_frames(2)
	assert_eq(String(app.get("current_screen")), "title")
	assert_not_null(app.get_node_or_null("UI"))
	assert_null(app.get("level"), "no level is running on the title")


func test_start_shift_builds_a_level_and_pauses() -> void:
	var app := MAIN_SCENE.instantiate()
	add_child_autofree(app)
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
	var app := MAIN_SCENE.instantiate()
	add_child_autofree(app)
	await app.call("start_shift", false)
	var level := app.get("level") as Node
	assert_not_null(level)
	GameState.add_stability(-500.0, "test")
	await wait_frames(2)
	assert_eq(String(app.get("current_screen")), "end")
	var end_screen := app.get_node_or_null("UI/EndFallback")
	if end_screen == null:
		end_screen = app.get_node_or_null("UI/EndScreen")
	assert_not_null(end_screen, "the end screen is shown")
	app.call("quit_to_menu")
	await wait_frames(12)
	assert_eq(String(app.get("current_screen")), "title")
	assert_null(app.get("level"), "the level is released when returning to the title")


func test_first_launch_plays_the_intro_before_the_title() -> void:
	Settings.intro_seen = false
	var app := MAIN_SCENE.instantiate()
	add_child_autofree(app)
	await wait_frames(2)
	assert_eq(
		String(app.get("current_screen")), "intro", "the lore plays once, on the first launch"
	)
	assert_false(Settings.intro_seen, "the flag is only set when the reel ends")
	assert_not_null(app.get_node_or_null("UI/IntroCinematic"), "the cinematic is on screen")


func test_the_intro_hands_over_to_the_title_and_is_remembered() -> void:
	Settings.intro_seen = false
	var app := MAIN_SCENE.instantiate()
	add_child_autofree(app)
	await wait_frames(2)
	var intro := app.get_node_or_null("UI/IntroCinematic")
	assert_not_null(intro, "the cinematic must be running")
	intro.call("skip")
	await wait_frames(4)
	assert_eq(String(app.get("current_screen")), "title", "skipping lands on the title")
	assert_true(Settings.intro_seen, "a skipped intro is still a seen intro")
	Settings.intro_seen = true


func test_the_title_history_row_replays_the_intro() -> void:
	var app := MAIN_SCENE.instantiate()
	add_child_autofree(app)
	await wait_frames(2)
	var title := app.get_node_or_null("UI/TitleScreen")
	assert_not_null(title, "the title must be up")
	title.emit_signal("history_requested")
	await wait_frames(3)
	assert_eq(String(app.get("current_screen")), "intro", "HISTORIA replays the cinematic")


func test_closing_the_last_page_and_leaving_hands_over_to_the_title() -> void:
	Settings.intro_seen = false
	var app := MAIN_SCENE.instantiate()
	add_child_autofree(app)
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
	Settings.intro_seen = true
