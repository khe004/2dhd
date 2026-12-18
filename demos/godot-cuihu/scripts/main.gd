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
var water_mist_mats: Array[ShaderMaterial] = []
var water_system: WaterSystem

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

# Automated CLI capture & verification state
var capture_mode: String = "" # "main" | "walk" | "dusk" | "lantern" | "water_close" | "nav_main" | "nav_entry" | "nav_collision"
var capture_out_path: String = ""
var capture_frames_waited: int = 0
var verify_collision_mode: bool = false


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
	water_mist_mats = env_info["mist_mats"]

	# Initialize real-time planar reflection & HD-2D water controller
	water_system = WaterSystem.new()
	water_system.name = "WaterSystem"
	add_child(water_system)
	water_system.setup(water_mat, water_mist_mats, camera, sun_light)
	water_system.update_boat_pose(boat_node)

	# Build layered 3D StaticBody3D scene collisions (Layer 1 lower, Layer 2 teahouse, Shared steps)
	CollisionBuilder.build(self)

	# Spawn white-robed swordsman on island cobble plaza facing west dock entry
	player.set_pose(Vector3(0.95, 0.72, 1.25), 2, 0)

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

	# Parse CLI arguments (--verify-collision, --capture=..., --capture-nav-main=..., etc.)
	_parse_cli_capture()
	if verify_collision_mode:
		call_deferred("_run_verify_collision")


func _parse_cli_capture() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--verify-collision":
			verify_collision_mode = true
		elif a.begins_with("--capture-nav-main="):
			capture_mode = "nav_main"
			capture_out_path = a.substr("--capture-nav-main=".length())
		elif a.begins_with("--capture-nav-entry="):
			capture_mode = "nav_entry"
			capture_out_path = a.substr("--capture-nav-entry=".length())
		elif a.begins_with("--capture-nav-collision="):
			capture_mode = "nav_collision"
			capture_out_path = a.substr("--capture-nav-collision=".length())
		elif a.begins_with("--capture-walk="):
			capture_mode = "walk"
			capture_out_path = a.substr("--capture-walk=".length())
		elif a.begins_with("--capture-dusk="):
			capture_mode = "dusk"
			capture_out_path = a.substr("--capture-dusk=".length())
		elif a.begins_with("--capture-lantern="):
			capture_mode = "lantern"
			capture_out_path = a.substr("--capture-lantern=".length())
		elif a.begins_with("--capture-water-close="):
			capture_mode = "water_close"
			capture_out_path = a.substr("--capture-water-close=".length())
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
	elif capture_mode == "water_close":
		# Close-up framing moored boat, wooden pier + lantern, stone bridge arch, shoreline rocks & pond water
		_on_preset_selected(3)
		_apply_lighting_preset(false)
		player.set_pose(Vector3(1.05, 0.72, 1.38), 0, 0)
		cam_cur_pos = Vector3(1.95, 2.95, 13.15)
		cam_cur_target = Vector3(2.05, 0.58, 2.75)
		cam_cur_fov = 31.8
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 3.2
			attrs.dof_blur_far_distance = 22.0
			attrs.dof_blur_amount = 0.08
	elif capture_mode == "main" or capture_mode == "nav_main":
		_on_preset_selected(0)
		if capture_mode == "nav_main":
			player.set_pose(Vector3(1.18, 0.73, 1.24), 2, 1)
		_apply_camera_immediate()
	elif capture_mode == "nav_entry":
		_on_preset_selected(1)
		player.set_pose(Vector3(1.24, 0.74, 1.42), 2, 1)
		cam_cur_pos = Vector3(-1.25, 3.55, 5.50)
		cam_cur_target = Vector3(1.75, 1.05, 1.25)
		cam_cur_fov = 28.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.5
			attrs.dof_blur_far_distance = 14.0
	elif capture_mode == "nav_collision":
		_on_preset_selected(1)
		player.set_pose(Vector3(5.88, 0.75, 0.93), 3, 0)
		cam_cur_pos = Vector3(4.25, 3.85, 7.35)
		cam_cur_target = Vector3(5.45, 1.15, 0.65)
		cam_cur_fov = 29.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.5
			attrs.dof_blur_far_distance = 14.0


func _process(delta: float) -> void:
	elapsed += delta

	# Gentle rocking of moored wooden boat
	if boat_node != null:
		boat_node.position.y = 0.05 + sin(elapsed * 1.45) * 0.018
		boat_node.rotation_degrees.z = sin(elapsed * 1.2) * 1.6
		boat_node.rotation_degrees.x = cos(elapsed * 0.95) * 1.1
		if water_system != null:
			water_system.update_boat_pose(boat_node)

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
	elif water_system != null:
		water_system.sync_camera(camera)

	# Handle automated CLI screenshot capture after rendering settles
	if capture_mode != "":
		capture_frames_waited += 1
		if capture_frames_waited == 16:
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
	if water_system != null:
		water_system.sync_camera(camera)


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
		if water_system != null:
			water_system.set_dusk_mode(true, sun_light)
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
		if water_system != null:
			water_system.set_dusk_mode(false, sun_light)
		if interior_light != null:
			interior_light.light_energy = 2.2
		for m in lattice_mats:
			m.emission_energy_multiplier = 1.45
		for m in lantern_mats:
			m.emission_energy_multiplier = 2.2
		for m in plaque_mats:
			m.emission_energy_multiplier = 0.50


func _walk_to_target(target_xz: Vector2, max_frames: int = 240, tol: float = 0.14) -> bool:
	player.use_forced_input = true
	for _i in range(max_frames):
		var cur := Vector2(player.position.x, player.position.z)
		var diff := target_xz - cur
		if diff.length() <= tol:
			player.forced_input = Vector2.ZERO
			player.use_forced_input = false
			return true
		player.forced_input = diff.normalized()
		await get_tree().physics_frame
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	return false


func _push_direction(start_pos: Vector3, dir_xz: Vector2, frames: int = 32) -> Vector3:
	player.use_forced_input = false
	player.set_pose(start_pos, 0, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.use_forced_input = true
	player.forced_input = dir_xz.normalized()
	for _i in range(frames):
		await get_tree().physics_frame
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	return player.position


func _push_verify_obb(start_pos: Vector3, dir_xz: Vector2, box_center_xz: Vector2, half_xz: Vector2, rot_deg_y: float, frames: int = 32) -> Dictionary:
	player.use_forced_input = false
	player.set_pose(start_pos, 0, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.use_forced_input = true
	player.forced_input = dir_xz.normalized()
	var min_clearance := 999.0
	var rad := deg_to_rad(rot_deg_y)
	var ca := cos(rad)
	var sa := sin(rad)
	for _i in range(frames):
		await get_tree().physics_frame
		var d := Vector2(player.position.x, player.position.z) - box_center_xz
		# Transform world offset into box local XZ (Godot rot_y: local X=(ca, -sa), local Z=(sa, ca))
		var lx := d.x * ca - d.y * sa
		var lz := d.x * sa + d.y * ca
		var qx := maxf(absf(lx) - half_xz.x, 0.0)
		var qz := maxf(absf(lz) - half_xz.y, 0.0)
		var sd := sqrt(qx * qx + qz * qz)
		if sd < min_clearance:
			min_clearance = sd
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	return {"min_clearance": min_clearance, "end_pos": player.position}


func _run_verify_collision() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame

	var failures: Array[String] = []
	var checks_passed := 0

	# 1. Full connectivity traversal via real _physics_process + move_and_slide()
	player.set_pose(Vector3(-9.2, 0.67, 3.2), 2, 0)
	await get_tree().physics_frame

	var route := [
		{"name": "bank_approach", "xz": Vector2(-6.20, 1.65), "y_min": 0.64, "y_max": 0.70, "mask": 1},
		{"name": "bridge_crest", "xz": Vector2(-3.20, 1.60), "y_min": 1.56, "y_max": 1.65, "mask": 1},
		{"name": "island_plaza", "xz": Vector2(0.45, 1.45), "y_min": 0.69, "y_max": 0.75, "mask": 1},
		{"name": "west_entry_threshold", "xz": Vector2(1.23, 1.24), "y_min": 0.71, "y_max": 0.76, "mask": 1},
		{"name": "left_wing_deck", "xz": Vector2(2.00, 1.25), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "left_wing_apron_turn", "xz": Vector2(2.70, 1.88), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "center_apron_steps_foot", "xz": Vector2(4.20, 1.88), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "steps_midpoint", "xz": Vector2(4.20, 0.90), "y_min": 1.08, "y_max": 1.26, "mask": 2},
		{"name": "teahouse_porch", "xz": Vector2(4.20, 0.35), "y_min": 1.35, "y_max": 1.42, "mask": 2},
		{"name": "teahouse_interior_front", "xz": Vector2(4.20, -0.72), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_interior_left", "xz": Vector2(3.05, -0.75), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_interior_back_left", "xz": Vector2(3.05, -2.15), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_interior_back_right", "xz": Vector2(5.35, -2.15), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_interior_front_right", "xz": Vector2(5.35, -0.75), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_doorway_exit", "xz": Vector2(4.20, -0.72), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_porch_exit", "xz": Vector2(4.20, 0.35), "y_min": 1.35, "y_max": 1.42, "mask": 2},
		{"name": "down_steps_to_apron", "xz": Vector2(4.20, 1.80), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "pier_entry", "xz": Vector2(5.45, 1.85), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "pier_mid", "xz": Vector2(5.45, 3.80), "y_min": 0.70, "y_max": 0.74, "mask": 1},
		{"name": "pier_end", "xz": Vector2(5.25, 4.95), "y_min": 0.70, "y_max": 0.74, "mask": 1},
	]

	for wp: Dictionary in route:
		var wp_name: String = wp["name"]
		var wp_xz: Vector2 = wp["xz"]
		var wp_ymin: float = wp["y_min"]
		var wp_ymax: float = wp["y_max"]
		var wp_mask: int = wp["mask"]
		var ok := await _walk_to_target(wp_xz, 260, 0.14)
		var pos := player.position
		if not ok:
			var msg := "Connectivity failed to reach %s %s (stopped at %s)" % [wp_name, str(wp_xz), str(pos)]
			print("[STEP_FAIL] " + msg)
			failures.append(msg)
		elif pos.y < wp_ymin or pos.y > wp_ymax:
			var msg := "Height mismatch at %s: y=%.3f not in [%.3f, %.3f] pos=%s" % [wp_name, pos.y, wp_ymin, wp_ymax, str(pos)]
			print("[STEP_FAIL] " + msg)
			failures.append(msg)
		elif player.collision_mask != wp_mask:
			var msg := "Layer mask mismatch at %s: mask=%d expected %d" % [wp_name, player.collision_mask, wp_mask]
			print("[STEP_FAIL] " + msg)
			failures.append(msg)
		else:
			checks_passed += 1
			print("[ROUTE_OK] %s -> pos=(%.2f, %.2f, %.2f) mask=%d" % [wp_name, pos.x, pos.y, pos.z, player.collision_mask])

	# 2. Zero-clipping collision push assertions
	var crate_cases := [
		{"name": "CrateDeckR_1", "start": Vector3(5.75, 0.75, 1.68), "dir": Vector2(1, 0), "c": Vector2(6.36, 1.68), "h": Vector2(0.21, 0.21), "rot": -14.0},
		{"name": "CrateDeckR_0", "start": Vector3(6.88, 0.75, 0.94), "dir": Vector2(0, 1), "c": Vector2(6.88, 1.48), "h": Vector2(0.26, 0.26), "rot": 8.0},
		{"name": "CrateIsland_0", "start": Vector3(0.58, 0.72, 1.15), "dir": Vector2(0, -1), "c": Vector2(0.58, 0.42), "h": Vector2(0.24, 0.24), "rot": 14.0},
	]
	for cc: Dictionary in crate_cases:
		var cname: String = cc["name"]
		var res := await _push_verify_obb(cc["start"], cc["dir"], cc["c"], cc["h"], cc["rot"])
		var clr: float = res["min_clearance"]
		if clr >= 0.21:
			checks_passed += 1
			print("[COL_OK] %s min_surface_clearance=%.3f (>= 0.21) end=%s" % [cname, clr, str(res["end_pos"])])
		else:
			var msg := "%s clipped: min_surface_clearance=%.3f < 0.21 end=%s" % [cname, clr, str(res["end_pos"])]
			print("[COL_FAIL] " + msg)
			failures.append(msg)

	var push_cases := [
		{"name": "right_plinth", "start": Vector3(6.00, 0.75, 1.15), "dir": Vector2(0, -1), "axis": "z", "op": ">=", "lim": 0.88},
		{"name": "right_dead_end", "start": Vector3(7.25, 0.75, 1.15), "dir": Vector2(0, -1), "axis": "z", "op": ">=", "lim": 0.88},
		{"name": "BarrelDeckL", "start": Vector3(2.25, 0.75, 1.45), "dir": Vector2(0, 1), "axis": "z", "op": "<=", "lim": 1.65},
		{"name": "BarrelDeckR", "start": Vector3(6.55, 0.75, 2.02), "dir": Vector2(1, 0), "axis": "x", "op": "<=", "lim": 6.78},
		{"name": "PierLantern", "start": Vector3(5.25, 0.72, 5.02), "dir": Vector2(1, 0), "axis": "x", "op": "<=", "lim": 5.58},
		{"name": "DeckRailFront", "start": Vector3(3.00, 0.75, 1.85), "dir": Vector2(0, 1), "axis": "z", "op": "<=", "lim": 2.15},
		{"name": "DeckRailWestShort", "start": Vector3(1.75, 0.75, 2.10), "dir": Vector2(-1, 0), "axis": "x", "op": ">=", "lim": 1.56},
		{"name": "BridgeParapetN", "start": Vector3(-3.20, 1.61, 1.50), "dir": Vector2(0, -1), "axis": "z", "op": ">=", "lim": 1.10},
		{"name": "TeaTable", "start": Vector3(4.20, 1.40, -0.65), "dir": Vector2(0, -1), "axis": "z", "op": ">=", "lim": -0.83},
		{"name": "TeahouseWallRight", "start": Vector3(5.60, 1.40, -1.50), "dir": Vector2(1, 0), "axis": "x", "op": "<=", "lim": 6.02},
		{"name": "VerandaRailFrontL", "start": Vector3(2.60, 1.38, 0.07), "dir": Vector2(0, 1), "axis": "z", "op": "<=", "lim": 0.12},
	]

	for pc: Dictionary in push_cases:
		var cname: String = pc["name"]
		var cstart: Vector3 = pc["start"]
		var cdir: Vector2 = pc["dir"]
		var caxis: String = pc["axis"]
		var cop: String = pc["op"]
		var clim: float = pc["lim"]
		var res := await _push_direction(cstart, cdir)
		var val: float = res.x if caxis == "x" else res.z
		var ok := (val >= clim) if cop == ">=" else (val <= clim)
		if ok:
			checks_passed += 1
			print("[COL_OK] %s stopped at %s=%.3f (%s %.2f) pos=%s" % [cname, caxis, val, cop, clim, str(res)])
		else:
			var msg := "%s failed: %s=%.3f expected %s %.2f pos=%s" % [cname, caxis, val, cop, clim, str(res)]
			print("[COL_FAIL] " + msg)
			failures.append(msg)

	if failures.is_empty():
		print("[VERIFY_PASS] All %d route & collision checks passed with zero clipping!" % checks_passed)
		await get_tree().process_frame
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("[VERIFY_FAIL] " + f)
		print("[VERIFY_FAIL] %d failures, %d passed" % [failures.size(), checks_passed])
		await get_tree().process_frame
		get_tree().quit(1)
