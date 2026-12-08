class_name ProjectionIntro
extends CanvasLayer
## 进入案件前的放映厅开场，盖在游戏界面上，梦醒式荡开后自行移除。
## 视频之外的闪光、海报和过渡都只由 `time` 推出；不碰时间轴、存档和判定。

signal finished

const VIDEO := "res://art/title/intro.ogv"
const SIZE := Vector2(1280, 720)
## 视频最后一帧里幕布的位置（`tools/art_sources/intro_projection.mp4`）。
const SCREEN := Rect2(442, 168, 392, 252)
const LIGHT := Color(1.0, 0.95, 0.84)
const VIDEO_END := 9.95
const MOTOR := 5.4
const FLASH_1 := 8.3
const FLASH_2 := 8.75
const TRANSITION := 9.4
const LENGTH := 10.7

var case_data: CaseData
var theme: Theme
var time := 0.0

var _frame: Control
var _video: VideoStreamPlayer
var _overlay: Control
var _ripple: ShaderMaterial
var _hint: Label
var _motor: AudioStreamPlayer
var _poster: Texture2D
var _wide := false
var _done := false


func _ready() -> void:
	layer = 50
	_frame = Control.new()
	_frame.theme = theme
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_frame)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	_video = VideoStreamPlayer.new()
	_video.size = SIZE
	_video.expand = true
	_video.bus = AudioBuses.SFX
	_video.volume_db = AppSettings.current.gain("sfx") if AppSettings.current.volume("sfx") > 0 else -80.0
	if ResourceLoader.exists(VIDEO):
		_video.stream = load(VIDEO) as VideoStream
	viewport.add_child(_video)
	if case_data:
		_poster = CaseLibrary.screen(case_data.id)
		_wide = _poster != null
		if not _wide:
			_poster = CaseLibrary.poster(case_data.id)
	_overlay = Control.new()
	_overlay.size = SIZE
	_overlay.draw.connect(_draw_overlay)
	viewport.add_child(_overlay)

	_ripple = ShaderMaterial.new()
	_ripple.shader = preload("res://ui/intro/dream_ripple.gdshader")
	_ripple.set_shader_parameter("aspect", SIZE.x / SIZE.y)
	var view := TextureRect.new()
	view.texture = viewport.get_texture()
	view.material = _ripple
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.add_child(view)

	_hint = Label.new()
	_hint.text = tr("INTRO_SKIP")
	_hint.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_frame.add_child(_hint)

	_motor = AudioStreamPlayer.new()
	_motor.bus = AudioBuses.SFX
	_motor.stream = projector_rattle()
	add_child(_motor)
	if _video.stream:
		_video.play()
	seek(0.0)


func _process(delta: float) -> void:
	seek(time + delta)


func _input(event: InputEvent) -> void:
	var pressed: bool = (
		(event is InputEventKey and event.pressed and not event.echo)
		or (event is InputEventMouseButton and event.pressed)
	)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	seek(TRANSITION if time < TRANSITION else LENGTH)


## 幕布上海报的亮度：先闪一下，第二下之后留住。
static func poster_level(t: float) -> float:
	if t < FLASH_1:
		return 0.0
	if t < FLASH_2:
		return exp(-(t - FLASH_1) * 12.0)
	return clampf((t - FLASH_2) / 0.15, 0.0, 1.0)


static func flash_level(t: float) -> float:
	var level := 0.0
	for at: float in [FLASH_1, FLASH_2]:
		if t >= at:
			level = maxf(level, exp(-(t - at) * 14.0))
	return level


static func ripple_progress(t: float) -> float:
	return clampf((t - TRANSITION) / (LENGTH - TRANSITION), 0.0, 1.0)


func seek(t: float) -> void:
	var jumped := absf(t - time) > 0.25
	time = minf(t, LENGTH)
	if _video.stream:
		if jumped:
			_video.stream_position = minf(time, VIDEO_END)
		_video.paused = time >= VIDEO_END
	var running := time >= MOTOR and time < LENGTH and AppSettings.current.volume("sfx") > 0
	if running and not _motor.playing:
		_motor.play()
	elif not running and _motor.playing:
		_motor.stop()
	var progress := ripple_progress(time)
	_motor.volume_db = AppSettings.current.gain("sfx") - 14.0 + linear_to_db(maxf(1.0 - progress, 0.001))
	_ripple.set_shader_parameter("progress", progress)
	_hint.modulate.a = clampf(time - 1.0, 0.0, 0.55) * (1.0 - progress)
	_overlay.queue_redraw()
	if time >= LENGTH and not _done:
		_done = true
		finished.emit()
		queue_free()


func _draw_overlay() -> void:
	var show := poster_level(time)
	if show > 0.0:
		if _wide:
			_draw_wide(show)
		else:
			_draw_portrait(show)
	var flash := flash_level(time)
	if flash > 0.0:
		_overlay.draw_rect(SCREEN.grow(6), Color(LIGHT, 0.85 * flash))
		_overlay.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(LIGHT, flash * 0.07))
	var fade := 1.0 - clampf(time / 0.5, 0.0, 1.0)
	if fade > 0.0:
		_overlay.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0, 0, 0, fade))


## 横版画面铺满幕布，底部压暗后叠上案名。
func _draw_wide(show: float) -> void:
	var tint := Color(0.86, 0.8, 0.7, show)
	_overlay.draw_texture_rect(_poster, SCREEN, false, tint)
	var band := SCREEN.size.y * 0.38
	var top := Vector2(0, SCREEN.end.y - band)
	var clear := Color(0, 0, 0, 0)
	var dark := Color(0.02, 0.015, 0.01, 0.75 * show)
	(
		_overlay
		. draw_polygon(
			PackedVector2Array(
				[
					Vector2(SCREEN.position.x, top.y),
					Vector2(SCREEN.end.x, top.y),
					SCREEN.end,
					Vector2(SCREEN.position.x, SCREEN.end.y),
				]
			),
			PackedColorArray([clear, clear, dark, dark])
		)
	)
	_title(Vector2(SCREEN.position.x, SCREEN.end.y - 20), 30, Color(0.96, 0.9, 0.78, show))


func _draw_portrait(show: float) -> void:
	_overlay.draw_rect(SCREEN, Color(LIGHT, 0.28 * show))
	if _poster:
		var h := SCREEN.size.y - 64.0
		var w := h * _poster.get_width() / _poster.get_height()
		var rect := Rect2(SCREEN.get_center().x - w * 0.5, SCREEN.position.y + 14, w, h)
		_overlay.draw_texture_rect(_poster, rect, false, Color(0.92, 0.86, 0.76, 0.88 * show))
	_title(Vector2(SCREEN.position.x, SCREEN.end.y - 16), 26, Color(0.16, 0.11, 0.08, show))


func _title(at: Vector2, font_size: int, color: Color) -> void:
	if case_data:
		var font := UiTheme.serif_font()
		_overlay.draw_string(font, at, case_data.title, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.size.x, font_size, color)


## 放映机的循环声：每秒 24 次快门轻响，叠一层马达低鸣。
static func projector_rattle() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 22050
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var count := wave.mix_rate
	var samples := PackedByteArray()
	samples.resize(count * 2)
	for i in count:
		var t := float(i) / wave.mix_rate
		var since := fposmod(t, 1.0 / 24.0)
		var tick := sin(t * TAU * 2300.0) * exp(-since * 260.0) * (0.8 + 0.2 * sin(t * TAU * 3.0))
		var hum := 0.35 * sin(t * TAU * 60.0) + 0.18 * sin(t * TAU * 120.0)
		samples.encode_s16(i * 2, int((tick * 0.6 + hum * 0.4) * 7000))
	wave.data = samples
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = count
	return wave
