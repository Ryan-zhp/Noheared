class_name TimelineBar
extends PanelContainer
## 底部播放控制条：倒退 / 播放 / 快进 / 倍速、时间码和进度条。

signal annotation_requested
signal line_requested(direction: int)

const SKIP_SECONDS := 10.0

var clock: TimelineClock
var scrubber: Scrubber

var instrument := TapeInstrument.new()
var click := WorkbenchSound.new()
var _play: Button
var _speed: Button
var _time_label: Label
var _total_label: Label


func setup(timeline: TimelineClock) -> void:
	clock = timeline
	var style := UiTheme.box(Color("352d27"), Color("ac8860"), 12)
	style.border_color = Color("b7956e")
	style.border_width_top = 1
	style.set_corner_radius_all(0)
	add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)

	add_child(click)
	click.prepare()
	instrument.clock = clock
	instrument.custom_minimum_size.x = TapeInstrument.WIDTH
	row.add_child(instrument)
	var console := VBoxContainer.new()
	console.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(console)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 3)
	console.add_child(keys)
	keys.add_child(_button("⟲ %d" % int(SKIP_SECONDS), func() -> void: clock.skip(-SKIP_SECONDS), 64))
	_play = _button("", func() -> void: clock.toggle(), 48)
	_play.custom_minimum_size.y = 43
	_play.add_theme_font_size_override("font_size", 20)
	keys.add_child(_play)
	keys.add_child(_button("%d ⟳" % int(SKIP_SECONDS), func() -> void: clock.skip(SKIP_SECONDS), 64))
	_speed = _button("", func() -> void: clock.cycle_speed(), 64)
	_speed.add_theme_font_override("font", UiTheme.mono_font())
	keys.add_child(_speed)

	for direction: int in [-1, 1]:
		var button := _button("[ ◀" if direction < 0 else "▶ ]", func() -> void: line_requested.emit(direction), 44)
		button.tooltip_text = tr("PREV_LINE" if direction < 0 else "NEXT_LINE")
		keys.add_child(button)

	keys.add_child(_button("✎ N", func() -> void: annotation_requested.emit(), 50))
	var times := HBoxContainer.new()
	times.alignment = BoxContainer.ALIGNMENT_END
	times.add_theme_constant_override("separation", 6)
	times.custom_minimum_size.x = 110
	times.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.add_child(times)
	_time_label = Label.new()
	_time_label.add_theme_font_override("font", UiTheme.mono_font())
	_time_label.add_theme_font_size_override("font_size", 23)
	_time_label.add_theme_color_override("font_color", UiTheme.TEXT)
	times.add_child(_time_label)
	_total_label = Label.new()
	_total_label.add_theme_font_override("font", UiTheme.mono_font())
	_total_label.add_theme_font_size_override("font_size", 15)
	_total_label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_total_label.text = "/ " + UiTheme.format_time(clock.duration)
	times.add_child(_total_label)

	scrubber = Scrubber.new()
	scrubber.duration = clock.duration
	scrubber.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrubber.seek_requested.connect(clock.seek)
	console.add_child(scrubber)

	clock.time_changed.connect(_on_time)
	clock.playing_changed.connect(_on_playing)
	clock.speed_changed.connect(_on_speed)
	_on_time(clock.time)
	_on_playing(clock.playing)
	_on_speed(clock.speed)


func _button(text: String, cb: Callable, width: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 43)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state in ["normal", "hover", "pressed"]:
		var cap := UiTheme.box(Color("decfb2") if state != "hover" else Color("fff1cf"), Color("81705d"), 8)
		var down: bool = state == "pressed"
		cap.border_width_bottom = 2 if down else 8
		cap.content_margin_bottom = 2 if down else 8
		cap.content_margin_top = 9 if down else 3
		cap.expand_margin_top = 0 if down else 4
		cap.shadow_size = 0 if down else 2
		cap.shadow_offset = Vector2(0, 2)
		b.add_theme_stylebox_override(state, cap)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, Color("30251c"))
	b.pressed.connect(click.strike)
	b.pressed.connect(cb)
	return b


func _on_time(t: float) -> void:
	instrument.queue_redraw()
	scrubber.time = t
	_time_label.text = "%s.%d" % [UiTheme.format_time(t), int(fmod(t, 1.0) * 10)]


func _on_playing(is_playing: bool) -> void:
	_play.text = "❚❚" if is_playing else "▶"
	_play.tooltip_text = tr("PAUSE") if is_playing else tr("PLAY")


func _on_speed(s: float) -> void:
	_speed.text = "×" + String.num(s, 2).trim_suffix(".0")
	_speed.tooltip_text = tr("SPEED") % String.num(s, 2).trim_suffix(".0")
