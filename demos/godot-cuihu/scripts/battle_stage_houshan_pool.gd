class_name BattleStageHoushanPool
extends BattleStageHoushan

## 寒潭：潭边的碎石滩，北面整片潭水和瀑布。以后的巨蟒从潭里出来，在这里打。

const WATER_Y := 0.38
const FALL_POS := Vector3(-3.4, 0.38, -14.6)


var fall_mat: ShaderMaterial
var mist_mat: ShaderMaterial
var spray: CPUParticles3D


func get_stage_id() -> String:
	return "houshan_pool"


func _paths() -> Array:
	return [
		[Vector3(-26.0, 1.2, 0.9), Vector3(-10.0, 0.4, 0.9), Vector3(-5.6, 1.0, 1.0), Vector3(-1.0, 2.4, 1.2), Vector3(3.6, 2.2, 1.0), Vector3(7.4, 0.8, 0.9), Vector3(12.0, 0.8, 0.9), Vector3(26.0, 0.4, 0.9)],
	]


## 潭边一带碎石滩，伸进盘面北边四五行
func _stony() -> Array:
	return [
		Vector3(-10.2, -7.6, 2.0), Vector3(-7.4, -6.2, 2.8), Vector3(-4.2, -5.4, 3.2), Vector3(-0.8, -5.0, 3.6), Vector3(2.6, -4.8, 3.4), Vector3(5.8, -5.6, 3.2), Vector3(9.0, -6.6, 2.6),
		Vector3(-6.6, 4.6, 0.9), Vector3(5.4, 4.8, 1.1), Vector3(8.6, -1.6, 1.0),
	]


func _plan() -> void:
	north_edge = -6.5
	terrace([Vector2(-34, -6.2), Vector2(-34, -30), Vector2(-13.0, -30), Vector2(-12.4, -16.5), Vector2(-13.2, -11.6), Vector2(-10.6, -8.6), Vector2(-6.2, -7.1), Vector2(-1.4, -7.7), Vector2(3.6, -7.0), Vector2(8.2, -7.8), Vector2(10.8, -10.4), Vector2(10.2, -16.0), Vector2(11.4, -30), Vector2(34, -30), Vector2(34, -6.2)], GRID_Y - 0.004, -0.6)
	_build_pool()
	rock(Vector2(-9.6, -17.4), Vector2(9.6, 5.0), 9.2, 7.0)
	rock(Vector2(-3.4, -18.4), Vector2(8.4, 5.4), 7.9, 0.0)
	rock(Vector2(4.4, -17.6), Vector2(9.6, 5.0), 9.8, -8.0)
	rock(Vector2(-17.4, -16.8), Vector2(8.6, 5.0), 7.8, 14.0)
	rock(Vector2(13.0, -17.0), Vector2(9.0, 5.0), 8.2, -12.0)
	rock(Vector2(-10.8, -8.0), Vector2(2.4, 1.8), 1.3, 20.0)
	rock(Vector2(9.8, -8.6), Vector2(2.2, 1.7), 1.2, -30.0)
	rock(Vector2(-6.8, -8.7), Vector2(1.7, 1.3), 0.5, 50.0, 0.4)
	rock(Vector2(1.6, -9.2), Vector2(1.5, 1.2), 0.4, -15.0, 0.4)
	rock(Vector2(5.8, -10.4), Vector2(2.0, 1.5), 0.8, 75.0, 0.4)
	rock(Vector2(-6.0, -11.4), Vector2(2.2, 1.6), 0.9, 10.0, 0.4)
	rock(Vector2(10.4, 3.4), Vector2(1.7, 1.3), 0.9, 25.0)
	_build_shore_stones()
	tree("fol_willow_bank", Vector2(13.2, -8.4), -30.0)
	tree("fol_maple_full", Vector2(-13.8, -5.2), 65.0)
	part("WW_Log", Vector2(-12.2, 3.6), 68.0)
	woods(["fol_fir_slender", "fol_fir_spire", "fol_pine_young", "fol_fir_slender"], 2.4, 843)
	undergrowth(["fol_tallgrass_reed", "fol_fern_broad", "fol_tallgrass_clump", "fol_bush_sprawl", "fol_fern_small", "fol_wildflower_white"], 0.55, 844)
	night_light(Vector3(0.0, 6.0, 4.6), 20.0, Color(0.62, 0.74, 0.96), 7.0)


func _build_pool() -> void:
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/still_pool.gdshader") as Shader
	var pool := MeshInstance3D.new()
	pool.name = "HS_Pool"
	var pm := PlaneMesh.new()
	pm.size = Vector2(30.0, 18.0)
	pool.mesh = pm
	pool.position = Vector3(-1.0, WATER_Y, -15.4)
	pool.material_override = wm
	pool.layers = WaterSystem.LAYER_MAIN_ONLY
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(pool)
	var fm := ShaderMaterial.new()
	fall_mat = fm
	fm.shader = load("res://shaders/waterfall.gdshader") as Shader
	var fall := MeshInstance3D.new()
	fall.name = "HS_Waterfall"
	var q := QuadMesh.new()
	q.size = Vector2(2.8, 7.6)
	fall.mesh = q
	fall.material_override = fm
	fall.position = FALL_POS + Vector3(0.0, 3.8, 0.0)
	fall.layers = WaterSystem.LAYER_MAIN_ONLY
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(fall)
	spray = MountainRegion.puff("HS_FallSpray", FALL_POS + Vector3(0.0, 0.3, 0.6), 30, 1.3, 0.07, Color(0.88, 0.95, 0.94, 0.75), 0.8, Vector3(1.3, 0.05, 0.3))
	holder.add_child(spray)
	MountainRegion.add_mist(holder, FALL_POS + Vector3(0.0, 0.8, 1.6), Vector2(7.0, 3.0), 1.5, 1.2, 0.45)
	mist_mat = (holder.get_child(-1) as MeshInstance3D).material_override as ShaderMaterial


func set_stage_active(active: bool) -> void:
	super(active)
	spray.emitting = active
	if active:
		spray.restart() # 一进场就有水花，不用等它慢慢攒


## 瀑布带自发光，水雾和水花是无光照材质，要自己跟着昼夜变色
func sync_dusk_fill(is_dusk: bool, is_winter: bool) -> void:
	super(is_dusk, is_winter)
	fall_mat.set_shader_parameter("water_tint", Color(0.24, 0.36, 0.48) if is_dusk else Color(0.48, 0.72, 0.70))
	fall_mat.set_shader_parameter("foam_tint", Color(0.42, 0.52, 0.64) if is_dusk else Color(0.90, 0.96, 0.95))
	mist_mat.set_shader_parameter("mist_color", Color(0.26, 0.34, 0.46) if is_dusk else Color(0.84, 0.87, 0.85))
	((spray.mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Color(0.38, 0.48, 0.62) if is_dusk else Color.WHITE


## 水边一溜散石，遮住草皮的直边
func _build_shore_stones() -> void:
	var kit := MountainKit.new(holder, null, 845)
	var rng := RandomNumberGenerator.new()
	rng.seed = 845
	var poly: PackedVector2Array = terraces[0]["poly"]
	for i in range(3, 11):
		var a := poly[i]
		var b := poly[i + 1]
		var t := 0.0
		while t < a.distance_to(b):
			var p := a.move_toward(b, t) + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.25, 0.35))
			var s := rng.randf_range(0.3, 0.75)
			var id := "WK_Boulder_A" if rng.randf() < 0.5 else "WK_Boulder_B"
			if off_board(p) > 1.0:
				planted.append({"id": id, "p": p, "scl": s})
				kit._put(id, Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled_local(Vector3(s, s * 0.8, s)), Vector3(p.x, WATER_Y + 0.12, p.y)))
			t += rng.randf_range(0.7, 1.5)
	kit.commit()
