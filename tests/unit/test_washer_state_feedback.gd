extends GutTest
## Regression for the inverted washer camera map (docs/FEEDBACK_RESEARCH.md §3.2 G3,
## §5.4) and for the MISS cue policy.

const MAIN_LEVEL := preload("res://scripts/main/MainLevel.gd")
const WASHER_SCENE := preload("res://scenes/entities/CosmicWasher.tscn")


func before_each() -> void:
	GameState.reset(77)
	FeedbackBus.reset_state()
	FeedbackBus.set_test_clock(0)
	Juice.release_motion()


func after_each() -> void:
	FeedbackBus.reset_state()
	FeedbackBus.set_test_clock(-1)
	Juice.release_motion()


func test_done_is_silent_for_the_camera() -> void:
	var plan := MAIN_LEVEL.camera_feedback_for_state(MAIN_LEVEL.STATE_DONE)
	assert_eq(StringName(plan.get(&"event", &"")), &"", "DONE is not an act")
	assert_almost_eq(float(plan.get(&"shake", 0.0)), 0.0, 0.0001)
	assert_almost_eq(float(plan.get(&"hitstop", 0.0)), 0.0, 0.0001)


func test_broken_owns_the_act() -> void:
	var plan := MAIN_LEVEL.camera_feedback_for_state(MAIN_LEVEL.STATE_BROKEN)
	assert_eq(StringName(plan.get(&"event", &"")), &"explosion")
	assert_gte(float(plan.get(&"shake", 0.0)), 0.5)
	assert_gt(float(plan.get(&"hitstop", 0.0)), 0.0)
	var cue := FeedbackBus.resolve(&"explosion")
	assert_ne(int(cue[&"motion"]) & FeedbackBus.Motion.SHAKE, 0)
	assert_ne(int(cue[&"motion"]) & FeedbackBus.Motion.HITSTOP, 0)


func test_turbulent_keeps_the_small_shake() -> void:
	var plan := MAIN_LEVEL.camera_feedback_for_state(MAIN_LEVEL.STATE_TURBULENT)
	assert_eq(StringName(plan.get(&"event", &"")), &"")
	assert_almost_eq(float(plan.get(&"shake", 0.0)), 0.22, 0.0001)


func test_miss_never_moves_the_camera() -> void:
	var plan := FeedbackBus.resolve(
		&"grade", {&"grade": RhythmEvaluator.Grade.MISS, &"reduce_motion": false}
	)
	assert_eq(int(plan[&"motion"]), FeedbackBus.Motion.NONE)
	FeedbackBus.set_test_clock(1000)
	assert_true(FeedbackBus.play(&"grade", {&"grade": RhythmEvaluator.Grade.MISS}))
	assert_almost_eq(float(Juice.trauma), 0.0, 0.0001, "a MISS is not a camera event")
	assert_almost_eq(float(Juice.get_zoom_punch()), 0.0, 0.0001)


func test_miss_pulse_is_local_and_does_not_touch_stability() -> void:
	var washer := WASHER_SCENE.instantiate() as CosmicWasher
	add_child_autofree(washer)
	washer.configure(&"washer_nw", Rect2(36, 32, 48, 48), Vector2(60, 80), &"red")
	var before := GameState.stability
	washer.pulse_miss()
	assert_true(washer.miss_pulse_active())
	assert_almost_eq(GameState.stability, before, 0.0001, "presentation only")
