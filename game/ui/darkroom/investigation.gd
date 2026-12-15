extends Game
## 正式调查与独立样片共用显示层。沿用正式 Game 的时间轴、声音、寻路、指认、批注、计分和复盘。

const Stage := preload("stage.gd")
const Viewfinder := preload("viewfinder.gd")
const Soundtrack := preload("soundtrack.gd")

var preview := false
var cinema := false
var touch_layout := OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()
var _restore_back := true
var _nav := HBoxContainer.new()
var _level: Button
var _stage: Stage
var _frame := Viewfinder.new()
var _wave := Soundtrack.new()
var _drawer := ColorRect.new()
var _buttons := HBoxContainer.new()
var _keys := HBoxContainer.new()
var _style_button: Button
var _fog_button: Button
var _view_button: Button
var _touch := preload("touch_map.gd").new()
var _safe_margin := 0.
var _keyboard_dialog: ConfirmationDialog
var _ink: ColorRect
var _dossier := preload("dossier.gd").new()
var _indices := HBoxContainer.new()
var _close: Button
var _play_key: Button
var _zoom_keys := HBoxContainer.new()
var _tools := HBoxContainer.new()


func _ready() -> void:
	cinema = cinema or preview
	_stage = Stage.new() if cinema else preload("floor_stage.gd").new()
	if OS.has_feature("android"):
		_restore_back = get_tree().quit_on_go_back
		get_tree().quit_on_go_back = false
	super()
	map.hide()
	actors.hide()
	listener.hide()
	_world.add_child(_stage)
	_stage.setup(self)
	if not touch_layout:
		_zoom_keys.free()
		_tools.free()
	if not preview:
		_navigation()
	else:
		_nav.free()
	if touch_layout:
		_frame.add_child(_tools)
		_frame.move_child(_tools, _drawer.get_index())
		_tools.add_theme_constant_override("separation", 14)
		if not preview:
			_nav.reparent(_tools, false)
		_zoom_keys.reparent(_tools, false)
		_buttons.reparent(_tools, false)
		_tools.minimum_size_changed.connect(_place_tools)
	_fit_camera()


## 三组按钮由同一个容器排版；按实际字宽给案名留出余量。
func _place_tools() -> void:
	var width := _tools.get_combined_minimum_size().x
	var available := _frame.size.x - 2. * _safe_margin - 220.
	_tools.scale = Vector2.ONE * clampf(available / maxf(1., width), .65, 1.)
	_tools.size = Vector2(width, 86)
	_tools.position = Vector2(
		_frame.size.x - 42. - _safe_margin - width * _tools.scale.x,
		Viewfinder.TOUCH_HEADER * .5 - 2. - 43. * _tools.scale.y
	)
	_frame.title_end = _tools.position.x - 18.
	_frame.queue_redraw()


func _navigation() -> void:
	_style_button.hide()
	_fog_button.hide()
	_view_button.hide()
	_frame.add_child(_nav)
	_frame.move_child(_nav, _drawer.get_index())
	_nav.add_theme_constant_override("separation", 8)
	_button(_nav, "档案室", _exit, 102.)
	_button(_nav, "设置", _settings, 80.)
	_level = _button(_nav, "", _next_floor, 124.)
	_level.visible = map.floor_count() > 1
	_level.clip_text = true
	_level.custom_minimum_size.x = 145.
	if touch_layout:
		_nav.get_child(0).custom_minimum_size.x = 106
		_nav.get_child(1).custom_minimum_size.x = 90
	_level.text = map.floor_name(map.current_floor) + "  >"


func _settings() -> void:
	clock.pause()
	SettingsDialog.open(_frame)


func _next_floor() -> void:
	_select_floor((map.current_floor + 1) % map.floor_count())


func _select_floor(index: int) -> void:
	_touch.pan = Vector2.ZERO
	_zoom_factor = 1.
	super(index)
	if _level:
		_level.text = map.floor_name(index) + "  >"


func _exit_tree() -> void:
	if OS.has_feature("android"):
		get_tree().quit_on_go_back = _restore_back
	super()


func _build_hud() -> void:
	super()
	# 正式 HUD 保留信号连接与快捷键，笔记、指认、答题改成临时抽屉。
	var base := _top.get_parent() as Control
	base.hide()
	_bar.instrument.set_process(false)
	_ink = _overlay_rect(base, preload("ink.gdshader"))
	_ink.reparent(base.get_parent(), false)
	_ink.hide()
	base.get_parent().add_child(_frame)
	_frame.theme = ui_theme
	_frame.setup(self)
	_overlay.reparent(_frame, false)
	_overlay.offset_right = 0
	_style_button = _button(_frame, "V  手绘", _toggle_style, 105)
	_fog_button = _button(_frame, "F  显影", _toggle_fog, 105)
	_fog_button.tooltip_text = "切换局部显影 / 全景对照（F）"
	_view_button = _button(_frame, "C  55°", _toggle_view, 101)
	_view_button.tooltip_text = "切换 55° / 75° 正交机位（C）"
	_style_button.tooltip_text = "切换复古手绘 / 黑色插画（V）"
	_style_button.add_theme_color_override("font_color", Viewfinder.FADED)
	_frame.add_child(_buttons)
	for i in 4:
		_button(
			_buttons,
			_side.get_tab_title(i) if i < 3 else "教学" if case_data.is_tutorial() else "操作",
			_open_drawer.bind(i)
		)
	var play := _button(_frame, "侦听" if touch_layout else "▶  侦听", clock.toggle, 146 if touch_layout else 110)
	_play_key = play
	play.add_theme_color_override("font_color", Viewfinder.RED)
	play.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	play.position = Vector2(184, _frame.size.y - 85)
	clock.playing_changed.connect(
		func(on: bool) -> void: play.text = ("暂停" if on else "侦听") if touch_layout else ("Ⅱ  暂停" if on else "▶  侦听")
	)
	_frame.add_child(_wave)
	_wave.touch_layout = touch_layout
	_wave.load_track(case_data, clock)
	_wave.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_wave.offset_left = 533
	_wave.offset_right = -425
	_wave.offset_top = -95
	_wave.offset_bottom = -27
	_frame.add_child(_keys)
	_button(_keys, "上一句", func() -> void: _jump_line(-1), 99).tooltip_text = "[  上一句"
	_button(_keys, "下一句", func() -> void: _jump_line(1), 99).tooltip_text = "]  下一句"
	var speed := _button(_keys, "×1", clock.cycle_speed)
	clock.speed_changed.connect(func(value: float) -> void: speed.text = "×" + String.num(value, 1))
	_button(_keys, "批注", _prompt_annotation).tooltip_text = "N  在此刻写批注"
	_drawer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drawer.color = Color(0.01, .04, .05, .85 if touch_layout else .5)
	_frame.add_child(_drawer)
	_side.reparent(_drawer, false)
	_drawer.add_child(_dossier)
	_dossier.setup(_side, touch_layout)
	child_entered_tree.connect(_on_dialog)
	_drawer.add_child(_indices)
	_indices.add_theme_constant_override("separation", 6)
	for i in 4:
		var index := _button(_indices, _side.get_tab_title(i), _open_drawer.bind(i), 106.)
		index.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		index.custom_minimum_size.y = 78 if touch_layout else 48
		index.toggle_mode = true
		var chosen := UiTheme.box(Color("293c3c"), Color("63736a"), 5)
		chosen.border_width_bottom = 3
		chosen.border_color = Viewfinder.RED
		index.add_theme_stylebox_override("pressed", chosen)
		index.add_theme_stylebox_override("hover_pressed", chosen)
		index.add_theme_color_override("font_pressed_color", Viewfinder.IVORY)
		index.add_theme_color_override("font_hover_pressed_color", Viewfinder.IVORY)
	_side.tab_changed.connect(_select_index)
	_select_index(_side.current_tab)
	_side.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_close = _button(_drawer, "收起   ×", _close_drawer, 152 if touch_layout else 110)
	_close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	if touch_layout:
		_frame.add_child(_zoom_keys)
		_frame.move_child(_zoom_keys, _drawer.get_index())
		_button(_zoom_keys, "-", _adjust_zoom.bind(1. / ZOOM_STEP))
		_button(_zoom_keys, "+", _adjust_zoom.bind(ZOOM_STEP))
		for key: Button in _zoom_keys.get_children():
			key.custom_minimum_size = Vector2(86., 86.)
		_style_button.hide()
		_fog_button.hide()
		_view_button.hide()
		_buttons.add_theme_constant_override("separation", 14)
		_keys.add_theme_constant_override("separation", 12)
		_wave.offset_left = 474
		_wave.offset_right = -592
		_wave.offset_top = -111
		_wave.offset_bottom = -13
	_drawer.draw.connect(_draw_folder)
	_drawer.gui_input.connect(_dismiss)
	_side.seek_requested.connect(func(_t: float) -> void: _close_drawer())
	_drawer.hide()


func _adjust_zoom(factor: float) -> void:
	_zoom_factor = clampf(_zoom_factor * factor, 1., ZOOM_MAX)


func _on_dialog(node: Node) -> void:
	if touch_layout and node is ConfirmationDialog:
		_keyboard_dialog = node
	if node is AcceptDialog or node is SolutionRecap:
		_dossier.style_dialog(node)


func _select_index(tab: int) -> void:
	for i in _indices.get_child_count():
		(_indices.get_child(i) as Button).set_pressed_no_signal(i == tab)


func _sheet_width() -> float:
	return minf(1360., _frame.size.x - 124.) if touch_layout else 535.


func _place_sheet() -> void:
	var gap := (_frame.size.x - _sheet_width()) * .5 if touch_layout else 26.
	_side.offset_right = -gap
	_side.offset_left = -gap - _sheet_width()
	_side.offset_top = 194 if touch_layout else 142
	_indices.position = Vector2(
		gap if touch_layout else _frame.size.x - gap - _sheet_width(), 108 if touch_layout else 86
	)
	_indices.size = Vector2(_sheet_width(), 78 if touch_layout else 48)
	_side.offset_bottom = -32 if touch_layout else -26
	_close.position = Vector2(_frame.size.x - gap - _close.custom_minimum_size.x, 18 if touch_layout else 27)
	_drawer.queue_redraw()


func _draw_folder() -> void:
	var x := _drawer.size.x + _side.offset_left - 18.
	var cover := Rect2(x, 12., _sheet_width() + 36., _drawer.size.y - 22.)
	_drawer.draw_rect(cover, Color("10191d"))
	_drawer.draw_rect(cover, Color("65736a"), false, 1.)
	_drawer.draw_rect(Rect2(x + 21., 42., 3., 26.), Viewfinder.RED)
	_drawer.draw_string(
		UiTheme.serif_font(), Vector2(x + 38., 64.), "调查卷宗", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Viewfinder.IVORY
	)
	_drawer.draw_string(
		UiTheme.mono_font(),
		Vector2(x + 161., 62.),
		"REC   ·   %s" % UiTheme.format_time(clock.time),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		16,
		Viewfinder.FADED
	)


func _button(parent: Control, caption: String, action: Callable, width := 78.) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(maxf(width, 122.), 86) if touch_layout else Vector2(width, 48)
	b.add_theme_font_override("font", UiTheme.serif_font())
	b.add_theme_font_size_override("font_size", 28 if touch_layout else 21)
	b.add_theme_color_override("font_color", Viewfinder.IVORY)
	b.add_theme_color_override("font_hover_color", Viewfinder.RED)
	b.add_theme_color_override("font_pressed_color", Viewfinder.INK)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", UiTheme.box(Color("203031"), Color.TRANSPARENT, 2))
	b.add_theme_stylebox_override("pressed", UiTheme.box(Viewfinder.RED, Color.TRANSPARENT, 2))
	if touch_layout:
		b.add_theme_stylebox_override("normal", UiTheme.box(Color("192729"), Color("415455"), 5))
	b.pressed.connect(_bar.click.strike)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _open_drawer(tab: int) -> void:
	_touch.cancel()
	clock.pause()
	if not _drawer.visible:
		_place_sheet()
		_drawer.show()
		var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(_drawer, "modulate:a", 1., .14).from(0.)
	_side.current_tab = tab
	_select_index(tab)


func _close_drawer() -> void:
	_drawer.hide()
	if _selected:
		_selected.selected = false
		_selected = null


func _dismiss(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_close_drawer()
		_drawer.accept_event()


func _select_person(id: StringName) -> void:
	_open_drawer(1)
	if not _stage.cast.local_actor(actors.dots[id]) and not actors.dots[id].assigned_name:
		_side.highlight_person(id)
	else:
		super(id)
	_dossier.sync_cards()


func _update_markers() -> void:
	super()
	_wave.annotations = save.annotations


func _toggle_fog() -> void:
	_stage.toggle_mask()
	_fog_button.text = "F  显影" if _stage.masked else "F  全景"


func _toggle_view() -> void:
	_stage.toggle_view()
	_view_button.text = "C  %d°" % int(_stage.elevation)
	_fit_camera()


func _toggle_style() -> void:
	_stage.set_graphic(not _stage.graphic)
	_ink.visible = _stage.graphic
	_style_button.text = "V  墨绘" if _stage.graphic else "V  手绘"


func _map_area() -> Rect2:
	return Viewfinder.map_rect(get_viewport().get_visible_rect().size, touch_layout, _safe_margin)


func _fit_camera() -> void:
	if not _stage or not _stage.bounds.has_area():
		return
	if OS.has_feature("android"):
		var safe := DisplayServer.get_display_safe_area()
		var width := maxi(1, get_window().size.x)
		if safe.has_area():
			_safe_margin = maxf(0., maxi(safe.position.x, width - safe.end.x) * _frame.size.x / width - 36.)
	var area := _map_area()
	var sheet := _stage.paper()
	_fit_zoom = minf(area.size.x / sheet.size.x, area.size.y / sheet.size.y)
	_update_camera(1.)
	_frame.frame(area)
	_place_sheet()
	var key_y := area.position.y * .5 - 26.
	_style_button.position = Vector2(area.get_center().x - 170., key_y)
	_fog_button.position = _style_button.position + Vector2(106, 0)
	_view_button.position = _style_button.position + Vector2(212, 0)
	if preview and not touch_layout:
		_buttons.position = Vector2(area.end.x - 552, key_y)
	_keys.position = _frame.size - Vector2(410, 85)
	if touch_layout:
		_place_tools()
		_keys.position = _frame.size - Vector2(582 + _safe_margin, 104)
		_play_key.position = Vector2(58 + _safe_margin, _frame.size.y - 104)
		_wave.offset_left = 474 + _safe_margin
		_wave.offset_right = -592 - _safe_margin
	if not preview and not touch_layout:
		_nav.position = Vector2(area.get_center().x - 208., key_y)
		_buttons.position = Vector2(area.end.x - 530., key_y)
	_overlay.offset_left = area.position.x
	_overlay.offset_right = -area.position.x
	_overlay.offset_top = area.position.y + 4
	_overlay.offset_bottom = area.position.y + 114


func _update_camera(blend: float) -> void:
	if not _stage or not _stage.bounds.has_area():
		return
	var z := lerpf(_camera.zoom.x, _fit_zoom * _zoom_factor, blend)
	var half := _map_area().size / (2 * z)
	var anchor := _stage.to_global(listener.position)
	if _zoom_factor <= 1.:
		_touch.pan = Vector2.ZERO
	var sheet := _stage.paper()
	var reach := (sheet.size * .5 - half).max(Vector2.ZERO)
	if map.current_floor != listener.floor_index:
		anchor = sheet.get_center()
	var center := (anchor + _touch.pan).clamp(sheet.get_center() - reach, sheet.get_center() + reach)
	_stage.set_zoom(z)
	if not is_equal_approx(z, actors.pixels_per_unit):
		actors.pixels_per_unit = z
		actors.layout_at(clock.time)
	if touch_layout and _touch.pan != Vector2.ZERO and is_equal_approx(z, _fit_zoom * _zoom_factor):
		_touch.pan = center - anchor
	var offset := get_viewport().get_visible_rect().size * .5 - _map_area().get_center()
	_camera.zoom = Vector2.ONE * z
	_camera.position = center + offset / z


func _on_map_click(world_point: Vector2) -> void:
	var point := _stage.to_local(world_point)
	var stair := _stair_end_at(point)
	if not stair.is_empty():
		_touch.pan = Vector2.ZERO
		listener.take_stair(stair.stair, stair.end)
		return
	if not _stage.bounds.grow(28.).has_point(point):
		return
	var person := _stage.cast.person_at(point, 18. / _camera.zoom.x if touch_layout else 0.)
	if person:
		_select_person(person.character.id)
	else:
		# 不回退到正式版 dot_at，否则点空白底片会选中隐藏人物。
		var room := map.room_at(point, &"", map.current_floor)
		if room:
			_touch.pan = Vector2.ZERO
			listener.walk_to(map.nearest_walkable(room, room.clamp_point(point, CaseMap.WALK_MARGIN + 4.)), room)


func _update_hover() -> void:
	if touch_layout:
		return
	var over := not _drawer.visible and _map_area().has_point(get_viewport().get_mouse_position())
	_stage.cast.hovered = _stage.cast.person_at(_stage.get_local_mouse_position()) if over else null
	var stairs := over and not _stair_end_at(_stage.get_local_mouse_position()).is_empty()
	var shape := Input.CURSOR_POINTING_HAND if _stage.cast.hovered or stairs else Input.CURSOR_ARROW
	if shape != _cursor:
		_cursor = shape
		Input.set_default_cursor_shape(shape)


func _process(delta: float) -> void:
	super(delta)
	if not touch_layout or not is_instance_valid(_keyboard_dialog) or not _keyboard_dialog.visible:
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return
	var keyboard := DisplayServer.virtual_keyboard_get_height()
	var occluded := roundi(keyboard * _frame.size.y / maxf(1., get_window().size.y))
	_keyboard_dialog.position.y = maxi(0, roundi((_frame.size.y - occluded - _keyboard_dialog.size.y) * .5))


func _input(event: InputEvent) -> void:
	if not touch_layout or _drawer.visible or not _stage.bounds.has_area():
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if _touch.handle(event, self):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _touch:
		_touch.cancel()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and touch_layout:
		if is_instance_valid(_keyboard_dialog) and _keyboard_dialog.visible:
			_keyboard_dialog.hide()
		elif _recap and _recap.visible:
			_recap.hide()
		elif _drawer.visible:
			_close_drawer()
		elif _zoom_factor > 1.:
			_zoom_factor = 1.
		else:
			_exit()


func _unhandled_input(event: InputEvent) -> void:
	# Android 可能在真实触摸后合成鼠标按下，不能再走一次或提前打开人物页。
	if touch_layout and event is InputEventMouseButton and event.device == -1:
		return
	if _drawer.visible:
		if event.is_action_pressed("ui_cancel"):
			_close_drawer()
		get_viewport().set_input_as_handled()
		return
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and not _drawer.visible
		and preview
		and event.keycode in [KEY_V, KEY_F, KEY_C]
	):
		if event.keycode == KEY_C:
			_toggle_view()
		elif event.keycode == KEY_F:
			_toggle_fog()
		else:
			_toggle_style()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and not _map_area().has_point(event.position):
		return
	super(event)
