extends GutTest
## The acta scene: the reveal is a pure function of `_t`, the sheet stays out of act one,
## and the skip rule is the intro's rule (D077).

const SCENE := preload("res://scenes/ui/OutroCinematic.tscn")
const Timeline := preload("res://scripts/logic/OutroTimeline.gd")

const VICTORY_RESULT := {
	"victory": true,
	"delivered": 41,
	"accuracy": 0.93,
	"miss": 5,
	"stability": 72.0,
	"shift_time": 480.0,
	"seed": 7001,
}
const DEFEAT_RESULT := {
	"victory": false,
	"delivered": 23,
	"accuracy": 0.71,
	"miss": 19,
	"stability": 0.0,
	"shift_time": 463.0,
	"seed": 7001,
}


func before_each() -> void:
	Settings.reset_to_defaults()


func after_each() -> void:
	Settings.reset_to_defaults()


func _spawn(result: Dictionary, reduce_motion: bool = false) -> Control:
	Settings.reduce_motion = reduce_motion
	var screen := SCENE.instantiate() as Control
	screen.call("setup", result)
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.set_process(false)
	return screen


func test_a_victory_acta_shows_the_victory_document() -> void:
	var screen := await _spawn(VICTORY_RESULT)
	assert_eq(screen.call("outcome"), Timeline.OUTCOME_VICTORY)
	screen.call("seek", 9.5)
	assert_eq((screen.get_node("Acta/DocTitle") as Label).text, "ACTA DE CIERRE")
	assert_eq((screen.get_node("Acta/Headline") as Label).text, "TURNO CERRADO")


func test_a_defeat_acta_shows_the_tear_document_and_the_real_clock() -> void:
	var screen := await _spawn(DEFEAT_RESULT)
	assert_eq(screen.call("outcome"), Timeline.OUTCOME_DEFEAT)
	screen.call("seek", 9.5)
	assert_eq((screen.get_node("Acta/DocTitle") as Label).text, "ACTA DE SINIESTRO")
	assert_eq((screen.get_node("Acta/Headline") as Label).text, "DESGARRO UNIVERSAL")
	assert_eq((screen.get_node("Plaque/Clock") as Label).text, "05:47")


func test_the_acta_is_not_visible_before_its_act() -> void:
	var screen := await _spawn(VICTORY_RESULT)
	var acta := screen.call("acta_layer") as Control
	assert_false(acta.visible, "act one is the room only")
	screen.call("advance", Timeline.ACT_TWO_END_S - 0.1)
	assert_false(acta.visible, "the sheet waits for the second act break")
	screen.call("advance", 0.2)
	assert_true(acta.visible, "the sheet rises once act two is over")


func test_advance_and_seek_reproduce_the_same_frame() -> void:
	var advanced := await _spawn(VICTORY_RESULT)
	var sought := await _spawn(VICTORY_RESULT)
	advanced.call("seek", 0.0)
	advanced.call("advance", 9.5)
	sought.call("seek", 9.5)
	assert_almost_eq(float(advanced.call("clock")), float(sought.call("clock")), 0.001)
	assert_eq(
		(advanced.get_node("Acta/DocTitle") as Label).text,
		(sought.get_node("Acta/DocTitle") as Label).text
	)
	for index in range(Timeline.ACTA_LINE_COUNT):
		var a := advanced.get_node("Acta/Line%d" % index) as Label
		var b := sought.get_node("Acta/Line%d" % index) as Label
		assert_eq(a.text, b.text, "line %d text" % index)
		assert_almost_eq(a.modulate.a, b.modulate.a, 0.001, "line %d alpha" % index)
	assert_eq(
		(advanced.call("acta_layer") as Control).position,
		(sought.call("acta_layer") as Control).position,
		"the paper sits on the same whole pixel"
	)


func test_seek_is_idempotent_and_never_finishes() -> void:
	var screen := await _spawn(DEFEAT_RESULT)
	watch_signals(screen)
	screen.call("seek", 9.5)
	screen.call("seek", 9.5)
	assert_false(bool(screen.call("is_done")))
	assert_signal_not_emitted(screen, "finished")


func test_skip_before_the_grace_does_nothing() -> void:
	var screen := await _spawn(VICTORY_RESULT)
	watch_signals(screen)
	screen.call("advance", Timeline.SKIP_GRACE_S - 0.2)
	screen.call("skip")
	assert_false(bool(screen.call("is_done")), "the opening press must not skip the acta")
	assert_signal_not_emitted(screen, "skipped")


func test_skip_after_the_grace_emits_skipped_exactly_once() -> void:
	var screen := await _spawn(VICTORY_RESULT)
	watch_signals(screen)
	screen.call("advance", Timeline.SKIP_GRACE_S + 0.1)
	screen.call("skip")
	assert_true(bool(screen.call("is_done")))
	assert_signal_emit_count(screen, "skipped", 1)
	screen.call("skip")
	assert_signal_emit_count(screen, "skipped", 1, "a second skip is a no-op")


func test_escape_space_and_enter_all_skip_after_the_grace() -> void:
	for keycode: Key in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
		var screen := await _spawn(VICTORY_RESULT)
		watch_signals(screen)
		screen.call("advance", Timeline.SKIP_GRACE_S + 0.1)
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = true
		screen.call("_unhandled_input", event)
		assert_signal_emit_count(screen, "skipped", 1, "key %s must skip" % keycode)


func test_advancing_past_the_duration_finishes_exactly_once() -> void:
	var screen := await _spawn(VICTORY_RESULT)
	watch_signals(screen)
	screen.call("advance", Timeline.VICTORY_S + 0.5)
	assert_true(bool(screen.call("is_done")))
	assert_signal_emit_count(screen, "finished", 1)
	screen.call("advance", 1.0)
	assert_signal_emit_count(screen, "finished", 1, "the acta cannot finish twice")


func test_reduce_motion_keeps_every_text_channel() -> void:
	var screen := await _spawn(DEFEAT_RESULT, true)
	screen.call("seek", 9.7)
	var acta := screen.call("acta_layer") as Control
	assert_true(acta.visible, "the sheet still rises")
	assert_eq(
		(acta.get_node("Letterhead") as Label).text,
		Timeline.LETTERHEAD,
		"the letterhead survives reduce-motion"
	)
	for index in range(Timeline.ACTA_LINE_COUNT):
		var label := acta.get_node("Line%d" % index) as Label
		assert_true(label.visible, "line %d is still shown" % index)
		assert_ne(label.text, "", "line %d still carries its copy" % index)
	screen.call("seek", 10.4)
	assert_true((acta.get_node("Stamp") as Control).visible, "the stamp is a text channel")
	assert_eq((screen.get_node("Room") as Node2D).position, Vector2.ZERO, "no drift")


func test_the_scene_has_no_timer_and_no_rng() -> void:
	var screen := await _spawn(VICTORY_RESULT)
	assert_true(_timers(screen).is_empty(), "the clock is `_t`, never a Timer")
	var source := (load("res://scripts/ui/OutroCinematic.gd") as GDScript).source_code
	assert_false(source.contains("FeedbackBus."), "the acta stamp must not enter the act window")
	assert_false(source.contains("RandomNumberGenerator"), "no RNG in the scene")
	assert_false(source.contains("randf("), "no random values in the scene")
	assert_false(source.contains("randi("), "no random values in the scene")


func test_setup_after_entering_the_tree_rebuilds_the_document() -> void:
	var screen := SCENE.instantiate() as Control
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.set_process(false)
	screen.call("seek", 9.5)
	assert_eq((screen.get_node("Acta/DocTitle") as Label).text, "ACTA DE CIERRE")
	screen.call("setup", DEFEAT_RESULT)
	screen.call("seek", 9.5)
	assert_eq((screen.get_node("Acta/DocTitle") as Label).text, "ACTA DE SINIESTRO")
	assert_eq((screen.get_node("Plaque/Clock") as Label).text, "05:47")


func test_the_footer_prints_the_order_number_only_when_there_is_one() -> void:
	var screen := await _spawn(VICTORY_RESULT)
	screen.call("seek", 9.5)
	assert_eq((screen.get_node("Acta/Footer") as Label).text, "OPERARIO 07 · PEDIDO 7001")
	var anonymous := await _spawn({"victory": true, "seed": 0})
	anonymous.call("seek", 9.5)
	assert_false((anonymous.get_node("Acta/Footer") as Label).visible)


func _timers(node: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child in node.get_children():
		if child is Timer:
			found.append(child)
		found.append_array(_timers(child))
	return found
