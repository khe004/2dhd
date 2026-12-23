class_name InteriorRoom
extends MountainRegion

## 武当室内共用的搭法：摆件、发光块、点光、立灯、四面墙的碰撞、封闭空间的光照。
## 房间原点在地面中心，南面敞开给镜头。丹房、大殿、弟子房都继承它。

var kit_glb := ""


func _part(root: Node3D, part: String, pos: Vector3, yaw: float = 0.0, node_name: String = "", glb: String = "") -> Node3D:
	var n := GlbLoader.instantiate_kit_part(kit_glb if glb == "" else glb, part, root, pos, Vector3(0.0, yaw, 0.0), Vector3.ONE, part if node_name == "" else node_name)
	MountainKit.own_part(n)
	return n


func _glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _glow_box(root: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material, yaw: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _omni(root: Node3D, pos: Vector3, color: Color, energy: float, reach: float, shadow: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = shadow
	root.add_child(l)
	return l


func _lamp_stands(root: Node3D, part: String, spots: Array) -> void:
	var mat := _glow_mat(Color(1.0, 0.78, 0.46), 1.7)
	for i in range(spots.size()):
		var p: Vector3 = spots[i]
		_part(root, part, p, 0.0, "%s_%d" % [part, i])
		_glow_box(root, "LampCore_%d" % i, p + Vector3(0.0, 1.82, 0.0), Vector3(0.24, 0.38, 0.24), mat)
		_omni(root, p + Vector3(0.0, 1.9, 0.35), Color(1.0, 0.76, 0.46), 1.5, 5.0)
		cyl_col(p, 0.26, 1.8)


## 南面门槛外的院子地面：说话时镜头下移也看不到场景边缘。
## sky_x：没有日光的屋子在院里补几盏天光，照亮门槛朝外的一面
func _forecourt(kit: MountainKit, half_w: float, zs: float, sky_x: Array = []) -> void:
	kit.pave_brick(-half_w - 5.0, half_w + 5.0, zs + 0.3, zs + 9.0, -0.3)
	for x: float in sky_x:
		_omni(kit.parent, Vector3(x, 1.6, zs + 3.2), Color(0.80, 0.86, 0.92), 1.3, 7.0)


## 四面墙；南面门洞半宽 door
func _wall_cols(half_w: float, zn: float, zs: float, door: float) -> void:
	box_col(Vector3(0.0, 1.5, zn - 0.1), Vector3(half_w * 2.0 + 0.4, 3.0, 0.5))
	var mid := (zn + zs) * 0.5
	for s: float in [-1.0, 1.0]:
		box_col(Vector3(s * (half_w + 0.15), 1.5, mid), Vector3(0.4, 3.0, zs - zn + 1.0))
		box_col(Vector3(s * (half_w + door) * 0.5, 0.6, zs + 0.15), Vector3(half_w - door + 0.1, 1.2, 0.3))


## 封闭空间：不受日光柱影响，环境光压低，让屋里的灯火当主角
func enclosed_result(ambient: float = 0.50, sun: float = 0.34) -> Dictionary:
	var out := result()
	out["shelter_min"] = Vector3(-20.0, -5.0, -20.0)
	out["shelter_max"] = Vector3(20.0, 20.0, 20.0)
	out["env_override"] = {
		"enclosed": true, "hide_god_rays": true,
		"sun_energy": sun, "sun_color": Color(0.80, 0.86, 0.95),
		"ambient_color": Color(0.50, 0.50, 0.54), "ambient_energy": ambient,
		"fog_density": 0.002, "fog_color": Color(0.12, 0.10, 0.09),
		"sky_top_color": Color(0.04, 0.04, 0.05), "sky_horizon_color": Color(0.07, 0.06, 0.06), "ground_horizon_color": Color(0.04, 0.04, 0.04),
		"glow_intensity": 0.50,
	}
	return out
