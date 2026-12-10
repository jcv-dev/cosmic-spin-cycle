extends GutTest
## Vesta's letter is data plus pure functions: the page lookup, the typing curve and the
## text budget of the letter column. Pages have no clock of their own (D068): the player
## turns them, so every function here takes a page index and a time on that page.

const Timeline := preload("res://scripts/logic/CinematicTimeline.gd")


func test_every_page_states_one_idea_and_explains_it_in_three_lines_or_fewer() -> void:
	assert_gte(Timeline.page_count(), 5, "the letter needs at least five pages")
	var seen := {}
	for index in range(Timeline.page_count()):
		var shot: Dictionary = Timeline.page(index)
		var id := StringName(shot.get("id", &""))
		assert_ne(id, &"", "every page needs an id")
		assert_false(seen.has(id), "duplicate page id %s" % id)
		seen[id] = true
		assert_ne(String(shot.get("kicker", "")), "", "page %d needs a label" % index)
		assert_ne(String(shot.get("headline", "")), "", "page %d needs a headline" % index)
		var lines: Array = shot.get("lines", [])
		assert_between(lines.size(), 1, Timeline.MAX_BODY_LINES, "page %d body lines" % index)


func test_page_lookup_clamps_at_both_ends() -> void:
	assert_eq(Timeline.id_of(-4), Timeline.id_of(0), "before the letter is page one")
	assert_eq(Timeline.id_of(99), Timeline.id_of(Timeline.page_count() - 1))


func test_the_page_label_counts_the_pages() -> void:
	for index in range(Timeline.page_count()):
		assert_true(
			Timeline.kicker_of(index).begins_with(
				"PÁGINA %d DE %d · " % [index + 1, Timeline.page_count()]
			),
			"label must count pages: %s" % Timeline.kicker_of(index)
		)


func test_the_copy_never_names_a_measure_before_explaining_it() -> void:
	# D067/D068: a joke may only ride on a sentence that already says what the thing is.
	var explained_drum := false
	for index in range(Timeline.page_count()):
		var text := _page_text(index)
		if text.contains("AGUJERO NEGRO") and not explained_drum:
			assert_true(
				text.contains("TAMBOR"), "the first black-hole mention must say it is the drum"
			)
			explained_drum = text.contains("TAMBOR")
		if text.contains("CLÁUSULA"):
			assert_true(
				text.contains("POR VIAJE"), "the clause must be explained where it is named"
			)
		if text.contains("SI BEMOL"):
			assert_true(
				text.contains("COMPÁS"), "the note must be tied to the beat rule on the page"
			)
	assert_true(explained_drum, "the letter must explain the washers somewhere")


func test_only_the_last_page_is_signed() -> void:
	for index in range(Timeline.page_count() - 1):
		assert_false(Timeline.has_signature(index), "page %d must not be signed" % index)
	assert_true(Timeline.has_signature(Timeline.page_count() - 1), "Vesta signs the last page")


func test_shot_ids_match_the_composition_ids_in_the_scene() -> void:
	var scene := load("res://scripts/ui/IntroCinematic.gd") as Script
	assert_not_null(scene, "IntroCinematic.gd must load")
	var compositions: Array = scene.get_script_constant_map()["COMPOSITION_IDS"]
	var ids: Array[String] = []
	for index in range(Timeline.page_count()):
		ids.append(String(Timeline.id_of(index)))
	var declared: Array[String] = []
	for id: Variant in compositions:
		declared.append(String(id))
	assert_eq(declared, ids, "every page needs exactly one photograph")


func test_typing_starts_empty_and_finishes_the_page() -> void:
	for index in range(Timeline.page_count()):
		assert_eq(Timeline.typed_chars_of(index, 0.0), 0, "page %d starts empty" % index)
		assert_eq(
			Timeline.typed_chars_of(index, 30.0),
			Timeline.block_length(index),
			"page %d finishes typing" % index
		)
		assert_true(Timeline.typed_out(index, 30.0), "page %d is fully read" % index)
		assert_false(Timeline.typed_out(index, 0.0), "page %d is not read on arrival" % index)


func test_typing_is_monotonic_inside_a_page() -> void:
	for index in range(Timeline.page_count()):
		var previous := -1
		var time := 0.0
		while time < 12.0:
			var typed := Timeline.typed_chars_of(index, time)
			assert_gte(typed, previous, "page %d typing goes backwards" % index)
			assert_lte(typed, Timeline.block_length(index), "never types past the block")
			previous = typed
			time += 0.05


func test_slots_type_in_reading_order() -> void:
	assert_eq(Timeline.typed_slot_of(0, 0, 0.0), "", "nothing is typed on arrival")
	var headline := Timeline.headline_of(0)
	var headline_done := Timeline.TYPE_DELAY_S + (headline.length() + 1) / Timeline.TYPE_CPS
	assert_eq(
		Timeline.typed_slot_of(0, 0, headline_done + 0.01),
		headline,
		"the headline types first and completely"
	)
	assert_eq(
		Timeline.typed_slot_of(0, 1, headline_done + 0.01),
		"",
		"the body must not start while the headline types"
	)
	assert_eq(Timeline.typed_slot_of(0, 99, headline_done), "", "out-of-range slot is empty")


func test_instant_mode_returns_the_whole_block() -> void:
	for index in range(Timeline.page_count()):
		assert_eq(
			Timeline.typed_chars_of(index, 0.0, true),
			Timeline.block_length(index),
			"reduce-motion skips the typewriter"
		)


func test_captions_fit_the_letter_column_and_the_voice_rules() -> void:
	var font := UITheme.font()
	var bold := UITheme.font_bold()
	assert_not_null(font, "the pixel font must load")
	assert_not_null(bold, "the headline font must load")
	for index in range(Timeline.page_count()):
		var kicker := Timeline.kicker_of(index)
		assert_lte(
			font.get_string_size(kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FONT_SMALL).x,
			Timeline.MAX_KICKER_W,
			"page label '%s' overflows at FONT_SMALL" % kicker
		)
		var headline := Timeline.headline_of(index)
		assert_lte(
			bold.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FONT_H2).x,
			Timeline.MAX_TEXT_W,
			"headline '%s' overflows the column at FONT_H2" % headline
		)
		assert_eq(headline, headline.to_upper(), "captions are uppercase (docs/LORE.md §10)")
		assert_false(headline.contains("!"), "no exclamations in the CHC voice")
		for line in Timeline.lines_of(index):
			var width := (
				font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FONT_BODY).x
			)
			assert_lte(width, Timeline.MAX_TEXT_W, "line '%s' overflows the column" % line)
			assert_eq(line, line.to_upper(), "captions are uppercase (docs/LORE.md §10)")
			assert_false(line.contains("!"), "no exclamations in the CHC voice")


func test_the_arrival_dialogue_is_five_boxes_and_the_farewell_is_one_line() -> void:
	assert_eq(Timeline.dialogue_count(), 5, "one box per line the player asked for")
	assert_string_starts_with(Timeline.dialogue_line(0), "Por fin me contestaron")
	assert_eq(Timeline.dialogue_line(1), "...", "the pause is its own box")
	assert_true(Timeline.dialogue_line(2).contains("Cooperativa de Higiene"))
	assert_eq(Timeline.dialogue_line(4), "Leamos...")
	assert_eq(Timeline.farewell_line(), "Pues tocará ir.")
	for index in range(Timeline.dialogue_count()):
		assert_ne(Timeline.dialogue_line(index), "", "box %d must not be empty" % index)


func test_the_letter_copy_avoids_the_usual_ai_tic_list() -> void:
	var tics: Array[String] = [
		"NO SOLO",
		"SINO TAMBIÉN",
		"SUMÉRJASE",
		"SUMÉRGETE",
		"TESTIMONIO",
		"EN CONSTANTE EVOLUCIÓN",
		"ES MÁS QUE",
		"DESCUBRA",
		"UN VIAJE",
		"EN EL MUNDO DE",
	]
	var all_text := ""
	for index in range(Timeline.page_count()):
		all_text += _page_text(index) + " "
	for tic in tics:
		assert_false(all_text.contains(tic), "AI tic found in the letter: %s" % tic)


func test_the_letter_sells_the_job_as_an_imperial_order() -> void:
	var all_text := ""
	for index in range(Timeline.page_count()):
		all_text += _page_text(index) + " "
	assert_true(all_text.contains("OPERARIO"), "the empire addresses Pip as an operator")
	assert_true(all_text.contains("IMPERIO"), "the empire is named as the authority")
	assert_true(all_text.contains("ORDEN"), "the job arrives as an order")
	assert_true(all_text.contains("LEY"), "the penalty is framed as law")
	assert_true(all_text.contains("INSPECCIÓN"), "the shift ends under inspection")


func _page_text(index: int) -> String:
	var text := Timeline.headline_of(index)
	for line in Timeline.lines_of(index):
		text += " " + line
	return text
