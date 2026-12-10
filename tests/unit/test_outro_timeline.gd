extends GutTest
## The two actas are data plus pure functions: outcome, durations, the reveal curve and
## the exact copy. No clock, no tree, no RNG, no `Settings` read (D077).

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


func test_outcome_comes_from_the_result_and_defaults_to_a_tear() -> void:
	assert_eq(Timeline.outcome_for(VICTORY_RESULT), Timeline.OUTCOME_VICTORY)
	assert_eq(Timeline.outcome_for(DEFEAT_RESULT), Timeline.OUTCOME_DEFEAT)
	assert_eq(Timeline.outcome_for({}), Timeline.OUTCOME_DEFEAT, "an unread result must not pass")


func test_both_actas_run_twelve_seconds_with_an_eight_tenths_grace() -> void:
	assert_almost_eq(Timeline.VICTORY_S, 12.0, 0.001)
	assert_almost_eq(Timeline.DEFEAT_S, 12.0, 0.001)
	assert_almost_eq(Timeline.duration_for(Timeline.OUTCOME_VICTORY), 12.0, 0.001)
	assert_almost_eq(Timeline.duration_for(Timeline.OUTCOME_DEFEAT), 12.0, 0.001)
	assert_almost_eq(Timeline.SKIP_GRACE_S, 0.8, 0.001)
	assert_lt(Timeline.SKIP_GRACE_S, Timeline.ACT_ONE_END_S, "grace ends before act two")


func test_both_actas_carry_exactly_six_lines() -> void:
	assert_eq(Timeline.acta_lines(Timeline.OUTCOME_VICTORY, VICTORY_RESULT).size(), 6)
	assert_eq(Timeline.acta_lines(Timeline.OUTCOME_DEFEAT, DEFEAT_RESULT).size(), 6)


func test_victory_substitutes_every_number_and_closes_at_six() -> void:
	var lines := Timeline.acta_lines(Timeline.OUTCOME_VICTORY, VICTORY_RESULT)
	assert_eq(lines[0], "CIERRE A LAS 06:00.")
	assert_eq(lines[1], "SE ENTREGARON 41 MUNDOS LIMPIOS AL DUCTO.")
	assert_eq(lines[2], "PRECISIÓN 93%. FALLOS 5.")
	assert_eq(lines[3], "ESTABILIDAD REGISTRADA: 72%.")
	assert_eq(lines[4], "NO SE DECLARA DESGARRO.")
	assert_eq(lines[5], "EL PRÓXIMO TURNO ES A LAS 00:00.")


func test_defeat_prints_the_real_failure_time_and_never_a_surviving_percentage() -> void:
	var lines := Timeline.acta_lines(Timeline.OUTCOME_DEFEAT, DEFEAT_RESULT)
	assert_eq(lines[0], "CIERRE A LAS 05:47.", "05:47 comes from shift_time, not a constant")
	assert_eq(lines[1], "ESTABILIDAD REGISTRADA: 0%.")
	assert_eq(lines[2], "SE DECLARA DESGARRO UNIVERSAL.")
	assert_eq(lines[3], "NO PROCEDE PRÓRROGA.")
	assert_eq(lines[4], "LA CARGA NO ENTREGADA SE DESGARRA.")
	assert_eq(lines[5], "NO ES ACCIDENTE. ES LA LEY.")
	assert_eq(Timeline.close_clock(Timeline.OUTCOME_DEFEAT, {"shift_time": 0.0}), "00:00")


func test_victory_ignores_shift_time() -> void:
	assert_eq(
		Timeline.close_clock(Timeline.OUTCOME_VICTORY, {"shift_time": 123.0}),
		"06:00",
		"the legal close is fixed at 06:00 (LORE §8)"
	)


func test_documents_headlines_and_stamps_are_fixed() -> void:
	assert_eq(Timeline.doc_title(Timeline.OUTCOME_VICTORY), "ACTA DE CIERRE")
	assert_eq(Timeline.doc_title(Timeline.OUTCOME_DEFEAT), "ACTA DE SINIESTRO")
	assert_eq(Timeline.headline(Timeline.OUTCOME_VICTORY), "TURNO CERRADO")
	assert_eq(Timeline.headline(Timeline.OUTCOME_DEFEAT), "DESGARRO UNIVERSAL")
	assert_eq(Timeline.stamp_text(Timeline.OUTCOME_VICTORY), "CONFORME")
	assert_eq(Timeline.stamp_text(Timeline.OUTCOME_DEFEAT), "NO CONFORME")


func test_footer_prints_only_a_positive_order_number() -> void:
	assert_eq(Timeline.footer({"seed": 7001}), "OPERARIO 07 · PEDIDO 7001")
	assert_eq(Timeline.footer({"seed": 0}), "", "a zero seed leaves the field blank")
	assert_eq(Timeline.footer({}), "", "a missing seed leaves the field blank")


func test_safe_defaults_never_emit_a_broken_number() -> void:
	var lines := Timeline.acta_lines(Timeline.OUTCOME_VICTORY, {})
	assert_eq(lines[1], "SE ENTREGARON 0 MUNDOS LIMPIOS AL DUCTO.")
	assert_eq(lines[2], "PRECISIÓN 0%. FALLOS 0.")
	assert_eq(lines[3], "ESTABILIDAD REGISTRADA: 0%.")
	var clamped := Timeline.acta_lines(
		Timeline.OUTCOME_VICTORY, {"delivered": 99999, "accuracy": 3.0, "stability": 500.0}
	)
	assert_eq(clamped[1], "SE ENTREGARON 999 MUNDOS LIMPIOS AL DUCTO.")
	assert_eq(clamped[2], "PRECISIÓN 100%. FALLOS 0.")
	assert_eq(clamped[3], "ESTABILIDAD REGISTRADA: 100%.")


func test_the_acta_is_not_visible_before_its_act() -> void:
	assert_false(Timeline.acta_visible(0.0))
	assert_false(Timeline.acta_visible(Timeline.ACT_TWO_END_S - 0.01))
	assert_true(Timeline.acta_visible(Timeline.ACT_TWO_END_S))
	assert_almost_eq(Timeline.acta_rise(Timeline.ACT_TWO_END_S), 0.0, 0.001)
	assert_almost_eq(Timeline.acta_rise(Timeline.ACT_TWO_END_S + Timeline.ACTA_RISE_S), 1.0, 0.001)


func test_lines_reveal_one_by_one_and_the_stamp_lands_last() -> void:
	for index in range(Timeline.ACTA_LINE_COUNT):
		assert_almost_eq(Timeline.line_alpha(Timeline.LINE_START_S, index), 0.0, 0.001)
		assert_true(Timeline.line_reveal(Timeline.LINE_START_S + float(index) * 1.0 + 0.01, index))
		assert_almost_eq(
			Timeline.line_alpha(
				Timeline.LINE_START_S + float(index) * Timeline.LINE_STEP_S + Timeline.LINE_FADE_S,
				index
			),
			1.0,
			0.001
		)
	assert_almost_eq(Timeline.line_alpha(9.0, 99), 0.0, 0.001, "out-of-range line is empty")
	assert_lt(Timeline.STAMP_S, Timeline.FADE_OUT_START_S, "the stamp is visible before the fade")
	assert_almost_eq(Timeline.stamp_alpha(Timeline.STAMP_S), 0.0, 0.001)
	assert_almost_eq(Timeline.stamp_alpha(Timeline.STAMP_S + Timeline.STAMP_FADE_S), 1.0, 0.001)


func test_fade_covers_the_first_and_last_frames() -> void:
	assert_almost_eq(Timeline.fade_alpha(0.0), 1.0, 0.001)
	assert_almost_eq(Timeline.fade_alpha(Timeline.FADE_IN_S), 0.0, 0.001)
	assert_almost_eq(Timeline.fade_alpha(5.0), 0.0, 0.001)
	assert_almost_eq(Timeline.fade_alpha(Timeline.FADE_OUT_START_S), 0.0, 0.001)
	assert_almost_eq(Timeline.fade_alpha(12.0), 1.0, 0.001)


func test_every_line_fits_the_48_character_budget() -> void:
	for outcome: StringName in [Timeline.OUTCOME_VICTORY, Timeline.OUTCOME_DEFEAT]:
		var result := VICTORY_RESULT if outcome == Timeline.OUTCOME_VICTORY else DEFEAT_RESULT
		for line in Timeline.acta_lines(outcome, result):
			assert_lte(line.length(), 48, "line too long: '%s'" % line)


func test_every_line_fits_the_acta_column_in_the_real_font() -> void:
	var font := UITheme.font()
	var bold := UITheme.font_bold()
	assert_not_null(font, "the pixel font must load")
	assert_not_null(bold, "the headline font must load")
	for outcome: StringName in [Timeline.OUTCOME_VICTORY, Timeline.OUTCOME_DEFEAT]:
		var result := VICTORY_RESULT if outcome == Timeline.OUTCOME_VICTORY else DEFEAT_RESULT
		var title := Timeline.doc_title(outcome)
		assert_lte(
			bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FONT_H1).x,
			Timeline.MAX_ACTA_TEXT_W,
			"doc title '%s' overflows" % title
		)
		var headline := Timeline.headline(outcome)
		assert_lte(
			bold.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FONT_H2).x,
			Timeline.MAX_ACTA_TEXT_W,
			"headline '%s' overflows" % headline
		)
		for line in Timeline.acta_lines(outcome, result):
			assert_lte(
				font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FONT_BODY).x,
				Timeline.MAX_ACTA_TEXT_W,
				"line '%s' overflows the acta column" % line
			)


func test_the_copy_passes_the_banned_tic_checklist() -> void:
	var text := _all_copy()
	var lower := text.to_lower()
	for tic: String in ["¡", "!"]:
		assert_false(text.contains(tic), "no exclamation marks")
	for tic: String in ["NO SOLO", "SINO TAMBIÉN", "MÁS QUE", "EN LUGAR DE"]:
		assert_false(text.contains(tic), "negative parallelism: %s" % tic)
	for word: String in [
		"CRUCIAL",
		"FUNDAMENTAL",
		"VIBRANTE",
		"PANORAMA",
		"TESTIMONIO",
		"METICULOS",
		"ROBUSTO",
		"CLAVE",
		"VITAL"
	]:
		assert_false(text.contains(word), "AI vocabulary: %s" % word)
	var second_person := RegEx.new()
	second_person.compile("\\b(TÚ|TU|HAS|PUEDES)\\b")
	assert_null(second_person.search(text), "the acta never addresses the player")
	var gerund := RegEx.new()
	gerund.compile("(ANDO|IENDO)\\.$")
	for line in _all_lines():
		assert_null(gerund.search(line), "line ends in a gerund: '%s'" % line)
	for outcome: StringName in [Timeline.OUTCOME_VICTORY, Timeline.OUTCOME_DEFEAT]:
		var result := VICTORY_RESULT if outcome == Timeline.OUTCOME_VICTORY else DEFEAT_RESULT
		var lines := Timeline.acta_lines(outcome, result)
		for index in range(lines.size() - 2):
			var lengths := [
				lines[index].length(), lines[index + 1].length(), lines[index + 2].length()
			]
			var spread: int = int(lengths.max()) - int(lengths.min())
			assert_gt(
				spread, 2, "three consecutive lines share a shape in %s: %s" % [outcome, lengths]
			)
	assert_true(lower.contains("operario 07"), "the acta addresses the operator, not the player")


func test_the_timeline_is_repeatable_and_contains_no_rng() -> void:
	var first := Timeline.acta_lines(Timeline.OUTCOME_DEFEAT, DEFEAT_RESULT)
	var second := Timeline.acta_lines(Timeline.OUTCOME_DEFEAT, DEFEAT_RESULT)
	assert_eq(first, second, "same result, same acta")
	var source := (Timeline as GDScript).source_code
	assert_false(source.contains("RandomNumberGenerator"), "the timeline must not roll dice")
	assert_false(source.contains("randi("), "the timeline must not call randi")
	assert_false(source.contains("randf("), "the timeline must not call randf")
	assert_false(source.contains("Settings."), "the timeline must not read Settings")


func _all_lines() -> Array[String]:
	var lines: Array[String] = []
	for outcome: StringName in [Timeline.OUTCOME_VICTORY, Timeline.OUTCOME_DEFEAT]:
		var result := VICTORY_RESULT if outcome == Timeline.OUTCOME_VICTORY else DEFEAT_RESULT
		for line in Timeline.acta_lines(outcome, result):
			lines.append(line)
	return lines


func _all_copy() -> String:
	var text := ""
	for line in _all_lines():
		text += line + "\n"
	text += Timeline.doc_title(Timeline.OUTCOME_VICTORY) + "\n"
	text += Timeline.doc_title(Timeline.OUTCOME_DEFEAT) + "\n"
	text += Timeline.headline(Timeline.OUTCOME_VICTORY) + "\n"
	text += Timeline.headline(Timeline.OUTCOME_DEFEAT) + "\n"
	text += Timeline.stamp_text(Timeline.OUTCOME_VICTORY) + "\n"
	text += Timeline.stamp_text(Timeline.OUTCOME_DEFEAT) + "\n"
	text += Timeline.footer(VICTORY_RESULT) + "\n"
	return text.to_upper()
