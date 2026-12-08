class_name Game
extends Node
## 一局游戏：组装地图、时间轴、人物、声音调度和 HUD，并处理输入与存档。

signal exit_requested

const SIDE_WIDTH := 400.0
const TOP_HEIGHT := 56.0
const BOTTOM_HEIGHT := 76.0
const FIT_PADDING := 0.96
const AUTOSAVE_INTERVAL := 10.0
const ZOOM_STEP := 1.15
const ZOOM_MAX := 3.0
const CAMERA_FOLLOW := 8.0

var case_data: CaseData
var ui_theme: Theme
## 为 false 时不读写存档（测试用）。
var persist: bool = true

var clock: TimelineClock
var map: CaseMap
var actors: ActorSystem
var listener: Listener
var scheduler: CueScheduler
var transcript: Transcript
var save: SaveGame

var _world: Node2D
var _camera: Camera2D
var _top: PanelContainer
var _floor_tabs: TabBar
var _side: SidePanel
var _bar: TimelineBar
var _recap: SolutionRecap
var _subtitles: SubtitleView
var _location: Label
var _film: ColorRect
var _overlay: AnnotationOverlay
var _selected: ActorDot
var _autosave_left: float = AUTOSAVE_INTERVAL
var _fit_zoom: float = 1.0
var _zoom_factor: float = 1.0
var _cursor := Input.CURSOR_ARROW


func _ready() -> void:
	if persist:
		save = SaveGame.load_for(case_data.id)
	else:
		save = SaveGame.new()
		save.case_id = case_data.id
	transcript = Transcript.new()
	transcript.load_dict(save.transcript)

	clock = TimelineClock.new(case_data.duration)
	add_child(clock)

	_world = Node2D.new()
	add_child(_world)
	map = case_data.map_scene.instantiate() as CaseMap
	_world.add_child(map)
	actors = ActorSystem.new()
	_world.add_child(actors)
	actors.setup(case_data, map, clock)
	listener = Listener.new()
	_world.add_child(listener)
	listener.setup(map)
	_camera = Camera2D.new()
	_world.add_child(_camera)
	_camera.make_current()

	scheduler = CueScheduler.new()
	add_child(scheduler)
	scheduler.setup(case_data, clock, actors, listener, map.build_acoustics(), _world)
	scheduler.line_heard.connect(transcript.add_line)
	scheduler.sfx_heard.connect(transcript.add_sfx)

	_build_hud()
	listener.moved.connect(_on_listener_moved)
	listener.floor_changed.connect(_select_floor)
	_restore()
	get_viewport().size_changed.connect(_fit_camera)
	_top.resized.connect(_fit_camera)
	_bar.resized.connect(_fit_camera)
	_fit_camera()


func _restore() -> void:
	for id: String in save.identities:
		_mark(StringName(id), save.identities[id])
	var floor_index := clampi(save.floor_index, 0, map.floor_count() - 1)
	_select_floor(floor_index)
	var start_room: Room = null
	var start_pos := Vector2.ZERO
	if save.has_listener_position:
		start_room = map.room_at(save.listener_position)
		start_pos = save.listener_position
	if start_room == null or not map.is_walkable(start_pos, start_room.floor_index):
		start_room = _default_room(floor_index)
		start_pos = map.nearest_walkable(start_room, start_room.get_center()) if start_room else Vector2.ZERO
	listener.place(start_pos, start_room)
	_select_floor(listener.floor_index)
	clock.seek(minf(save.time, case_data.duration))
	_update_markers()


func _default_room(floor_index: int) -> Room:
	var first_speaker: StringName = case_data.voice_lines[0].speaker if not case_data.voice_lines.is_empty() else &""
	if first_speaker != &"":
		actors.update_at(case_data.voice_lines[0].start)
		var r := actors.get_room(first_speaker)
		actors.update_at(clock.time)
		if r and r.floor_index == floor_index:
			return r
	for r in map.get_rooms():
		if r.floor_index == floor_index:
			return r
	return null


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = ui_theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var lamp := _overlay_rect(root, preload("res://ui/hud/desk_light.gdshader"))
	lamp.offset_top = TOP_HEIGHT
	lamp.offset_bottom = -BOTTOM_HEIGHT
	lamp.offset_right = -SIDE_WIDTH
	_top = PanelContainer.new()
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top.offset_bottom = TOP_HEIGHT
	_top.offset_right = -SIDE_WIDTH
	var top_style := UiTheme.box(UiTheme.BG, Color(0, 0, 0, 0), 12)
	top_style.set_corner_radius_all(0)
	top_style.border_color = UiTheme.LINE
	top_style.border_width_bottom = 1
	_top.add_theme_stylebox_override("panel", top_style)
	root.add_child(_top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	_top.add_child(top_row)
	var back := Button.new()
	back.text = tr("BACK")
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(_exit)
	top_row.add_child(back)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", -2)
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_child(titles)
	var case_no := Label.new()
	case_no.text = String(case_data.id).to_upper()
	case_no.add_theme_font_override("font", UiTheme.mono_font())
	case_no.add_theme_font_size_override("font_size", 10)
	case_no.add_theme_color_override("font_color", UiTheme.ACCENT)
	titles.add_child(case_no)
	var title := Label.new()
	title.text = case_data.title
	title.add_theme_font_override("font", UiTheme.serif_font())
	title.add_theme_font_size_override("font_size", 19)
	titles.add_child(title)
	_floor_tabs = TabBar.new()
	_floor_tabs.focus_mode = Control.FOCUS_NONE
	_floor_tabs.clip_tabs = false
	for i in map.floor_count():
		_floor_tabs.add_tab(map.floor_name(i))
	_floor_tabs.visible = map.floor_count() > 1
	_floor_tabs.tab_changed.connect(_select_floor)
	top_row.add_child(_floor_tabs)
	_location = Label.new()
	_location.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_location.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_location.add_theme_color_override("font_color", UiTheme.ACCENT)
	_location.add_theme_font_size_override("font_size", 15)
	top_row.add_child(_location)
	var help := Button.new()
	help.text = "?"
	help.tooltip_text = tr("HELP_HINT")
	var instructions := AcceptDialog.new()
	instructions.theme = ui_theme
	var help_body := DialogChrome.setup(instructions, tr("HELP_TITLE"))
	var hint := Label.new()
	hint.text = tr("HELP_HINT")
	help_body.add_child(hint)
	if case_data.is_tutorial():
		help_body.add_child(HSeparator.new())
		var guide := Label.new()
		guide.text = case_data.description
		guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		guide.custom_minimum_size.x = 640
		help_body.add_child(guide)
	root.add_child(instructions)
	help.pressed.connect(func() -> void: instructions.popup_centered())
	top_row.add_child(help)
	var settings := Button.new()
	settings.text = "⚙"
	settings.tooltip_text = tr("MENU_SETTINGS")
	settings.pressed.connect(
		func() -> void:
			clock.pause()
			SettingsDialog.open(root)
	)
	top_row.add_child(settings)

	var side_bg := ColorRect.new()
	side_bg.color = Color(UiTheme.BG, 1.0)
	side_bg.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	side_bg.offset_left = -SIDE_WIDTH
	root.add_child(side_bg)

	_side = SidePanel.new()
	_side.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_side.offset_left = -SIDE_WIDTH
	root.add_child(_side)
	_side.setup(case_data, transcript, save, _display_name, map)
	_side.seek_requested.connect(clock.seek)
	_side.annotation_edit_requested.connect(_prompt_annotation)
	_side.annotation_delete_requested.connect(_prompt_delete)
	_side.person_selected.connect(_select_person)
	_side.identity_changed.connect(_on_identity_changed)
	_side.recap_requested.connect(_show_recap)
	_side.answers_submitted.connect(_on_submit)

	_bar = TimelineBar.new()
	_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_top = -BOTTOM_HEIGHT
	_bar.offset_right = -SIDE_WIDTH
	root.add_child(_bar)
	_bar.setup(clock)
	_bar.annotation_requested.connect(_prompt_annotation)
	scheduler.level_sampled.connect(
		func(level: float) -> void:
			_bar.instrument.level = level
			_bar.instrument.queue_redraw()
	)
	_bar.line_requested.connect(_jump_line)

	_overlay = AnnotationOverlay.new()
	_overlay.clock = clock
	_overlay.save = save
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_overlay.offset_top = TOP_HEIGHT + 8
	_overlay.offset_bottom = TOP_HEIGHT + 124
	_overlay.offset_right = -SIDE_WIDTH
	root.add_child(_overlay)
	_subtitles = SubtitleView.new()
	_subtitles.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitles.anchor_left = 0.0
	_subtitles.anchor_right = 1.0
	_subtitles.offset_left = 80
	_subtitles.offset_right = -SIDE_WIDTH - 80
	_subtitles.offset_bottom = -BOTTOM_HEIGHT - 20
	_subtitles.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_subtitles)
	_subtitles.setup(_display_name)

	_film = _overlay_rect(root, preload("res://ui/hud/film_grain.gdshader"))
	AppSettings.current.changed.connect(_sync_film)
	_sync_film()
	transcript.changed.connect(_update_markers)


func _sync_film() -> void:
	_film.visible = AppSettings.current.config.get_value("settings", "film_grain", true)


func _overlay_rect(parent: Control, shader: Shader) -> ColorRect:
	var rect := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(rect)
	return rect


func _display_name(character_id: StringName) -> String:
	var c := case_data.get_character(character_id)
	if c == null:
		return String(character_id)
	var base := tr("DOT_LABEL") % c.label
	var assigned := String(save.identities.get(String(character_id), ""))
	return base if assigned == "" else "%s·%s" % [base, assigned]


func _process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if (
		not get_viewport().gui_get_focus_owner() is LineEdit
		and get_window().has_focus()
		and not (_recap and _recap.visible)
	):
		listener.step(direction, Input.is_action_pressed("move_run"), delta)
	listener.modulate.a = 1.0 if listener.floor_index == map.current_floor else 0.0
	_update_camera(minf(delta * CAMERA_FOLLOW, 1.0))
	_update_hover()
	_subtitles.show_lines(scheduler.active_lines, case_data)
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		_autosave_left = AUTOSAVE_INTERVAL
		_save()


func _unhandled_input(event: InputEvent) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit:
		if event is InputEventKey:
			if event.is_action_pressed("ui_cancel"):
				focus.release_focus()
			return
		if event is InputEventMouseButton and event.pressed and _map_area().has_point(event.position):
			focus.release_focus()
	if event.is_action_pressed("toggle_play"):
		_bar.click.strike()
		clock.toggle()
	elif event.is_action_pressed("seek_back"):
		_bar.click.strike()
		clock.skip(-5.0)
	elif event.is_action_pressed("seek_forward"):
		_bar.click.strike()
		clock.skip(5.0)
	elif event.is_action_pressed("previous_line"):
		_bar.click.strike()
		_jump_line(-1)
	elif event.is_action_pressed("next_line"):
		_bar.click.strike()
		_jump_line(1)
	elif event.is_action_pressed("add_annotation"):
		_bar.click.strike()
		_prompt_annotation()
	elif event.is_action_pressed("cycle_speed"):
		_bar.click.strike()
		clock.cycle_speed()
	elif event is InputEventMouseButton and event.pressed:
		var on_map := _map_area().has_point(event.position)
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_on_map_click(_world.get_global_mouse_position())
			MOUSE_BUTTON_WHEEL_UP when on_map:
				_zoom_factor = minf(_zoom_factor * ZOOM_STEP, ZOOM_MAX)
			MOUSE_BUTTON_WHEEL_DOWN when on_map:
				_zoom_factor = maxf(_zoom_factor / ZOOM_STEP, 1.0)
			_:
				return
	else:
		return
	get_viewport().set_input_as_handled()


func _on_map_click(point: Vector2) -> void:
	var dot := actors.dot_at(point)
	if dot:
		_select_person(dot.character.id)
		return
	var stair := _stair_end_at(point)
	if not stair.is_empty():
		listener.take_stair(stair.stair, stair.end)
		return
	var room := map.room_at(point, &"", map.current_floor)
	if room:
		listener.walk_to(map.nearest_walkable(room, room.clamp_point(point, CaseMap.WALK_MARGIN + 4.0)), room)


## 鼠标指着楼梯口时高亮它、换成手形光标。指着 HUD 时不算。
func _update_hover() -> void:
	var hit := {}
	if get_viewport().gui_get_hovered_control() == null:
		hit = _stair_end_at(_world.get_global_mouse_position())
	for s in map.get_stairs():
		s.hovered_end = hit.end if s == hit.get("stair") else -1
	var shape := Input.CURSOR_POINTING_HAND if not hit.is_empty() else Input.CURSOR_ARROW
	if shape != _cursor:
		_cursor = shape
		Input.set_default_cursor_shape(shape)


## 当前楼层上 `point` 指着的楼梯口：{stair, end}，没有返回空字典。
func _stair_end_at(point: Vector2) -> Dictionary:
	for s in map.get_stairs():
		var end := s.end_at(point, map.current_floor)
		if end >= 0:
			return {"stair": s, "end": end}
	return {}


func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _on_listener_moved(room: Room) -> void:
	_location.text = "◉ %s" % (room.room_name if room else "—")
	map.light_from(room.room_name if room else "")


func _select_floor(index: int) -> void:
	map.show_floor(index)
	if _floor_tabs and _floor_tabs.current_tab != index:
		_floor_tabs.current_tab = index
	save.floor_index = index
	actors.update_at(clock.time)
	_fit_camera()


func _fit_camera() -> void:
	if _camera == null:
		return
	var bounds := map.get_bounds(map.current_floor)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	var area := _map_area()
	if not area.has_area():
		return
	_fit_zoom = minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y) * FIT_PADDING
	_update_camera(1.0)


func _map_area() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var top_edge := _top.get_global_rect().end.y
	return Rect2(0, top_edge, vp.x - SIDE_WIDTH, _bar.get_global_rect().position.y - top_edge)


## 不缩放时显示整层；放大后镜头跟着监听者。`blend` 为 1 时直接到位。
func _update_camera(blend: float) -> void:
	if _camera == null:
		return
	var bounds := map.get_bounds(map.current_floor)
	var z := _fit_zoom * _zoom_factor
	var focus := bounds.get_center()
	if _zoom_factor > 1.001 and listener.floor_index == map.current_floor:
		var t := clampf((_zoom_factor - 1.0) / 0.5, 0.0, 1.0)
		focus = focus.lerp(listener.position, t)
	var vp := get_viewport().get_visible_rect().size
	var target := focus - (_map_area().get_center() - vp * 0.5) / z
	_camera.zoom = _camera.zoom.lerp(Vector2(z, z), blend)
	_camera.position = _camera.position.lerp(target, blend)
	var pixels := _camera.zoom.x * get_viewport().get_stretch_transform().x.length()
	if not is_equal_approx(pixels, actors.pixels_per_unit):
		actors.pixels_per_unit = pixels
		actors.layout_at(clock.time)
		for room in map.get_rooms():
			room.set_label_zoom(pixels)
		for stair in map.get_stairs():
			stair.set_label_zoom(pixels)


func _jump_line(direction: int) -> void:
	var target := CueScheduler.clear_line_target(
		case_data, map, scheduler.acoustics, listener.room_name(), clock.time, direction
	)
	if target != clock.time:
		clock.seek(target)


func _prompt_annotation(index: int = -1) -> void:
	clock.pause()
	var at := clock.time if index < 0 else float(save.annotations[index].time)
	var dialog := ConfirmationDialog.new()
	dialog.theme = ui_theme
	var body := DialogChrome.setup(dialog, "%s · %s" % [tr("ANNOTATION"), UiTheme.format_time(at)])
	dialog.ok_button_text = tr("DIALOG_SAVE")
	dialog.cancel_button_text = tr("DIALOG_CANCEL")
	var input := LineEdit.new()
	input.placeholder_text = tr("ANNOTATION_HINT")
	input.max_length = 120
	if index >= 0:
		input.text = save.annotations[index].text
		input.caret_column = input.text.length()
	body.add_child(input)
	add_child(dialog)
	dialog.get_ok_button().disabled = input.text.strip_edges().is_empty()
	input.text_changed.connect(func(s: String) -> void: dialog.get_ok_button().disabled = s.strip_edges().is_empty())
	dialog.register_text_enter(input)
	dialog.confirmed.connect(
		func() -> void:
			var ok := save.add_annotation(at, input.text) if index < 0 else save.edit_annotation(index, input.text)
			if ok:
				_annotation_changed()
	)
	dialog.visibility_changed.connect(
		func() -> void:
			if not dialog.visible:
				dialog.queue_free()
	)
	dialog.popup_centered(Vector2i(520, 0))
	input.grab_focus()


func _prompt_delete(index: int) -> void:
	clock.pause()
	var dialog := ConfirmationDialog.new()
	dialog.theme = ui_theme
	var body := DialogChrome.setup(dialog, tr("ANNOTATION_DELETE"))
	var message := Label.new()
	message.text = tr("ANNOTATION_DELETE_ASK") % UiTheme.format_time(save.annotations[index].time)
	body.add_child(message)
	dialog.ok_button_text = tr("ANNOTATION_DELETE")
	dialog.cancel_button_text = tr("DIALOG_CANCEL")
	add_child(dialog)
	dialog.confirmed.connect(
		func() -> void:
			if save.delete_annotation(index):
				_annotation_changed()
	)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _annotation_changed() -> void:
	_side.refresh_notes()
	_update_markers()
	_overlay.queue_redraw()
	_save()


func _update_markers() -> void:
	var markers: Array[Dictionary] = []
	for i: int in transcript.heard_lines:
		var line := case_data.voice_lines[i]
		var c := case_data.get_character(line.speaker)
		markers.append({"time": line.start, "color": c.color if c else Color.WHITE})
	for i: int in transcript.heard_sfx:
		markers.append({"time": case_data.sfx_events[i].time, "color": Color(0.95, 0.8, 0.5)})
	_bar.scrubber.markers = markers
	_bar.scrubber.annotations = save.annotations


func _select_person(id: StringName) -> void:
	if _selected:
		_selected.selected = false
	_selected = actors.dots[id]
	_selected.selected = true
	var room := actors.get_room(id)
	if room and room.floor_index != map.current_floor:
		_select_floor(room.floor_index)
	_side.highlight_person(id)


func _on_identity_changed(character_id: StringName, assigned: String) -> void:
	save.identities[String(character_id)] = assigned
	_mark(character_id, assigned)
	transcript.changed.emit()


func _mark(character_id: StringName, assigned: String) -> void:
	var dot: ActorDot = actors.dots.get(character_id)
	if dot:
		dot.assigned_name = assigned
		dot.portrait = CaseLibrary.portrait_for_name(case_data, assigned) if assigned != "" else null


func _on_submit() -> void:
	var result := Scoring.evaluate(case_data, save.identities, save.answers)
	var was_solved := save.solved
	save.record_submission(result)
	_side.show_result(result)
	if save.solved and not was_solved:
		_show_recap()
	_save()


func _show_recap() -> void:
	if not save.solved:
		return
	clock.pause()
	if not _recap:
		_recap = SolutionRecap.new()
		_recap.theme = ui_theme
		_recap.setup(case_data, save.grade_label())
		_recap.seek_requested.connect(clock.seek)
		add_child(_recap)
	_recap.popup_centered_clamped(Vector2i(900, 730), 0.88)


func _save() -> void:
	if not persist:
		return
	save.time = clock.time
	save.listener_position = listener.position
	save.has_listener_position = true
	save.transcript = transcript.to_dict()
	save.write()


func _exit() -> void:
	clock.pause()
	scheduler.release_all()
	_save()
	exit_requested.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and save != null:
		_save()
