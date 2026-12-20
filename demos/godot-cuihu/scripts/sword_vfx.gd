class_name SwordVFX
extends Node3D

# Renders "翠湖一剑" 3D crescent cyan-white pixel slash arcs, sparks, and dynamic OmniLight3D.
# Strictly assigned to Visual Layer 1 so the planar water reflection mirrors every slash!

const SLASH_DURATION := 0.36
const SLASH_SHADER_PATH := "res://shaders/sword_slash_vfx.gdshader"

var _shader: Shader
var _active_slashes: Array[Dictionary] = []
var _is_dusk: bool = false
var _last_primary_arc_layers: int = 0
var _total_triggered: int = 0
var _last_slash_palette: Dictionary = {}
var _last_slash_intensity_mult: float = 1.0
var is_paused: bool = false


func _ready() -> void:
	_shader = load(SLASH_SHADER_PATH) as Shader


func set_dusk_mode(dusk: bool) -> void:
	_is_dusk = dusk


func get_active_count() -> int:
	return _active_slashes.size()


func get_total_triggered() -> int:
	return _total_triggered


func get_primary_arc_layers() -> int:
	return _last_primary_arc_layers


func get_last_slash_palette() -> Dictionary:
	return _last_slash_palette


func get_last_slash_intensity_mult() -> float:
	return _last_slash_intensity_mult


func clear_all() -> void:
	for s: Dictionary in _active_slashes:
		var root := s["root"] as Node3D
		if is_instance_valid(root):
			root.queue_free()
	_active_slashes.clear()


func trigger_slash(origin_world: Vector3, facing_row: int, combo_idx: int = 0, qi_override: Dictionary = {}) -> void:
	_spawn_slash(origin_world, facing_row, combo_idx, false, 0.0, qi_override)


func freeze_at_peak(origin_world: Vector3, facing_row: int, progress_val: float = 0.30, combo_idx: int = 0, qi_override: Dictionary = {}) -> void:
	clear_all()
	_spawn_slash(origin_world, facing_row, combo_idx, true, progress_val, qi_override)


func _spawn_slash(
	origin_world: Vector3,
	facing_row: int,
	combo_idx: int,
	frozen: bool,
	frozen_progress: float,
	qi_override: Dictionary = {}
) -> void:
	if _shader == null:
		_shader = load(SLASH_SHADER_PATH) as Shader
	if _shader == null:
		push_error("SwordVFX: missing shader " + SLASH_SHADER_PATH)
		return

	_total_triggered += 1

	var root := Node3D.new()
	root.name = "SwordSlashFX_%d" % _total_triggered
	add_child(root)

	# Compute facing direction vector & yaw (local +Z points toward slash apex)
	var fwd := Vector3(0.0, 0.0, 1.0)
	var yaw_deg := 0.0
	var pitch_deg := -6.0
	match facing_row:
		0: # front (+Z)
			fwd = Vector3(0.0, 0.0, 1.0)
			yaw_deg = 0.0
			pitch_deg = -6.0
		1: # left (-X)
			fwd = Vector3(-1.0, 0.0, 0.0)
			yaw_deg = -90.0
			pitch_deg = -3.0
		2: # right (+X)
			fwd = Vector3(1.0, 0.0, 0.0)
			yaw_deg = 90.0
			pitch_deg = -3.0
		3: # back (-Z)
			fwd = Vector3(0.0, 0.0, -1.0)
			yaw_deg = 180.0
			pitch_deg = -4.0

	var is_backhand := (combo_idx % 2) == 1
	var roll_deg := -8.0 if is_backhand else 8.0
	var sweep_dir := -1.0 if is_backhand else 1.0

	# Anchor slash tightly at sword hilt/waist height so the 3D crescent connects seamlessly to the sprite blade!
	root.global_position = origin_world + Vector3(0.0, 0.58, 0.0) + fwd * 0.08
	root.rotation_degrees = Vector3(pitch_deg, yaw_deg, roll_deg)

	# Resolve palette & Qi-boost multiplier (inherits active Qi Aura style + 1.18x radiance boost!)
	var has_qi := not qi_override.is_empty()
	var boost_mult := float(qi_override.get("intensity_mult", 1.18)) if has_qi else 1.0
	var core_c: Color = qi_override.get("core_color", Color(0.95, 1.0, 1.0)) if has_qi else Color(0.95, 1.0, 1.0)
	var mid_c: Color = qi_override.get("mid_color", Color(0.14, 0.88, 0.78)) if has_qi else Color(0.14, 0.88, 0.78)
	var edge_c: Color = qi_override.get("edge_color", Color(0.06, 0.42, 0.96)) if has_qi else Color(0.06, 0.42, 0.96)
	var light_c: Color = qi_override.get("light_color", Color(0.26, 0.94, 0.98)) if has_qi else Color(0.26, 0.94, 0.98)
	var spark_c: Color = qi_override.get("spark_color", Color(0.18, 0.90, 0.92)) if has_qi else Color(0.18, 0.90, 0.92)
	_last_slash_intensity_mult = boost_mult
	_last_slash_palette = {
		"qi_enhanced": has_qi,
		"style_id": str(qi_override.get("style_id", "default")) if has_qi else "default",
		"core_color": core_c,
		"mid_color": mid_c,
		"edge_color": edge_c,
		"light_color": light_c,
	}

	# 1. Primary wide crescent wave (Layer 1 for real-time lake planar reflection)
	var mat_main := _make_arc_material(sweep_dir, (1.85 if _is_dusk else 1.40) * boost_mult, core_c, mid_c, edge_c)
	var arc_main := MeshInstance3D.new()
	arc_main.name = "CrescentMain"
	arc_main.mesh = _build_crescent_mesh(0.58, 1.96, 158.0, 0.12, 32)
	arc_main.material_override = mat_main
	arc_main.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc_main.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(arc_main)
	_last_primary_arc_layers = arc_main.layers

	# 2. Secondary gently offset inner razor echo (stays nearly co-planar, never edge-on across face!)
	var mat_inner := _make_arc_material(sweep_dir, (2.05 if _is_dusk else 1.55) * boost_mult, core_c, mid_c, edge_c)
	mat_inner.set_shader_parameter("pixel_steps_u", 52.0)
	mat_inner.set_shader_parameter("pixel_steps_v", 14.0)
	var arc_inner := MeshInstance3D.new()
	arc_inner.name = "CrescentInner"
	arc_inner.mesh = _build_crescent_mesh(0.84, 1.72, 140.0, 0.06, 28)
	arc_inner.material_override = mat_inner
	arc_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc_inner.rotation_degrees = Vector3(3.0, 0.0, -4.0 if not is_backhand else 4.0)
	arc_inner.position = Vector3(0.0, 0.06, 0.04)
	arc_inner.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(arc_inner)

	# 3. Flying pixel spark particles along the slash arc (Layer 1)
	var sparks := _build_spark_particles(fwd, is_backhand, core_c, spark_c, edge_c, boost_mult)
	sparks.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(sparks)
	sparks.emitting = true

	# 4. Dynamic OmniLight3D placed out along the blade arc to cast crisp rim-light
	# onto the swordsman's normal map and deck planks WITHOUT blowing out his robe/face
	var light := OmniLight3D.new()
	light.name = "SlashFlashLight"
	light.light_color = light_c
	light.omni_range = 5.8 * (1.08 if has_qi else 1.0)
	light.omni_attenuation = 1.35
	light.shadow_enabled = false
	light.position = Vector3(0.0, 0.16, 1.82)
	var peak_energy := (2.95 if _is_dusk else 1.85) * boost_mult
	light.light_energy = peak_energy
	root.add_child(light)

	var entry := {
		"root": root,
		"arc_main": arc_main,
		"arc_inner": arc_inner,
		"mat_main": mat_main,
		"mat_inner": mat_inner,
		"light": light,
		"peak_energy": peak_energy,
		"elapsed": frozen_progress * SLASH_DURATION,
		"frozen": frozen,
	}
	_apply_slash_state(entry, frozen_progress)
	_active_slashes.append(entry)


func _make_arc_material(
	sweep_dir: float,
	intensity_val: float,
	core_c: Color = Color(0.95, 1.0, 1.0),
	mid_c: Color = Color(0.14, 0.88, 0.78),
	edge_c: Color = Color(0.06, 0.42, 0.96)
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("intensity", intensity_val)
	mat.set_shader_parameter("sweep_dir", sweep_dir)
	mat.set_shader_parameter("core_color", core_c)
	mat.set_shader_parameter("mid_color", mid_c)
	mat.set_shader_parameter("edge_color", edge_c)
	return mat


# Generates a curved, gently cupped 3D crescent ribbon centered around +Z apex
func _build_crescent_mesh(
	inner_r: float,
	outer_r: float,
	arc_deg: float,
	dish_height: float,
	segments: int
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_rad := deg_to_rad(arc_deg * 0.5)
	for i in range(segments):
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var a0 := lerpf(-half_rad, half_rad, t0)
		var a1 := lerpf(-half_rad, half_rad, t1)

		var taper0 := sin(t0 * PI)
		var taper1 := sin(t1 * PI)
		var ro0 := lerpf(inner_r + 0.06, outer_r, pow(taper0, 0.58))
		var ro1 := lerpf(inner_r + 0.06, outer_r, pow(taper1, 0.58))
		var ri0 := inner_r + (1.0 - taper0) * 0.14
		var ri1 := inner_r + (1.0 - taper1) * 0.14

		var y_out0 := sin(a0) * dish_height
		var y_out1 := sin(a1) * dish_height

		var p_i0 := Vector3(sin(a0) * ri0, y_out0 * 0.4, cos(a0) * ri0)
		var p_o0 := Vector3(sin(a0) * ro0, y_out0, cos(a0) * ro0)
		var p_i1 := Vector3(sin(a1) * ri1, y_out1 * 0.4, cos(a1) * ri1)
		var p_o1 := Vector3(sin(a1) * ro1, y_out1, cos(a1) * ro1)

		var n := Vector3(0.0, 1.0, 0.0)
		st.set_normal(n)
		st.set_uv(Vector2(t0, 0.0))
		st.add_vertex(p_i0)

		st.set_normal(n)
		st.set_uv(Vector2(t0, 1.0))
		st.add_vertex(p_o0)

		st.set_normal(n)
		st.set_uv(Vector2(t1, 1.0))
		st.add_vertex(p_o1)

		st.set_normal(n)
		st.set_uv(Vector2(t0, 0.0))
		st.add_vertex(p_i0)

		st.set_normal(n)
		st.set_uv(Vector2(t1, 1.0))
		st.add_vertex(p_o1)

		st.set_normal(n)
		st.set_uv(Vector2(t1, 0.0))
		st.add_vertex(p_i1)

	return st.commit()


func _build_spark_particles(
	_fwd: Vector3,
	is_backhand: bool,
	core_c: Color = Color(0.95, 1.0, 1.0),
	spark_c: Color = Color(0.18, 0.90, 0.92),
	edge_c: Color = Color(0.06, 0.42, 0.96),
	boost_mult: float = 1.0
) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "SlashSparks"
	p.amount = 26 if boost_mult > 1.05 else 22
	p.lifetime = 0.34
	p.one_shot = true
	p.explosiveness = 0.92
	p.local_coords = false
	p.emitting = false

	var quad := QuadMesh.new()
	quad.size = Vector2(0.062, 0.062)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = core_c.lerp(spark_c, 0.35)
	mat.emission_enabled = true
	mat.emission = spark_c
	mat.emission_energy_multiplier = (1.85 if _is_dusk else 1.45) * boost_mult
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = mat
	p.mesh = quad

	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.10, 0.12, 0.42)
	p.position = Vector3(0.0, 0.04, 1.48)
	var tx := -1.0 if is_backhand else 1.0
	p.direction = Vector3(tx * 0.55, 0.35, 0.85).normalized()
	p.spread = 48.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 4.2
	p.gravity = Vector3(0.0, -2.4, 0.0)
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.45

	var grad := Gradient.new()
	grad.set_color(0, Color(core_c.r, core_c.g, core_c.b, 1.0))
	grad.add_point(0.35, Color(spark_c.r, spark_c.g, spark_c.b, 0.95))
	grad.set_color(1, Color(edge_c.r, edge_c.g, edge_c.b, 0.0))
	p.color_ramp = grad

	return p


func _apply_slash_state(s: Dictionary, t: float) -> void:
	var prog := clampf(t, 0.0, 1.0)
	var mat_main := s["mat_main"] as ShaderMaterial
	var mat_inner := s["mat_inner"] as ShaderMaterial
	var arc_main := s["arc_main"] as MeshInstance3D
	var arc_inner := s["arc_inner"] as MeshInstance3D
	var light := s["light"] as OmniLight3D
	var peak_e: float = s["peak_energy"]

	if mat_main != null:
		mat_main.set_shader_parameter("progress", prog)
	if mat_inner != null:
		mat_inner.set_shader_parameter("progress", clampf(prog * 1.12, 0.0, 1.0))

	# Dynamic outward expansion as the crescent qi surges forward
	var expand := 0.84 + 0.38 * (1.0 - pow(1.0 - prog, 2.4))
	if arc_main != null:
		arc_main.scale = Vector3(expand, 1.0, expand)
		arc_main.position.z = prog * 0.42
	if arc_inner != null:
		arc_inner.scale = Vector3(expand * 0.96, 1.0, expand * 0.96)
		arc_inner.position.z = 0.06 + prog * 0.36

	if light != null:
		# Crisp fast flash peaking around t=0.14 then decaying softly
		var env := sin(clampf(prog / 0.28, 0.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.16, 1.0, prog))
		light.light_energy = peak_e * env


func set_paused(paused: bool) -> void:
	is_paused = paused


func _process(delta: float) -> void:
	if is_paused:
		return
	var idx := _active_slashes.size() - 1
	while idx >= 0:
		var s := _active_slashes[idx]
		if not bool(s["frozen"]):
			s["elapsed"] = float(s["elapsed"]) + delta
			var t := float(s["elapsed"]) / SLASH_DURATION
			if t >= 1.0:
				var root := s["root"] as Node3D
				if is_instance_valid(root):
					root.queue_free()
				_active_slashes.remove_at(idx)
			else:
				_apply_slash_state(s, t)
		idx -= 1
