class_name DialogChrome
extends RefCounted
## 只去掉窗口装饰，保留 Window 的模态输入、焦点以及 AcceptDialog 的确认/取消行为。


static func setup(window: Window, caption: String) -> VBoxContainer:
	window.borderless = true
	window.transient = true
	window.exclusive = true
	window.title = caption  # 供辅助功能读取；界面只画下面的标题。
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	if window is AcceptDialog:
		var dialog := window as AcceptDialog
		dialog.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, UiTheme.LINE, 18))
		dialog.ok_button_text = dialog.tr("DIALOG_CLOSE")
		dialog.add_child(col)
	else:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, UiTheme.LINE, 18))
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		window.add_child(panel)
		panel.add_child(col)
	var heading := Label.new()
	heading.text = caption
	heading.add_theme_font_override("font", UiTheme.serif_font())
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", UiTheme.ACCENT)
	col.add_child(heading)
	col.add_child(HSeparator.new())
	return col
