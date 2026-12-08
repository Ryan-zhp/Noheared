class_name AnnotationOverlay
extends Control
## 弹幕没有播放队列：同一条存档在同一 clock.time 总是画在同一处。

const TRAVEL := 7.0
const FONT_SIZE := 22
var clock: TimelineClock
var save: SaveGame


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	clock.time_changed.connect(func(_t: float) -> void: queue_redraw())
	AppSettings.current.changed.connect(queue_redraw)


func _draw() -> void:
	if not AppSettings.current.config.get_value("settings", "overlay", true):
		return
	var font := get_theme_default_font()
	for i in save.annotations.size():
		var note := save.annotations[i]
		var age := clock.time - float(note.time)
		if age < 0 or age >= TRAVEL:
			continue
		var text := str(note.text)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var x := lerpf(maxf(0, size.x - minf(width + 28, size.x * 0.75)), -width - 16, age / TRAVEL)
		var pos := Vector2(x, 30 + (i % 3) * 36)
		draw_rect(Rect2(pos - Vector2(8, 25), Vector2(width + 16, 33)), Color(UiTheme.BG, 0.9))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, UiTheme.TEXT)
