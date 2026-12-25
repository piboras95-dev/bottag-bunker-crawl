class_name PlayerController
extends CharacterBody3D
## Gorilla Tag-style arm locomotion controller with seamless 1P / 3P camera switching.
## Works with virtual joystick (touch & mouse), WASD/Arrow keys, and drag-to-look/orbit.

signal camera_mode_changed(is_first_person: bool)

const GRAVITY: float = 18.0
const MAX_SPEED: float = 5.4
const MOVE_ACCEL: float = 15.0
const MOVE_FRICTION: float = 7.5
const JUMP_UP_SPEED: float = 7.6
const JUMP_FWD_BOOST: float = 3.6
const BODY_BASE_Y: float = 0.84

var rig: RobotRig
var camera: Camera3D
var hud: Node = null

var yaw: float = 0.0
var pitch_fp: float = -0.08
var orbit_yaw: float = 0.0
var orbit_pitch: float = 0.30
var orbit_dist: float = 3.4
var is_first_person: bool = true

# Movement input fed by HUD virtual joystick + keyboard
var joystick_vec: Vector2 = Vector2.ZERO
var sound_enabled: bool = true

# Gorilla Tag gait state
var _gait_phase: float = 0.0
var _left_planted: bool = false
var _right_planted: bool = false
var _left_anchor: Vector3 = Vector3.ZERO
var _right_anchor: Vector3 = Vector3.ZERO
var _left_hand_world: Vector3 = Vector3.ZERO
var _right_hand_world: Vector3 = Vector3.ZERO
var _jump_anim_timer: float = 0.0
var _spawn_pos: Vector3 = Vector3(0.0, 0.05, 3.8)
var _was_on_floor: bool = true

# Body secondary motion
var _body_bob: float = 0.0
var _body_roll: float = 0.0
var _body_pitch: float = 0.0
var _surge_pulse: float = 0.0

# Audio players
var _sfx_left: AudioStreamPlayer
var _sfx_right: AudioStreamPlayer
var _sfx_jump: AudioStreamPlayer
var _sfx_hum: AudioStreamPlayer

# Touch look tracking (ignore joystick pointer id)
var _look_touch_id: int = -1
var _mouse_dragging: bool = false
var _dust_pool: Array[CPUParticles3D] = []
var _dust_idx: int = 0

func _ready() -> void:
	global_position = _spawn_pos
	_build_collision()
	_build_rig()
	_build_camera()
	_build_audio()
	_build_dust_pool()
	_init_hand_positions()
	set_camera_mode(true)

func _build_collision() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.44
	cap.height = 1.65
	cs.shape = cap
	cs.position = Vector3(0.0, 0.85, 0.0)
	add_child(cs)
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.35

func _build_rig() -> void:
	rig = RobotRig.new()
	rig.name = "RobotRig"
	rig.position = Vector3(0.0, BODY_BASE_Y, 0.0)
	add_child(rig)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.current = true
	camera.fov = 74.0
	camera.near = 0.08
	camera.far = 95.0
	add_child(camera)

func _build_audio() -> void:
	_sfx_left = AudioStreamPlayer.new()
	_sfx_left.stream = ProcAudio.make_claw_clank(0.95)
	_sfx_left.volume_db = -8.0
	add_child(_sfx_left)

	_sfx_right = AudioStreamPlayer.new()
	_sfx_right.stream = ProcAudio.make_claw_clank(1.08)
	_sfx_right.volume_db = -8.0
	add_child(_sfx_right)

	_sfx_jump = AudioStreamPlayer.new()
	_sfx_jump.stream = ProcAudio.make_double_push()
	_sfx_jump.volume_db = -5.0
	add_child(_sfx_jump)

	_sfx_hum = AudioStreamPlayer.new()
	_sfx_hum.stream = ProcAudio.make_bunker_hum()
	_sfx_hum.volume_db = -18.0
	_sfx_hum.autoplay = true
	add_child(_sfx_hum)

func _build_dust_pool() -> void:
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.62, 0.58, 0.48, 0.65)
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := BoxMesh.new()
	quad.size = Vector3(0.055, 0.055, 0.055)
	quad.material = dust_mat

	for i in 4:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.92
		p.amount = 8
		p.lifetime = 0.32
		p.mesh = quad
		p.direction = Vector3(0.0, 1.0, 0.0)
		p.spread = 72.0
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 2.0
		p.gravity = Vector3(0.0, -4.5, 0.0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.25
		p.top_level = true
		add_child(p)
		_dust_pool.append(p)

func _spawn_dust(world_pos: Vector3) -> void:
	if _dust_pool.is_empty():
		return
	var p: CPUParticles3D = _dust_pool[_dust_idx]
	_dust_idx = (_dust_idx + 1) % _dust_pool.size()
	p.global_position = world_pos + Vector3(0.0, 0.05, 0.0)
	p.restart()
	p.emitting = true

func _init_hand_positions() -> void:
	_left_hand_world = _local_to_world(Vector3(-0.42, 1.12, -1.24))
	_right_hand_world = _local_to_world(Vector3(0.42, 1.12, -1.24))
	_left_anchor = _left_hand_world
	_right_anchor = _right_hand_world

func _local_to_world(local_pt: Vector3) -> Vector3:
	return global_position + Basis(Vector3.UP, yaw) * local_pt

func _raycast_floor(world_xz: Vector3, top_y: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(world_xz.x, top_y + 1.4, world_xz.z),
		Vector3(world_xz.x, top_y - 2.6, world_xz.z),
		1,
		[get_rid()]
	)
	var hit := space.intersect_ray(q)
	if hit.size() > 0:
		return hit["position"].y
	return global_position.y

func set_camera_mode(first_person: bool) -> void:
	is_first_person = first_person
	if rig != null:
		rig.set_first_person(first_person)
	if first_person:
		orbit_yaw = 0.0
	camera_mode_changed.emit(first_person)

func toggle_camera_mode() -> void:
	set_camera_mode(not is_first_person)

func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	if _sfx_hum != null:
		_sfx_hum.stream_paused = not enabled

func reset_player() -> void:
	global_position = _spawn_pos
	velocity = Vector3.ZERO
	yaw = 0.0
	pitch_fp = -0.08
	orbit_yaw = 0.0
	orbit_pitch = 0.30
	_gait_phase = 0.0
	_left_planted = false
	_right_planted = false
	_jump_anim_timer = 0.0
	_init_hand_positions()

func trigger_jump() -> void:
	if not is_on_floor():
		return
	var fwd: Vector3 = Basis(Vector3.UP, yaw) * Vector3.FORWARD
	velocity.y = JUMP_UP_SPEED
	var input_dir: Vector2 = _get_combined_input()
	var push_dir: Vector3 = fwd
	if input_dir.length() > 0.15:
		push_dir = (Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, -input_dir.y)).normalized()
	velocity.x += push_dir.x * JUMP_FWD_BOOST
	velocity.z += push_dir.z * JUMP_FWD_BOOST
	_jump_anim_timer = 0.38
	_left_planted = false
	_right_planted = false
	_spawn_dust(global_position + Basis(Vector3.UP, yaw) * Vector3(-0.48, 0.0, -0.35))
	_spawn_dust(global_position + Basis(Vector3.UP, yaw) * Vector3(0.48, 0.0, -0.35))
	if sound_enabled and _sfx_jump != null:
		_sfx_jump.play()

func _get_combined_input() -> Vector2:
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	var combined: Vector2 = joystick_vec + kb
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined

func _is_point_on_ui(pos: Vector2) -> bool:
	if hud != null and hud.has_method("is_screen_point_consumed"):
		return bool(hud.is_screen_point_consumed(pos))
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_V or event.keycode == KEY_C:
			toggle_camera_mode()
		elif event.keycode == KEY_SPACE:
			trigger_jump()
		elif event.keycode == KEY_R:
			reset_player()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _look_touch_id == -1 and not _is_point_on_ui(st.position):
				_look_touch_id = st.index
		else:
			if st.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _look_touch_id:
			_apply_look_delta(sd.relative, 0.0052)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and not _is_point_on_ui(mb.position):
				_mouse_dragging = true
			elif not mb.pressed:
				_mouse_dragging = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and not is_first_person:
			orbit_dist = clampf(orbit_dist - 0.35, 1.9, 6.2)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and not is_first_person:
			orbit_dist = clampf(orbit_dist + 0.35, 1.9, 6.2)
	elif event is InputEventMouseMotion and _mouse_dragging:
		var mm := event as InputEventMouseMotion
		_apply_look_delta(mm.relative, 0.0046)

func _apply_look_delta(rel: Vector2, sens: float) -> void:
	if is_first_person:
		yaw -= rel.x * sens
		pitch_fp = clampf(pitch_fp - rel.y * sens, -0.78, 0.65)
	else:
		# In 3P, dragging orbits freely around the robot so you can watch from the side/front too!
		orbit_yaw -= rel.x * sens * 1.15
		orbit_pitch = clampf(orbit_pitch + rel.y * sens, 0.05, 1.05)

func _physics_process(delta: float) -> void:
	var input_vec: Vector2 = _get_combined_input()
	var input_mag: float = input_vec.length()

	# Turn smoothly slightly if only Q/E pressed
	if Input.is_key_pressed(KEY_Q):
		yaw += 1.9 * delta
	if Input.is_key_pressed(KEY_E):
		yaw -= 1.9 * delta

	var move_dir: Vector3 = Vector3.ZERO
	if input_mag > 0.05:
		move_dir = (Basis(Vector3.UP, yaw) * Vector3(input_vec.x, 0.0, -input_vec.y)).normalized()

	# Rhythmic Gorilla Tag pull burst when arms plant on the floor!
	_surge_pulse = maxf(0.0, _surge_pulse - delta * 3.8)
	var target_vel_xz: Vector3 = move_dir * (MAX_SPEED * input_mag * (0.72 + _surge_pulse * 0.68))

	if is_on_floor():
		var accel: float = MOVE_ACCEL if input_mag > 0.05 else MOVE_FRICTION
		velocity.x = move_toward(velocity.x, target_vel_xz.x, accel * delta)
		velocity.z = move_toward(velocity.z, target_vel_xz.z, accel * delta)
	else:
		velocity.x = move_toward(velocity.x, target_vel_xz.x, 3.8 * delta)
		velocity.z = move_toward(velocity.z, target_vel_xz.z, 3.8 * delta)

	# Gravity
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif not _was_on_floor:
		# Soft landing thump & body squash
		_body_bob = -0.14
		_spawn_dust(global_position)
		if sound_enabled and _sfx_left != null:
			_sfx_left.play()
	_was_on_floor = is_on_floor()

	move_and_slide()

	if _jump_anim_timer > 0.0:
		_jump_anim_timer = maxf(0.0, _jump_anim_timer - delta)

	_update_gorilla_gait(delta, input_vec, move_dir)
	_update_camera(delta)

func _update_gorilla_gait(delta: float, input_vec: Vector2, move_dir: Vector3) -> void:
	var mag: float = input_vec.length()
	var on_ground: bool = is_on_floor()

	# Advance alternating cycle while moving
	var target_bob: float = 0.0
	var target_roll: float = 0.0
	var target_pitch: float = 0.0
	var left_grip: float = 0.15
	var right_grip: float = 0.15

	if _jump_anim_timer > 0.0:
		# Double-arm push down -> flare up during jump launch!
		var jt: float = 1.0 - (_jump_anim_timer / 0.38)
		var push_y: float = lerpf(0.08, 1.38, clampf(jt * 1.6, 0.0, 1.0))
		var push_z: float = lerpf(-0.55, -0.95, jt)
		_left_hand_world = _left_hand_world.lerp(_local_to_world(Vector3(-0.62, push_y, push_z)), minf(1.0, delta * 18.0))
		_right_hand_world = _right_hand_world.lerp(_local_to_world(Vector3(0.62, push_y, push_z)), minf(1.0, delta * 18.0))
		target_pitch = lerpf(-0.22, 0.12, jt)
		left_grip = 1.0 if jt < 0.35 else 0.05
		right_grip = left_grip
	elif mag > 0.08 and on_ground:
		var cycle_speed: float = lerpf(3.4, 6.2, mag)
		_gait_phase = fmod(_gait_phase + delta * cycle_speed, TAU)

		# Left arm phase [0 .. TAU], Right arm offset by PI (alternating Gorilla crawl!)
		var l_res: Dictionary = _step_arm(true, _gait_phase, move_dir, input_vec, delta)
		var r_res: Dictionary = _step_arm(false, fmod(_gait_phase + PI, TAU), move_dir, input_vec, delta)
		left_grip = l_res["grip"]
		right_grip = r_res["grip"]

		# Expressive Gorilla Tag torso bounce, sway, and forward lean
		target_bob = absf(sin(_gait_phase)) * 0.11 - 0.04
		target_roll = sin(_gait_phase) * 0.11
		target_pitch = -0.14 * input_vec.y
	else:
		# Idle breathing hover + arms reaching forward ready (iconic FPS pose!)
		_left_planted = false
		_right_planted = false
		var t_idle: float = Time.get_ticks_msec() * 0.001
		var sway: float = sin(t_idle * 1.8) * 0.035
		target_bob = sin(t_idle * 1.9) * 0.032

		var l_rest: Vector3
		var r_rest: Vector3
		if is_first_person:
			# Matches photo-20261225-204531-o9xvhu.jpg framing: corrugated arms sweeping into lower thirds!
			l_rest = _local_to_world(Vector3(-0.42, 1.12 + sway, -1.26))
			r_rest = _local_to_world(Vector3(0.42, 1.12 - sway, -1.26))
		else:
			# Natural floating Gorilla-bot stance visible in 3P!
			l_rest = _local_to_world(Vector3(-0.74, 0.68 + sway, -0.78))
			r_rest = _local_to_world(Vector3(0.74, 0.68 - sway, -0.78))
		_left_hand_world = _left_hand_world.lerp(l_rest, minf(1.0, delta * 9.0))
		_right_hand_world = _right_hand_world.lerp(r_rest, minf(1.0, delta * 9.0))
		left_grip = 0.22 + sin(t_idle * 1.5) * 0.08
		right_grip = 0.22 - sin(t_idle * 1.5) * 0.08

	_body_bob = lerpf(_body_bob, target_bob, minf(1.0, delta * 10.0))
	_body_roll = lerpf(_body_roll, target_roll, minf(1.0, delta * 10.0))
	_body_pitch = lerpf(_body_pitch, target_pitch, minf(1.0, delta * 9.0))

	rig.position.y = BODY_BASE_Y + _body_bob
	rig.rotation = Vector3(0.0, yaw, 0.0)
	rig.set_arm_targets(_left_hand_world, _right_hand_world, left_grip, right_grip, Vector3(_body_pitch, 0.0, _body_roll), pitch_fp if is_first_person else 0.0)

func _step_arm(is_left: bool, phase: float, move_dir: Vector3, input_vec: Vector2, delta: float) -> Dictionary:
	var side: float = -1.0 if is_left else 1.0
	var is_stance: bool = (phase < PI) # First half: claw planted on concrete pulling body!
	var s: float = phase / PI if is_stance else (phase - PI) / PI # 0..1 within phase

	var was_planted: bool = _left_planted if is_left else _right_planted
	var grip: float = 0.1

	if is_stance:
		if not was_planted:
			# Just slammed claw down onto floor ahead in movement direction!
			var forward_reach: float = 1.02 if input_vec.y >= -0.1 else 0.58
			var reach_pt: Vector3 = _local_to_world(Vector3(side * 0.50, 0.0, -0.32)) + move_dir * forward_reach
			var floor_y: float = _raycast_floor(reach_pt, global_position.y)
			var anchor := Vector3(reach_pt.x, floor_y + 0.18, reach_pt.z)
			if is_left:
				_left_anchor = anchor
				_left_planted = true
				if sound_enabled and _sfx_left != null:
					_sfx_left.play()
			else:
				_right_anchor = anchor
				_right_planted = true
				if sound_enabled and _sfx_right != null:
					_sfx_right.play()
			_surge_pulse = 1.0
			_spawn_dust(anchor)

		var anchor_pt: Vector3 = _left_anchor if is_left else _right_anchor
		# Anchor sticks to floor in world space while body pulls past it!
		var cur_hand: Vector3 = _left_hand_world if is_left else _right_hand_world
		var blended: Vector3 = cur_hand.lerp(anchor_pt, minf(1.0, delta * 24.0))
		if is_left:
			_left_hand_world = blended
		else:
			_right_hand_world = blended
		grip = 0.95
	else:
		if is_left:
			_left_planted = false
		else:
			_right_planted = false
		# Swing arm forward & up in an expressive arc clearly visible in 1P AND 3P!
		var lift_h: float = 0.96 if is_first_person else 0.72
		var arc_y: float = lerpf(0.28, 0.34, s) + sin(s * PI) * lift_h
		var start_local := Vector3(side * 0.54, arc_y, 0.04)
		var end_local := Vector3(side * 0.42, arc_y, -1.26)
		var target_pt: Vector3 = _local_to_world(start_local.lerp(end_local, s)) + move_dir * (s * 0.38)
		if is_left:
			_left_hand_world = _left_hand_world.lerp(target_pt, minf(1.0, delta * 15.0))
		else:
			_right_hand_world = _right_hand_world.lerp(target_pt, minf(1.0, delta * 15.0))
		grip = lerpf(0.05, 0.35, s)

	return {"grip": grip}

func _update_camera(delta: float) -> void:
	if is_first_person:
		# Mounted at the robot's cyan goggles facing -Z (body hidden via shadow-only!)
		var eye_pos: Vector3 = _local_to_world(Vector3(0.0, BODY_BASE_Y + 0.72 + _body_bob * 0.85, -0.26))
		camera.global_position = camera.global_position.lerp(eye_pos, minf(1.0, delta * 24.0))
		var target_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch_fp) * Basis(Vector3.BACK, _body_roll * 0.35)
		camera.global_transform.basis = target_basis
	else:
		# Smooth third-person orbit camera so you can watch from back, side, or front!
		var total_yaw: float = yaw + orbit_yaw
		var look_target: Vector3 = global_position + Vector3(0.0, 1.05 + _body_bob * 0.5, 0.0)
		var offset := Vector3(
			sin(total_yaw) * cos(orbit_pitch) * orbit_dist,
			sin(orbit_pitch) * orbit_dist + 0.35,
			cos(total_yaw) * cos(orbit_pitch) * orbit_dist
		)
		var desired_pos: Vector3 = look_target + offset

		# Raycast wall push-in so camera never clips outside bunker walls!
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(look_target, desired_pos, 1, [get_rid()])
		var hit := space.intersect_ray(q)
		if hit.size() > 0:
			desired_pos = hit["position"] - (desired_pos - look_target).normalized() * 0.28

		camera.global_position = camera.global_position.lerp(desired_pos, minf(1.0, delta * 14.0))
		camera.look_at(look_target, Vector3.UP)
