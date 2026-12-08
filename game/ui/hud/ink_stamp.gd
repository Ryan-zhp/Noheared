class_name InkStamp
extends Label
## Rubber impression: only the visual scale/rotation is animated.

var _press: Tween


func imprint(caption: String, animate: bool) -> void:
	text = caption
	visible = true
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_color_override("font_color", ArchivePaper.OXBLOOD)
	add_theme_font_override("font", UiTheme.serif_font())
	add_theme_font_size_override("font_size", 24)
	var rim := UiTheme.box(Color("f3dfbd"), ArchivePaper.OXBLOOD, 10)
	rim.set_border_width_all(3)
	add_theme_stylebox_override("normal", rim)
	if _press:
		_press.kill()
	pivot_offset = size * 0.5
	scale = Vector2.ONE
	rotation = -0.045
	if animate:
		scale = Vector2.ONE * 1.25
		_press = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_press.tween_property(self, "scale", Vector2.ONE, 0.19)
