class_name ArchivePaper
extends RefCounted
## Local stationery palette. Do not recolour dialogs or popups outside the notebook.

const SHEET := Color("efe4cb")
const CARD := Color("faf1db")
const INK := Color("322820")
const MUTED := Color("584735")
const RULE := Color("a68d68")
const OXBLOOD := Color("832f26")


static func surface(color := SHEET, margin := 10) -> StyleBoxFlat:
	var style := UiTheme.box(color, RULE, margin)
	style.border_width_bottom = 2
	return style


static func button(b: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var active := state.contains("pressed")
		b.add_theme_stylebox_override(
			state, surface(Color("c9ad84") if active else (CARD if state == "hover" else Color("e6d4b0")), 9)
		)
	for key: String in [
		"font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"
	]:
		b.add_theme_color_override(key, INK)
	b.mouse_entered.connect(func() -> void: tint_to(b, Color(1.00, 0.96, 0.86)))
	b.mouse_exited.connect(func() -> void: tint_to(b, Color.WHITE))
	var focus := surface(Color.TRANSPARENT)
	focus.border_color = OXBLOOD
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", focus)


static func tint_to(control: Control, target: Color, start := Color.TRANSPARENT) -> void:
	if control.has_meta("tint_tween"):
		(control.get_meta("tint_tween") as Tween).kill()
	if start.a > 0:
		control.modulate = start
	var tween := control.create_tween()
	control.set_meta("tint_tween", tween)
	tween.tween_property(control, "modulate", target, 0.14)


static func heading(text: String, px := 19) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.serif_font())
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", INK)
	return label
