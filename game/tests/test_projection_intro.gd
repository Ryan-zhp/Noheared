extends GdUnitTestSuite


func test_overlay_levels_follow_time() -> void:
	assert_float(ProjectionIntro.poster_level(ProjectionIntro.FLASH_1 - 0.01)).is_equal(0.0)
	assert_float(ProjectionIntro.poster_level(ProjectionIntro.FLASH_2 + 0.5)).is_equal(1.0)
	assert_float(ProjectionIntro.flash_level(ProjectionIntro.FLASH_1)).is_equal_approx(1.0, 0.001)
	assert_float(ProjectionIntro.ripple_progress(ProjectionIntro.TRANSITION)).is_equal(0.0)
	assert_float(ProjectionIntro.ripple_progress(ProjectionIntro.LENGTH)).is_equal(1.0)


func test_skip_jumps_to_the_ripple_then_finishes() -> void:
	var intro: ProjectionIntro = auto_free(ProjectionIntro.new())
	add_child(intro)
	var done := [false]
	intro.finished.connect(func() -> void: done[0] = true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	intro._input(click)
	assert_float(intro.time).is_equal(ProjectionIntro.TRANSITION)
	intro._input(click)
	assert_bool(done[0]).is_true()
