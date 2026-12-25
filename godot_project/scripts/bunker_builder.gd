class_name BunkerBuilder
extends Node3D
## Builds an atmospheric underground concrete corridor & Gorilla Tag crawl arena
## inspired by the user's first-person reference image.

var _mat_floor: StandardMaterial3D
var _mat_wall: StandardMaterial3D
var _mat_ceiling: StandardMaterial3D
var _mat_hazard: StandardMaterial3D
var _mat_door_blue: StandardMaterial3D
var _mat_metal_dark: StandardMaterial3D
var _mat_cable_black: StandardMaterial3D
var _mat_cable_red: StandardMaterial3D
var _mat_crate: StandardMaterial3D
var _mat_light_bar: StandardMaterial3D
var _mat_led_green: StandardMaterial3D
var _mat_led_amber: StandardMaterial3D

func _ready() -> void:
	_init_materials()
	_build_main_corridor()
	_build_arena()
	_build_corridor_props()
	_build_hanging_cables()

func _init_materials() -> void:
	var floor_tex: ImageTexture = ProcTextures.make_concrete_floor(256)
	var wall_tex: ImageTexture = ProcTextures.make_concrete_wall(256)
	var haz_tex: ImageTexture = ProcTextures.make_hazard_stripes(128)
	var blue_tex: ImageTexture = ProcTextures.make_robot_blue(128)

	_mat_floor = StandardMaterial3D.new()
	_mat_floor.albedo_texture = floor_tex
	_mat_floor.uv1_scale = Vector3(12.0, 22.0, 1.0)
	_mat_floor.roughness = 0.88
	_mat_floor.metallic = 0.05

	_mat_wall = StandardMaterial3D.new()
	_mat_wall.albedo_texture = wall_tex
	_mat_wall.uv1_scale = Vector3(4.0, 2.0, 1.0)
	_mat_wall.roughness = 0.92

	_mat_ceiling = StandardMaterial3D.new()
	_mat_ceiling.albedo_texture = wall_tex
	_mat_ceiling.albedo_color = Color(0.68, 0.66, 0.62)
	_mat_ceiling.uv1_scale = Vector3(6.0, 12.0, 1.0)
	_mat_ceiling.roughness = 0.95

	_mat_hazard = StandardMaterial3D.new()
	_mat_hazard.albedo_texture = haz_tex
	_mat_hazard.uv1_scale = Vector3(1.0, 3.0, 1.0)
	_mat_hazard.roughness = 0.7

	_mat_door_blue = StandardMaterial3D.new()
	_mat_door_blue.albedo_texture = blue_tex
	_mat_door_blue.albedo_color = Color(0.75, 0.85, 0.96)
	_mat_door_blue.metallic = 0.45
	_mat_door_blue.roughness = 0.55

	_mat_metal_dark = StandardMaterial3D.new()
	_mat_metal_dark.albedo_color = Color(0.22, 0.23, 0.22)
	_mat_metal_dark.metallic = 0.72
	_mat_metal_dark.roughness = 0.54

	_mat_cable_black = StandardMaterial3D.new()
	_mat_cable_black.albedo_color = Color(0.08, 0.08, 0.09)
	_mat_cable_black.roughness = 0.72

	_mat_cable_red = StandardMaterial3D.new()
	_mat_cable_red.albedo_color = Color(0.45, 0.12, 0.10)
	_mat_cable_red.roughness = 0.68

	_mat_crate = StandardMaterial3D.new()
	_mat_crate.albedo_color = Color(0.38, 0.34, 0.28)
	_mat_crate.roughness = 0.86

	_mat_light_bar = StandardMaterial3D.new()
	_mat_light_bar.albedo_color = Color(1.0, 0.97, 0.88)
	_mat_light_bar.emission_enabled = true
	_mat_light_bar.emission = Color(0.98, 0.94, 0.82)
	_mat_light_bar.emission_energy_multiplier = 3.8

	_mat_led_green = StandardMaterial3D.new()
	_mat_led_green.albedo_color = Color(0.2, 1.0, 0.45)
	_mat_led_green.emission_enabled = true
	_mat_led_green.emission = Color(0.15, 0.95, 0.4)
	_mat_led_green.emission_energy_multiplier = 2.6

	_mat_led_amber = StandardMaterial3D.new()
	_mat_led_amber.albedo_color = Color(1.0, 0.68, 0.18)
	_mat_led_amber.emission_enabled = true
	_mat_led_amber.emission = Color(1.0, 0.58, 0.12)
	_mat_led_amber.emission_energy_multiplier = 3.0

func _add_solid_box(size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, uv_scale: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	add_child(body)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	if uv_scale != Vector3.ZERO and mat is StandardMaterial3D:
		var m := mat.duplicate() as StandardMaterial3D
		m.uv1_scale = uv_scale
		mi.material_override = m
	else:
		mi.material_override = mat
	body.add_child(mi)

	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	return body

func _add_deco_box(size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi

func _add_fluorescent_fixture(pos: Vector3, energy: float = 2.4, range_m: float = 11.5) -> void:
	_add_deco_box(Vector3(1.6, 0.08, 0.30), pos + Vector3(0.0, 0.04, 0.0), _mat_metal_dark)
	_add_deco_box(Vector3(1.42, 0.045, 0.15), pos, _mat_light_bar)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0.0, -0.35, 0.0)
	light.light_color = Color(0.95, 0.92, 0.84)
	light.light_energy = energy
	light.omni_range = range_m
	light.omni_attenuation = 1.35
	light.shadow_enabled = false
	add_child(light)

func _build_main_corridor() -> void:
	# Corridor runs from Z = +8 down to Z = -28 (width 8.8m, height 4.6m)
	# Floor spans corridor + far arena seamlessly
	_add_solid_box(Vector3(24.0, 0.6, 62.0), Vector3(0.0, -0.3, -21.0), _mat_floor)
	# Ceiling over corridor
	_add_solid_box(Vector3(9.8, 0.5, 36.0), Vector3(0.0, 4.85, -10.0), _mat_ceiling, Vector3.ZERO, Vector3(3.0, 10.0, 1.0))
	# Back wall behind player spawn
	_add_solid_box(Vector3(9.6, 5.0, 0.6), Vector3(0.0, 2.5, 8.0), _mat_wall)
	# Side walls of corridor
	_add_solid_box(Vector3(0.6, 5.0, 36.0), Vector3(-4.7, 2.5, -10.0), _mat_wall, Vector3.ZERO, Vector3(10.0, 2.0, 1.0))
	_add_solid_box(Vector3(0.6, 5.0, 36.0), Vector3(4.7, 2.5, -10.0), _mat_wall, Vector3.ZERO, Vector3(10.0, 2.0, 1.0))

	# Structural concrete pillars + ceiling beams + hazard strips every 7m
	var pillar_z_list := [4.0, -3.0, -10.0, -17.0, -24.0]
	for z in pillar_z_list:
		for side in [-1.0, 1.0]:
			_add_solid_box(Vector3(0.85, 4.6, 0.90), Vector3(side * 4.02, 2.3, z), _mat_wall, Vector3.ZERO, Vector3(0.8, 2.2, 1.0))
			# Yellow/black hazard bumper strip on lower pillar corners
			_add_deco_box(Vector3(0.90, 1.25, 0.16), Vector3(side * 4.00, 0.80, z + 0.43), _mat_hazard)
			_add_deco_box(Vector3(0.90, 1.25, 0.16), Vector3(side * 4.00, 0.80, z - 0.43), _mat_hazard)
		# Overhead concrete beam
		_add_deco_box(Vector3(8.8, 0.55, 0.65), Vector3(0.0, 4.35, z), _mat_wall)

	# Fluorescent lights along corridor ceiling
	for z in [1.0, -6.0, -13.0, -20.0, -26.5]:
		_add_fluorescent_fixture(Vector3(0.0, 4.55, z), 2.5, 11.5)

	# Overhead blue/grey steel arch at corridor exit to arena
	_add_solid_box(Vector3(7.8, 5.4, 0.6), Vector3(-7.9, 2.7, -28.0), _mat_wall)
	_add_solid_box(Vector3(7.8, 5.4, 0.6), Vector3(7.9, 2.7, -28.0), _mat_wall)
	_add_deco_box(Vector3(8.4, 0.45, 0.8), Vector3(0.0, 4.42, -28.0), _mat_hazard)

func _build_arena() -> void:
	# Wide industrial test chamber at Z = -28 .. -52 (width 24m, height 7.5m)
	_add_solid_box(Vector3(24.0, 0.6, 25.0), Vector3(0.0, 7.6, -40.0), _mat_ceiling, Vector3.ZERO, Vector3(8.0, 8.0, 1.0))
	_add_solid_box(Vector3(24.0, 7.8, 0.7), Vector3(0.0, 3.9, -52.0), _mat_wall, Vector3.ZERO, Vector3(8.0, 3.0, 1.0))
	_add_solid_box(Vector3(0.7, 7.8, 25.0), Vector3(-11.8, 3.9, -40.0), _mat_wall, Vector3.ZERO, Vector3(8.0, 3.0, 1.0))
	_add_solid_box(Vector3(0.7, 7.8, 25.0), Vector3(11.8, 3.9, -40.0), _mat_wall, Vector3.ZERO, Vector3(8.0, 3.0, 1.0))

	# Overhead arena lights
	for lx in [-5.5, 5.5]:
		for lz in [-34.0, -45.0]:
			_add_fluorescent_fixture(Vector3(lx, 7.25, lz), 3.2, 16.0)
	_add_fluorescent_fixture(Vector3(0.0, 7.25, -39.5), 3.6, 18.0)

	# Climbable Gorilla-Tag test platforms, stepping crates & sloped ramp
	_add_solid_box(Vector3(5.0, 1.1, 4.2), Vector3(-5.8, 0.55, -37.0), _mat_crate)
	_add_solid_box(Vector3(4.0, 2.0, 4.0), Vector3(-6.2, 1.0, -43.5), _mat_crate)
	_add_solid_box(Vector3(5.2, 0.45, 5.6), Vector3(-5.8, 0.55, -32.6), _mat_wall, Vector3(-0.34, 0.0, 0.0))

	# Right-side raised metal deck & stepping stones
	_add_solid_box(Vector3(4.4, 0.75, 4.4), Vector3(6.2, 0.375, -35.0), _mat_metal_dark)
	_add_solid_box(Vector3(4.4, 1.55, 4.4), Vector3(6.2, 0.775, -40.5), _mat_metal_dark)
	_add_solid_box(Vector3(4.4, 2.35, 4.4), Vector3(6.2, 1.175, -46.0), _mat_door_blue)

	# Central raised industrial box with hazard trim (great for 3P watching!)
	_add_solid_box(Vector3(3.2, 0.9, 3.2), Vector3(0.0, 0.45, -40.0), _mat_metal_dark)
	_add_deco_box(Vector3(3.28, 0.22, 3.28), Vector3(0.0, 0.80, -40.0), _mat_hazard)

	# Big blue bulkhead door on far wall
	_add_deco_box(Vector3(4.2, 4.8, 0.25), Vector3(0.0, 2.4, -51.55), _mat_door_blue)
	_add_deco_box(Vector3(0.32, 4.9, 0.32), Vector3(-2.15, 2.45, -51.52), _mat_hazard)
	_add_deco_box(Vector3(0.32, 4.9, 0.32), Vector3(2.15, 2.45, -51.52), _mat_hazard)

func _build_corridor_props() -> void:
	# Blue industrial doors on right side & grey service doors on left (matches photo 2!)
	_add_deco_box(Vector3(0.18, 2.7, 1.45), Vector3(4.36, 1.35, -6.5), _mat_door_blue)
	_add_deco_box(Vector3(0.18, 2.7, 1.45), Vector3(4.36, 1.35, -19.5), _mat_door_blue)
	_add_deco_box(Vector3(0.18, 2.6, 1.35), Vector3(-4.36, 1.30, -13.2), _mat_metal_dark)
	_add_deco_box(Vector3(0.18, 2.6, 1.35), Vector3(-4.36, 1.30, -2.0), _mat_metal_dark)

	# Wall electrical breaker boxes with small green/amber LED indicators
	for bz in [-5.0, -14.8, -22.2]:
		_add_deco_box(Vector3(0.30, 0.85, 0.58), Vector3(-4.26, 1.72, bz), _mat_metal_dark)
		_add_deco_box(Vector3(0.05, 0.06, 0.06), Vector3(-4.10, 1.92, bz - 0.14), _mat_led_green)
		_add_deco_box(Vector3(0.05, 0.06, 0.06), Vector3(-4.10, 1.92, bz + 0.02), _mat_led_amber)

	# Metal utility cart along right wall (like photo 2!)
	var cart_pos := Vector3(3.15, 0.0, -12.8)
	_add_solid_box(Vector3(0.95, 0.08, 1.55), cart_pos + Vector3(0.0, 0.88, 0.0), _mat_metal_dark)
	_add_deco_box(Vector3(0.92, 0.07, 1.52), cart_pos + Vector3(0.0, 0.28, 0.0), _mat_metal_dark)
	for lx in [-0.42, 0.42]:
		for lz in [-0.70, 0.70]:
			_add_deco_box(Vector3(0.07, 0.88, 0.07), cart_pos + Vector3(lx, 0.44, lz), _mat_metal_dark)

	# Low industrial crates along left wall to crawl around
	_add_solid_box(Vector3(1.15, 0.82, 1.25), Vector3(-3.35, 0.41, -7.8), _mat_crate)
	_add_solid_box(Vector3(0.95, 0.65, 0.95), Vector3(-3.45, 0.325, -20.8), _mat_crate)

	# Overhead wall conduit pipes
	for side in [-1.0, 1.0]:
		var pipe := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08
		cm.bottom_radius = 0.08
		cm.height = 35.0
		pipe.mesh = cm
		pipe.material_override = _mat_metal_dark
		pipe.position = Vector3(side * 4.22, 3.65, -10.0)
		pipe.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		add_child(pipe)

	# Subtle warm wall sconce lights near doors
	for lz in [-6.5, -19.5]:
		var sl := OmniLight3D.new()
		sl.position = Vector3(3.65, 2.35, lz)
		sl.light_color = Color(1.0, 0.78, 0.45)
		sl.light_energy = 1.2
		sl.omni_range = 6.5
		add_child(sl)

func _add_sagging_cable(a: Vector3, b: Vector3, sag: float, mat: Material, radius: float = 0.025) -> void:
	var segs: int = 8
	var prev: Vector3 = a
	for i in range(1, segs + 1):
		var t: float = float(i) / float(segs)
		var p: Vector3 = a.lerp(b, t)
		p.y -= sin(t * PI) * sag
		var diff: Vector3 = p - prev
		var dist: float = diff.length()
		if dist > 0.01:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = radius
			cm.bottom_radius = radius
			cm.height = dist
			cm.radial_segments = 6
			mi.mesh = cm
			mi.material_override = mat
			var y_ax: Vector3 = diff / dist
			var ref := Vector3.UP if absf(y_ax.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
			var x_ax: Vector3 = ref.cross(y_ax).normalized()
			var z_ax: Vector3 = x_ax.cross(y_ax).normalized()
			mi.transform = Transform3D(Basis(x_ax, y_ax, z_ax), (prev + p) * 0.5)
			add_child(mi)
		prev = p

func _build_hanging_cables() -> void:
	for z in [-1.5, -8.5, -15.5, -23.0]:
		_add_sagging_cable(Vector3(-4.1, 4.05, z), Vector3(4.1, 4.05, z - 0.8), 0.75, _mat_cable_black, 0.028)
		_add_sagging_cable(Vector3(-4.1, 3.85, z + 0.4), Vector3(4.1, 3.90, z - 0.2), 0.55, _mat_cable_red, 0.018)
