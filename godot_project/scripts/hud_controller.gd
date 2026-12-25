class_name HudController
extends CanvasLayer
## Touch + mouse HUD: Virtual Joystick, 1P/3P camera toggle, Jump (double-arm push), Sound & Reset.

var player: PlayerController

var _joy_base: Control
var _joy_knob: Control
var _joy_active: bool = false
var _joy_touch_id: int = -1
var _joy_radius: float = 64.0
var _joy_center := Vector2.ZERO
var _joy_value := Vector2.ZERO

var _btn_cam: Button
var _btn_jump: Button
var _btn_sound: Button
var _btn_reset: Button
var _mode_label: Label
var _hint_label: Label
var _consumed_rects: Array[Control] = []

func _ready() -> void:
	layer = 10
	_build_ui()

func bind_player(p: PlayerController) -> void:
	player = p
	player.hud = self
	player.camera_mode_changed.connect(_on_camera_mode_changed)
	_on_camera_mode_changed(player.is_first_person)

func _make_panel_style(bg: Color, border: Color, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	return sb

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- TOP-LEFT STATUS BADGE ---
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(20, 18)
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.09, 0.11, 0.78), Color(0.28, 0.65, 0.90, 0.65), 10, 1))
	root.add_child(top_panel)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 2)
	top_panel.add_child(top_vbox)

	_mode_label = Label.new()
	_mode_label.text = "1-Е ЛИЦО: ВИД ИЗ ГЛАЗ"
	_mode_label.add_theme_font_size_override("font_size", 16)
	_mode_label.add_theme_color_override("font_color", Color(0.45, 0.90, 1.0))
	top_vbox.add_child(_mode_label)

	_hint_label = Label.new()
	_hint_label.text = "Джойстик / WASD • Поворот: свайп • V — Камера • Пробел — Прыжок"
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color(0.82, 0.84, 0.86, 0.88))
	top_vbox.add_child(_hint_label)

	# --- TOP-RIGHT UTILITY BUTTONS ---
	var top_right := HBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.position = Vector2(-210, 18)
	top_right.custom_minimum_size = Vector2(190, 44)
	top_right.add_theme_constant_override("separation", 8)
	top_right.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(top_right)

	_btn_sound = Button.new()
	_btn_sound.text = "ЗВУК: ВКЛ"
	_btn_sound.custom_minimum_size = Vector2(96, 42)
	_btn_sound.focus_mode = Control.FOCUS_NONE
	_btn_sound.add_theme_font_size_override("font_size", 13)
	_btn_sound.add_theme_stylebox_override("normal", _make_panel_style(Color(0.11, 0.12, 0.14, 0.82), Color(0.45, 0.47, 0.50, 0.7), 8, 1))
	_btn_sound.add_theme_stylebox_override("hover", _make_panel_style(Color(0.17, 0.19, 0.22, 0.92), Color(0.42, 0.82, 1.0, 0.9), 8, 1))
	_btn_sound.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.12, 0.28, 0.44, 0.95), Color(0.45, 0.90, 1.0, 1.0), 8, 1))
	_btn_sound.pressed.connect(_on_sound_pressed)
	top_right.add_child(_btn_sound)
	_consumed_rects.append(_btn_sound)

	_btn_reset = Button.new()
	_btn_reset.text = "СБРОС"
	_btn_reset.custom_minimum_size = Vector2(82, 42)
	_btn_reset.focus_mode = Control.FOCUS_NONE
	_btn_reset.add_theme_font_size_override("font_size", 13)
	_btn_reset.add_theme_stylebox_override("normal", _make_panel_style(Color(0.14, 0.11, 0.10, 0.82), Color(0.75, 0.42, 0.22, 0.75), 8, 1))
	_btn_reset.add_theme_stylebox_override("hover", _make_panel_style(Color(0.24, 0.15, 0.12, 0.92), Color(0.95, 0.55, 0.28, 0.95), 8, 1))
	_btn_reset.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.35, 0.18, 0.10, 0.95), Color(1.0, 0.65, 0.30, 1.0), 8, 1))
	_btn_reset.pressed.connect(_on_reset_pressed)
	top_right.add_child(_btn_reset)
	_consumed_rects.append(_btn_reset)

	# --- BOTTOM-LEFT VIRTUAL JOYSTICK ---
	_joy_base = Control.new()
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.position = Vector2(36, -196)
	_joy_base.size = Vector2(160, 160)
	_joy_base.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_joy_base)
	_consumed_rects.append(_joy_base)

	var ring := Panel.new()
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.09, 0.11, 0.52), Color(0.35, 0.75, 0.98, 0.72), 80, 3))
	_joy_base.add_child(ring)

	var joy_tag := Label.new()
	joy_tag.text = "ХОД"
	joy_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	joy_tag.position = Vector2(0, 12)
	joy_tag.size = Vector2(160, 20)
	joy_tag.add_theme_font_size_override("font_size", 11)
	joy_tag.add_theme_color_override("font_color", Color(0.75, 0.85, 0.92, 0.65))
	_joy_base.add_child(joy_tag)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(64, 64)
	_joy_knob.position = Vector2(48, 48)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_theme_stylebox_override("panel", _make_panel_style(Color(0.16, 0.42, 0.74, 0.88), Color(0.50, 0.90, 1.0, 0.95), 32, 2))
	_joy_base.add_child(_joy_knob)

	# --- BOTTOM-RIGHT ACTION BUTTONS ---
	var right_box := VBoxContainer.new()
	right_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_box.position = Vector2(-190, -188)
	right_box.custom_minimum_size = Vector2(160, 156)
	right_box.add_theme_constant_override("separation", 12)
	right_box.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(right_box)

	_btn_cam = Button.new()
	_btn_cam.text = "КАМЕРА: 1P"
	_btn_cam.custom_minimum_size = Vector2(156, 56)
	_btn_cam.focus_mode = Control.FOCUS_NONE
	_btn_cam.add_theme_font_size_override("font_size", 15)
	_btn_cam.add_theme_stylebox_override("normal", _make_panel_style(Color(0.11, 0.25, 0.48, 0.88), Color(0.42, 0.85, 1.0, 0.88), 14, 2))
	_btn_cam.add_theme_stylebox_override("hover", _make_panel_style(Color(0.15, 0.34, 0.62, 0.95), Color(0.55, 0.94, 1.0, 1.0), 14, 2))
	_btn_cam.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.18, 0.42, 0.74, 1.0), Color(0.75, 0.98, 1.0, 1.0), 14, 2))
	_btn_cam.pressed.connect(_on_cam_pressed)
	right_box.add_child(_btn_cam)
	_consumed_rects.append(_btn_cam)

	_btn_jump = Button.new()
	_btn_jump.text = "ПРЫЖОК"
	_btn_jump.custom_minimum_size = Vector2(156, 74)
	_btn_jump.focus_mode = Control.FOCUS_NONE
	_btn_jump.add_theme_font_size_override("font_size", 17)
	_btn_jump.add_theme_stylebox_override("normal", _make_panel_style(Color(0.58, 0.34, 0.08, 0.88), Color(0.98, 0.70, 0.22, 0.92), 16, 2))
	_btn_jump.add_theme_stylebox_override("hover", _make_panel_style(Color(0.72, 0.42, 0.10, 0.95), Color(1.0, 0.82, 0.35, 1.0), 16, 2))
	_btn_jump.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.84, 0.50, 0.12, 1.0), Color(1.0, 0.92, 0.55, 1.0), 16, 2))
	_btn_jump.pressed.connect(_on_jump_pressed)
	right_box.add_child(_btn_jump)
	_consumed_rects.append(_btn_jump)

	# Handle joystick input cleanly for both touch and mouse
	_joy_base.gui_input.connect(_on_joy_gui_input)

func is_screen_point_consumed(pos: Vector2) -> bool:
	for ctrl in _consumed_rects:
		if ctrl != null and ctrl.get_global_rect().has_point(pos):
			return true
	return false

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _joy_touch_id == -1:
			if _joy_base.get_global_rect().has_point(st.position):
				_joy_touch_id = st.index
				_joy_active = true
				_update_joy_from_global(st.position)
		elif not st.pressed and st.index == _joy_touch_id:
			_joy_touch_id = -1
			_reset_joy()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_touch_id:
			_update_joy_from_global(sd.position)

func _on_joy_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_joy_active = true
				_update_joy_from_local(mb.position)
			else:
				_reset_joy()
	elif event is InputEventMouseMotion and _joy_active:
		var mm := event as InputEventMouseMotion
		_update_joy_from_local(mm.position)

func _update_joy_from_global(gpos: Vector2) -> void:
	_update_joy_from_local(gpos - _joy_base.global_position)

func _update_joy_from_local(lpos: Vector2) -> void:
	_joy_center = _joy_base.size * 0.5
	var offset: Vector2 = lpos - _joy_center
	if offset.length() > _joy_radius:
		offset = offset.normalized() * _joy_radius
	_joy_knob.position = _joy_center + offset - (_joy_knob.size * 0.5)
	_joy_value = Vector2(offset.x / _joy_radius, -offset.y / _joy_radius)
	if player != null:
		player.joystick_vec = _joy_value

func _reset_joy() -> void:
	_joy_active = false
	_joy_value = Vector2.ZERO
	_joy_knob.position = (_joy_base.size - _joy_knob.size) * 0.5
	if player != null:
		player.joystick_vec = Vector2.ZERO

func _on_cam_pressed() -> void:
	if player != null:
		player.toggle_camera_mode()

func _on_jump_pressed() -> void:
	if player != null:
		player.trigger_jump()

func _on_reset_pressed() -> void:
	if player != null:
		player.reset_player()

func _on_sound_pressed() -> void:
	if player != null:
		player.set_sound_enabled(not player.sound_enabled)
		_btn_sound.text = "ЗВУК: ВКЛ" if player.sound_enabled else "ЗВУК: ВЫКЛ"

func _on_camera_mode_changed(is_fp: bool) -> void:
	if _btn_cam != null:
		_btn_cam.text = "КАМЕРА: 1P" if is_fp else "КАМЕРА: 3P"
	if _mode_label != null:
		_mode_label.text = "1-Е ЛИЦО: ВИД ИЗ ГЛАЗ" if is_fp else "3-Е ЛИЦО: ВИД СО СТОРОНЫ"
