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
	# Most tests are about the pages; the arrival has its own three above.
	if _screen.phase() == &"arrive":
		_screen.forward()


func after_each() -> void:
	Settings.reset_to_defaults()


func test_the_letter_opens_with_pips_arrival() -> void:
	var fresh := await _fresh_screen()
	assert_eq(fresh.phase(), &"arrive", "the screen opens on the desk, not on the pages")
	var paper := fresh.get_node_or_null("Paper") as Control
	assert_not_null(paper, "the sheet exists but is not readable yet")
	assert_false(paper.visible, "the pages stay hidden while Pip walks in")
	assert_not_null(fresh.get_node_or_null("Prelude/Pip"), "Pip must be on screen for the arrival")
	assert_not_null(fresh.get_node_or_null("Desk"), "the desk backdrop is drawn")
	assert_not_null(
		fresh.get_node_or_null("Prelude/env_desk_idle"), "the desk sprite gives the note a table"
	)
	assert_not_null(fresh.get_node_or_null("Prelude/Note"), "the folded note lies on the desk")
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
	fresh.advance(IntroScript.PRELUDE_S + 0.1)
	assert_eq(fresh.phase(), &"letter", "the arrival hands over to page one")
	assert_eq(fresh.current_page(), 0, "the letter opens on page one")
	assert_true(paper.visible, "the page becomes readable")


func test_skipping_the_arrival_goes_straight_to_page_one() -> void:
	var fresh := await _fresh_screen()
	fresh.advance(IntroScript.TURN_COOLDOWN_S)
	fresh.forward()
	assert_eq(fresh.phase(), &"letter")
	assert_eq(fresh.current_page(), 0, "skipping the arrival must not turn a page")


func test_the_arrival_is_a_pure_function_of_its_clock() -> void:
	var fresh := await _fresh_screen()
	fresh.advance(0.9)
	var early := (fresh.get_node("Prelude/Pip") as Node2D).position
	fresh.advance(0.6)
	var later := (fresh.get_node("Prelude/Pip") as Node2D).position
	assert_lt(later.x, early.x, "Pip walks in from the right")
	fresh.advance(IntroScript.PRELUDE_S)
	assert_eq(fresh.phase(), &"letter")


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


func test_forward_on_the_last_page_closes_the_letter() -> void:
	_screen.seek_page(Timeline.page_count() - 1)
	watch_signals(_screen)
	_screen.forward()
	assert_signal_emitted(_screen, "finished")
	assert_true(_screen.is_done())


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
	var paper := _screen.get_node_or_null("Paper") as TextureRect
	assert_not_null(paper, "the letter must be a paper sheet")
	assert_not_null(paper.texture, "the paper texture is generated in code")
	assert_eq(
		Vector2i(paper.texture.get_size()), IntroScript.PAPER_ART, "the sheet is pixel art at ×4"
	)
	assert_not_null(_screen.get_node_or_null("Letterhead"), "CHC letterhead")
	assert_not_null(_screen.get_node_or_null("Stamp"), "the CHC stamp")
	assert_not_null(_screen.get_node_or_null("PageTabs"), "the page tabs")
	assert_not_null(_screen.get_node_or_null("TearLine"), "the perforated tear line")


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
	assert_not_null(_screen.get_node_or_null("PhotoFrame"), "the pinned photo needs a frame")
	var photo := _screen.get_node_or_null("Photo") as TextureRect
	assert_not_null(photo, "the photograph is drawn from a viewport texture")
	assert_not_null(photo.texture, "the TextureRect must own the viewport texture")
	var viewport := _screen.get_node_or_null("PhotoViewport") as SubViewport
	assert_not_null(viewport, "the screen must own a real SubViewport")
	assert_gt(viewport.size.x, 0)
	assert_gt(viewport.size.y, 0)
	# The photo is drawn above the frame and below the ink (D068): paper 0, frame 1, photo 2.
	assert_eq(photo.z_index, 2, "the photo must stack over the frame")
	assert_eq(
		(_screen.get_node("PhotoFrame") as Control).z_index, 1, "the frame sits over the paper"
	)


func test_the_caption_types_on_the_page_the_player_is_reading() -> void:
	# Deterministic: the screen has already processed two frames, so reset the page clock
	# instead of assuming it is still at zero.
	_screen.seek_page(0)
	_screen._page_time = 0.0
	_screen.render()
	assert_eq((_screen.get_node("Headline") as Label).text, "", "the page starts untyped")
	_screen.seek_page(0)
	assert_eq((_screen.get_node("Kicker") as Label).text, Timeline.kicker_of(0))
	assert_eq((_screen.get_node("Headline") as Label).text, Timeline.headline_of(0))
	var lines := Timeline.lines_of(0)
	for index in range(lines.size()):
		assert_eq((_screen.get_node("Line%d" % index) as Label).text, lines[index])


func test_the_hint_only_brightens_once_the_page_is_read() -> void:
	var hint := _screen.get_node("SkipHint") as Label
	assert_almost_eq(hint.modulate.a, 0.45, 0.001, "the hint waits while the page types")
	_screen.seek_page(0)
	assert_gt(hint.modulate.a, 0.7, "a fully read page invites the player to turn it")


func test_the_last_page_carries_vesta_signature_and_the_closing_hint() -> void:
	var signature := _screen.get_node("Signature") as Label
	assert_not_null(signature, "Vesta must have a signature line")
	assert_false(signature.visible, "no signature before the last page")
	_screen.seek_page(Timeline.page_count() - 1)
	assert_true(signature.visible, "the last page is signed")
	assert_eq(signature.text, IntroScript.SIGNATURE)
	assert_eq(
		(_screen.get_node("SkipHint") as Label).text, IntroScript.HINT_LAST, "closing hint text"
	)


func test_reduce_motion_shows_the_whole_page_immediately() -> void:
	Settings.reduce_motion = true
	var reduced := SCENE.instantiate() as Control
	add_child_autofree(reduced)
	await wait_process_frames(1)
	assert_eq(
		(reduced.get_node("Headline") as Label).text,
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
