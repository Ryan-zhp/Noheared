class_name TapeInstrument
extends Control
## Reels are sampled from tape position, not integrated from elapsed frames.

var clock: TimelineClock
var level := 0.0


func _draw() -> void:
	if clock == null:
		return
	var middle := size.y * 0.5
	var ink := Color("241e19")
	var brass := Color("c7a477")
	draw_style_box(UiTheme.box(ink, brass, 2), Rect2(0, middle - 25, 106, 50))
	for x: float in [28.0, 78.0]:
		var hub := Vector2(x, middle)
		draw_circle(hub, 21, Color("6f523a"), true, -1, true)
		draw_circle(hub, 16, brass, true, -1, true)
		for k in 3:
			var angle := clock.time * 2.4 + k * TAU / 3.0
			draw_circle(hub + Vector2.from_angle(angle) * 9, 4, ink, true, -1, true)
		draw_circle(hub, 3, ink)
	draw_line(Vector2(28, middle + 20), Vector2(78, middle + 20), brass, 1, true)
	var dial := Rect2(114, middle - 25, 90, 50)
	draw_style_box(UiTheme.box(Color("e7d4aa"), ink), dial)
	var pivot := Vector2(159, middle + 17)
	for k in 11:
		var v := Vector2.from_angle(deg_to_rad(218 + 10.4 * k))
		draw_line(pivot + v * 32, pivot + v * 38, ink if k < 8 else Color("a32f23"), 2, true)
	var needle := Vector2.from_angle(deg_to_rad(218 + 104 * clampf(level, 0, 1)))
	draw_line(pivot, pivot + needle * 33, Color("963021"), 2, true)
	draw_string(UiTheme.mono_font(), Vector2(120, middle + 17), "VU", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
