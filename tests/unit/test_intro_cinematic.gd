extends GutTest
## Vesta's letter as a scene: the paper, the pinned photograph, the page tabs and above all
## **manual** page turning — a page stays open forever unless the player turns it (D068).

const SCENE := preload("res://scenes/ui/IntroCinematic.tscn")
const IntroScript := preload("res://scripts/ui/IntroCinematic.gd")
const Timeline := preload("res://scripts/logic/CinematicTimeline.gd")

var _screen: Control


func before_each() -> void:
	Settings.reset_to_defaults()
	_screen = SCENE.instantiate() as Control
	add_child_autofree(_screen)
	await wait_process_frames(2)
	# Most tests are about the pages; the arrival has its own tests above.
	if _screen.phase() != &"letter":
		_screen.seek_page(0)


func after_each() -> void:
	Settings.reset_to_defaults()


func test_the_letter_opens_with_pips_arrival() -> void:
	var fresh := await _fresh_screen()
	assert_eq(fresh.phase(), &"arrive", "the screen opens on the desk, not on the pages")
	var paper := fresh.get_node_or_null("LetterLayer/Paper") as Control
	assert_not_null(paper, "the sheet exists but is not readable yet")
	assert_false(paper.is_visible_in_tree(), "the pages stay hidden while Pip walks in")
	assert_not_null(fresh.get_node_or_null("Prelude/Pip"), "Pip must be on screen for the arrival")
	assert_not_null(fresh.get_node_or_null("Desk"), "the desk backdrop is drawn")
	assert_not_null(
		fresh.get_node_or_null("Prelude/env_desk_idle"), "the desk sprite gives the note a table"
	)
	assert_not_null(fresh.get_node_or_null("Prelude/Note"), "the folded note lies on the desk")
	assert_not_null(fresh.get_node_or_null("Dialogue"), "the arrival dialogue box exists")
	# The note must sit inside the desk's top face, or it reads as floating (D070).
	var desk := fresh.get_node("Prelude/env_desk_idle") as Sprite2D
	var note := fresh.get_node("Prelude/Note") as Control
	assert_not_null(desk, "stage/env_desk_idle")
	assert_not_null(note, "stage/Note")
	# env_desk's top face is art rect (4, 5, 40, 13) and the sprite is pivot-anchored.
	var art_scale := float(SpriteSheet.art_scale("env_desk"))
	var origin := desk.position - SpriteSheet.pivot("env_desk") * art_scale
	var desk_top := Rect2(origin + Vector2(4.0, 5.0) * art_scale, Vector2(40.0, 13.0) * art_scale)
	assert_true(
		desk_top.encloses(Rect2(note.position, note.size)),
		"the note must lie on the desk top face, not on its drawers"
	)
	fresh.advance(IntroScript.PRELUDE_RUN_END_S + 0.1)
	assert_eq(fresh.phase(), &"dialogue", "Pip reaches the desk and starts talking")
	assert_eq(fresh.dialogue_index(), 0, "the first box is the job reply")
	assert_eq(
		(fresh.get_node("Dialogue/Text") as Label).text,
		Timeline.dialogue_line(0),
		"the box shows the first line of the script"
	)
	assert_false(paper.is_visible_in_tree(), "the letter waits for the dialogue to finish")


func test_the_dialogue_advances_one_box_per_press_and_the_book_rises() -> void:
	var fresh := await _fresh_screen()
	fresh.advance(IntroScript.PRELUDE_RUN_END_S + 0.1)
	for index in range(Timeline.dialogue_count() - 1):
		fresh.forward()
		assert_eq(fresh.phase(), &"dialogue", "the letter must not open mid-dialogue")
		assert_eq(fresh.dialogue_index(), index + 1)
		assert_eq(
			(fresh.get_node("Dialogue/Text") as Label).text,
			Timeline.dialogue_line(index + 1),
			"each press shows exactly the next line"
		)
	fresh.forward()
	assert_eq(fresh.phase(), &"opening", "the last line hands over to the sheet")
	var layer := fresh.get_node("LetterLayer") as Control
	assert_gt(layer.position.y, 600.0, "the sheet starts below the frame")
	assert_true((fresh.get_node("LetterLayer/Paper") as Control).visible)
	fresh.advance(IntroScript.LETTER_RISE_S * 0.5)
	assert_gt(layer.position.y, 0.0, "halfway through the rise the sheet is still moving")
	assert_lt(layer.position.y, 720.0)
	fresh.advance(IntroScript.LETTER_RISE_S)
	assert_eq(fresh.phase(), &"letter", "the sheet lands and the pages become readable")
	assert_almost_eq(layer.position.y, 0.0, 0.001)


func test_seek_page_bypasses_the_arrival_and_the_dialogue() -> void:
	var fresh := await _fresh_screen()
	fresh.seek_page(0)
	assert_eq(fresh.phase(), &"letter")
	assert_eq(fresh.current_page(), 0, "the QA hook must not turn a page")


func test_forward_during_the_arrival_opens_the_dialogue() -> void:
	var fresh := await _fresh_screen()
	fresh.advance(IntroScript.TURN_COOLDOWN_S)
	fresh.forward()
	assert_eq(fresh.phase(), &"dialogue")
	assert_eq(fresh.dialogue_index(), 0)


func test_the_arrival_is_a_pure_function_of_its_clock() -> void:
	var fresh := await _fresh_screen()
	fresh.advance(0.9)
	var early := (fresh.get_node("Prelude/Pip") as Node2D).position
	fresh.advance(0.6)
	var later := (fresh.get_node("Prelude/Pip") as Node2D).position
	assert_lt(later.x, early.x, "Pip walks in from the right")
	fresh.advance(IntroScript.PRELUDE_RUN_END_S)
	assert_eq(fresh.phase(), &"dialogue")


func test_pages_never_advance_on_their_own() -> void:
	_screen.advance(12.0)
	assert_eq(_screen.current_page(), 0, "a page stays open until the player turns it")
	assert_gte(_screen.page_clock(), 12.0, "only the typewriter clock moved")
	assert_false(_screen.is_done(), "the letter never closes itself")


func test_forward_and_back_turn_one_page_each() -> void:
	_screen.advance(IntroScript.TURN_COOLDOWN_S)
	_screen.forward()
	assert_eq(_screen.current_page(), 1)
	_screen.advance(IntroScript.TURN_COOLDOWN_S)
	_screen.back()
	assert_eq(_screen.current_page(), 0, "← turns back to the previous page")
	_screen.advance(IntroScript.TURN_COOLDOWN_S)
	_screen.back()
	assert_eq(_screen.current_page(), 0, "← on page one does not close the letter")
	assert_false(_screen.is_done())


func test_the_cooldown_stops_one_press_from_turning_two_pages() -> void:
	_screen.advance(IntroScript.TURN_COOLDOWN_S)
	_screen.forward()
	_screen.forward()
	assert_eq(_screen.current_page(), 1, "a second press inside the cooldown is ignored")


func test_closing_the_last_page_moves_to_the_farewell_not_the_title() -> void:
	_screen.seek_page(Timeline.page_count() - 1)
	watch_signals(_screen)
	_screen.forward()
	assert_eq(_screen.phase(), &"closing")
	assert_false(_screen.is_done(), "the letter is closing, not finished")
	assert_signal_not_emitted(_screen, "finished")
	_screen.advance(IntroScript.LETTER_CLOSE_S + 0.1)
	assert_eq(_screen.phase(), &"farewell")
	assert_eq(
		(_screen.get_node("Dialogue/Text") as Label).text,
		Timeline.farewell_line(),
		"the last box is Pip's one line"
	)
	assert_false(_screen.is_done(), "the character still has to leave")


func test_pip_does_not_move_until_the_letter_is_closed() -> void:
	var fresh := await _fresh_screen()
	fresh.advance(IntroScript.PRELUDE_RUN_END_S + 0.1)
	var pip := fresh.get_node("Prelude/Pip") as Node2D
	var at_desk := pip.position.x
	for index in range(Timeline.dialogue_count()):
		fresh.forward()
	fresh.advance(IntroScript.LETTER_RISE_S)
	fresh.seek_page(Timeline.page_count() - 1)
	fresh.forward()
	fresh.advance(IntroScript.LETTER_CLOSE_S + 0.1)
	assert_eq(fresh.phase(), &"farewell")
	assert_almost_eq(pip.position.x, at_desk, 0.001, "he stays at the desk while reading")
	fresh.forward()
	assert_eq(fresh.phase(), &"exit")
	fresh.advance(IntroScript.EXIT_S * 0.5)
	assert_lt(pip.position.x, at_desk, "he only walks off after the farewell line")
	watch_signals(fresh)
	fresh.advance(IntroScript.EXIT_S)
	assert_signal_emitted(fresh, "finished")
	assert_true(fresh.is_done())


func test_escape_closes_the_letter_early() -> void:
	_screen.advance(IntroScript.SKIP_GRACE_S)
	watch_signals(_screen)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	_screen._unhandled_input(event)
	assert_signal_emitted(_screen, "skipped")
	assert_true(_screen.is_done())


func test_the_letter_is_paper_with_a_letterhead_and_a_stamp() -> void:
	var paper := _screen.get_node_or_null("LetterLayer/Paper") as TextureRect
	assert_not_null(paper, "the letter must be a paper sheet")
	assert_not_null(paper.texture, "the paper texture is generated in code")
	assert_eq(
		Vector2i(paper.texture.get_size()), IntroScript.PAPER_ART, "the sheet is pixel art at ×4"
	)
	assert_not_null(_screen.get_node_or_null("LetterLayer/Letterhead"), "CHC letterhead")
	assert_not_null(_screen.get_node_or_null("LetterLayer/Stamp"), "the CHC stamp")
	assert_not_null(_screen.get_node_or_null("LetterLayer/PageTabs"), "the page tabs")
	assert_not_null(_screen.get_node_or_null("LetterLayer/TearLine"), "the perforated tear line")


func test_the_generated_paper_only_uses_palette_colours() -> void:
	var image := IntroScript.paper_texture().get_image() as Image
	assert_not_null(image, "the paper must be an image texture")
	var palette := load("res://scripts/visual/Palette.gd") as Script
	var allowed: Array[Color] = []
	for key: String in palette.get_script_constant_map():
		var value: Variant = palette.get_script_constant_map()[key]
		if value is Color:
			allowed.append(value)
	var offenders: Array[Color] = []
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var pixel := image.get_pixel(x, y)
			if not allowed.has(pixel):
				offenders.append(pixel)
	assert_eq(offenders.size(), 0, "the paper must be palette-locked: %s" % str(offenders))


func test_every_page_shows_exactly_one_photograph() -> void:
	for index in range(Timeline.page_count()):
		_screen.seek_page(index)
		var id := Timeline.id_of(index)
		var visible := 0
		for key: StringName in IntroScript.COMPOSITION_IDS:
			var group: Node2D = _screen.stage_group(key)
			assert_not_null(group, "missing composition %s" % key)
			if group.visible:
				visible += 1
				assert_eq(key, id, "the wrong photograph is on page %d" % index)
		assert_eq(visible, 1, "page %d must show one photograph" % index)


func test_the_photograph_camera_uses_the_declared_focus_and_zoom() -> void:
	for index in range(Timeline.page_count()):
		_screen.seek_page(index)
		var setup: Array = IntroScript.PHOTO[Timeline.id_of(index)]
		assert_eq(_screen._camera.position, setup[0], "page %d camera focus" % index)
		assert_almost_eq(_screen._camera.zoom.x, float(setup[1]), 0.0001)
		# Zoom must keep the art on whole screen pixels: 4 × zoom is an integer.
		assert_almost_eq(
			_screen._camera.zoom.x * float(Config.ART_SCALE),
			roundf(_screen._camera.zoom.x * float(Config.ART_SCALE)),
			0.0001,
			"page %d would shimmer at a fractional pixel scale" % index
		)


func test_the_photograph_is_a_real_viewport_with_a_frame() -> void:
	assert_not_null(
		_screen.get_node_or_null("LetterLayer/PhotoFrame"), "the pinned photo needs a frame"
	)
	var photo := _screen.get_node_or_null("LetterLayer/Photo") as TextureRect
	assert_not_null(photo, "the photograph is drawn from a viewport texture")
	assert_not_null(photo.texture, "the TextureRect must own the viewport texture")
	var viewport := _screen.get_node_or_null("PhotoViewport") as SubViewport
	assert_not_null(viewport, "the screen must own a real SubViewport")
	assert_gt(viewport.size.x, 0)
	assert_gt(viewport.size.y, 0)
	# The photo is drawn above the frame and below the ink (D068): paper 0, frame 1, photo 2.
	assert_eq(photo.z_index, 2, "the photo must stack over the frame")
	assert_eq(
		(_screen.get_node("LetterLayer/PhotoFrame") as Control).z_index,
		1,
		"the frame sits over the paper"
	)


func test_the_caption_types_on_the_page_the_player_is_reading() -> void:
	# Deterministic: the screen has already processed two frames, so reset the page clock
	# instead of assuming it is still at zero.
	_screen.seek_page(0)
	_screen._page_time = 0.0
	_screen.render()
	assert_eq(
		(_screen.get_node("LetterLayer/Headline") as Label).text, "", "the page starts untyped"
	)
	_screen.seek_page(0)
	assert_eq((_screen.get_node("LetterLayer/Kicker") as Label).text, Timeline.kicker_of(0))
	assert_eq((_screen.get_node("LetterLayer/Headline") as Label).text, Timeline.headline_of(0))
	var lines := Timeline.lines_of(0)
	for index in range(lines.size()):
		assert_eq((_screen.get_node("LetterLayer/Line%d" % index) as Label).text, lines[index])


func test_the_hint_only_brightens_once_the_page_is_read() -> void:
	var hint := _screen.get_node("LetterLayer/SkipHint") as Label
	_screen._page_time = 0.0
	_screen.render()
	assert_almost_eq(hint.modulate.a, 0.45, 0.001, "the hint waits while the page types")
	_screen.seek_page(0)
	assert_gt(hint.modulate.a, 0.7, "a fully read page invites the player to turn it")


func test_the_last_page_carries_vesta_signature_and_the_closing_hint() -> void:
	var signature := _screen.get_node("LetterLayer/Signature") as Label
	assert_not_null(signature, "Vesta must have a signature line")
	assert_false(signature.visible, "no signature before the last page")
	_screen.seek_page(Timeline.page_count() - 1)
	assert_true(signature.visible, "the last page is signed")
	assert_eq(signature.text, IntroScript.SIGNATURE)
	assert_eq(
		(_screen.get_node("LetterLayer/SkipHint") as Label).text,
		IntroScript.HINT_LAST,
		"closing hint text"
	)


func test_reduce_motion_shows_the_whole_page_immediately() -> void:
	Settings.reduce_motion = true
	var reduced := SCENE.instantiate() as Control
	add_child_autofree(reduced)
	await wait_process_frames(1)
	assert_eq(reduced.phase(), &"dialogue", "reduce-motion keeps the readable dialogue")
	reduced.seek_page(0)
	assert_eq(
		(reduced.get_node("LetterLayer/Headline") as Label).text,
		Timeline.headline_of(0),
		"reduce-motion never animates the typewriter"
	)


func test_the_beat_shot_speaks_the_hud_grade_words() -> void:
	var beat: Node2D = _screen.stage_group(&"beat")
	assert_not_null(beat, "the rhythm page is its own composition")
	var words: Array[String] = []
	for child in beat.get_children():
		var label := child as Label
		if label != null:
			words.append(label.text)
	assert_eq(words, ["PERFECTO", "BIEN", "FUERA DE RITMO"], "the three grades the HUD shows")


func test_the_wide_shot_uses_the_real_room_and_machinery() -> void:
	var branch: Node2D = _screen.stage_group(&"branch")
	assert_not_null(branch)
	var animated := 0
	for child in branch.get_children():
		if child is AnimatedSprite2D:
			animated += 1
	assert_gte(animated, 6, "four drums, the chute and Pip at least")
	assert_gte(branch.get_child_count(), 12, "room, belts, shredders and machinery")


func test_every_dialogue_line_fits_inside_the_box() -> void:
	var font := UITheme.font()
	var width := IntroScript.DIALOGUE_RECT.size.x - 48.0
	for index in range(Timeline.dialogue_count()):
		var measured := font.get_multiline_string_size(
			Timeline.dialogue_line(index), HORIZONTAL_ALIGNMENT_LEFT, width, UITheme.FONT_BODY
		)
		assert_lte(measured.y, 76.0, "dialogue line %d wraps past the box" % index)


func test_no_text_below_the_type_floor() -> void:
	assert_gte(_min_font_size(_screen), 12, "no player-facing text below 12 px")


## A second screen, still on the arrival (the suite's `_screen` is already open on page one).
func _fresh_screen() -> Control:
	var fresh := SCENE.instantiate() as Control
	add_child_autofree(fresh)
	await wait_process_frames(1)
	return fresh


func _min_font_size(node: Node) -> int:
	var smallest := 999
	if node is Label or node is Button:
		smallest = mini(smallest, (node as Control).get_theme_font_size("font_size"))
	for child in node.get_children():
		smallest = mini(smallest, _min_font_size(child))
	return smallest
