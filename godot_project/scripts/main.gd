extends Node3D
## Root scene assembling the bunker environment, lighting, Gorilla-Tag robot player, and HUD.

func _ready() -> void:
	_setup_environment()

	var bunker := BunkerBuilder.new()
	bunker.name = "Bunker"
	add_child(bunker)

	var player := PlayerController.new()
	player.name = "Player"
	add_child(player)

	var hud := HudController.new()
	hud.name = "HUD"
	add_child(hud)
	hud.bind_player(player)

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.06, 0.068)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.34, 0.36)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08

	# Gritty underground volumetric-like depth fog
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.12, 0.13)
	env.fog_density = 0.022
	env.fog_sky_affect = 0.0

	we.environment = env
	add_child(we)

	# Soft overhead directional fill so shadows read cleanly on both robot & floor
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-65.0), deg_to_rad(25.0), 0.0)
	sun.light_color = Color(0.95, 0.90, 0.80)
	sun.light_energy = 0.42
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.55
	add_child(sun)
