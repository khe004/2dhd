class_name FarVista
extends Node3D

## 虚化的远景和前景剪影（看板 #127）。一张室外图写一份图层数据就有纵深：
## 最远的山、中间的主体（峰顶道观、山寨）、云海，加上贴近镜头压黑的枝叶当画框。
## - 远景是立着的大贴图，离镜头 60 到 115 米，平时那档景深自然会把它虚掉，人和脚下的地面照旧清楚
## - 颜色不写死：每帧读 WorldEnvironment 和太阳当时的值，四季、昼夜、下雨、演出压暗都跟着变
## - 默认镜头俯角 19 度，画面里没有天边。要看见远景，在 world_regions.json 的 tall_zones 里把那一带的 pitch 压低
##
## 每层 [类别, 贴图, 位置, 参数]。远景的位置是贴图底边正中。前景只在 front_area 里露出来，演出和战斗时收起。

const FAR_PX := 0.0175 / 24.0 # 每离镜头 1 米，一个贴图像素多大：和侠客在屏幕上的颗粒一样粗
const SUN_SHARE := 0.45 # 立着的山受多少阳光
const HAZE_FROM_TOP := 0.45
const FRONT_SLIDE := 0.05 # 侠客每走一米，前景往反方向错开半幅宽的几成
const FRONT_SLIDE_MAX := 0.14

var _far_mats: Array[ShaderMaterial] = []
var _fronts: Array[Dictionary] = []
var _fires: Array[Dictionary] = []
var _t: float = 0.0


## front_area 是看得见前景的范围（挂在哪一块就用哪一块的坐标 x、z），出了范围 ease 米内收掉
var front_area: Rect2
var front_ease: float = 3.0


static func create(layers: Array, p_front_area: Rect2 = Rect2()) -> FarVista:
	var v := FarVista.new()
	v.name = "FarVista"
	v.front_area = p_front_area
	for i in range(layers.size()):
		var l: Array = layers[i]
		match str(l[0]):
			"far":
				v._add_far(i, l[1], l[2], l[3])
			"front":
				v._add_front(i, l[1], l[2], l[3])
			"fire":
				v._add_fire(i, l[2], l[3])
	return v


func _quad(node_name: String, size: Vector2, center: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = mat
	mi.position = center
	mi.layers = WaterSystem.LAYER_MAIN_ONLY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## dist 是离镜头多远（只用来定颗粒粗细），tiles 横着接几张，haze 多靠近天边的颜色
func _add_far(i: int, tex_name: String, foot: Vector3, o: Dictionary) -> void:
	var tex := TextureLoader.load_tex(tex_name + ".png")
	var tiles := float(o.get("tiles", 1.0))
	var px := FAR_PX * float(o["dist"]) * float(o.get("scale", 1.0))
	var size := Vector2(tex.get_width() * tiles, tex.get_height()) * px
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/far_vista.gdshader") as Shader
	m.render_priority = -100 + i # 先远后近，都垫在别的半透明东西底下
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("tiles", Vector2(tiles, 1.0))
	for k: String in ["haze", "foot_haze", "opacity", "offset", "drift"]:
		if o.has(k):
			m.set_shader_parameter(k, float(o[k]))
	_quad("Far_%d" % i, size, foot + Vector3(0.0, size.y * 0.5, 0.0), m)
	_far_mats.append(m)


## 画框：钉在画面的一条边上，跟着镜头走，侠客左右走时略微错开一点。at.x、at.y 是离画面中心多远（占半幅宽、半幅高的几成），
## 指的是贴图挂住的那条边或那个角；at.z 是离镜头多少米。width 是占画面宽的几成
func _add_front(i: int, tex_name: String, at: Vector3, o: Dictionary) -> void:
	var tex := TextureLoader.load_tex(tex_name + ".png")
	var hang := bool(o.get("hang", true))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/front_silhouette.gdshader") as Shader
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("root_at_top", 1.0 if hang else 0.0)
	m.set_shader_parameter("flip", -1.0 if bool(o.get("flip", false)) else 1.0)
	m.set_shader_parameter("seed", float(i) * 1.9)
	m.set_shader_parameter("sway", float(o.get("sway", 0.03)))
	var node := _quad("Front_%d" % i, Vector2.ONE, Vector3.ZERO, m)
	node.visible = false
	node.top_level = true
	_fronts.append({"node": node, "at": at, "aspect": float(tex.get_height()) / float(tex.get_width()), "width": float(o["width"]),
		"pin": float(o.get("pin", 0.0)), "hang": hang})


## 远处一点火光：虚化以后是一团暖色的光斑
func _add_fire(i: int, at: Vector3, o: Dictionary) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.albedo_color = Color(1.0, 0.45, 0.14)
	var s := float(o.get("size", 0.8))
	_fires.append({"mat": m, "seed": float(i) * 2.3, "node": _quad("Fire_%d" % i, Vector2(s, s * 1.3), at, m)})


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		sync()
	else:
		for f in _fronts: # top_level 的节点不跟着父节点藏
			(f["node"] as Node3D).visible = false


## 分块挂在整张图下面，再往上才是 main
func _host() -> Node:
	return MountainRegion.host_of(get_parent())


func sync() -> void:
	var cam := get_viewport().get_camera_3d()
	var env := get_world_3d().environment
	var atmo := _host().get("atmosphere_system") as AtmosphereSystem
	if cam == null or env == null or atmo == null:
		return
	var sun := atmo.sun_light
	var light := env.ambient_light_color * env.ambient_light_energy + sun.light_color * sun.light_energy * SUN_SHARE
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var haze := sky.sky_horizon_color.lerp(sky.sky_top_color, HAZE_FROM_TOP) # 比天边深一点，山才不会化在天里
	for m in _far_mats:
		m.set_shader_parameter("light", Vector3(light.r, light.g, light.b))
		m.set_shader_parameter("haze_color", haze)
	for f in _fires:
		var k := 3.2 + sin(_t * 7.3 + float(f["seed"])) * 0.5 + sin(_t * 12.9 + float(f["seed"]) * 2.0) * 0.4
		(f["mat"] as StandardMaterial3D).albedo_color = Color(1.0, 0.42, 0.12) * k
		(f["node"] as Node3D).scale.y = 0.85 + 0.08 * k
	_sync_fronts(cam)


## 前景露出几成：0 收起，1 全露
func front_weight(hero: Vector3) -> float:
	var p := Vector2(hero.x - (get_parent() as Node3D).position.x, hero.z - (get_parent() as Node3D).position.z)
	var off := (p - p.clamp(front_area.position, front_area.end)).length()
	return 1.0 - smoothstep(0.0, front_ease, off)


func _sync_fronts(cam: Camera3D) -> void:
	if _fronts.is_empty():
		return
	var cs := _host().get("cutscene_player") as CutscenePlayer
	var hero := (_host().get("player") as Node3D).position
	var w := 0.0 if cs != null and cs.is_playing else front_weight(hero)
	var mid := (get_parent() as Node3D).position.x + front_area.get_center().x
	var slide := clampf((mid - hero.x) * FRONT_SLIDE, -FRONT_SLIDE_MAX, FRONT_SLIDE_MAX)
	var view := get_viewport().get_visible_rect().size
	if view.y < 1.0: # 窗口收起来了
		return
	for f in _fronts:
		var node := f["node"] as MeshInstance3D
		node.visible = w > 0.01
		if not node.visible:
			continue
		var at: Vector3 = f["at"]
		var half_h := at.z * tan(deg_to_rad(cam.fov) * 0.5)
		var half_w := half_h * view.x / view.y
		var size := Vector2(1.0, float(f["aspect"])) * float(f["width"]) * half_w * 2.0
		(node.mesh as QuadMesh).size = size
		var up := -0.5 if bool(f["hang"]) else 0.5 # 挂住的是上边还是下边
		var x := (at.x + slide) * half_w - float(f["pin"]) * size.x * 0.5
		var out := size.y + maxf(0.0, 1.0 + at.y * signf(up)) * half_h # 收起时要整个退到画面外，不然会突然消失
		var y := at.y * half_h + up * size.y - signf(up) * out * (1.0 - w)
		node.global_transform = cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(x, y, -at.z))
