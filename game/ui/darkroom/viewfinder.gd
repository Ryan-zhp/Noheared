extends Control
## 底片画框、声源字幕和双卷盘。时间、人物指认与清晰度直接取自正在运行的案件。

const IVORY := Color("ffeed2")
const RED := Color("ff6747")
const FADED := Color("bbc1c8")
const RULE := Color("736855")
const INK := Color("10141f")

var game: Game
var mobile := false
var aperture := Rect2()
var matte := TextureRect.new()
var _flash: Tween
var _last_time := 0.


func setup(session: Game) -> void:
	game = session
	mobile = session.get("touch_layout")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	matte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	matte.stretch_mode = TextureRect.STRETCH_SCALE
	matte.texture = CaseLibrary.screen(game.case_data.id)
	var mat := ShaderMaterial.new()
	mat.shader = preload("matte.gdshader")
	mat.set_shader_parameter("flash", 0.0)
	matte.material = mat
	matte.show_behind_parent = true
	add_child(matte)
	game.clock.seeked.connect(_rewind)
	game.clock.time_changed.connect(func(t: float) -> void: _last_time = t)
	AppSettings.current.changed.connect(_grain)
	_grain()


func _grain() -> void:
	matte.material.set_shader_parameter("grain", AppSettings.current.config.get_value("settings", "film_grain", true))


func _rewind(t: float) -> void:
	if t > _last_time - 1.0 or (_flash and _flash.is_running()):
		return
	_flash = create_tween()
	_flash.tween_property(matte.material, "shader_parameter/flash", 0., .21).from(.14)


func frame(rect: Rect2) -> void:
	aperture = rect
	var a := rect.position / size
	var b := rect.end / size
	matte.material.set_shader_parameter("aperture", Vector4(a.x, a.y, b.x, b.y))


func _process(_delta: float) -> void:
	queue_redraw()


func _type(text: String, pos: Vector2, pt: int, color: Color, mono := false, width := -1.) -> void:
	var font := UiTheme.mono_font() if mono else UiTheme.serif_font()
	var align := HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, pos, text, align, width, pt, color)


func _draw() -> void:
	var left := aperture.position.x
	var right := aperture.end.x
	var top := aperture.position.y
	var bottom := aperture.end.y
	var center := size.x / 2.
	var y := top - 60.
	var red := RED if game.clock.playing else FADED
	for i in 8:
		draw_circle(Vector2(left - 36, y), 15 - i, Color(red, .028), true, -1, true)
	draw_circle(Vector2(left - 36, y), 5, red, true, -1, true)
	var tag := ArchivePaper.file_tag(game.case_data)
	var title := game.case_data.title.trim_prefix("教学 · ")
	var available := 175. if mobile else 340.
	var font := UiTheme.serif_font()
	var pt := 40
	while pt > 23 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x > available:
		pt -= 1
	while title.length() > 2 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x > available:
		title = title.left(-2) + "…"
	_type(tag, Vector2(left - 16, y + 7), 20, red)
	_type(title, Vector2(left + 54, y + pt * .36), pt, IVORY)
	if not mobile:
		_stamp(Vector2(right - 31, y))
	var border := aperture.grow(10.)
	draw_rect(border, RULE, false, 1)
	for sx: float in [-1., 1.]:
		for sy: float in [-1., 1.]:
			var corner := border.get_center() + Vector2(sx, sy) * (border.size * .5 + Vector2(17, 17))
			draw_line(corner, corner - Vector2(sx * 30., 0), FADED)
			draw_line(corner, corner - Vector2(0, sy * 30.), FADED)
	var mid_y := aperture.get_center().y
	draw_set_transform(Vector2(left - 67, mid_y + 98), -PI / 2)
	_type("E A R W I T N E S S   /   REC", Vector2.ZERO, 13, FADED, true)
	draw_set_transform(Vector2.ZERO)
	for i in 41:
		var pos := Vector2(right + 68, mid_y + (i - 20) * 10.)
		draw_line(pos, pos - Vector2(18 if i % 5 == 0 else 8, 0), RULE)
	if game.get("cinema") and game._zoom_factor <= 1.01:
		for i in 2:
			var room := game.map.get_rooms()[i]
			var at := Vector2(left + 23 if i == 0 else right - 137, bottom - 61)
			draw_rect(Rect2(at, Vector2(114, 48)), Color(INK, .88))
			draw_rect(Rect2(at, Vector2(3, 48)), RED if game.listener.room == room else RULE)
			_type(room.room_name, at + Vector2(2, 33), 23, IVORY, false, 112)
	_subtitle(center, (bottom + size.y - 112) * .5)
	_transport()


func _stamp(origin: Vector2) -> void:
	draw_set_transform(origin, -.124)
	draw_rect(Rect2(-59, -24, 118, 48), RED, false, 2, true)
	_type("已 结 案" if game.save.solved else "未 公 开", Vector2(-59, 9), 23, RED, false, 118)
	for i in 54:
		var spot := Vector2(fposmod(i * 33.6, 118) - 59, fposmod(i * i * 1.61, 50) - 25)
		draw_rect(Rect2(spot, Vector2(3, 2)), Color(INK, .59))
	draw_set_transform(Vector2.ZERO)


func _subtitle(center: float, y: float) -> void:
	var who := String(game.listener.room_name())
	if game.map.floor_count() > 1:
		who = game.map.floor_name(game.listener.floor_index) + " · " + who
	var text := ""
	var muted := false
	for entry in game.scheduler.active_lines:
		if entry.clarity == Acoustics.Clarity.CLEAR:
			who += "    /    " + game._display_name(entry.line.speaker)
			text = "「 %s 」" % entry.line.text
			break
		if entry.clarity == Acoustics.Clarity.MUFFLED:
			muted = true
	if text.is_empty():
		if muted:
			who += "    /    隔墙"
			text = "（隔墙传来模糊的人声。到隔壁再听一次。）"
		elif game.clock.time >= game.clock.duration:
			text = "录音结束。打开「人物」核对姓名，在「问题」里提交推断。"
		elif game.case_data.is_tutorial() and game.clock.time < 2.:
			who += "    /    教学"
			text = "闭馆前，有人发现片盒是空的。按空格开始侦听。" if not game.clock.playing else "闭馆前，有人发现片盒是空的。"
		else:
			text = "点击地面移动耳机，点击人影指认身份。" if game.clock.time < 11. else ""
	if mobile:
		text = text.replace("按空格开始侦听。", "轻触下方「侦听」开始。")
	var base := y if text.is_empty() else y - 20
	var half := UiTheme.serif_font().get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x * .5 + 22
	for s: float in [-1., 1.]:
		draw_line(Vector2(center + s * half, base), Vector2(center + s * (half + 67), base), RULE)
	_type(who, Vector2(0, base + 7), 21, FADED, false, size.x)
	var font := UiTheme.serif_font()
	var pt := AppSettings.current.font_size() + 8
	while font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x > size.x - 130 and pt > 22:
		pt -= 1
	_type(text, Vector2(0, y + 38), pt, FADED if muted else IVORY, false, size.x)


func _transport() -> void:
	var y := size.y - 61.
	draw_line(Vector2(66, size.y - 112), Vector2(size.x - 66, size.y - 112), RULE)
	var t := game.clock.time
	if mobile:
		_type(
			"%s.%d" % [UiTheme.format_time(t), int(fmod(t, 1.) * 10)],
			Vector2(222 + float(game.get("_safe_margin")), y + 10),
			28,
			IVORY,
			true
		)
		_type(
			"/ " + UiTheme.format_time(game.clock.duration),
			Vector2(358 + float(game.get("_safe_margin")), y + 9),
			21,
			FADED,
			true
		)
		return
	for x: float in [92., 146.]:
		var hub := Vector2(x, y - 2)
		draw_circle(hub, 22, Color("253432"), true, -1, true)
		draw_arc(hub, 22, 0, TAU, 64, FADED, 1.45, true)
		draw_circle(hub, 15, FADED, true, -1, true)
		for k in 3:
			draw_circle(hub + Vector2.from_angle(t * 2.4 + k * TAU / 3) * 8.7, 4.25, INK, true, -1, true)
		draw_circle(hub, 2, INK, true, -1, true)
	draw_polyline(
		PackedVector2Array([Vector2(107, y + 14), Vector2(113, y + 23), Vector2(125, y + 23), Vector2(131, y + 14)]),
		FADED,
		1.6,
		true
	)
	_type("%s.%d" % [UiTheme.format_time(t), int(fmod(t, 1.) * 10)], Vector2(312, y + 8), 24, IVORY, true)
	_type("/  " + UiTheme.format_time(game.clock.duration), Vector2(429, y + 7), 17, FADED, true)
