extends RefCounted
## 手势只改变取景或在松手时派发一次点按，不参与轨迹、听觉和判定。
var pan := Vector2.ZERO
var _points: Dictionary[int, Vector2] = {}
var _origin := Vector2.ZERO
var _drag := false


func cancel() -> void:
	_points.clear()
	_drag = false


func handle(event: InputEvent, scene: Node) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			if not scene._map_area().has_point(event.position):
				return false
			if _points.is_empty():
				_origin = event.position
				_drag = false
			else:
				_drag = true
			_points[event.index] = event.position
		elif _points.has(event.index):
			_points.erase(event.index)
			if (
				not event.canceled
				and not _drag
				and _origin.distance_to(event.position) < 14.
				and scene._map_area().has_point(event.position)
			):
				var world: Vector2 = scene._world.get_canvas_transform().affine_inverse() * event.position
				scene._on_map_click(world)
		else:
			return false
		return true
	if not event is InputEventScreenDrag or not _points.has(event.index):
		return false
	var old := _points[event.index]
	_points[event.index] = event.position
	if not _drag and event.position.distance_to(_origin) < 14.:
		return true
	_drag = true
	var move: Vector2 = event.position - old
	if _points.size() == 2:
		var ids := _points.keys()
		var other := _points[ids[1] if ids[0] == event.index else ids[0]]
		var previous := maxf(1., old.distance_to(other))
		var factor := clampf(scene._zoom_factor * event.position.distance_to(other) / previous, 1., scene.ZOOM_MAX)
		var center: Vector2 = scene._map_area().get_center()
		var anchor: Vector2 = (old + other) * .5 - center
		pan += anchor / (scene._fit_zoom * scene._zoom_factor) - (anchor + move * .5) / (scene._fit_zoom * factor)
		scene._zoom_factor = factor
	elif _points.size() == 1 and scene._zoom_factor > 1.:
		pan -= move / (scene._fit_zoom * scene._zoom_factor)
	if scene._zoom_factor <= 1.:
		pan = Vector2.ZERO
	scene._update_camera(1.)
	return true
