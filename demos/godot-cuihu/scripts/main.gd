extends Node3D

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var camera: Camera3D = $Camera3D
@onready var player: PlayerController = $Player
@onready var hud: CuihuHUD = $HUD

var boat_node: Node3D
var lantern_lights: Array[OmniLight3D] = []
var interior_light: OmniLight3D
var lattice_mats: Array[StandardMaterial3D] = []
var lantern_mats: Array[StandardMaterial3D] = []
var plaque_mats: Array[StandardMaterial3D] = []
var god_rays_node: Node3D
var water_mat: ShaderMaterial

var elapsed: float = 0.0
var is_dusk: bool = false
var dof_enabled: bool = true
var active_preset: int = 0

# Camera presets: [position, target, fov, dof_far_dist, dof_near_dist]
var presets := [
	# 0: Main Panorama (matches reference 《翠湖小筑》 composition)
	{"pos": Vector3(-1.85, 8.35, 22.80), "target": Vector3(0.45, 2.55, -0.35), "fov": 26.8, "far_d": 26.5, "near_d": 15.0},
	# 1: Swordsman Walk / Teahouse Close-up
	{"pos": Vector3(-1.45, 4.45, 11.40), "target": Vector3(-0.35, 1.65, 0.70), "fov": 28.5, "far_d": 14.5, "near_d": 7.2},
	# 2: Stone Arch Bridge & Waterfall
	{"pos": Vector3(-4.20, 4.85, 11.60), "target": Vector3(-3.30, 1.75, -0.60), "fov": 27.5, "far_d": 15.0, "near_d": 7.8},
	# 3: Wooden Pier & Moored Boat
	{"pos": Vector3(6.20, 4.55, 12.60), "target": Vector3(4.35, 1.25, 2.30), "fov": 27.5, "far_d": 14.5, "near_d": 7.5},
]

var cam_cur_pos: Vector3
var cam_cur_target: Vector3
var cam_cur_fov: float = 26.8
var cam_orbit_offset: Vector2 = Vector2.ZERO
var is_dragging_cam: bool = false

# Automated CLI capture state
var capture_mode: String = "" # "main" | "walk" | "dusk" | "lantern"
var capture_out_path: String = ""
var capture_frames_waited: int = 0


func _ready() -> void:
	# Build modular 3D architecture & environment from Blender GLBs
	var arch_info := ArchitectureBuilder.build(self)
	boat_node = arch_info["boat"]
	lantern_lights = arch_info["lantern_lights"]
	interior_light = arch_info["interior_light"]
	lattice_mats = arch_info["lattice_mats"]
	lantern_mats = arch_info["lantern_mats"]
	plaque_mats = arch_info["plaque_mats"]

	var env_info := EnvironmentBuilder.build(self)
	god_rays_node = env_info["god_rays"]
	water_mat = env_info["water_mat"]

	# Spawn white-robed swordsman on island cobble plaza left of teahouse
	player.set_pose(Vector3(1.05, 0.72, 1.48), 0, 0)

	# Initialize camera
	cam_cur_pos = presets[0]["pos"]
	cam_cur_target = presets[0]["target"]
	cam_cur_fov = presets[0]["fov"]
	_apply_camera_immediate()
	_apply_lighting_preset(false)
	_apply_dof(true)

	# Wire HUD signals
	hud.preset_selected.connect(_on_preset_selected)
	hud.lighting_toggled.connect(_on_lighting_toggled)
	hud.dof_toggled.connect(_on_dof_toggled)

	# Parse CLI capture arguments (-- --capture=<path>, --capture-walk=<path>, --capture-dusk=<path>, --capture-lantern=<path>)
	_parse_cli_capture()


func _parse_cli_capture() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--capture-walk="):
			capture_mode = "walk"
			capture_out_path = a.substr("--capture-walk=".length())
		elif a.begins_with("--capture-dusk="):
			capture_mode = "dusk"
			capture_out_path = a.substr("--capture-dusk=".length())
		elif a.begins_with("--capture-lantern="):
			capture_mode = "lantern"
			capture_out_path = a.substr("--capture-lantern=".length())
		elif a.begins_with("--capture="):
			capture_mode = "main"
			capture_out_path = a.substr("--capture=".length())

	if capture_mode == "walk":
		# Place swordsman walking right across the curved stone arch bridge for interactive close-up
		player.set_pose(Vector3(-2.65, 1.55, 1.55), 2, 1)
		_on_preset_selected(1)
		cam_cur_pos = Vector3(-1.45, 4.95, 13.00)
		cam_cur_target = Vector3(0.35, 1.95, 0.45)
		cam_cur_fov = 29.0
		_apply_camera_immediate()
	elif capture_mode == "dusk":
		_on_preset_selected(0)
		_apply_lighting_preset(true)
		_apply_camera_immediate()
	elif capture_mode == "lantern":
		# Place swordsman on wooden pier right beside PierLantern & teahouse warm glow in dusk mode
		_on_preset_selected(3)
		_apply_lighting_preset(true)
		player.set_pose(Vector3(5.28, 0.72, 4.15), 0, 0)
		cam_cur_pos = Vector3(4.10, 2.32, 8.75)
		cam_cur_target = Vector3(5.46, 1.38, 3.80)
		cam_cur_fov = 25.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 2.0
			attrs.dof_blur_far_distance = 10.0
	elif capture_mode == "main":
		_on_preset_selected(0)
		_apply_camera_immediate()


func _process(delta: float) -> void:
	elapsed += delta

	# Gentle rocking of moored wooden boat
	if boat_node != null:
		boat_node.position.y = 0.05 + sin(elapsed * 1.45) * 0.018
		boat_node.rotation_degrees.z = sin(elapsed * 1.2) * 1.6
		boat_node.rotation_degrees.x = cos(elapsed * 0.95) * 1.1

	# Warm subtle breathing flicker on lanterns
	var base_e := 4.4 if is_dusk else 2.4
	for i in range(lantern_lights.size()):
		var l := lantern_lights[i]
		l.light_energy = base_e + sin(elapsed * 3.8 + float(i) * 1.9) * 0.14

	# Smooth camera transition
	var p: Dictionary = presets[active_preset]
	if capture_mode == "":
		var target_pos: Vector3 = p["pos"] + Vector3(cam_orbit_offset.x, cam_orbit_offset.y, 0.0)
		var target_look: Vector3 = p["target"]
		cam_cur_pos = cam_cur_pos.lerp(target_pos, clampf(delta * 5.0, 0.0, 1.0))
		cam_cur_target = cam_cur_target.lerp(target_look, clampf(delta * 5.0, 0.0, 1.0))
		cam_cur_fov = lerpf(cam_cur_fov, p["fov"], clampf(delta * 5.0, 0.0, 1.0))
		_apply_camera_immediate()

	# Handle automated CLI screenshot capture after rendering settles
	if capture_mode != "":
		capture_frames_waited += 1
		if capture_frames_waited == 12:
			_save_screenshot(capture_out_path)
			get_tree().quit(0)


func _save_screenshot(out_path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(out_path)
		if err == OK:
			print("[CAPTURE_OK] " + out_path)
		else:
			push_error("Failed to save screenshot: " + str(err))
	else:
		push_error("Viewport image is null")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				_on_preset_selected(0)
			KEY_2:
				_on_preset_selected(1)
			KEY_3:
				_on_preset_selected(2)
			KEY_4:
				_on_preset_selected(3)
			KEY_L:
				_on_lighting_toggled()
			KEY_F:
				_on_dof_toggled()
			KEY_H:
				hud.set_hud_visible(hud.is_hud_hidden)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		is_dragging_cam = event.pressed
	elif event is InputEventMouseMotion and is_dragging_cam:
		cam_orbit_offset.x = clampf(cam_orbit_offset.x - event.relative.x * 0.015, -3.5, 3.5)
		cam_orbit_offset.y = clampf(cam_orbit_offset.y + event.relative.y * 0.012, -1.8, 2.5)


func _on_preset_selected(idx: int) -> void:
	active_preset = clampi(idx, 0, presets.size() - 1)
	cam_orbit_offset = Vector2.ZERO
	hud.set_active_preset(active_preset)
	_apply_dof(dof_enabled)


func _on_lighting_toggled() -> void:
	_apply_lighting_preset(not is_dusk)


func _on_dof_toggled() -> void:
	_apply_dof(not dof_enabled)


func _apply_camera_immediate() -> void:
	camera.position = cam_cur_pos
	camera.fov = cam_cur_fov
	camera.look_at(cam_cur_target, Vector3.UP)


func _apply_dof(enabled: bool) -> void:
	dof_enabled = enabled
	hud.update_dof_label(enabled)
	var attrs := camera.attributes as CameraAttributesPractical
	if attrs == null:
		attrs = CameraAttributesPractical.new()
		camera.attributes = attrs
	var p: Dictionary = presets[active_preset]
	attrs.dof_blur_far_enabled = enabled
	attrs.dof_blur_far_distance = p["far_d"]
	attrs.dof_blur_far_transition = 8.5
	attrs.dof_blur_near_enabled = enabled
	attrs.dof_blur_near_distance = p["near_d"]
	attrs.dof_blur_near_transition = 4.0
	attrs.dof_blur_amount = 0.14


func _apply_lighting_preset(dusk: bool) -> void:
	is_dusk = dusk
	hud.update_lighting_label(dusk)
	var env := world_env.environment
	var sky_mat: ProceduralSkyMaterial = null
	if env != null and env.sky != null:
		sky_mat = env.sky.sky_material as ProceduralSkyMaterial

	if dusk:
		sun_light.light_color = Color(0.56, 0.62, 0.88)
		sun_light.light_energy = 0.38
		if sky_mat != null:
			sky_mat.sky_top_color = Color(0.08, 0.12, 0.22)
			sky_mat.sky_horizon_color = Color(0.24, 0.26, 0.36)
			sky_mat.ground_horizon_color = Color(0.12, 0.15, 0.22)
		if env != null:
			env.ambient_light_color = Color(0.16, 0.22, 0.36)
			env.ambient_light_energy = 0.28
			env.fog_light_color = Color(0.18, 0.22, 0.32)
			env.fog_density = 0.014
			env.glow_intensity = 0.92
		if god_rays_node != null:
			god_rays_node.visible = false
		if water_mat != null:
			water_mat.set_shader_parameter("lantern_reflection_boost", 2.15)
		if interior_light != null:
			interior_light.light_energy = 5.2
		for m in lattice_mats:
			m.emission_energy_multiplier = 3.4
		for m in lantern_mats:
			m.emission_energy_multiplier = 4.6
		for m in plaque_mats:
			m.emission_energy_multiplier = 1.05
	else:
		sun_light.light_color = Color(1.0, 0.90, 0.72)
		sun_light.light_energy = 1.65
		if sky_mat != null:
			sky_mat.sky_top_color = Color(0.42, 0.54, 0.53)
			sky_mat.sky_horizon_color = Color(0.72, 0.80, 0.76)
			sky_mat.ground_horizon_color = Color(0.58, 0.68, 0.64)
		if env != null:
			env.ambient_light_color = Color(0.42, 0.54, 0.50)
			env.ambient_light_energy = 0.45
			env.fog_light_color = Color(0.60, 0.70, 0.66)
			env.fog_density = 0.010
			env.glow_intensity = 0.52
		if god_rays_node != null:
			god_rays_node.visible = true
		if water_mat != null:
			water_mat.set_shader_parameter("lantern_reflection_boost", 1.45)
		if interior_light != null:
			interior_light.light_energy = 2.2
		for m in lattice_mats:
			m.emission_energy_multiplier = 1.45
		for m in lantern_mats:
			m.emission_energy_multiplier = 2.2
		for m in plaque_mats:
			m.emission_energy_multiplier = 0.50
