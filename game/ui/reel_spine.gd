class_name ReelSpine
extends Button
## A rolled metal lip, paper inventory strip and two brass rivets. Load images only in visible rows.

var pack: CasePack
var save: SaveGame
var fresh := false
var selected := false
var developer := false
var _photo: Texture2D
var _requested := false


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(92, 244)
	tooltip_text = pack.summary.title


func _draw() -> void:
	var frame := Rect2(4, 5 if selected else 17, 82, 233 if selected else 219)
	var metal := StyleBoxFlat.new()
	metal.set_corner_radius_all(12)
	metal.set_border_width_all(3)
	metal.bg_color = Color("484039") if selected else Color("342f2b")
	metal.border_color = Color("dfb96e") if selected else Color("716456")
	metal.shadow_size = 4
	metal.shadow_offset = Vector2(3, 4)
	draw_style_box(metal, frame)
	var at := frame.position
	for x in [6, 10, 71, 75]:
		draw_line(at + Vector2(x, 12), at + Vector2(x, frame.size.y - 12), Color("73695a"), 1.5)
	for x in [12, 69]:
		draw_circle(at + Vector2(x, 8), 2, Color("b39a70"))
	var paper := Rect2(at + Vector2(13, 17), Vector2(56, frame.size.y - 36))
	draw_rect(paper, Color("dcc7a1"))
	draw_rect(paper.grow(-3), Color("947a59"), false, 1)
	var ink := ArchivePaper.INK
	var serif := UiTheme.serif_font()
	var mono := UiTheme.mono_font()
	_load_visible()
	if _photo:
		draw_texture_rect(_photo, Rect2(paper.position + Vector2(8, 7), Vector2(41, 50)), false)
	var label := pack.summary.title.trim_prefix("教学 · ").left(5)
	var x := paper.position.x
	var y := paper.position.y
	for i in label.length():
		draw_string(serif, Vector2(x, y + 79 + i * 19), label[i], HORIZONTAL_ALIGNMENT_CENTER, 56, 18, ink)
	draw_string(
		mono,
		Vector2(x, y + paper.size.y - 17),
		ArchivePaper.file_tag(pack.summary).left(6),
		HORIZONTAL_ALIGNMENT_CENTER,
		56,
		14,
		ink
	)
	draw_string(
		mono,
		Vector2(x, y + paper.size.y - 3),
		UiTheme.format_time(pack.summary.duration),
		HORIZONTAL_ALIGNMENT_CENTER,
		56,
		12,
		ink
	)
	var tag := tr("REEL_REJECT") if pack.rejected() else (tr("REEL_NEW") if fresh else "")
	if save and save.solved:
		tag = tr("REEL_SOLVED") + " " + save.grade_label()
	if tag:
		draw_set_transform(at + Vector2(5, 42), -0.12)
		draw_rect(Rect2(0, 0, 72, 22), ArchivePaper.OXBLOOD if not fresh or pack.rejected() else Color("77562c"))
		draw_string(serif, Vector2(0, 17), tag, HORIZONTAL_ALIGNMENT_CENTER, 72, 14, ArchivePaper.CARD)
		draw_set_transform(Vector2.ZERO)
	if developer and not pack.rejected() and not pack.issues.is_empty():
		draw_circle(at + Vector2(72, 13), 5, Color.GOLD)


func _load_visible() -> void:
	if _requested:
		return
	var ancestor := get_parent()
	while ancestor:
		if ancestor is ScrollContainer and not ancestor.get_global_rect().intersects(get_global_rect()):
			return
		ancestor = ancestor.get_parent()
	_requested = true
	_photo = pack.art("poster") if not pack.rejected() else null
	if not _photo and CaseSource.safe_id(pack.summary.cover):
		_photo = CaseSource.new("res://art/title").texture("photo_%s.png" % pack.summary.cover)
