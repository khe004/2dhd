class_name BattleCinematicVFX
extends Node3D

# v8.1 Polished Cinematic 3D Martial Arts VFX Factory & Live Animator
# Combines rich saturated blend_mix flame/disc/crescent cores with anti-whiteout HDR blend_add
# energy veins & razor-sharp electric lightning bolts.
# ALL spawned meshes & particles strictly reside on WaterSystem.LAYER_ABOVE_WATER (Layer 1)!

const SHADER_PATH := "res://shaders/battle_cinematic_vfx.gdshader"

var _shader: Shader
var _glaze_shader: Shader
var _pillar_glaze_shader: Shader
var _crescent_glaze_shader: Shader
var _bagua_shader: Shader
var _spark_tex: ImageTexture
var _active_entries: Array[Dictionary] = []
var is_paused: bool = false


func _ready() -> void:
	_ensure_resources()


func _ensure_resources() -> void:
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader

	# 1. Saturated blend_mix swirling horizontal disc glaze (gives vivid crimson-magenta disc like Ref 2!)
	if _glaze_shader == null:
		_glaze_shader = Shader.new()
		_glaze_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float phase = 0.0;
uniform float alpha_scale = 1.0;
uniform vec3 outer_color : source_color = vec3(0.66, 0.04, 0.26);
uniform vec3 mid_color : source_color = vec3(0.96, 0.16, 0.46);
uniform vec3 core_color : source_color = vec3(1.00, 0.72, 0.86);
float h21(vec2 p){p=fract(p*vec2(127.1,311.7));p+=dot(p,p+34.53);return fract(p.x*p.y);}
float vn(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.0-2.0*f);return mix(mix(h21(i),h21(i+vec2(1,0)),u.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),u.x),u.y);}
void fragment(){
	if(alpha_scale<=0.004) discard;
	vec2 p=(UV-0.5)*2.0; float r=length(p); if(r>0.98) discard;
	float a=atan(p.y,p.x);
	float sw=a-phase*7.5+r*6.2;
	float n=vn(vec2(cos(sw),sin(sw))*r*3.8+vec2(phase*1.5,-phase*1.1));
	float n2=vn(vec2(a*4.2,r*6.5-phase*4.0)+n*1.6);
	float arm=pow(0.5+0.5*sin(a*7.0+r*13.0-phase*14.0+n*3.4),1.7);
	float rim=0.86+(n-0.5)*0.15+arm*0.06;
	float body=smoothstep(0.06,0.28,r)*(1.0-smoothstep(rim-0.22,min(0.97,rim+0.04),r));
	float slash_ring=exp(-pow((r-0.68+(n-0.5)*0.08)*7.5,2.0));
	float cov=clamp((body*(0.58+0.42*arm*n2)+slash_ring*0.45)*alpha_scale*0.88,0.0,0.90);
	if(cov<=0.015) discard;
	vec3 c=mix(outer_color,mid_color,smoothstep(0.18,0.78,arm*0.65+n2*0.45));
	c=mix(c,core_color,clamp(slash_ring*0.65+pow(arm,3.0)*0.32,0.0,0.75));
	ALBEDO=c;
	ALPHA=cov;
}
"""

	# 2. Saturated blend_mix vertical flame pillar shader (gives deep crimson/fiery orange 达摩武经 pillar like Ref 1!)
	if _pillar_glaze_shader == null:
		_pillar_glaze_shader = Shader.new()
		_pillar_glaze_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float phase = 0.0;
uniform float alpha_scale = 1.0;
uniform vec3 outer_color : source_color = vec3(0.68, 0.06, 0.01);
uniform vec3 mid_color : source_color = vec3(0.98, 0.34, 0.04);
uniform vec3 core_color : source_color = vec3(1.00, 0.88, 0.42);
float h21(vec2 p){p=fract(p*vec2(127.1,311.7));p+=dot(p,p+34.53);return fract(p.x*p.y);}
float vn(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.0-2.0*f);return mix(mix(h21(i),h21(i+vec2(1,0)),u.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),u.x),u.y);}
void fragment(){
	if(alpha_scale<=0.004) discard;
	float ang=UV.x*6.2831853;
	float h=1.0-UV.y;
	float sw=ang+h*6.4-phase*4.6;
	float n1=vn(vec2(cos(sw)*2.0,sin(sw)*2.0+h*5.6-phase*4.2));
	float n2=vn(vec2(cos(ang*2.0-h*5.2+phase*3.5)*2.8,h*10.5-phase*6.5)+n1*1.4);
	float streak=pow(0.5+0.5*sin(ang*7.0+h*9.5-phase*7.5+n1*3.8),1.7);
	float vert=smoothstep(0.0,0.03,h)*(1.0-smoothstep(0.88,1.0,h));
	float ndv=pow(clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0),0.95);
	float body=(0.35+0.68*streak*n2+0.32*n1)*vert*ndv;
	float cov=clamp(body*alpha_scale*0.86,0.0,0.88);
	if(cov<=0.02) discard;
	vec3 c=mix(outer_color,mid_color,smoothstep(0.22,0.75,streak*0.65+n2*0.48));
	float core_hot=smoothstep(0.68,1.10,ndv*0.75+streak*0.45)*exp(-h*1.4);
	c=mix(c,core_color,clamp(core_hot*0.82,0.0,0.85));
	ALBEDO=c*1.12;
	ALPHA=cov;
}
"""

	# 3. Saturated blend_mix emerald-jade crescent glaze (gives bold colorful 翠湖横扫 wave instead of white haze!)
	if _crescent_glaze_shader == null:
		_crescent_glaze_shader = Shader.new()
		_crescent_glaze_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float phase = 0.0;
uniform float alpha_scale = 1.0;
uniform vec3 outer_color : source_color = vec3(0.04, 0.42, 0.68);
uniform vec3 mid_color : source_color = vec3(0.10, 0.84, 0.66);
uniform vec3 core_color : source_color = vec3(0.88, 1.00, 0.94);
float h21(vec2 p){p=fract(p*vec2(127.1,311.7));p+=dot(p,p+34.53);return fract(p.x*p.y);}
float vn(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.0-2.0*f);return mix(mix(h21(i),h21(i+vec2(1,0)),u.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),u.x),u.y);}
void fragment(){
	if(alpha_scale<=0.004) discard;
	float u=UV.x; float v=UV.y;
	float arc=pow(sin(clamp(u,0.0,1.0)*3.14159265),0.46);
	float n=vn(vec2(u*11.0-phase*4.5,v*6.0-phase*2.5));
	float outer_cut=1.0-smoothstep(0.86,1.0,v);
	float inner_cut=smoothstep(0.06+(1.0-arc)*0.28,0.46,v);
	float crest=exp(-pow((v-0.80+(n-0.5)*0.07)*10.5,2.0))*arc;
	float cov=clamp((outer_cut*inner_cut*arc*(0.52+0.48*n)+crest*0.55)*alpha_scale*0.86,0.0,0.88);
	if(cov<=0.02) discard;
	vec3 c=mix(outer_color,mid_color,smoothstep(0.16,0.68,v+n*0.20));
	c=mix(c,core_color,clamp(crest*0.88,0.0,0.90));
	ALBEDO=c*1.12;
	ALPHA=cov;
}
"""

	if _bagua_shader == null:
		_bagua_shader = Shader.new()
		_bagua_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec3 core_col : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 mid_col : source_color = vec3(0.92, 0.24, 0.72);
uniform vec3 edge_col : source_color = vec3(0.54, 0.10, 0.94);
uniform float phase = 0.0;
uniform float alpha_scale = 1.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	if (r > 0.98 || alpha_scale <= 0.005) discard;
	float a = atan(p.y, p.x);
	float rot = a + phase * 1.9;
	float oct_r = r * (0.94 + 0.06 * cos(rot * 8.0));
	float r1 = smoothstep(0.048, 0.0, abs(oct_r - 0.86));
	float r2 = smoothstep(0.042, 0.0, abs(oct_r - 0.56));
	float r3 = smoothstep(0.038, 0.0, abs(r - 0.24));
	float spokes = smoothstep(0.94, 0.99, abs(cos(rot * 4.0))) * smoothstep(0.22, 0.30, r) * (1.0 - smoothstep(0.82, 0.90, r));
	float runes = step(0.35, fract((rot + 3.14159) / 0.3927)) * smoothstep(0.055, 0.0, abs(r - 0.71));
	float energy = r1 * 0.95 + r2 * 0.75 + r3 * 0.85 + spokes * 0.65 + runes * 0.55;
	vec3 col = mix(edge_col, mid_col, clamp(r1 + r2 + runes, 0.0, 1.0));
	col = mix(col, core_col, clamp(r3 * 0.7, 0.0, 0.75));
	float al = clamp(energy * alpha_scale * 0.82, 0.0, 0.85);
	if (al < 0.02) discard;
	ALBEDO = col * 0.95;
	ALPHA = al;
}
"""
	if _spark_tex == null:
		var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
		var g := [
			0.00, 0.00, 0.60, 0.00, 0.00,
			0.00, 0.85, 1.00, 0.85, 0.00,
			0.60, 1.00, 1.00, 1.00, 0.60,
			0.00, 0.85, 1.00, 0.85, 0.00,
			0.00, 0.00, 0.60, 0.00, 0.00,
		]
		for y in range(5):
			for x in range(5):
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, float(g[y * 5 + x])))
		_spark_tex = ImageTexture.create_from_image(img)


func set_paused(paused: bool) -> void:
	is_paused = paused


func clear_all() -> void:
	for e in _active_entries:
		var n := e.get("root") as Node3D
		if is_instance_valid(n):
			n.queue_free()
	_active_entries.clear()


func get_active_layer1_check() -> bool:
	for e in _active_entries:
		var root := e.get("root") as Node3D
		if not is_instance_valid(root):
			continue
		if not _check_subtree_layer1(root):
			return false
	return true


func _check_subtree_layer1(node: Node) -> bool:
	if node is VisualInstance3D and not (node is Light3D):
		if (node as VisualInstance3D).layers != WaterSystem.LAYER_ABOVE_WATER:
			return false
	for c in node.get_children():
		if not _check_subtree_layer1(c):
			return false
	return true


func _make_vfx_mat(mode: int, palette: Dictionary, intensity_val: float, seed_off: float = 0.0, prio: int = 4) -> ShaderMaterial:
	_ensure_resources()
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.render_priority = prio
	m.set_shader_parameter("vfx_mode", mode)
	m.set_shader_parameter("phase", 0.45 + seed_off * 0.25)
	m.set_shader_parameter("progress", 0.45)
	m.set_shader_parameter("alpha_scale", 1.0)
	m.set_shader_parameter("intensity", intensity_val)
	m.set_shader_parameter("seed_offset", seed_off)
	m.set_shader_parameter("core_color", palette.get("core", Color(1.00, 0.99, 0.96)))
	m.set_shader_parameter("mid_color", palette.get("mid", Color(0.92, 0.24, 0.72)))
	m.set_shader_parameter("outer_color", palette.get("outer", Color(0.55, 0.08, 0.88)))
	return m


func _register_fx(
	root: Node3D,
	mats: Array[ShaderMaterial],
	duration: float,
	frozen: bool,
	lights: Array[OmniLight3D] = [],
	spin_nodes: Array[Node3D] = [],
	spin_speed: float = 0.0,
	grow_nodes: Array[Dictionary] = [],
	fade_in_frac: float = 0.12,
	fade_out_frac: float = 0.74
) -> Node3D:
	var light_peaks: Array[float] = []
	for l in lights:
		light_peaks.append(l.light_energy)
	_active_entries.append({
		"root": root,
		"mats": mats,
		"lights": lights,
		"light_peaks": light_peaks,
		"spin_nodes": spin_nodes,
		"spin_speed": spin_speed,
		"grow_nodes": grow_nodes,
		"elapsed": duration * 0.45 if frozen else 0.0,
		"duration": maxf(0.15, duration),
		"frozen": frozen,
		"fade_in_frac": fade_in_frac,
		"fade_out_frac": fade_out_frac,
		"phase": 1.45 if frozen else 0.0,
	})
	return root


func _process(delta: float) -> void:
	var dt := delta * (0.04 if is_paused else 1.0)
	var i := _active_entries.size() - 1
	while i >= 0:
		var e: Dictionary = _active_entries[i]
		var root := e["root"] as Node3D
		if not is_instance_valid(root):
			_active_entries.remove_at(i)
			i -= 1
			continue

		if bool(e["frozen"]):
			i -= 1
			continue

		e["elapsed"] = float(e["elapsed"]) + dt
		e["phase"] = float(e["phase"]) + dt * 1.65
		var dur: float = float(e["duration"])
		var u := clampf(float(e["elapsed"]) / dur, 0.0, 1.0)
		if u >= 1.0:
			root.queue_free()
			_active_entries.remove_at(i)
			i -= 1
			continue

		var fin: float = float(e["fade_in_frac"])
		var fout: float = float(e["fade_out_frac"])
		var alpha_env := 1.0
		if u < fin:
			alpha_env = smoothstep(0.0, fin, u)
		elif u > fout:
			alpha_env = 1.0 - smoothstep(fout, 1.0, u)

		var ph: float = float(e["phase"])
		for m in e["mats"]:
			var sm := m as ShaderMaterial
			if sm != null:
				sm.set_shader_parameter("phase", ph)
				sm.set_shader_parameter("progress", u)
				sm.set_shader_parameter("alpha_scale", alpha_env)

		var lights: Array = e["lights"]
		var peaks: Array = e["light_peaks"]
		for li in range(lights.size()):
			var l := lights[li] as OmniLight3D
			if is_instance_valid(l):
				l.light_energy = float(peaks[li]) * alpha_env

		var spin_spd: float = float(e["spin_speed"])
		if absf(spin_spd) > 0.001:
			for sn in e["spin_nodes"]:
				var n3 := sn as Node3D
				if is_instance_valid(n3):
					n3.rotation.y += dt * spin_spd

		for gn in e["grow_nodes"]:
			var n3 := gn["node"] as Node3D
			if is_instance_valid(n3):
				var s0: Vector3 = gn["from"]
				var s1: Vector3 = gn["to"]
				var gu := 1.0 - pow(1.0 - u, 2.2)
				n3.scale = s0.lerp(s1, gu)

		i -= 1


# ==============================================================================
# 1. Skill 2 (游龙穿云): Slow-mo Sword-Tip Star Gather + Giant Dragon Flame Lance
# ==============================================================================
func spawn_pierce_windup(hero_world: Vector3, dir_vec: Vector3, palette: Dictionary, duration: float = 0.34, frozen: bool = false) -> Node3D:
	_ensure_resources()
	var root := Node3D.new()
	root.name = "DragonPierceWindupVFX"
	var fwd := dir_vec.normalized() if dir_vec.length_squared() > 0.001 else Vector3(1, 0, 0)
	root.position = hero_world + Vector3(0.0, 0.92, 0.0) + fwd * 0.42
	add_child(root)

	var mats: Array[ShaderMaterial] = []
	var ring_m := _make_vfx_mat(1, palette, 1.15, 0.7, 5)
	mats.append(ring_m)
	var ring := MeshInstance3D.new()
	var rq := QuadMesh.new()
	rq.size = Vector2(1.35, 1.35)
	ring.mesh = rq
	ring.material_override = ring_m
	ring.look_at_from_position(Vector3.ZERO, fwd, Vector3.UP)
	ring.layers = WaterSystem.LAYER_ABOVE_WATER
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	var star_m := _make_vfx_mat(3, palette, 1.45, 1.3, 6)
	mats.append(star_m)
	for ang in [0.0, 45.0, 90.0, 135.0]:
		var s := MeshInstance3D.new()
		var sq := QuadMesh.new()
		sq.size = Vector2(1.05, 0.18)
		s.mesh = sq
		s.rotation_degrees = Vector3(0.0, 0.0, ang)
		s.material_override = star_m
		s.layers = WaterSystem.LAYER_ABOVE_WATER
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(s)

	var light := OmniLight3D.new()
	light.light_color = palette.get("mid", Color(0.24, 0.96, 0.88))
	light.light_energy = 2.0
	light.omni_range = 5.0
	root.add_child(light)

	return _register_fx(root, mats, duration, frozen, [light], [], 0.0, [
		{"node": ring, "from": Vector3(1.45, 1.45, 1.45), "to": Vector3(0.26, 0.26, 0.26)},
	], 0.18, 0.72)


func spawn_dragon_pierce_beam(caster_world: Vector3, dir_vec: Vector3, palette: Dictionary, duration: float = 0.78, frozen: bool = false) -> Node3D:
	_ensure_resources()
	var root := Node3D.new()
	root.name = "DragonPierceLanceVFX"
	var fwd := dir_vec.normalized() if dir_vec.length_squared() > 0.001 else Vector3(1, 0, 0)
	var yaw := atan2(fwd.x, fwd.z)
	root.position = caster_world + Vector3(0.0, 0.90, 0.0)
	root.rotation = Vector3(0.0, yaw, 0.0)
	add_child(root)

	var mats: Array[ShaderMaterial] = []
	var grow_nodes: Array[Dictionary] = []

	var core_m := _make_vfx_mat(4, palette, 1.45, 0.2, 5)
	var outer_m := _make_vfx_mat(4, palette, 1.05, 2.1, 4)
	mats.append_array([core_m, outer_m])

	var core_mi := _make_open_cylinder(0.05, 0.18, 4.35, 20, core_m, "DragonCore")
	core_mi.position = Vector3(0.0, 0.0, 2.20)
	core_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(core_mi)

	var outer_mi := _make_open_cylinder(0.12, 0.40, 4.45, 24, outer_m, "DragonOuter")
	outer_mi.position = Vector3(0.0, 0.0, 2.22)
	outer_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(outer_mi)

	for idx in range(3):
		var rm := _make_vfx_mat(1, palette, 1.15, float(idx) * 1.7, 6)
		mats.append(rm)
		var ring := MeshInstance3D.new()
		ring.name = "PierceRing_%d" % idx
		var rq := QuadMesh.new()
		var sz := 1.45 + float(idx) * 0.30
		rq.size = Vector2(sz, sz)
		ring.mesh = rq
		ring.position = Vector3(0.0, 0.0, 1.05 + float(idx) * 1.15)
		ring.material_override = rm
		ring.layers = WaterSystem.LAYER_ABOVE_WATER
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		grow_nodes.append({"node": ring, "from": Vector3(0.45, 0.45, 0.45), "to": Vector3(1.50, 1.50, 1.50)})

	var sparks := _make_spark_emitter(64, 0.58, palette, Vector3(0.0, -0.78, 2.15), Vector3(0.32, 0.12, 1.95), Vector3(0.0, 0.65, 0.75), 55.0, 2.6, 5.8, frozen)
	root.add_child(sparks)

	var light := OmniLight3D.new()
	light.light_color = palette.get("mid", Color(0.20, 0.96, 0.85))
	light.light_energy = 2.6
	light.omni_range = 8.0
	light.position = Vector3(0.0, 0.3, 2.2)
	root.add_child(light)

	return _register_fx(root, mats, duration, frozen, [light], [], 0.0, grow_nodes, 0.08, 0.62)


# ==============================================================================
# 2. Skill 3 (翠湖横扫): Massive 4.8m Dual-Layered Rich Jade-Gold Crescent Tidal Sword Wave!
# ==============================================================================
func spawn_cuihu_sweep_wave(origin_world: Vector3, dir_vec: Vector3, palette: Dictionary, wave_idx: int = 0, duration: float = 0.82, frozen: bool = false) -> Node3D:
	_ensure_resources()
	var root := Node3D.new()
	root.name = "CuihuSweepWaveVFX_%d" % wave_idx
	var fwd := dir_vec.normalized() if dir_vec.length_squared() > 0.001 else Vector3(1, 0, 0)
	var yaw := atan2(fwd.x, fwd.z)
	root.position = origin_world + Vector3(0.0, 0.86, 0.0) + fwd * 0.25
	root.rotation = Vector3(0.0, yaw, -0.14 if wave_idx == 0 else 0.16)
	add_child(root)

	var mats: Array[ShaderMaterial] = []
	var grow_nodes: Array[Dictionary] = []

	# Saturated blend_mix jade-teal crescent body underneath crisp additive cutting crest!
	var glaze_m := ShaderMaterial.new()
	glaze_m.shader = _crescent_glaze_shader
	glaze_m.render_priority = 4
	glaze_m.set_shader_parameter("phase", 1.2 + float(wave_idx))
	glaze_m.set_shader_parameter("alpha_scale", 1.0)
	glaze_m.set_shader_parameter("outer_color", palette.get("outer", Color(0.03, 0.42, 0.72)))
	glaze_m.set_shader_parameter("mid_color", palette.get("mid", Color(0.10, 0.86, 0.66)))
	glaze_m.set_shader_parameter("core_color", palette.get("core", Color(0.92, 1.00, 0.95)))
	mats.append(glaze_m)

	var main_m := _make_vfx_mat(5, palette, 1.15, float(wave_idx) * 2.3, 5)
	var upper_m := _make_vfx_mat(5, palette, 0.95, float(wave_idx) * 2.3 + 4.1, 6)
	mats.append_array([main_m, upper_m])

	var mesh_low := _build_wide_crescent_mesh(0.70, 2.48, 174.0, 0.34, 36)
	var mesh_up := _build_wide_crescent_mesh(0.92, 2.34, 166.0, 0.56, 36)

	var arc_glaze := MeshInstance3D.new()
	arc_glaze.name = "SweepCrescentGlaze"
	arc_glaze.mesh = mesh_low
	arc_glaze.position = Vector3(0.0, 0.06, 0.0)
	arc_glaze.rotation_degrees = Vector3(18.0, 0.0, 0.0)
	arc_glaze.material_override = glaze_m
	arc_glaze.layers = WaterSystem.LAYER_ABOVE_WATER
	arc_glaze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(arc_glaze)

	var arc_lower := MeshInstance3D.new()
	arc_lower.name = "SweepCrescentLower"
	arc_lower.mesh = mesh_low
	arc_lower.position = Vector3(0.0, 0.08, 0.0)
	arc_lower.rotation_degrees = Vector3(18.0, 0.0, 0.0)
	arc_lower.material_override = main_m
	arc_lower.layers = WaterSystem.LAYER_ABOVE_WATER
	arc_lower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(arc_lower)

	var arc_upper_glaze := MeshInstance3D.new()
	arc_upper_glaze.name = "SweepCrescentUpperGlaze"
	arc_upper_glaze.mesh = mesh_up
	arc_upper_glaze.position = Vector3(0.0, 0.42, 0.16)
	arc_upper_glaze.rotation_degrees = Vector3(26.0, 0.0, 8.0 if wave_idx == 0 else -8.0)
	arc_upper_glaze.material_override = glaze_m
	arc_upper_glaze.layers = WaterSystem.LAYER_ABOVE_WATER
	arc_upper_glaze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(arc_upper_glaze)

	var arc_upper := MeshInstance3D.new()
	arc_upper.name = "SweepCrescentUpper"
	arc_upper.mesh = mesh_up
	arc_upper.position = Vector3(0.0, 0.44, 0.18)
	arc_upper.rotation_degrees = Vector3(26.0, 0.0, 8.0 if wave_idx == 0 else -8.0)
	arc_upper.material_override = upper_m
	arc_upper.layers = WaterSystem.LAYER_ABOVE_WATER
	arc_upper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(arc_upper)

	# Controlled subtle ground tidal wake (never white-out!)
	var wake_m := _make_vfx_mat(1, palette, 0.68, 3.3, 4)
	mats.append(wake_m)
	var wake := MeshInstance3D.new()
	var wq := QuadMesh.new()
	wq.size = Vector2(4.50, 4.50)
	wake.mesh = wq
	wake.position = Vector3(0.0, -0.78, 1.15)
	wake.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	wake.material_override = wake_m
	wake.layers = WaterSystem.LAYER_ABOVE_WATER
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wake)

	var sparks := _make_spark_emitter(72, 0.62, palette, Vector3(0.0, 0.10, 1.55), Vector3(1.85, 0.36, 0.72), Vector3(0.0, 0.45, 0.85), 62.0, 2.8, 6.4, frozen)
	root.add_child(sparks)

	var light := OmniLight3D.new()
	light.light_color = palette.get("mid", Color(0.24, 0.96, 0.78))
	light.light_energy = 2.4
	light.omni_range = 8.5
	light.position = Vector3(0.0, 0.45, 1.65)
	root.add_child(light)

	grow_nodes.append({"node": arc_glaze, "from": Vector3(0.68, 0.88, 0.68), "to": Vector3(1.18, 1.10, 1.24)})
	grow_nodes.append({"node": arc_lower, "from": Vector3(0.68, 0.88, 0.68), "to": Vector3(1.18, 1.10, 1.24)})
	grow_nodes.append({"node": arc_upper_glaze, "from": Vector3(0.62, 0.85, 0.62), "to": Vector3(1.14, 1.12, 1.20)})
	grow_nodes.append({"node": arc_upper, "from": Vector3(0.62, 0.85, 0.62), "to": Vector3(1.14, 1.12, 1.20)})

	return _register_fx(root, mats, duration, frozen, [light], [wake], 5.2, grow_nodes, 0.08, 0.64)


# ==============================================================================
# 3. Skill 6 (心法 · 运功聚气): 1:1 达摩武经 Rich Fiery 8m Sky-Piercing Energy Pillar!
# ==============================================================================
func spawn_qi_sky_pillar(origin_world: Vector3, palette: Dictionary, duration: float = 1.48, frozen: bool = false) -> Node3D:
	_ensure_resources()
	var root := Node3D.new()
	root.name = "QiSkyPillarVFX"
	root.position = Vector3(origin_world.x, BattleStage.GRID_Y + 0.02, origin_world.z)
	add_child(root)

	var mats: Array[ShaderMaterial] = []
	var spin_nodes: Array[Node3D] = []
	var grow_nodes: Array[Dictionary] = []

	# 1. Saturated blend_mix deep crimson-orange swirling flame pillar body (1:1 Ref 1 达摩武经 fiery red/orange!)
	var glaze_p := ShaderMaterial.new()
	glaze_p.shader = _pillar_glaze_shader
	glaze_p.render_priority = 4
	glaze_p.set_shader_parameter("phase", 1.35)
	glaze_p.set_shader_parameter("alpha_scale", 1.0)
	glaze_p.set_shader_parameter("outer_color", palette.get("outer", Color(0.72, 0.06, 0.01)))
	glaze_p.set_shader_parameter("mid_color", palette.get("mid", Color(0.98, 0.34, 0.04)))
	glaze_p.set_shader_parameter("core_color", palette.get("core", Color(1.00, 0.90, 0.50)))
	mats.append(glaze_p)

	# Slender-to-medium fiery flame column shooting far past top of viewport (tapered gracefully!)
	var flame_body := _make_open_cylinder(0.46, 0.94, 8.6, 28, glaze_p, "QiPillarFlameGlaze")
	flame_body.position = Vector3(0.0, 4.25, 0.0)
	root.add_child(flame_body)
	spin_nodes.append(flame_body)

	# 2. Narrow incandescent fiery inner core + swirling additive flame tongues (controlled HDR -> zero white blob!)
	var core_m := _make_vfx_mat(0, palette, 1.32, 0.4, 6)
	var outer_m := _make_vfx_mat(0, palette, 0.85, 2.9, 5)
	mats.append_array([core_m, outer_m])

	var core_cyl := _make_open_cylinder(0.16, 0.42, 8.8, 20, core_m, "QiPillarCore")
	core_cyl.position = Vector3(0.0, 4.35, 0.0)
	root.add_child(core_cyl)

	var outer_cyl := _make_open_cylinder(0.32, 1.24, 8.0, 24, outer_m, "QiPillarOuterTaper")
	outer_cyl.position = Vector3(0.0, 3.95, 0.0)
	root.add_child(outer_cyl)
	spin_nodes.append(outer_cyl)

	# 3. Sweeping translucent fiery storm rings (blend_mix glaze + crisp thin additive arcs like Ref 1!)
	var ring_glaze := ShaderMaterial.new()
	ring_glaze.shader = _glaze_shader
	ring_glaze.render_priority = 4
	ring_glaze.set_shader_parameter("phase", 1.1)
	ring_glaze.set_shader_parameter("alpha_scale", 0.72)
	ring_glaze.set_shader_parameter("outer_color", palette.get("outer", Color(0.75, 0.08, 0.02)))
	ring_glaze.set_shader_parameter("mid_color", palette.get("mid", Color(0.98, 0.36, 0.06)))
	ring_glaze.set_shader_parameter("core_color", palette.get("core", Color(1.00, 0.88, 0.52)))
	mats.append(ring_glaze)

	var ring_add := _make_vfx_mat(1, palette, 0.82, 2.2, 5)
	mats.append(ring_add)

	var g_ring_gz := MeshInstance3D.new()
	g_ring_gz.name = "QiStormGroundGlaze"
	var gq0 := QuadMesh.new()
	gq0.size = Vector2(4.60, 4.60)
	g_ring_gz.mesh = gq0
	g_ring_gz.position = Vector3(0.0, 0.12, 0.0)
	g_ring_gz.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	g_ring_gz.material_override = ring_glaze
	g_ring_gz.layers = WaterSystem.LAYER_ABOVE_WATER
	g_ring_gz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g_ring_gz)
	spin_nodes.append(g_ring_gz)

	var g_ring := MeshInstance3D.new()
	g_ring.name = "QiStormGroundRing"
	var gq := QuadMesh.new()
	gq.size = Vector2(5.20, 5.20)
	g_ring.mesh = gq
	g_ring.position = Vector3(0.0, 0.15, 0.0)
	g_ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	g_ring.material_override = ring_add
	g_ring.layers = WaterSystem.LAYER_ABOVE_WATER
	g_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g_ring)
	spin_nodes.append(g_ring)

	# Sleek swirling mid-height crimson-orange energy vortex sweeping horizontally around pillar (Ref 1!)
	var mid_ring := MeshInstance3D.new()
	mid_ring.name = "QiStormMidRing"
	var mq := QuadMesh.new()
	mq.size = Vector2(4.90, 4.90)
	mid_ring.mesh = mq
	mid_ring.position = Vector3(0.0, 1.52, 0.0)
	mid_ring.rotation_degrees = Vector3(-76.0, 0.0, 9.0)
	mid_ring.material_override = ring_glaze
	mid_ring.layers = WaterSystem.LAYER_ABOVE_WATER
	mid_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mid_ring)
	spin_nodes.append(mid_ring)

	# 4. Crisp horizontal-streaming glowing golden pixel sparks across right ground (1:1 Ref 1 embers!)
	var sweep_sparks := _make_spark_emitter(110, 0.95, palette, Vector3(1.15, 0.24, 0.15), Vector3(1.90, 0.22, 0.95), Vector3(0.92, 0.22, 0.0), 42.0, 1.8, 5.4, frozen)
	root.add_child(sweep_sparks)

	var rise_sparks := _make_spark_emitter(64, 1.15, palette, Vector3(0.0, 0.50, 0.0), Vector3(0.85, 0.55, 0.85), Vector3(0.0, 1.0, 0.0), 20.0, 3.0, 7.2, frozen)
	root.add_child(rise_sparks)

	var light := OmniLight3D.new()
	light.light_color = palette.get("mid", Color(1.0, 0.44, 0.08))
	light.light_energy = 3.2
	light.omni_range = 10.5
	light.position = Vector3(0.0, 1.65, 0.45)
	root.add_child(light)

	grow_nodes.append({"node": g_ring_gz, "from": Vector3(0.45, 0.45, 0.45), "to": Vector3(1.10, 1.10, 1.10)})
	grow_nodes.append({"node": g_ring, "from": Vector3(0.45, 0.45, 0.45), "to": Vector3(1.10, 1.10, 1.10)})

	return _register_fx(root, mats, duration, frozen, [light], spin_nodes, 3.6, grow_nodes, 0.10, 0.78)


# ==============================================================================
# 4. Skill 4 (绝式 · 翠湖剑阵) Act 1 Windup: Hero-Visible White-Gold Pillar + Gossamer Dome (Ref 3!)
# ==============================================================================
func spawn_ult_act1_windup(hero_world: Vector3, palette: Dictionary, duration: float = 1.12, frozen: bool = false) -> Node3D:
	_ensure_resources()
	var root := Node3D.new()
	root.name = "UltAct1WindupVFX"
	root.position = Vector3(hero_world.x, BattleStage.GRID_Y + 0.02, hero_world.z)
	add_child(root)

	var gold_pal := {
		"core": Color(1.00, 1.00, 0.96),
		"mid": Color(1.00, 0.90, 0.54).lerp(palette.get("mid", Color(1.0, 0.84, 0.46)), 0.18),
		"outer": Color(0.94, 0.68, 0.22).lerp(palette.get("outer", Color(0.75, 0.45, 0.96)), 0.18),
	}

	var mats: Array[ShaderMaterial] = []
	var spin_nodes: Array[Node3D] = []
	var grow_nodes: Array[Dictionary] = []

	# 1. Slim luminous white-gold gathering pillar offset slightly behind hero (-0.22 Z) so hero's raised sword stays 100% CRISP (Ref 3!)
	var pillar_core_m := _make_vfx_mat(0, gold_pal, 1.05, 0.2, 4)
	var pillar_outer_m := _make_vfx_mat(0, gold_pal, 0.62, 1.8, 3)
	mats.append_array([pillar_core_m, pillar_outer_m])

	var p_core := _make_open_cylinder(0.28, 0.46, 8.6, 20, pillar_core_m, "UltWindupCorePillar")
	p_core.position = Vector3(0.0, 4.25, -0.22)
	root.add_child(p_core)

	var p_outer := _make_open_cylinder(0.62, 0.96, 8.2, 24, pillar_outer_m, "UltWindupHaloPillar")
	p_outer.position = Vector3(0.0, 4.05, -0.24)
	root.add_child(p_outer)
	spin_nodes.append(p_outer)

	# 2. Delicate gossamer translucent radial energy dome (rim-only Fresnel! Hero & Teahouse crystal clear inside!)
	var dome_m := _make_vfx_mat(2, gold_pal, 0.85, 0.9, 6)
	mats.append(dome_m)
	var dome := MeshInstance3D.new()
	dome.name = "UltWindupEnergyDome"
	var sm := SphereMesh.new()
	sm.radius = 2.15
	sm.height = 4.30
	sm.radial_segments = 28
	sm.rings = 18
	dome.mesh = sm
	dome.position = Vector3(0.0, 0.55, 0.0)
	dome.material_override = dome_m
	dome.layers = WaterSystem.LAYER_ABOVE_WATER
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dome)
	grow_nodes.append({"node": dome, "from": Vector3(0.32, 0.28, 0.32), "to": Vector3(1.48, 1.32, 1.48)})

	# 3. Luminous golden gathering shock ring at feet
	var ring_m := _make_vfx_mat(1, gold_pal, 0.92, 2.4, 5)
	mats.append(ring_m)
	var g_ring := MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(3.80, 3.80)
	g_ring.mesh = gq
	g_ring.position = Vector3(0.0, 0.06, 0.0)
	g_ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	g_ring.material_override = ring_m
	g_ring.layers = WaterSystem.LAYER_ABOVE_WATER
	g_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g_ring)
	spin_nodes.append(g_ring)

	var sparks := _make_spark_emitter(52, 0.85, gold_pal, Vector3(0.0, 0.45, 0.0), Vector3(1.15, 0.45, 1.15), Vector3(0.0, 1.0, 0.0), 30.0, 1.8, 4.4, frozen)
	root.add_child(sparks)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.94, 0.72)
	light.light_energy = 2.6
	light.omni_range = 9.5
	light.position = Vector3(0.0, 1.45, 0.40)
	root.add_child(light)

	return _register_fx(root, mats, duration, frozen, [light], spin_nodes, 2.6, grow_nodes, 0.14, 0.82)


# ==============================================================================
# 5. Skill 4 (绝式 · 翠湖剑阵) Act 2: 7 Slim Towering Sky-Sword Beams + Razor-Crisp Upper-Screen Lightning Web!
# (1:1 homage to Bilibili 1:31-1:34 紫庭七元剑 Reference 2!)
# ==============================================================================
func spawn_ult_act2_sky_lightning(center_world: Vector3, palette: Dictionary, duration: float = 1.65, frozen: bool = false) -> Node3D:
	_ensure_resources()
	var root := Node3D.new()
	root.name = "UltAct2SkyLightningVFX"
	root.position = Vector3(center_world.x, BattleStage.GRID_Y + 0.02, center_world.z)
	add_child(root)

	var mats: Array[ShaderMaterial] = []
	var spin_nodes: Array[Node3D] = []

	# 1. Glowing Bagua Ground Seal (Layer 1)
	var bagua_m := ShaderMaterial.new()
	bagua_m.shader = _bagua_shader
	bagua_m.render_priority = 3
	bagua_m.set_shader_parameter("core_col", palette.get("core", Color(1.0, 0.98, 0.96)))
	bagua_m.set_shader_parameter("mid_col", palette.get("mid", Color(0.95, 0.24, 0.72)))
	bagua_m.set_shader_parameter("edge_col", palette.get("outer", Color(0.56, 0.10, 0.94)))
	bagua_m.set_shader_parameter("phase", 1.2)
	bagua_m.set_shader_parameter("alpha_scale", 0.95)
	mats.append(bagua_m)

	var bagua := MeshInstance3D.new()
	bagua.name = "UltBaguaSeal"
	var bq := QuadMesh.new()
	bq.size = Vector2(5.20, 5.20)
	bagua.mesh = bq
	bagua.position = Vector3(0.0, 0.03, 0.0)
	bagua.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	bagua.material_override = bagua_m
	bagua.layers = WaterSystem.LAYER_ABOVE_WATER
	bagua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bagua)

	# 2. SEVEN Distinct Slim 10m+ Sky-Piercing Light-Sword Beams (clearly countable & stabbing into the heavens!)
	var pillar_offsets := [
		Vector3(0.0, 0.0, -0.15),
		Vector3(-2.15, 0.0, -0.95),
		Vector3(2.15, 0.0, -0.95),
		Vector3(-3.10, 0.0, 0.25),
		Vector3(3.10, 0.0, 0.25),
		Vector3(-1.15, 0.0, -1.60),
		Vector3(1.15, 0.0, -1.60),
	]
	for idx in range(pillar_offsets.size()):
		var off: Vector3 = pillar_offsets[idx]
		var is_main := (idx == 0)
		var pm := _make_vfx_mat(0, palette, 1.38 if is_main else 1.12, float(idx) * 1.37, 5)
		mats.append(pm)
		var r_top := 0.14 if is_main else 0.085
		var r_bot := 0.24 if is_main else 0.15
		var cyl := _make_open_cylinder(r_top, r_bot, 10.4, 14, pm, "SkySwordPillar_%d" % idx)
		cyl.position = Vector3(off.x, 5.15, off.z)
		root.add_child(cyl)
		spin_nodes.append(cyl)

		# Razor-crisp bright vertical sword-bolt core inside each pillar
		var bm := _make_vfx_mat(3, palette, 1.65 if is_main else 1.35, float(idx) * 2.11, 6)
		mats.append(bm)
		var blade_q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(9.8, 0.34 if is_main else 0.24)
		blade_q.mesh = qm
		blade_q.position = Vector3(off.x, 4.95, off.z)
		blade_q.rotation_degrees = Vector3(0.0, float(idx) * 14.0 - 16.0, 90.0)
		blade_q.material_override = bm
		blade_q.layers = WaterSystem.LAYER_ABOVE_WATER
		blade_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(blade_q)

	# 3. FULL-SCREEN UPPER-HALF RAZOR-CRISP CRISSCROSSING SWORD-LIGHTNING WEB (34 dense branching bolts!)
	# Strictly elevated Y in [2.25, 5.15] so the enemies & crimson disc below stay 100% readable while the upper half blazes like Ref 2!
	var rng := RandomNumberGenerator.new()
	rng.seed = 77099
	for idx in range(34):
		var lm := _make_vfx_mat(3, palette, rng.randf_range(1.42, 1.95), float(idx) * 0.93 + 0.4, 7)
		mats.append(lm)
		var arc := MeshInstance3D.new()
		arc.name = "SkyLightningArc_%02d" % idx
		var aq := QuadMesh.new()
		var len_m := rng.randf_range(3.0, 6.2)
		var wid_m := rng.randf_range(0.32, 0.62)
		aq.size = Vector2(len_m, wid_m)
		arc.mesh = aq
		var px := rng.randf_range(-4.0, 3.6)
		var py := rng.randf_range(2.35, 5.15)
		var pz := rng.randf_range(-2.0, 0.9)
		arc.position = Vector3(px, py, pz)
		var rz := rng.randf_range(-68.0, 68.0)
		var ry := rng.randf_range(-22.0, 22.0)
		arc.rotation_degrees = Vector3(rng.randf_range(-10.0, 10.0), ry, rz)
		arc.material_override = lm
		arc.layers = WaterSystem.LAYER_ABOVE_WATER
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(arc)

	var light := OmniLight3D.new()
	light.light_color = palette.get("mid", Color(0.95, 0.36, 0.96))
	light.light_energy = 3.2
	light.omni_range = 14.0
	light.position = Vector3(0.0, 2.90, 0.5)
	root.add_child(light)

	return _register_fx(root, mats, duration, frozen, [light], spin_nodes, 2.2, [], 0.06, 0.76)


# ==============================================================================
# 6. Skill 4 (绝式 · 翠湖剑阵) Act 3: 6.8m Vivid Crimson-Magenta Spinning Horizontal Disc + Embers!
# ==============================================================================
func spawn_ult_act3_shockwave_disc(center_world: Vector3, palette: Dictionary, duration: float = 1.15, frozen: bool = false) -> Node3D:
	_ensure_resources()
	var root := Node3D.new()
	root.name = "UltAct3ShockwaveDiscVFX"
	root.position = Vector3(center_world.x, BattleStage.GRID_Y + 0.02, center_world.z)
	add_child(root)

	var mats: Array[ShaderMaterial] = []
	var spin_nodes: Array[Node3D] = []
	var grow_nodes: Array[Dictionary] = []

	# 1. Saturated blend_mix 6.85m spinning deep crimson-magenta horizontal disc slicing at enemy waist height (1:1 Ref 2!)
	var glaze_m := ShaderMaterial.new()
	glaze_m.shader = _glaze_shader
	glaze_m.render_priority = 6
	glaze_m.set_shader_parameter("phase", 1.55)
	glaze_m.set_shader_parameter("alpha_scale", 1.12)
	glaze_m.set_shader_parameter("outer_color", palette.get("disc_outer", Color(0.56, 0.02, 0.20)))
	glaze_m.set_shader_parameter("mid_color", palette.get("disc_mid", Color(0.90, 0.09, 0.36)))
	glaze_m.set_shader_parameter("core_color", Color(1.00, 0.52, 0.72))
	mats.append(glaze_m)

	var disc_glaze := MeshInstance3D.new()
	disc_glaze.name = "UltHorizontalDiscGlaze"
	var dq0 := QuadMesh.new()
	dq0.size = Vector2(7.05, 7.05)
	disc_glaze.mesh = dq0
	disc_glaze.position = Vector3(0.0, 0.58, 0.0)
	disc_glaze.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	disc_glaze.material_override = glaze_m
	disc_glaze.layers = WaterSystem.LAYER_ABOVE_WATER
	disc_glaze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc_glaze)
	spin_nodes.append(disc_glaze)

	# 2. Controlled razor-thin additive slash streaks hovering right over the crimson disc (zero pastel washout!)
	var disc_pal := {
		"core": palette.get("core", Color(1.00, 0.88, 0.95)),
		"mid": palette.get("disc_mid", Color(0.92, 0.12, 0.40)),
		"outer": palette.get("disc_outer", Color(0.58, 0.03, 0.22)),
	}
	var disc_m := _make_vfx_mat(1, disc_pal, 0.42, 0.6, 7)
	mats.append(disc_m)

	var disc_main := MeshInstance3D.new()
	disc_main.name = "UltHorizontalDiscMain"
	var dq1 := QuadMesh.new()
	dq1.size = Vector2(6.85, 6.85)
	disc_main.mesh = dq1
	disc_main.position = Vector3(0.0, 0.63, 0.0)
	disc_main.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	disc_main.material_override = disc_m
	disc_main.layers = WaterSystem.LAYER_ABOVE_WATER
	disc_main.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc_main)
	spin_nodes.append(disc_main)

	# Slightly tilted upper swirling crimson slash ribbon for bold 3D disc thickness at low eye-level!
	var disc_tilt := MeshInstance3D.new()
	disc_tilt.name = "UltHorizontalDiscTilt"
	var dq2 := QuadMesh.new()
	dq2.size = Vector2(6.35, 6.35)
	disc_tilt.mesh = dq2
	disc_tilt.position = Vector3(0.0, 0.74, 0.0)
	disc_tilt.rotation_degrees = Vector3(-84.0, 0.0, 3.8)
	disc_tilt.material_override = glaze_m
	disc_tilt.layers = WaterSystem.LAYER_ABOVE_WATER
	disc_tilt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc_tilt)
	spin_nodes.append(disc_tilt)

	# 3. Delicate gossamer outer Fresnel dome (never covers enemy sprites!)
	var dome_m := _make_vfx_mat(2, disc_pal, 0.62, 2.2, 6)
	mats.append(dome_m)
	var dome := MeshInstance3D.new()
	dome.name = "UltAct3EnergyDome"
	var sm := SphereMesh.new()
	sm.radius = 3.20
	sm.height = 5.40
	dome.mesh = sm
	dome.position = Vector3(0.0, 0.40, 0.0)
	dome.material_override = dome_m
	dome.layers = WaterSystem.LAYER_ABOVE_WATER
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dome)
	grow_nodes.append({"node": dome, "from": Vector3(0.48, 0.42, 0.48), "to": Vector3(1.45, 1.32, 1.45)})

	# 4. Crisp blazing crimson-gold embers whipping outward across battlefield
	var sparks := _make_spark_emitter(96, 0.88, disc_pal, Vector3(0.0, 0.68, 0.0), Vector3(3.10, 0.45, 1.75), Vector3(0.0, 0.60, 0.0), 82.0, 2.4, 6.5, frozen)
	root.add_child(sparks)

	var light := OmniLight3D.new()
	light.light_color = disc_pal["mid"]
	light.light_energy = 2.8
	light.omni_range = 12.5
	light.position = Vector3(0.0, 1.15, 0.40)
	root.add_child(light)

	grow_nodes.append({"node": disc_glaze, "from": Vector3(0.45, 0.45, 0.45), "to": Vector3(1.06, 1.06, 1.06)})
	grow_nodes.append({"node": disc_main, "from": Vector3(0.45, 0.45, 0.45), "to": Vector3(1.06, 1.06, 1.06)})

	return _register_fx(root, mats, duration, frozen, [light], spin_nodes, 9.2, grow_nodes, 0.06, 0.72)


# ==============================================================================
# Shared Procedural Geometry & Particle Helpers (Strictly Layer 1!)
# ==============================================================================
func _make_open_cylinder(top_r: float, bot_r: float, h: float, segs: int, mat: Material, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	mi.material_override = mat
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_wide_crescent_mesh(inner_r: float, outer_r: float, arc_deg: float, dish_height: float, segments: int) -> ArrayMesh:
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
		var ro0 := lerpf(inner_r + 0.14, outer_r, pow(taper0, 0.52))
		var ro1 := lerpf(inner_r + 0.14, outer_r, pow(taper1, 0.52))
		var ri0 := inner_r + (1.0 - taper0) * 0.18
		var ri1 := inner_r + (1.0 - taper1) * 0.18

		var y0 := sin(t0 * PI) * dish_height
		var y1 := sin(t1 * PI) * dish_height

		var p_i0 := Vector3(sin(a0) * ri0, y0 * 0.35, cos(a0) * ri0)
		var p_o0 := Vector3(sin(a0) * ro0, y0, cos(a0) * ro0)
		var p_i1 := Vector3(sin(a1) * ri1, y1 * 0.35, cos(a1) * ri1)
		var p_o1 := Vector3(sin(a1) * ro1, y1, cos(a1) * ro1)

		st.set_normal(Vector3.UP); st.set_uv(Vector2(t0, 0.0)); st.add_vertex(p_i0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(t0, 1.0)); st.add_vertex(p_o0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(t1, 1.0)); st.add_vertex(p_o1)

		st.set_normal(Vector3.UP); st.set_uv(Vector2(t0, 0.0)); st.add_vertex(p_i0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(t1, 1.0)); st.add_vertex(p_o1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(t1, 0.0)); st.add_vertex(p_i1)

	return st.commit()


func _make_spark_emitter(
	cnt: int,
	life: float,
	palette: Dictionary,
	pos: Vector3,
	extents: Vector3,
	dir: Vector3,
	spread: float,
	v_min: float,
	v_max: float,
	frozen: bool
) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = cnt
	p.lifetime = life
	p.one_shot = not frozen
	p.explosiveness = 0.25 if frozen else 0.78
	p.local_coords = false
	p.position = pos
	p.layers = WaterSystem.LAYER_ABOVE_WATER
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var q := QuadMesh.new()
	q.size = Vector2(0.115, 0.115)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = _spark_tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = mat
	p.mesh = q

	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = dir.normalized()
	p.spread = spread
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.gravity = Vector3(0.0, -2.2, 0.0)
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.65

	var c_core: Color = palette.get("core", Color(1.0, 0.98, 0.90))
	var c_mid: Color = palette.get("mid", Color(1.0, 0.65, 0.20))
	var c_out: Color = palette.get("outer", Color(0.95, 0.20, 0.12))
	var g := Gradient.new()
	g.set_color(0, Color(c_core.r, c_core.g, c_core.b, 1.0))
	g.add_point(0.35, Color(c_mid.r, c_mid.g, c_mid.b, 0.96))
	g.set_color(1, Color(c_out.r, c_out.g, c_out.b, 0.0))
	p.color_ramp = g
	p.emitting = true
	return p
