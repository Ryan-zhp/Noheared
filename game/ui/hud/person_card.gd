class_name PersonCard
extends PanelContainer
## The photo belongs to the selected name, never to the hidden solution.

signal activated
signal assigned(identity: String)

var _photo := TextureRect.new()
var _nameplate := Button.new()
var _bio := Label.new()
var _choices := HFlowContainer.new()
var _case_id: StringName
var _neutral := Label.new()


func setup(c: CharacterData, case_id: StringName, roster: Array[CharacterData], current: String) -> void:
	_case_id = case_id
	var col := VBoxContainer.new()
	add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	row.add_child(_mount(_photo, _neutral))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	words.add_child(ArchivePaper.heading(tr("DOT_LABEL") % c.label))
	ArchivePaper.button(_nameplate)
	_nameplate.add_theme_font_override("font", UiTheme.serif_font())
	_nameplate.pressed.connect(activated.emit)
	words.add_child(_nameplate)
	_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bio.add_theme_color_override("font_color", ArchivePaper.MUTED)
	words.add_child(_bio)
	col.add_child(_choices)
	_set_identity(null)
	for person in roster:
		_add_choice(person)
		if person.display_name == current:
			_set_identity(person)
	_add_choice(null)
	set_highlight(false)


static func _mount(photo: TextureRect, neutral: Label) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.custom_minimum_size = Vector2(76, 88)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var paper := ArchivePaper.surface(Color("fffaeb"), 6)
	paper.content_margin_top = 10
	paper.content_margin_bottom = 8
	frame.add_theme_stylebox_override("panel", paper)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(photo)
	neutral.text = "?"
	neutral.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	neutral.add_theme_color_override("font_color", ArchivePaper.MUTED)
	neutral.add_theme_font_size_override("font_size", 30)
	frame.add_child(neutral)
	frame.draw.connect(
		func() -> void: frame.draw_circle(Vector2(frame.size.x / 2, 5), 3.8, ArchivePaper.OXBLOOD, true, -1, true)
	)
	return frame


static func record(case_id: StringName, person: CharacterData) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ArchivePaper.surface(ArchivePaper.NOTE_CARD))
	var row := HBoxContainer.new()
	card.add_child(row)
	var photo := TextureRect.new()
	var fallback := Label.new()
	row.add_child(_mount(photo, fallback))
	photo.texture = CaseLibrary.portrait(case_id, person.id)
	fallback.visible = photo.texture == null
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(ArchivePaper.heading(person.display_name))
	var bio := Label.new()
	bio.text = person.description if not person.description.is_empty() else card.tr("NO_BIO")
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.add_theme_color_override("font_color", ArchivePaper.MUTED)
	col.add_child(bio)
	return card


func _add_choice(person: CharacterData) -> void:
	var tag := Button.new()
	tag.text = person.display_name if person else tr("UNASSIGNED")
	ArchivePaper.button(tag)
	tag.add_theme_font_override("font", UiTheme.serif_font())
	_choices.add_child(tag)
	tag.pressed.connect(
		func() -> void:
			_set_identity(person)
			_choices.hide()
			assigned.emit(person.display_name if person else "")
	)


func _set_identity(person: CharacterData) -> void:
	_photo.texture = CaseLibrary.portrait(_case_id, person.id) if person else null
	_neutral.visible = _photo.texture == null
	_nameplate.text = person.display_name if person else tr("PIN_NAME")
	_bio.visible = person != null
	if person:
		_bio.text = person.description if not person.description.is_empty() else tr("NO_BIO")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		activated.emit()


func set_highlight(active: bool) -> void:
	_choices.visible = active
	var style := ArchivePaper.surface(ArchivePaper.NOTE_CARD)
	style.border_color = ArchivePaper.OXBLOOD if active else ArchivePaper.RULE
	style.border_width_left = 4 if active else 1
	add_theme_stylebox_override("panel", style)
