class_name ActorSystem
extends Node2D
## 每帧按时间轴采样所有角色的位置。位置只取决于 t，倒退、拖动都与剧本一致。

## 两侧边框与右下角编号之间的留白（屏幕像素）。
const TOKEN_GAP := 10.0

var case_data: CaseData
var map: CaseMap
var clock: TimelineClock

var dots: Dictionary = {}

var pixels_per_unit := 1.0
var _ordered: Array[ActorDot] = []
var _poses: Dictionary = {}
var _rooms: Dictionary = {}


func setup(data: CaseData, case_map: CaseMap, timeline: TimelineClock) -> void:
	case_data = data
	map = case_map
	clock = timeline
	process_priority = -50
	for c in case_data.characters:
		TrackMath.sort_track(c.track)
		var dot := ActorDot.new()
		dot.character = c
		dot.name = "Actor_%s" % c.id
		add_child(dot)
		dots[c.id] = dot
		_ordered.append(dot)
	_ordered.sort_custom(func(a: ActorDot, b: ActorDot) -> bool: return String(a.character.id) < String(b.character.id))
	update_at(clock.time)


func _process(_delta: float) -> void:
	if clock:
		update_at(clock.time)


func update_at(t: float) -> void:
	for c in case_data.characters:
		var pose := TrackMath.sample(c.track, t)
		var room := map.room_for_pose(c, pose)
		_poses[c.id] = pose
		_rooms[c.id] = room
		var dot: ActorDot = dots[c.id]
		dot.position = pose.position
		dot.visible = map.current_floor < 0 or room == null or room.floor_index == map.current_floor

	layout_at(t)


## 每次从当前采样重新分组。只合并同房间的碰撞组；合并后再查一遍，
## 避免散开的棋子挡住相邻的一组。每次合并都使组数减少。
func layout_at(t: float) -> void:
	var centers: Dictionary[ActorDot, Vector2] = {}
	var groups: Dictionary[ActorDot, Array] = {}
	for dot in _ordered:
		centers[dot] = dot.position
		groups[dot] = [dot]
	while _merge_overlapping(centers, groups):
		pass
	for dot in _ordered:
		dot.set_display(centers[dot], pixels_per_unit, t)


func _merge_overlapping(centers: Dictionary[ActorDot, Vector2], groups: Dictionary[ActorDot, Array]) -> bool:
	for i in _ordered.size():
		var a := _ordered[i]
		var room := get_room(a.character.id)
		if not a.visible or not room:
			continue
		for j in range(i + 1, _ordered.size()):
			var b := _ordered[j]
			if get_room(b.character.id) != room or is_same(groups[a], groups[b]):
				continue
			if centers[a].distance_to(centers[b]) * pixels_per_unit >= a.radius() + b.radius() + TOKEN_GAP:
				continue
			var members := groups[a] + groups[b]
			members.sort_custom(
				func(x: ActorDot, y: ActorDot) -> bool: return String(x.character.id) < String(y.character.id)
			)
			_spread(members, centers, groups)
			return true
	return false


func _spread(members: Array, centers: Dictionary[ActorDot, Vector2], groups: Dictionary[ActorDot, Array]) -> void:
	var center := Vector2.ZERO
	var largest := 0.0
	for dot: ActorDot in members:
		center += dot.position
		largest = maxf(largest, dot.radius())
	center /= members.size()
	var step := TAU / members.size()
	var arm := (largest + TOKEN_GAP * 0.5) / (sin(step * 0.5) * pixels_per_unit)
	# StringName 的内部顺序随资源加载顺序改变。以离组中心最近的人为锚点；
	# 同距离按稳定的文本 ID 解平，余下成员沿圆周按 ID 排列。
	var first: ActorDot = members[0]
	for dot: ActorDot in members:
		if dot.position.distance_squared_to(center) < first.position.distance_squared_to(center):
			first = dot
	members.erase(first)
	members.push_front(first)
	var direction := (first.position - center).angle() if first.position != center else PI
	for i in members.size():
		centers[members[i]] = center + Vector2.from_angle(direction + step * i) * arm
		groups[members[i]] = members


func get_pose(character_id: StringName) -> TrackMath.Pose:
	return _poses.get(character_id)


func get_room(character_id: StringName) -> Room:
	return _rooms.get(character_id)


func get_room_name(character_id: StringName) -> StringName:
	var room: Room = _rooms.get(character_id)
	return StringName(room.room_name) if room else &""


func dot_at(map_point: Vector2) -> ActorDot:
	var best: ActorDot = null
	var best_d := INF
	for dot: ActorDot in dots.values():
		if not dot.visible or not dot.hit_at(map_point):
			continue
		var d := dot.display_center.distance_squared_to(map_point)
		if d < best_d:
			best = dot
			best_d = d
	return best


func set_speaking(states: Dictionary) -> void:
	for id: StringName in dots:
		var dot: ActorDot = dots[id]
		dot.speaking = states.get(id, Acoustics.Clarity.NONE)
