extends CanvasLayer

signal interact_requested
signal puzzle_solved
signal restart_requested

enum Modal { NONE, PUZZLE, COMPLETION, PAUSE }

const GameText = preload("res://prototype/text_vi.gd")

const TEXT := Color("#efe6d2")
const MUTED := Color("#c6b99e")
const AMBER := Color("#f3cd88")
const BRASS := Color("#8e7650")
const BORDER := Color("#5d4e35")
const PANEL := Color("#2a231c")
const HUD_PANEL := Color("#161511db")
const TOUCH_PANEL := Color("#15140fd1")


class PadIcon extends Control:
	var points: PackedVector2Array
	var ink: Color

	func _draw() -> void:
		var path := PackedVector2Array()
		for point in points:
			path.append(point + size / 2.0)
		draw_polyline(path, ink, 2.5, true)


var _hud: Control
var _pads: Control
var _clue_count: Label
var _area_name: Label
var _hint_panel: PanelContainer
var _hint: Label
var _notice_panel: PanelContainer
var _notice: Label
var _notice_timer: Timer
var _interact_pad: Panel
var _interact_icon: PadIcon
var _interact_available := false
var _modal: ColorRect
var _modal_body: VBoxContainer
var _modal_kind := Modal.NONE
var _solution: Array[String] = []
var _choices: Array[String] = []
var _attempt: Array[String] = []
var _slots: Array[Label] = []
var _feedback: Label
var _clear: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	var screen := Control.new()
	screen.name = "Screen"
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_hud = Control.new()
	_hud.name = "HUD"
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_hud()
	_build_pads()

	_modal = ColorRect.new()
	_modal.name = "Modal"
	_modal.color = Color("#0f0d0bdd")
	_modal.hide()
	screen.add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_modal.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := _panel(Color("#19160f"), BRASS, 10, 6, 6)
	frame.custom_minimum_size.x = 560
	var frame_style := frame.get_theme_stylebox("panel") as StyleBoxFlat
	frame_style.shadow_size = 12
	frame_style.shadow_color = Color("#00000094")
	frame_style.shadow_offset = Vector2(0, 7)
	center.add_child(frame)
	var card := _panel(PANEL, BORDER, 5, 22, 19)
	frame.add_child(card)
	_modal_body = VBoxContainer.new()
	_modal_body.add_theme_constant_override("separation", 13)
	card.add_child(_modal_body)


func _exit_tree() -> void:
	if _modal_kind == Modal.PAUSE:
		get_tree().paused = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_handle_back_request()


func set_interact_hint(text: String) -> void:
	_hint.text = text
	_hint_panel.visible = not text.is_empty()
	_interact_available = _hint_panel.visible
	_set_pad_style(_interact_pad, _interact_icon, _interact_available, false)


func set_progress(found: int) -> void:
	_set_count(GameText.CLUE_COUNT_LABEL, found)


func set_lantern_progress(lit: int) -> void:
	_set_count(GameText.LANTERN_COUNT_LABEL, lit)


func _set_count(label: String, count: int) -> void:
	_clue_count.text = GameText.COUNT_FORMAT % [label, clampi(count, 0, 3)]
	_clue_count.add_theme_color_override("font_color", AMBER if count >= 3 else TEXT)


func set_area_name(text: String) -> void:
	_area_name.text = text


func show_notice(text: String) -> void:
	_notice.text = text
	_notice_panel.show()
	_notice_timer.start()


func is_modal_open() -> bool:
	return _modal_kind != Modal.NONE


func open_puzzle(solution: Array[String], choices: Array[String]) -> void:
	_solution = solution.duplicate()
	_choices = choices.duplicate()
	_attempt.clear()
	_slots.clear()
	_open_modal(Modal.PUZZLE)
	_modal_body.add_child(_label(GameText.PUZZLE_TITLE, 31, TEXT, true))

	var instructions := _label(GameText.PUZZLE_INSTRUCTIONS, 18, MUTED, true)
	_modal_body.add_child(instructions)

	var sequence := HBoxContainer.new()
	sequence.alignment = BoxContainer.ALIGNMENT_CENTER
	sequence.add_theme_constant_override("separation", 9)
	_modal_body.add_child(sequence)
	for index in _solution.size():
		var slot_panel := _panel(Color("#1b1712"), BORDER, 5, 13, 7)
		slot_panel.custom_minimum_size = Vector2(110, 52)
		sequence.add_child(slot_panel)
		var slot := _label(str(index + 1), 21, MUTED, true)
		slot_panel.add_child(slot)
		_slots.append(slot)

	var options := HBoxContainer.new()
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	options.add_theme_constant_override("separation", 9)
	_modal_body.add_child(options)
	for index in _choices.size():
		var choice := _button(GameText.symbol_label(_choices[index]), true)
		choice.name = "Choice%d" % (index + 1)
		choice.tooltip_text = GameText.KEY_NUMBER_FORMAT % (index + 1)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.custom_minimum_size.y = 60
		choice.pressed.connect(_select_choice.bind(index))
		options.add_child(choice)

	_feedback = _label(GameText.PUZZLE_FIRST, 18, MUTED, true)
	_feedback.custom_minimum_size.y = 28
	_modal_body.add_child(_feedback)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	_modal_body.add_child(actions)
	_clear = _button(GameText.PUZZLE_CLEAR)
	_clear.name = "ClearChoice"
	_clear.pressed.connect(_clear_attempt)
	actions.add_child(_clear)
	var close := _button(GameText.PUZZLE_CLOSE)
	close.name = "ClosePuzzle"
	close.tooltip_text = GameText.KEY_ESCAPE
	close.pressed.connect(_close_modal)
	actions.add_child(close)
	_update_attempt()


func show_completion(elapsed_seconds: float) -> void:
	_open_modal(Modal.COMPLETION)
	_modal_body.add_child(_label(GameText.COMPLETION_TITLE, 32, TEXT, true))
	var seconds := maxi(0, int(elapsed_seconds))
	var time_text := GameText.TIME_FORMAT % [int(seconds / 60.0), seconds % 60]
	_modal_body.add_child(_label(time_text, 20, AMBER, true))
	var restart := _button(GameText.RESTART, true)
	restart.name = "Restart"
	restart.custom_minimum_size = Vector2(180, 52)
	restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	restart.pressed.connect(func() -> void: restart_requested.emit())
	_modal_body.add_child(restart)
	restart.grab_focus()


func _show_pause() -> void:
	_open_modal(Modal.PAUSE)
	get_tree().paused = true
	_modal_body.add_child(_label(GameText.PAUSE, 31, TEXT, true))

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	_modal_body.add_child(actions)

	var resume := _button(GameText.RESUME, true)
	resume.name = "Resume"
	resume.pressed.connect(_close_modal)
	actions.add_child(resume)
	resume.grab_focus()

	var restart := _button(GameText.RESTART_FROM_BEGINNING)
	restart.name = "PauseRestart"
	restart.custom_minimum_size.x = 162
	restart.pressed.connect(func() -> void:
		_close_modal()
		restart_requested.emit()
	)
	actions.add_child(restart)


func _build_hud() -> void:
	var title := _panel(HUD_PANEL, BORDER, 6, 13, 6)
	_hud.add_child(title)
	title.position = Vector2(23, 21)
	var title_text := VBoxContainer.new()
	title_text.add_theme_constant_override("separation", 1)
	title.add_child(title_text)
	title_text.add_child(_label(GameText.GAME_TITLE, 21, TEXT))
	_area_name = _label("", 15, AMBER)
	_area_name.name = "AreaName"
	title_text.add_child(_area_name)

	var progress := _panel(HUD_PANEL, BORDER, 6, 12, 6)
	_hud.add_child(progress)
	progress.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	progress.offset_left = -284
	progress.offset_right = -130
	progress.offset_top = 21
	_clue_count = _label("", 18, TEXT, true)
	progress.add_child(_clue_count)
	set_progress(0)

	var pause := _button(GameText.PAUSE)
	pause.name = "Pause"
	pause.custom_minimum_size = Vector2(96, 56)
	pause.tooltip_text = GameText.KEY_ESCAPE
	pause.add_theme_stylebox_override("normal", _box(HUD_PANEL, BORDER, 6))
	pause.pressed.connect(_show_pause)
	_hud.add_child(pause)
	pause.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause.offset_left = -121
	pause.offset_right = -23
	pause.offset_top = 21
	pause.offset_bottom = 77

	_notice_panel = _panel(HUD_PANEL, BORDER, 6, 15, 8)
	_hud.add_child(_notice_panel)
	_notice_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_notice_panel.offset_left = -285
	_notice_panel.offset_right = 285
	_notice_panel.offset_top = 69
	_notice = _label("", 19, AMBER, true)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_panel.add_child(_notice)
	_notice_panel.hide()
	_notice_timer = Timer.new()
	_notice_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	_notice_timer.one_shot = true
	_notice_timer.wait_time = 4.0
	_notice_timer.timeout.connect(_notice_panel.hide)
	add_child(_notice_timer)

	_hint_panel = _panel(HUD_PANEL, BORDER, 6, 15, 8)
	_hud.add_child(_hint_panel)
	_hint_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_panel.offset_left = -300
	_hint_panel.offset_right = 300
	_hint_panel.offset_top = -85
	_hint_panel.offset_bottom = -39
	_hint = _label("", 19, TEXT, true)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_panel.add_child(_hint)
	_hint_panel.hide()


func _build_pads() -> void:
	_pads = Control.new()
	_pads.name = "TouchControls"
	_pads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_pads)
	_pads.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left := PackedVector2Array([Vector2(5, -9), Vector2(-5, 0), Vector2(5, 9)])
	var right := PackedVector2Array([Vector2(-5, -9), Vector2(5, 0), Vector2(-5, 9)])
	var jump := PackedVector2Array([Vector2(-9, 5), Vector2(0, -5), Vector2(9, 5)])
	var interact := PackedVector2Array([
		Vector2(0, -10), Vector2(9, 0), Vector2(0, 10), Vector2(-9, 0), Vector2(0, -10)
	])
	_add_pad("MoveLeft", left, GameText.CONTROLS_LEFT, &"Move_left", false, 23, 84)
	_add_pad("MoveRight", right, GameText.CONTROLS_RIGHT, &"Move_right", false, 118, 84)
	_add_pad("Interact", interact, GameText.CONTROLS_INTERACT, &"", true, -251, 114)
	_add_pad("Jump", jump, GameText.CONTROLS_JUMP, &"Jump", true, -125, 102)


func _add_pad(
	pad_name: String, points: PackedVector2Array, text: String, action: StringName,
	right: bool, x: float, width: float
) -> void:
	var panel := Panel.new()
	panel.name = pad_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pads.add_child(panel)
	var preset := Control.PRESET_BOTTOM_RIGHT if right else Control.PRESET_BOTTOM_LEFT
	panel.set_anchors_and_offsets_preset(preset)
	panel.offset_left = x
	panel.offset_right = x + width
	panel.offset_top = -98
	panel.offset_bottom = -23

	var icon := PadIcon.new()
	icon.points = points
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	icon.offset_bottom = 44

	var caption := _label(text, 16, MUTED, true)
	panel.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -29
	caption.offset_bottom = -6

	var touch := TouchScreenButton.new()
	touch.name = "Touch"
	touch.position = Vector2(width / 2.0, 37.5)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 75)
	touch.shape = shape
	touch.shape_centered = false
	touch.action = action
	touch.passby_press = action == &"Move_left" or action == &"Move_right"
	touch.pressed.connect(_set_pad_pressed.bind(panel, icon, true))
	touch.released.connect(_set_pad_pressed.bind(panel, icon, false))
	panel.add_child(touch)

	if action.is_empty():
		_interact_pad = panel
		_interact_icon = icon
		touch.pressed.connect(func() -> void:
			if _interact_available:
				interact_requested.emit()
		)
	_set_pad_style(panel, icon, false, false)


func _set_pad_pressed(panel: Panel, icon: PadIcon, pressed: bool) -> void:
	_set_pad_style(panel, icon, panel == _interact_pad and _interact_available, pressed)


func _set_pad_style(panel: Panel, icon: PadIcon, available: bool, pressed: bool) -> void:
	var fill := TOUCH_PANEL
	var line := BRASS
	var ink := TEXT
	if available or pressed:
		line = AMBER
		ink = AMBER
	if pressed:
		fill = Color("#453722ef")
	panel.add_theme_stylebox_override("panel", _box(fill, line, 8))
	icon.ink = ink
	icon.queue_redraw()


func _open_modal(kind: Modal) -> void:
	for child in _modal_body.get_children():
		_modal_body.remove_child(child)
		child.queue_free()
	_modal_kind = kind
	_hud.hide()
	_modal.show()


func _close_modal() -> void:
	if _modal_kind == Modal.PAUSE:
		get_tree().paused = false
	_modal_kind = Modal.NONE
	_modal.hide()
	_hud.show()


func _select_choice(index: int) -> void:
	if _modal_kind != Modal.PUZZLE or index >= _choices.size():
		return
	_attempt.append(_choices[index])
	if _attempt.size() == _solution.size():
		if _attempt == _solution:
			_close_modal()
			puzzle_solved.emit()
			return
		_attempt.clear()
		_feedback.text = GameText.PUZZLE_WRONG
		_feedback.add_theme_color_override("font_color", Color("#ffb49a"))
	else:
		_feedback.text = GameText.PUZZLE_NEXT
		_feedback.add_theme_color_override("font_color", MUTED)
	_update_attempt()


func _clear_attempt() -> void:
	_attempt.clear()
	_feedback.text = GameText.PUZZLE_FIRST
	_feedback.add_theme_color_override("font_color", MUTED)
	_update_attempt()


func _update_attempt() -> void:
	for index in _slots.size():
		var filled := index < _attempt.size()
		_slots[index].text = GameText.symbol_label(_attempt[index]) if filled else str(index + 1)
		_slots[index].add_theme_color_override("font_color", AMBER if filled else MUTED)
	_clear.disabled = _attempt.is_empty()


func _handle_back_request() -> bool:
	match _modal_kind:
		Modal.NONE:
			_show_pause()
		Modal.PUZZLE, Modal.PAUSE:
			_close_modal()
		_:
			return false
	return true


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		if not _handle_back_request():
			return
	elif _modal_kind == Modal.PUZZLE:
		match key.keycode:
			KEY_1, KEY_KP_1:
				_select_choice(0)
			KEY_2, KEY_KP_2:
				_select_choice(1)
			KEY_3, KEY_KP_3:
				_select_choice(2)
			_:
				return
	else:
		return
	get_viewport().set_input_as_handled()


func _label(text: String, font_size: int, color: Color, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _panel(fill: Color, line: Color, radius: int, padding_x: int, padding_y: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _box(fill, line, radius)
	style.content_margin_left = padding_x
	style.content_margin_right = padding_x
	style.content_margin_top = padding_y
	style.content_margin_bottom = padding_y
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _button(text: String, accent := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(142, 45)
	button.add_theme_font_size_override("font_size", 20 if accent else 17)
	button.add_theme_color_override("font_color", AMBER if accent else TEXT)
	button.add_theme_color_override("font_hover_color", AMBER)
	button.add_theme_color_override("font_pressed_color", AMBER)
	button.add_theme_color_override("font_focus_color", AMBER if accent else TEXT)
	button.add_theme_color_override("font_disabled_color", Color("#a49984"))
	button.add_theme_stylebox_override("normal", _box(Color("#342a1e"), BRASS, 5))
	button.add_theme_stylebox_override("hover", _box(Color("#453725"), AMBER, 5))
	button.add_theme_stylebox_override("pressed", _box(Color("#593e28"), AMBER, 5))
	button.add_theme_stylebox_override("disabled", _box(Color("#231e18"), BORDER, 5))
	button.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, AMBER, 5, 2))
	return button


func _box(fill: Color, line: Color, radius: int, border_width := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	return box
