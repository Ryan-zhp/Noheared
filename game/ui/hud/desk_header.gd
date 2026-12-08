class_name DeskHeader
extends PanelContainer
## 皮革包边的桌沿。针脚和纸签都画在文字背后，不拦截操作。

const BRASS := Color("ab8960")


func _init() -> void:
	var leather := UiTheme.box(Color("392e27"), Color("221c18"), 14)
	leather.set_corner_radius_all(0)
	leather.content_margin_top = 7
	leather.content_margin_bottom = 7
	add_theme_stylebox_override("panel", leather)


func _draw() -> void:
	draw_line(Vector2(0, size.y - 2), Vector2(size.x, size.y - 2), BRASS, 1)
	for y: float in [4.5, size.y - 5.5]:
		draw_dashed_line(Vector2(4, y), Vector2(size.x - 4, y), Color("897156"), 1, 4)


static func nameplate(data: CaseData) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame := UiTheme.box(Color("e6d4af"), BRASS, 14)
	frame.set_border_width_all(2)
	frame.shadow_size = 2
	frame.shadow_offset = Vector2(0, 1)
	frame.content_margin_top = 3
	frame.content_margin_bottom = 3
	plate.add_theme_stylebox_override("panel", frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	plate.add_child(row)
	var tag := ArchivePaper.heading(ArchivePaper.file_label(data), 16)
	tag.add_theme_color_override("font_color", ArchivePaper.OXBLOOD)
	row.add_child(tag)
	var divider := ColorRect.new()
	divider.color = ArchivePaper.RULE
	divider.custom_minimum_size = Vector2(1, 20)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(divider)
	var title := data.title.trim_prefix("教学 · ") if data.is_tutorial() else data.title
	row.add_child(ArchivePaper.heading(title, 22))
	return plate


static func fitting(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 36
	for state: String in ["normal", "hover", "pressed"]:
		var tone := Color("504034") if state == "normal" else Color("6d5240")
		var rim := UiTheme.box(tone.darkened(0.25) if state == "pressed" else tone, BRASS, 8)
		rim.border_width_bottom = 2
		b.add_theme_stylebox_override(state, rim)
		b.add_theme_color_override(
			"font_color" if state == "normal" else "font_" + state + "_color", ArchivePaper.SHEET
		)
	return b
