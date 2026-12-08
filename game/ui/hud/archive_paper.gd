class_name ArchivePaper
extends RefCounted
## 档案纸、卷标与索引贴：档案室和调查工作台共用。

const SHEET := Color("efe4cb")
const NOTE_PAPER := Color("d3c19b")
const NOTE_CARD := Color("e0d0ac")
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


## 卷标属于案件，不随抽屉里文件的位置变化。自定义案件可用非数字 ID。
static func file_tag(data: CaseData) -> String:
	if data.is_tutorial():
		return TranslationServer.translate("CASE_TUTORIAL")
	var suffix := String(data.id).trim_prefix("case")
	return "%02d" % suffix.to_int() if suffix.is_valid_int() else String(data.id)


static func file_label(data: CaseData) -> String:
	return file_tag(data) if data.is_tutorial() else TranslationServer.translate("CASE_FILE") % file_tag(data)


static func index_tabs(control: Control, margin := 18) -> void:
	control.add_theme_font_override("font", UiTheme.serif_font())
	control.add_theme_font_size_override("font_size", 19)
	for state: String in ["selected", "unselected", "hovered"]:
		var tab := surface(SHEET if state == "selected" else Color("c4ae8b"), margin)
		tab.border_width_top = 4
		tab.border_color = OXBLOOD if state == "selected" else RULE
		control.add_theme_stylebox_override("tab_" + state, tab)
		control.add_theme_color_override("font_" + state + "_color", INK)
