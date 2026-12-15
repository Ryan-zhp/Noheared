extends Scrubber
## 从本案语音离线抽取包络；不会播放、修改音量或向笔记登记台词。

const RATE := 8
const RED := Color("ff6747")
var touch_layout := false
var _finger := -1
var _spans := PackedFloat32Array()
var _peaks := PackedFloat32Array()
var _columns := PackedFloat32Array()


func load_track(data: CaseData, timeline: TimelineClock) -> void:
	duration = timeline.duration
	seek_requested.connect(timeline.seek)
	timeline.time_changed.connect(func(t: float) -> void: time = t)
	_peaks.resize(ceili(duration * RATE) + 1)
	# 先铺出有声段范围，尚未解码的区间也能用来避开长空窗。
	_spans.resize(_peaks.size())
	for cue in data.voice_lines:
		if not cue.stream:
			continue
		var first := clampi(floori(cue.start * RATE), 0, _spans.size())
		var last := clampi(ceili((cue.start + cue.duration) * RATE), 0, _spans.size())
		for sample in range(first, last):
			_spans[sample] = maxf(_spans[sample], clampf(cue.loudness, .22, 1.)) if touch_layout else .28
	# 触屏端按台词时段和响度一次生成示意波形，不再额外混音整部剧本。
	if touch_layout:
		resized.connect(_cache_columns)
		_cache_columns()
		return
	var frames := roundi(AudioServer.get_mix_rate() / (4 * RATE))
	# 长录音分帧解码，避免开案时同步扫描整卷；解码进度只影响波形。
	var until := Time.get_ticks_usec() + 2200
	for line in data.voice_lines:
		if not line.stream:
			continue
		var playback := line.stream.instantiate_playback()
		playback.start()
		for i in ceili(line.duration * RATE):
			if Time.get_ticks_usec() > until:
				queue_redraw()
				await get_tree().process_frame
				if not is_inside_tree():
					return
				until = Time.get_ticks_usec() + 2200
			var samples := playback.mix_audio(4., frames)
			var peak := 0.0
			for j in range(0, samples.size(), 8):
				peak = maxf(peak, absf(samples[j].x))
			var k := mini(roundi(line.start * RATE) + i, _peaks.size() - 1)
			_spans[k] = 0.
			_peaks[k] = maxf(_peaks[k], sqrt(peak))
		playback.stop()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if touch_layout and event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			var flag := _annotation_at(event.position)
			if not flag.is_empty():
				seek_requested.emit(flag.time)
			else:
				_finger = event.index
				_scrub(event.position.x)
		elif not event.pressed and _finger == event.index:
			_finger = -1
			_hover_x = -1.
			queue_redraw()
		accept_event()
	elif touch_layout and event is InputEventScreenDrag and event.index == _finger:
		_scrub(event.position.x)
		accept_event()
	elif not (touch_layout and event is InputEventMouse and event.device == -1):
		super(event)


func _scrub(x: float) -> void:
	_hover_x = clampf(x, 0., size.x)
	_emit_seek(_hover_x)
	queue_redraw()


func _peak(x: int) -> float:
	var peak := 0.
	for k in range(int(_x_to_time(x) * RATE), ceili(_x_to_time(x + 4) * RATE)):
		peak = maxf(peak, maxf(_peaks[k], _spans[k]))
	return peak


func _cache_columns() -> void:
	_columns.clear()
	for x in range(0, int(size.x), 4):
		_columns.append(_peak(x))
	queue_redraw()


func _draw() -> void:
	var y := size.y * .5
	var px := _time_to_x(time)
	for x in range(0, int(size.x), 4):
		var peak := _columns[x >> 2] if touch_layout else _peak(x)
		var h := 1. + minf(1., peak) * 24.
		draw_rect(Rect2(x, y - h, 2.25, h * 2), Color("f4ca8d") if x < px else Color("8191a5"))
	for note in annotations:
		var x := _time_to_x(note.time)
		draw_line(Vector2(x, 3), Vector2(x, 18), RED, 2)
		draw_colored_polygon(PackedVector2Array([Vector2(x, 2), Vector2(x + 10, 6), Vector2(x, 10)]), RED)
	if _hover_x >= 0.:
		draw_line(Vector2(_hover_x, 5), Vector2(_hover_x, size.y - 5), Color.WHITE)
		var t := _x_to_time(_hover_x)
		var label := UiTheme.format_time(t)
		var box := Vector2(68, 24)
		if touch_layout:
			label += ".%d" % int(fmod(t, 1.) * 10)
			box = Vector2(172, 52)
		var at := Vector2(clampf(_hover_x - box.x * .5, 0., size.x - box.x), -198. if touch_layout else -box.y - 7.)
		draw_rect(Rect2(at, box), Color("102126"))
		draw_rect(Rect2(at, box), Color("c79c6a"), false, 1.)
		draw_string(
			UiTheme.mono_font(),
			at + Vector2(0, box.y * .73),
			label,
			HORIZONTAL_ALIGNMENT_CENTER,
			box.x,
			28 if touch_layout else 16,
			Color("ffedce")
		)
	draw_rect(Rect2(px - 1, 3, 2, size.y - 6), RED)
	draw_colored_polygon(PackedVector2Array([Vector2(px - 5, 1), Vector2(px + 5, 1), Vector2(px, 8)]), RED)
