class_name TapeInstrument
extends Control
## 卷盘只采样录音时间。_needle 仅用于表针绘制，绝不反馈给时间轴或声音调度。

const WIDTH := 340.0
const INK := Color("231e1a")
const BRASS := Color("c4a477")
const RELEASE_SECONDS := 0.23

var clock: TimelineClock
var level := 0.0
var _needle := 0.0


func _process(delta: float) -> void:
	var target := clampf(level, 0, 1)
	var next := target if target >= _needle else lerpf(target, _needle, exp(-delta / RELEASE_SECONDS))
	if not is_equal_approx(_needle, next):
		_needle = next
		queue_redraw()


func _draw() -> void:
	if clock == null:
		return
	draw_set_transform(Vector2(0, (size.y - 84) / 2))
	draw_style_box(UiTheme.box(INK, BRASS), Rect2(0, 0, 174, 84))
	# 磁带从两卷内侧引到导轮，经磁头横向穿过观察窗。
	var path := PackedVector2Array([Vector2(59, 32), Vector2(78, 70), Vector2(96, 70), Vector2(115, 32)])
	draw_polyline(path, Color("a36943"), 3.5, true)
	for point: Vector2 in [path[1], path[2]]:
		draw_circle(point + Vector2.UP * 3, 3, BRASS, true, -1, true)
	for x: float in [38.0, 136.0]:
		var hub := Vector2(x, 39)
		draw_circle(hub, 30, Color("71553f"), true, -1, true)
		draw_arc(hub, 29, 0, TAU, 64, BRASS, 1, true)
		draw_circle(hub, 23, BRASS, true, -1, true)
		for k in 3:
			var angle := clock.time * 2.4 + k * TAU / 3
			draw_circle(hub + Vector2.from_angle(angle) * 14, 6, INK, true, -1, true)
		draw_circle(hub, 4, INK, true, -1, true)
	_draw_meter()


func _draw_meter() -> void:
	draw_style_box(UiTheme.box(Color("eadbbc"), BRASS), Rect2(182, 0, 156, 84))
	var pivot := Vector2(260, 75)
	for i in 13:
		var vec := Vector2.from_angle(deg_to_rad(214 + 112.0 * i / 12))
		var color := INK if i < 10 else Color("953524")
		draw_line(pivot + vec * (48 if i % 3 == 0 else 51), pivot + vec * 56, color, 1.6, true)
		if i % 3 == 0:
			var at := pivot + vec * 64 + Vector2(-12, 4)
			draw_string(UiTheme.mono_font(), at, str(i * 25 / 3), HORIZONTAL_ALIGNMENT_CENTER, 24, 12, color)
	draw_string(UiTheme.mono_font(), Vector2(191, 74), "VU", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	var needle := Vector2.from_angle(deg_to_rad(214 + 112 * _needle))
	draw_line(pivot, pivot + needle * 55, Color("8a2920"), 2.6, true)
	draw_circle(pivot, 4, INK, true, -1, true)
