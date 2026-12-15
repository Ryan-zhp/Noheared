class_name CaseOpening
extends CanvasLayer
## 开案时先换幕。读档、片头与调查时钟彼此独立，跳过片头也不能提前操作调查。

var bar := ProgressBar.new()
var status := Label.new()
var _title := Label.new()
var _pulse := Label.new()
var _thread := Thread.new()
var _lock := Mutex.new()
var _done := 0
var _total := 0
var _elapsed := 0.
var _streams := {}


func _ready() -> void:
	layer = 51
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -440
	panel.offset_right = 440
	panel.offset_top = -178
	panel.offset_bottom = -47
	panel.add_theme_stylebox_override("panel", UiTheme.box(Color("10191df5"), Color("64604e"), 20))
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	_title.add_theme_font_override("font", UiTheme.serif_font())
	_title.add_theme_font_size_override("font_size", 28)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_title)
	_pulse.add_theme_font_override("font", UiTheme.mono_font())
	_pulse.add_theme_color_override("font_color", Color("e7b778"))
	_pulse.custom_minimum_size.x = 175
	row.add_child(_pulse)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.add_theme_stylebox_override("background", UiTheme.box(Color("364446"), Color.TRANSPARENT, 0))
	bar.add_theme_stylebox_override("fill", UiTheme.box(Color("edb476"), Color.TRANSPARENT, 0))
	col.add_child(bar)
	status.add_theme_font_size_override("font_size", 22)
	status.text = tr("REEL_PREPARE")
	col.add_child(status)


func _process(delta: float) -> void:
	_elapsed += delta
	_pulse.text = "LOADING" + ".".repeat(1 + int(_elapsed * 3) % 3)


func start(pack: CasePack) -> void:
	_title.text = pack.summary.title
	bar.indeterminate = true
	# 在片头结束或关闭时保留独立的幕布，绝不透回卷宗。
	var background := CanvasLayer.new()
	background.layer = 49
	add_child(background)
	var shade := ColorRect.new()
	shade.color = Color("091114")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_child(shade)
	var poster := pack.art("poster")
	if poster:
		var image := TextureRect.new()
		image.texture = poster
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image.offset_top = 36
		image.offset_bottom = -201
		shade.add_child(image)
	await get_tree().process_frame
	await get_tree().process_frame


func load_recordings(pack: CasePack) -> CaseData:
	var data := CaseJson.build_case(pack.json, pack.source, false)
	_total = data.voice_lines.size() + data.sfx_events.size()
	bar.max_value = maxi(1, _total)
	bar.indeterminate = false
	var work := _read_tracks.bind(pack, data)
	if pack.source.builtin() or pack.source.needs_document_tree() or _thread.start(work) != OK:
		# Java 文档树只在主线程访问；文件夹包按帧预算让出绘制时间。
		var until := Time.get_ticks_usec() + 6000
		for i in _total:
			_read_one(pack, pack.source, data, i)
			if Time.get_ticks_usec() >= until:
				bar.value = i + 1
				status.text = tr("REEL_AUDIO_COUNT") % [i + 1, _total]
				await get_tree().process_frame
				until = Time.get_ticks_usec() + 6000
	else:
		while _thread.is_alive():
			_lock.lock()
			var n := _done
			_lock.unlock()
			bar.value = n
			status.text = tr("REEL_AUDIO_COUNT") % [n, _total]
			await get_tree().process_frame
		_thread.wait_to_finish()
	bar.value = bar.max_value
	status.text = tr("REEL_MAP")
	await get_tree().process_frame
	return data


## 线程持有独立的读取器和未发布的录音数据；不创建场景节点、不碰界面和时间轴。
func _read_tracks(pack: CasePack, data: CaseData) -> void:
	var source := pack.source.playback_source()
	for i in _total:
		_read_one(pack, source, data, i)
		_lock.lock()
		_done = i + 1
		_lock.unlock()


func _read_one(pack: CasePack, source: CaseSource, data: CaseData, i: int) -> void:
	var voices := data.voice_lines.size()
	var path: String = data.voice_lines[i].audio_path if i < voices else pack.json.sfx[i - voices].get("audio", "")
	if path:
		if not _streams.has(path):
			_streams[path] = source.audio(path)
		if i < voices:
			data.voice_lines[i].stream = _streams[path]
		else:
			data.sfx_events[i - voices].stream = _streams[path]


func _exit_tree() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()
