extends GutTest
## FeedbackBus policy: pure resolve, voice stealing, guards, cooldowns, act window,
## ducking and the reduce-motion contract (docs/FEEDBACK_RESEARCH.md §7.2–§7.6).

const GRADE := RhythmEvaluator.Grade
const ALL_EVENTS: Array[StringName] = [
	&"grade",
	&"delivery",
	&"combo",
	&"combo_bell",
	&"shredder",
	&"jam",
	&"explosion",
	&"heartbeat",
	&"danger_enter",
	&"turbulence_tick",
	&"stability_damage",
	&"stability_gain",
]


func before_each() -> void:
	FeedbackBus.reset_state()
	FeedbackBus.set_test_clock(0)
	Juice.release_motion()
	Settings.reduce_motion = false


func after_each() -> void:
	FeedbackBus.reset_state()
	FeedbackBus.set_test_clock(-1)
	Juice.release_motion()
	Settings.reduce_motion = false


# --- pure resolve -----------------------------------------------------------


func test_resolve_perfect_is_a_short_click_with_motion() -> void:
	var plan := FeedbackBus.resolve(&"grade", {&"grade": GRADE.PERFECT})
	assert_eq(plan[&"sound"], &"ui_click")
	assert_almost_eq(float(plan[&"pitch"]), 1.50, 0.001)
	assert_eq(int(plan[&"priority"]), FeedbackBus.Priority.MAJOR)
	assert_eq(int(plan[&"cooldown_ms"]), 80)
	assert_ne(int(plan[&"motion"]) & FeedbackBus.Motion.SHAKE, 0)


func test_resolve_good_is_cheaper_than_perfect() -> void:
	var perfect := FeedbackBus.resolve(&"grade", {&"grade": GRADE.PERFECT})
	var good := FeedbackBus.resolve(&"grade", {&"grade": GRADE.GOOD})
	assert_lt(float(good[&"pitch"]), float(perfect[&"pitch"]))
	assert_lt(float(good[&"volume_db"]), float(perfect[&"volume_db"]), "GOOD is quieter")


func test_miss_has_no_motion_at_all() -> void:
	var plan := FeedbackBus.resolve(&"grade", {&"grade": GRADE.MISS})
	assert_eq(int(plan[&"motion"]), FeedbackBus.Motion.NONE)
	assert_almost_eq(float(plan[&"shake"]), 0.0, 0.0001)
	assert_almost_eq(float(plan[&"hitstop"]), 0.0, 0.0001)
	assert_almost_eq(float(plan[&"zoom"]), 0.0, 0.0001)
	assert_false(bool(plan[&"flash"]))
	assert_almost_eq(float(plan[&"pitch"]), 0.70, 0.001, "quiet falling tick")


func test_reduce_motion_keeps_audio_but_cuts_motion() -> void:
	var normal := FeedbackBus.resolve(&"grade", {&"grade": GRADE.PERFECT})
	var reduced := FeedbackBus.resolve(&"grade", {&"grade": GRADE.PERFECT, &"reduce_motion": true})
	assert_almost_eq(float(reduced[&"pitch"]), float(normal[&"pitch"]), 0.0001)
	assert_almost_eq(float(reduced[&"volume_db"]), float(normal[&"volume_db"]), 0.0001)
	assert_eq(int(reduced[&"motion"]), FeedbackBus.Motion.NONE)
	assert_eq(int(reduced[&"priority"]), int(normal[&"priority"]))


func test_unknown_event_is_silent() -> void:
	var plan := FeedbackBus.resolve(&"not_a_cue")
	assert_eq(plan[&"sound"], FeedbackBus.SOUND_NONE)
	assert_eq(int(plan[&"motion"]), FeedbackBus.Motion.NONE)


func test_explosion_is_the_only_act_and_ducks() -> void:
	var plan := FeedbackBus.resolve(&"explosion")
	assert_eq(int(plan[&"priority"]), FeedbackBus.Priority.ACT)
	assert_lt(float(plan[&"duck_db"]), 0.0)
	assert_ne(int(plan[&"motion"]) & FeedbackBus.Motion.HITSTOP, 0)


func test_punishment_is_never_louder_than_the_act() -> void:
	var act := FeedbackBus.resolve(&"explosion")
	for event in FeedbackBus.PUNISH_EVENTS:
		var plan := FeedbackBus.resolve(event)
		assert_lte(
			float(plan[&"volume_db"]),
			float(act[&"volume_db"]),
			"%s must not be louder than the act" % event
		)


func test_no_new_audio_assets_are_referenced() -> void:
	for sound in FeedbackBus.SOUND_FILES:
		var path := FeedbackBus.SFX_DIR + String(FeedbackBus.SOUND_FILES[sound])
		assert_true(ResourceLoader.exists(path), "shipped asset: " + path)


func test_every_resolved_sound_is_mapped_and_loaded() -> void:
	for event in ALL_EVENTS:
		var plan := FeedbackBus.resolve(event)
		var sound := StringName(plan[&"sound"])
		assert_ne(sound, FeedbackBus.SOUND_NONE, "%s must resolve to a sample" % event)
		assert_true(
			FeedbackBus.SOUND_FILES.has(sound),
			"%s resolved to an unmapped sound id: %s" % [event, sound]
		)
		assert_not_null(
			FeedbackBus.stream_for(sound), "%s has no loadable stream: %s" % [event, sound]
		)


func test_every_mapped_sound_has_a_loadable_stream() -> void:
	for sound in FeedbackBus.SOUND_FILES:
		assert_not_null(FeedbackBus.stream_for(sound), "mapped but silent: %s" % sound)


# --- combo ladder -----------------------------------------------------------


func test_combo_pitch_is_monotonic_and_capped() -> void:
	assert_eq(FeedbackBus.COMBO_MAX, Config.COMBO_MAX, "the bus mirrors the gameplay cap")
	var previous := 0.0
	for combo in range(1, 9):
		var pitch := FeedbackBus.combo_pitch(combo)
		assert_gt(pitch, previous)
		previous = pitch
	assert_almost_eq(FeedbackBus.combo_pitch(8), 1.4983, 0.001)
	assert_lte(FeedbackBus.combo_pitch(8), 1.5)
	assert_almost_eq(FeedbackBus.combo_pitch(99), FeedbackBus.combo_pitch(8), 0.0001)
	assert_almost_eq(FeedbackBus.combo_pitch(1), 1.0, 0.0001)


# --- voice allocation -------------------------------------------------------


func test_voice_pool_has_six_voices() -> void:
	assert_eq(FeedbackBus.VOICES, 6)
	assert_eq(FeedbackBus.POLICY[&"voices"], 6)


func test_pick_voice_uses_a_free_slot_first() -> void:
	assert_eq(FeedbackBus.pick_voice([2, 2], [10, 20], 1), 2)


func test_pick_voice_steals_the_oldest_same_priority() -> void:
	assert_eq(FeedbackBus.pick_voice([2, 2, 2, 2, 2, 2], [10, 90, 30, 40, 50, 60], 2), 1)


func test_pick_voice_steals_a_less_important_occupant() -> void:
	# Occupant priority 4 is less important than the incoming priority 1; the oldest 4 wins.
	assert_eq(FeedbackBus.pick_voice([4, 4, 4, 4, 4, 3], [1, 2, 3, 4, 5, 6], 1), 4)


func test_pick_voice_drops_when_every_occupant_matters_more() -> void:
	assert_eq(FeedbackBus.pick_voice([1, 1, 1, 1, 1, 1], [1, 2, 3, 4, 5, 6], 4), -1)


# --- guards and cooldowns ---------------------------------------------------


func test_same_grade_tick_cannot_stack() -> void:
	FeedbackBus.set_test_clock(1000)
	assert_true(FeedbackBus.play(&"grade", {&"grade": GRADE.PERFECT}))
	FeedbackBus.set_test_clock(1020)
	assert_false(FeedbackBus.play(&"grade", {&"grade": GRADE.PERFECT}), "20 ms later")
	assert_eq(FeedbackBus.played_count, 1)


func test_grade_cooldown_expires() -> void:
	FeedbackBus.set_test_clock(1000)
	assert_true(FeedbackBus.play(&"grade", {&"grade": GRADE.PERFECT}))
	FeedbackBus.set_test_clock(1081)
	assert_true(FeedbackBus.play(&"grade", {&"grade": GRADE.PERFECT}), "81 ms later")


func test_act_window_blocks_a_second_act_for_ten_seconds() -> void:
	FeedbackBus.set_test_clock(0)
	assert_true(FeedbackBus.play(&"explosion"))
	FeedbackBus.set_test_clock(5000)
	assert_false(FeedbackBus.play(&"explosion"), "no second act inside 10 s")
	FeedbackBus.set_test_clock(10001)
	assert_true(FeedbackBus.play(&"explosion"))


func test_act_blocks_heartbeat_and_reward_in_its_hold() -> void:
	FeedbackBus.set_test_clock(0)
	assert_true(FeedbackBus.play(&"explosion"))
	FeedbackBus.set_test_clock(100)
	assert_false(FeedbackBus.play(&"heartbeat"))
	assert_false(FeedbackBus.play(&"grade", {&"grade": GRADE.PERFECT}))
	FeedbackBus.set_test_clock(501)
	assert_true(FeedbackBus.play(&"heartbeat"))


func test_delivery_wins_the_grade_tick() -> void:
	FeedbackBus.set_test_clock(1000)
	assert_true(FeedbackBus.play(&"delivery"))
	FeedbackBus.set_test_clock(1200)
	assert_false(FeedbackBus.play(&"grade", {&"grade": GRADE.PERFECT}))
	FeedbackBus.set_test_clock(1301)
	assert_true(FeedbackBus.play(&"grade", {&"grade": GRADE.PERFECT}))


func test_big_cues_are_guarded_at_one_hundred_twenty_ms() -> void:
	FeedbackBus.set_test_clock(0)
	assert_true(FeedbackBus.play(&"jam"))
	FeedbackBus.set_test_clock(50)
	assert_false(FeedbackBus.play(&"danger_enter"), "two big cues in 50 ms")
	FeedbackBus.set_test_clock(130)
	assert_true(FeedbackBus.play(&"danger_enter"))


func test_suppression_reason_is_reported() -> void:
	FeedbackBus.set_test_clock(1000)
	assert_true(FeedbackBus.play(&"explosion"))
	FeedbackBus.set_test_clock(1100)
	assert_false(FeedbackBus.play(&"heartbeat"))
	assert_eq(FeedbackBus.last_suppressed_reason, &"act_hold")
	assert_eq(FeedbackBus.suppressed_count, 1)


func test_play_reads_the_live_reduce_motion_setting() -> void:
	Settings.reduce_motion = true
	FeedbackBus.set_test_clock(1000)
	assert_true(FeedbackBus.play(&"grade", {&"grade": GRADE.PERFECT}))
	assert_almost_eq(float(Juice.trauma), 0.0, 0.0001, "motion is cut before it reaches Juice")
	assert_eq(FeedbackBus.played_count, 1, "the audio still plays")


# --- combo layer must survive the grade tick (D075 review fix) --------------


func test_combo_layer_is_not_suppressed_by_the_grade_tick() -> void:
	FeedbackBus.set_test_clock(1000)
	assert_true(FeedbackBus.play(&"grade", {&"grade": GRADE.PERFECT}))
	FeedbackBus.set_test_clock(1001)
	assert_true(FeedbackBus.play(&"combo", {&"combo": 4}), "1 ms later the ×4 layer still speaks")
	assert_eq(FeedbackBus.played_count, 2)
	assert_eq(FeedbackBus.last_played_event, &"combo")
	var grade_plan := FeedbackBus.resolve(&"grade", {&"grade": GRADE.PERFECT})
	var combo_plan := FeedbackBus.resolve(&"combo", {&"combo": 4})
	assert_ne(
		StringName(combo_plan[&"sound"]),
		StringName(grade_plan[&"sound"]),
		"the combo layer must not share the grade tick's sample"
	)


func test_x8_bell_is_not_suppressed_by_the_combo_layer() -> void:
	FeedbackBus.set_test_clock(2000)
	assert_true(FeedbackBus.play(&"combo", {&"combo": 8}))
	FeedbackBus.set_test_clock(2001)
	assert_true(FeedbackBus.play(&"combo_bell"), "the ×8 layer is a second, distinct voice")
	assert_eq(FeedbackBus.played_count, 2)
	assert_eq(FeedbackBus.last_played_event, &"combo_bell")
	var combo_plan := FeedbackBus.resolve(&"combo", {&"combo": 8})
	var bell_plan := FeedbackBus.resolve(&"combo_bell")
	assert_ne(StringName(bell_plan[&"sound"]), StringName(combo_plan[&"sound"]))
	assert_ne(StringName(bell_plan[&"sound"]), StringName(FeedbackBus.resolve(&"grade")[&"sound"]))
