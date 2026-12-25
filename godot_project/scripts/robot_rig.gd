class_name RobotRig
extends Node3D
## Faithful 3D model of the retro industrial robot from the user's turnaround & FPS images.
## Includes analytical 2-bone IK for corrugated hose arms, animated rusty claws, and 1P shadow trick.

var body_pivot: Node3D
var head_pivot: Node3D
var body_meshes: Array[MeshInstance3D] = []
var head_meshes: Array[MeshInstance3D] = []
var arm_meshes: Array[MeshInstance3D] = []
var eye_light: OmniLight3D

# Arm constants (meters)
const UPPER_LEN: float = 0.72
const FORE_LEN: float = 0.76
const SHOULDER_LEFT_LOCAL := Vector3(-0.46, 0.16, -0.06)
const SHOULDER_RIGHT_LOCAL := Vector3(0.46, 0.16, -0.06)

var _left_arm: Dictionary = {}
var _right_arm: Dictionary = {}
var _first_person: bool = true

var _mat_beige: StandardMaterial3D
var _mat_blue: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_steel: StandardMaterial3D
var _mat_groove: StandardMaterial3D
var _mat_rust: StandardMaterial3D
var _mat_cyan_eye: StandardMaterial3D
var _mat_bezel: StandardMaterial3D

func _ready() -> void:
	_init_materials()
	_build_body()
	_build_head()
	_left_arm = _build_arm("LeftArm", -1.0)
	_right_arm = _build_arm("RightArm", 1.0)
	set_first_person(_first_person)

func _init_materials() -> void:
	var tex_beige: ImageTexture = ProcTextures.make_robot_beige(256)
	var tex_blue: ImageTexture = ProcTextures.make_robot_blue(128)
	var tex_rust: ImageTexture = ProcTextures.make_rusty_claw(128)
	var tex_corr: ImageTexture = ProcTextures.make_corrugated_steel(128)

	_mat_beige = StandardMaterial3D.new()
	_mat_beige.albedo_texture = tex_beige
	_mat_beige.metallic = 0.25
	_mat_beige.roughness = 0.62

	_mat_blue = StandardMaterial3D.new()
	_mat_blue.albedo_texture = tex_blue
	_mat_blue.metallic = 0.35
	_mat_blue.roughness = 0.45

	_mat_dark = StandardMaterial3D.new()
	_mat_dark.albedo_color = Color(0.16, 0.15, 0.14)
	_mat_dark.metallic = 0.65
	_mat_dark.roughness = 0.58

	_mat_steel = StandardMaterial3D.new()
	_mat_steel.albedo_texture = tex_corr
	_mat_steel.albedo_color = Color(0.84, 0.83, 0.79)
	_mat_steel.metallic = 0.82
	_mat_steel.roughness = 0.34

	_mat_groove = StandardMaterial3D.new()
	_mat_groove.albedo_color = Color(0.20, 0.19, 0.18)
	_mat_groove.metallic = 0.70
	_mat_groove.roughness = 0.55

	_mat_rust = StandardMaterial3D.new()
	_mat_rust.albedo_texture = tex_rust
	_mat_rust.metallic = 0.58
	_mat_rust.roughness = 0.72

	_mat_bezel = StandardMaterial3D.new()
	_mat_bezel.albedo_color = Color(0.32, 0.33, 0.35)
	_mat_bezel.metallic = 0.80
	_mat_bezel.roughness = 0.38

	_mat_cyan_eye = StandardMaterial3D.new()
	_mat_cyan_eye.albedo_color = Color(0.55, 0.94, 1.0)
	_mat_cyan_eye.emission_enabled = true
	_mat_cyan_eye.emission = Color(0.32, 0.86, 1.0)
	_mat_cyan_eye.emission_energy_multiplier = 3.2
	_mat_cyan_eye.roughness = 0.12

func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3, group: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	if group == "body":
		body_meshes.append(mi)
	elif group == "head":
		head_meshes.append(mi)
	else:
		arm_meshes.append(mi)
	return mi

func _build_body() -> void:
	body_pivot = Node3D.new()
	body_pivot.name = "BodyPivot"
	add_child(body_pivot)

	# Tapered ribbed barrel torso (wider top, narrower bottom)
	var num_ribs: int = 9
	for i in num_ribs:
		var t: float = float(i) / float(num_ribs - 1) # 0 bottom -> 1 top
		var r: float = lerpf(0.29, 0.44, t)
		var y: float = lerpf(-0.42, 0.24, t)
		var is_blue: bool = (i == 5 or i == 6)

		var cyl := CylinderMesh.new()
		cyl.top_radius = r * 1.02
		cyl.bottom_radius = r * 0.97
		cyl.height = 0.088
		cyl.radial_segments = 24
		_add_mesh(body_pivot, cyl, _mat_blue if is_blue else _mat_beige, Vector3(0.0, y, 0.0), Vector3.ZERO, "body")

		# Dark recessed groove between ribs
		if i < num_ribs - 1:
			var g := CylinderMesh.new()
			g.top_radius = r * 0.93
			g.bottom_radius = r * 0.93
			g.height = 0.025
			g.radial_segments = 20
			_add_mesh(body_pivot, g, _mat_dark, Vector3(0.0, y + 0.044, 0.0), Vector3.ZERO, "body")

	# Top rim collar plate
	var top_lid := CylinderMesh.new()
	top_lid.top_radius = 0.465
	top_lid.bottom_radius = 0.455
	top_lid.height = 0.045
	top_lid.radial_segments = 24
	_add_mesh(body_pivot, top_lid, _mat_beige, Vector3(0.0, 0.28, 0.0), Vector3.ZERO, "body")

	# Lower dark mechanical undercarriage (no legs — stubby nubs like turnaround sheet!)
	var base_plate := CylinderMesh.new()
	base_plate.top_radius = 0.26
	base_plate.bottom_radius = 0.18
	base_plate.height = 0.10
	base_plate.radial_segments = 16
	_add_mesh(body_pivot, base_plate, _mat_dark, Vector3(0.0, -0.49, 0.0), Vector3.ZERO, "body")

	for side in [-1.0, 1.0]:
		var nub := CylinderMesh.new()
		nub.top_radius = 0.042
		nub.bottom_radius = 0.036
		nub.height = 0.13
		nub.radial_segments = 12
		_add_mesh(body_pivot, nub, _mat_rust, Vector3(side * 0.13, -0.58, 0.0), Vector3.ZERO, "body")

	# Shoulder socket mounts
	for side in [-1.0, 1.0]:
		var sock := CylinderMesh.new()
		sock.top_radius = 0.088
		sock.bottom_radius = 0.095
		sock.height = 0.08
		sock.radial_segments = 14
		_add_mesh(body_pivot, sock, _mat_dark, Vector3(side * 0.43, 0.16, -0.04), Vector3(0.0, 0.0, side * PI * 0.5), "body")

	# Flexible spring neck
	var neck_core := CylinderMesh.new()
	neck_core.top_radius = 0.095
	neck_core.bottom_radius = 0.105
	neck_core.height = 0.22
	neck_core.radial_segments = 14
	_add_mesh(body_pivot, neck_core, _mat_dark, Vector3(0.0, 0.39, 0.0), Vector3.ZERO, "body")

	for i in 5:
		var coil := TorusMesh.new()
		coil.inner_radius = 0.092
		coil.outer_radius = 0.128
		coil.rings = 16
		coil.ring_segments = 8
		_add_mesh(body_pivot, coil, _mat_rust, Vector3(0.0, 0.31 + float(i) * 0.040, 0.0), Vector3.ZERO, "body")

func _build_head() -> void:
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.72, 0.0)
	body_pivot.add_child(head_pivot)

	# Cylindrical riveted bucket head
	var head_cyl := CylinderMesh.new()
	head_cyl.top_radius = 0.315
	head_cyl.bottom_radius = 0.31
	head_cyl.height = 0.49
	head_cyl.radial_segments = 24
	_add_mesh(head_pivot, head_cyl, _mat_beige, Vector3.ZERO, Vector3.ZERO, "head")

	# Top & bottom rims
	for ry in [0.23, -0.23]:
		var rim := CylinderMesh.new()
		rim.top_radius = 0.335
		rim.bottom_radius = 0.335
		rim.height = 0.055
		rim.radial_segments = 24
		_add_mesh(head_pivot, rim, _mat_beige, Vector3(0.0, ry, 0.0), Vector3.ZERO, "head")

	# Mid horizontal seam ring
	var seam := TorusMesh.new()
	seam.inner_radius = 0.305
	seam.outer_radius = 0.326
	seam.rings = 24
	seam.ring_segments = 8
	_add_mesh(head_pivot, seam, _mat_beige, Vector3(0.0, -0.02, 0.0), Vector3.ZERO, "head")

	# Rivets along top perimeter
	var rivet_mesh := SphereMesh.new()
	rivet_mesh.radius = 0.017
	rivet_mesh.height = 0.034
	rivet_mesh.radial_segments = 8
	rivet_mesh.rings = 4
	for i in 14:
		var ang: float = float(i) / 14.0 * TAU
		var rpos := Vector3(cos(ang) * 0.333, 0.225, sin(ang) * 0.333)
		_add_mesh(head_pivot, rivet_mesh, _mat_bezel, rpos, Vector3.ZERO, "head")

	# Side hinge brackets (left/right)
	for side in [-1.0, 1.0]:
		var br := BoxMesh.new()
		br.size = Vector3(0.05, 0.11, 0.12)
		_add_mesh(head_pivot, br, _mat_bezel, Vector3(side * 0.325, 0.0, 0.02), Vector3.ZERO, "head")

	# Big glowing cyan round goggle eyes facing -Z (Godot forward)
	for side in [-1.0, 1.0]:
		var ex: float = side * 0.145
		var bezel := CylinderMesh.new()
		bezel.top_radius = 0.112
		bezel.bottom_radius = 0.124
		bezel.height = 0.08
		bezel.radial_segments = 20
		_add_mesh(head_pivot, bezel, _mat_bezel, Vector3(ex, 0.04, -0.305), Vector3(PI * 0.5, 0.0, 0.0), "head")

		var lens := SphereMesh.new()
		lens.radius = 0.088
		lens.height = 0.06
		lens.radial_segments = 16
		lens.rings = 8
		_add_mesh(head_pivot, lens, _mat_cyan_eye, Vector3(ex, 0.04, -0.338), Vector3(PI * 0.5, 0.0, 0.0), "head")

	# Subtle cyan headlight aura from robot's goggles
	eye_light = OmniLight3D.new()
	eye_light.position = Vector3(0.0, 0.05, -0.58)
	eye_light.light_color = Color(0.45, 0.88, 1.0)
	eye_light.light_energy = 1.15
	eye_light.omni_range = 6.5
	eye_light.omni_attenuation = 1.4
	head_pivot.add_child(eye_light)

func _build_arm_segment(arm_name: String, num_rings: int, ring_radius: float) -> Dictionary:
	var root := Node3D.new()
	root.name = arm_name
	add_child(root)

	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = ring_radius * 0.84
	core_cyl.bottom_radius = ring_radius * 0.84
	core_cyl.height = 1.0
	core_cyl.radial_segments = 14
	var core_mi := _add_mesh(root, core_cyl, _mat_groove, Vector3(0.0, 0.5, 0.0), Vector3.ZERO, "arm")

	var rings: Array[MeshInstance3D] = []
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = ring_radius * 0.72
	ring_mesh.outer_radius = ring_radius * 1.08
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8
	for i in num_rings:
		var mi := _add_mesh(root, ring_mesh, _mat_steel, Vector3.ZERO, Vector3.ZERO, "arm")
		rings.append(mi)

	return {"root": root, "core": core_mi, "rings": rings}

func _build_arm(arm_name: String, side: float) -> Dictionary:
	var upper: Dictionary = _build_arm_segment(arm_name + "_Upper", 13, 0.068)
	var fore: Dictionary = _build_arm_segment(arm_name + "_Fore", 14, 0.062)

	# Elbow ball joint
	var elbow_node := Node3D.new()
	add_child(elbow_node)
	var elbow_mesh := SphereMesh.new()
	elbow_mesh.radius = 0.072
	elbow_mesh.height = 0.144
	elbow_mesh.radial_segments = 14
	elbow_mesh.rings = 8
	_add_mesh(elbow_node, elbow_mesh, _mat_steel, Vector3.ZERO, Vector3.ZERO, "arm")

	# Wrist + blue collar + rusty two-prong mechanical claw gripper
	var wrist := Node3D.new()
	wrist.name = arm_name + "_Wrist"
	add_child(wrist)

	var collar := CylinderMesh.new()
	collar.top_radius = 0.074
	collar.bottom_radius = 0.078
	collar.height = 0.075
	collar.radial_segments = 18
	_add_mesh(wrist, collar, _mat_blue, Vector3(0.0, 0.032, 0.0), Vector3.ZERO, "arm")

	var knuckle := SphereMesh.new()
	knuckle.radius = 0.056
	knuckle.height = 0.112
	knuckle.radial_segments = 12
	knuckle.rings = 8
	_add_mesh(wrist, knuckle, _mat_rust, Vector3(0.0, 0.095, 0.0), Vector3.ZERO, "arm")

	# Two hinged jaws along +Y (opening outward on ±X)
	var jaws: Array[Node3D] = []
	for j_side in [-1.0, 1.0]:
		var jaw_pivot := Node3D.new()
		jaw_pivot.position = Vector3(j_side * 0.038, 0.11, 0.0)
		wrist.add_child(jaw_pivot)

		var base_prong := BoxMesh.new()
		base_prong.size = Vector3(0.032, 0.115, 0.044)
		_add_mesh(jaw_pivot, base_prong, _mat_rust, Vector3(j_side * 0.018, 0.055, 0.0), Vector3(0.0, 0.0, -j_side * 0.24), "arm")

		var tip_prong := BoxMesh.new()
		tip_prong.size = Vector3(0.026, 0.095, 0.036)
		_add_mesh(jaw_pivot, tip_prong, _mat_rust, Vector3(j_side * 0.012, 0.140, 0.0), Vector3(0.0, 0.0, j_side * 0.34), "arm")

		jaws.append(jaw_pivot)

	return {
		"side": side,
		"upper": upper,
		"fore": fore,
		"elbow": elbow_node,
		"wrist": wrist,
		"jaws": jaws,
	}

func _orient_segment(seg: Dictionary, a: Vector3, b: Vector3) -> void:
	var root: Node3D = seg["root"]
	var diff: Vector3 = b - a
	var dist: float = maxf(diff.length(), 0.05)
	var y_axis: Vector3 = diff / dist

	var ref := Vector3.UP
	if absf(y_axis.dot(ref)) > 0.96:
		ref = Vector3.FORWARD
	var x_axis: Vector3 = ref.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()

	root.global_transform = Transform3D(Basis(x_axis, y_axis, z_axis), a)

	var core_mi: MeshInstance3D = seg["core"]
	core_mi.position = Vector3(0.0, dist * 0.5, 0.0)
	core_mi.scale = Vector3(1.0, dist, 1.0)

	var rings: Array[MeshInstance3D] = seg["rings"]
	var count: int = rings.size()
	for i in count:
		var t: float = (float(i) + 0.5) / float(count)
		rings[i].position = Vector3(0.0, t * dist, 0.0)

func _solve_two_bone_ik(shoulder: Vector3, target: Vector3, pole_dir: Vector3, l1: float, l2: float) -> Vector3:
	var to_t: Vector3 = target - shoulder
	var max_reach: float = l1 + l2 - 0.015
	var d: float = clampf(to_t.length(), 0.16, max_reach)
	var dir: Vector3 = to_t.normalized() if to_t.length_squared() > 0.0001 else Vector3.FORWARD

	# Law of cosines for shoulder elbow bend angle
	var cos_a: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var sin_a: float = sqrt(maxf(0.0, 1.0 - cos_a * cos_a))

	# Gram-Schmidt bend axis perpendicular to dir toward pole_dir
	var bend: Vector3 = pole_dir - dir * pole_dir.dot(dir)
	if bend.length_squared() < 0.0001:
		bend = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
		if bend.length_squared() < 0.0001:
			bend = Vector3.RIGHT
	bend = bend.normalized()

	return shoulder + (dir * cos_a + bend * sin_a) * l1

func _update_arm(arm: Dictionary, shoulder_local: Vector3, target_world: Vector3, grip_amount: float) -> void:
	var side: float = arm["side"]
	var shoulder_world: Vector3 = body_pivot.global_transform * shoulder_local
	# Elbow bends outward and slightly down (matches both turnaround & FPS views!)
	var pole_local := Vector3(side * 0.90, -0.55 if not _first_person else -0.68, 0.25)
	var pole_world: Vector3 = (body_pivot.global_transform.basis * pole_local).normalized()

	var elbow_world: Vector3 = _solve_two_bone_ik(shoulder_world, target_world, pole_world, UPPER_LEN, FORE_LEN)

	# Clamp hand position smoothly so forearm stays attached
	var fore_dir: Vector3 = (target_world - elbow_world)
	var fore_dist: float = clampf(fore_dir.length(), 0.18, FORE_LEN)
	var hand_world: Vector3 = elbow_world + (fore_dir.normalized() if fore_dir.length_squared() > 0.0001 else Vector3.FORWARD) * fore_dist

	_orient_segment(arm["upper"], shoulder_world, elbow_world)
	_orient_segment(arm["fore"], elbow_world, hand_world)

	var elbow_node: Node3D = arm["elbow"]
	elbow_node.global_position = elbow_world

	var wrist: Node3D = arm["wrist"]
	var w_y: Vector3 = (hand_world - elbow_world).normalized()
	var w_ref := Vector3.UP
	if absf(w_y.dot(w_ref)) > 0.95:
		w_ref = Vector3.FORWARD
	var w_x: Vector3 = w_ref.cross(w_y).normalized()
	var w_z: Vector3 = w_x.cross(w_y).normalized()
	wrist.global_transform = Transform3D(Basis(w_x, w_y, w_z), hand_world)

	# Pinch/open the two rusty claw jaws (0 = wide open, 1 = gripping floor)
	var open_angle: float = lerpf(0.36, 0.03, clampf(grip_amount, 0.0, 1.0))
	var jaws: Array[Node3D] = arm["jaws"]
	jaws[0].rotation.z = open_angle
	jaws[1].rotation.z = -open_angle

func set_arm_targets(left_world: Vector3, right_world: Vector3, left_grip: float, right_grip: float, body_tilt: Vector3, head_pitch: float = 0.0) -> void:
	body_pivot.rotation = body_tilt
	head_pivot.rotation.x = clampf(head_pitch, -0.55, 0.55)
	_update_arm(_left_arm, SHOULDER_LEFT_LOCAL, left_world, left_grip)
	_update_arm(_right_arm, SHOULDER_RIGHT_LOCAL, right_world, right_grip)

func set_first_person(enabled: bool) -> void:
	_first_person = enabled
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for mi in body_meshes:
		mi.cast_shadow = mode
	for mi in head_meshes:
		mi.cast_shadow = mode
	if eye_light != null:
		eye_light.visible = not enabled
