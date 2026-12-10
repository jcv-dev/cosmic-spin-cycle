extends GutTest
## D064: the METEOR telegraph draws the shipped `fx_meteor` sheet (faceted molten
## boulder + plume) instead of the flat vector polygon. The polygon stays as the
## fallback for builds where the art pipeline has not been imported.

const HAZARD := preload("res://scenes/environment/Hazard.tscn")


func test_meteor_sheet_matches_the_art_contract() -> void:
	assert_true(SpriteSheet.has_sheet("fx_meteor"), "fx_meteor must ship with the project")
	assert_eq(SpriteSheet.frame_size("fx_meteor"), Vector2i(32, 44))
	assert_eq(SpriteSheet.pivot("fx_meteor"), Vector2(15, 30))
	assert_eq(SpriteSheet.art_scale("fx_meteor"), Config.ART_SCALE)
	var frames := SpriteSheet.sprite_frames("fx_meteor")
	assert_not_null(frames)
	assert_true(frames.has_animation(&"fall"))
	assert_eq(frames.get_frame_count(&"fall"), 4)
	assert_almost_eq(frames.get_animation_speed(&"fall"), 12.0, 0.001)
	assert_true(frames.get_animation_loop(&"fall"))


func test_meteor_hazard_instantiates_the_rock_sprite() -> void:
	var hazard := HAZARD.instantiate() as Hazard
	add_child_autofree(hazard)
	hazard.setup(Config.HazardKind.METEOR, Vector2(320, 240), 0.0, 1.0)
	var rock := hazard.get_node_or_null("MeteorRock") as AnimatedSprite2D
	assert_not_null(rock, "the METEOR hazard must own its rock sprite")
	if rock == null:
		return
	assert_eq(rock.animation, &"fall")
	assert_true(rock.is_playing())
	assert_true(rock.visible)
	# it starts above the strike point and travels down to it
	assert_lt(rock.position.y, 0.0)
	hazard.set("_elapsed", hazard.warning_s)
	hazard.set("_active", true)
	hazard.call("_update_rock")
	assert_eq(rock.position.y, 0.0)
	assert_false(rock.visible, "the explosion replaces the rock on the strike")


func test_other_hazards_have_no_rock_sprite() -> void:
	var hazard := HAZARD.instantiate() as Hazard
	add_child_autofree(hazard)
	hazard.setup(Config.HazardKind.VOID_VENT, Vector2(320, 240), 0.0, 1.0)
	assert_null(hazard.get_node_or_null("MeteorRock"))
