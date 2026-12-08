class_name SolutionRecap
extends Window
## 已破案案件的复盘；节点只发出时间，不更改监听者位置或轨迹。

signal seek_requested(time: float)


func setup(data: CaseData, grade: String) -> void:
	title = tr("RECAP")
	transient = true
	exclusive = true
	visible = false
	close_requested.connect(hide)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG, UiTheme.LINE, 24))
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var heading := Label.new()
	heading.text = "%s   /   %s" % [data.title, tr("CASE_GRADE") % grade]
	heading.add_theme_font_override("font", UiTheme.serif_font())
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", UiTheme.ACCENT)
	col.add_child(heading)
	col.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var truth := Label.new()
	truth.text = data.truth if not data.truth.strip_edges().is_empty() else tr("NO_TRUTH")
	truth.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	truth.add_theme_constant_override("line_spacing", 4)
	body.add_child(truth)
	body.add_child(HSeparator.new())
	var hint := Label.new()
	hint.text = tr("RECAP_TIMES") if not data.truth_beats.is_empty() else tr("NO_BEATS")
	hint.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	body.add_child(hint)
	var beats := data.truth_beats.duplicate()
	beats.sort_custom(func(a: TruthBeat, b: TruthBeat) -> bool: return a.time < b.time)
	for beat in beats:
		var jump := Button.new()
		jump.text = "%s    %s" % [UiTheme.format_time(beat.time), beat.text]
		jump.alignment = HORIZONTAL_ALIGNMENT_LEFT
		jump.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		jump.pressed.connect(_jump.bind(beat.time))
		body.add_child(jump)
	var close := Button.new()
	close.text = tr("RECAP_CLOSE")
	close.pressed.connect(hide)
	col.add_child(close)


func _jump(time: float) -> void:
	hide()
	seek_requested.emit(time)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		hide()
		set_input_as_handled()
