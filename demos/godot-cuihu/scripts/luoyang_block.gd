class_name LuoyangBlock
extends WoodedRegion

## 洛阳各块街区的公用件：石板、矮挡墙、铺面台基、货物立牌、入夜亮灯。

const GLB := "ly_square.glb"
const PAPER := ["lys_shop_door", "lys_shop_window", "wt_window"] # 夜里从里面透光的门窗

var _glow: Array[StandardMaterial3D] = []
var _atmo: AtmosphereSystem = null
var dusk_now := -1


## 铺面一行：部件、正中 x、墙面 z、台基顶高、台基宽、踏步半宽、半面宽、进深、门前街面高（不写就是 0）。踏步最前沿的 z
static func step_front(s: Array) -> float:
	var base := float(s[8]) if s.size() > 8 else 0.0
	return float(s[2]) + float(s[4]) + maxf(0.3, (float(s[3]) - base) * 2.1)


static func in_planter(planters: Array, q: Vector2) -> bool:
	return planters.any(func(r: Array) -> bool: return q.y > float(r[2]) - 0.2 and q.y < float(r[3]) + 0.2 and q.x > float(r[0]) - 0.2 and q.x < float(r[1]) + 0.2)


func set_dusk(dusk: bool) -> void:
	if dusk_now == int(dusk):
		return
	dusk_now = int(dusk)
	super.set_dusk(dusk)
	for m in _glow:
		m.emission_energy_multiplier = (2.0 if m.resource_name.contains("lantern") else 1.7) if dusk else (0.12 if m.resource_name.contains("lantern") else 0.0)


## 眼前的季节：春夏秋冬 0 到 3
func season_now() -> int:
	if _atmo == null:
		_atmo = get_parent().get_node_or_null("AtmosphereSystem") as AtmosphereSystem
	return 2 if _atmo == null else SectStoryDirector.SEASON_IDS.find(_atmo.get_season_name())


## 秋天才落叶（春天的花瓣、冬天的雪是全游戏共用的）：整张图只有一份，跟着主角走；一下子换了地方就重新起一阵，不然头几秒没有叶子
func follow_leaves(ambient_node: TownAmbient) -> void:
	if not is_visible_in_tree():
		return
	var fall := ambient_node._leaf_particles
	var on := season_now() == 2
	var started := on and not fall.visible
	fall.visible = on
	if not on:
		fall.emitting = false
		return
	var at := to_local(player.global_position) + Vector3(0.0, 8.2, 1.0)
	started = started or fall.position.distance_to(at) > 12.0
	fall.position = at
	if started:
		fall.restart()


# ---------------------------------------------------------------- 摆东西

## 街面的石板。swept 是冬天扫掉多少雪
static func street_mat(prefix: String, swept: float) -> ShaderMaterial:
	var m := MountainKit.world_material(prefix, 3, Color.WHITE)
	m.set_shader_parameter("snow_swept", swept)
	return m


func _slab(root: Node3D, node_name: String, x0: float, x1: float, z0: float, z1: float, y: float, mat: Material, thick: float = 0.3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = Vector3(x1 - x0, thick, z1 - z0)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = Vector3((x0 + x1) * 0.5, y - thick * 0.5, (z0 + z1) * 0.5)
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(mi)


## 矮挡墙加石栏。rail_z 是石栏中线，INF 表示只要墙
func _ledge(kit: MountainKit, x0: float, x1: float, z: float, y0: float, y1: float, rail_z: float) -> void:
	kit.wall(x0, x1, z, y0 - 0.15, y1, 0.34)
	if is_finite(rail_z):
		kit.rail(Vector3(x0 + 0.13, y1 + 0.02, rail_z), Vector3(x1 - 0.13, y1 + 0.02, rail_z))


func _part(root: Node3D, part: String, pos: Vector3, node_name: String = "", yaw: float = 0.0, scl: Vector3 = Vector3.ONE, glb: String = GLB) -> Node3D:
	var n := GlbLoader.instantiate_kit_part(glb, part, root, pos, Vector3(0.0, yaw, 0.0), scl, part if node_name == "" else node_name)
	MountainKit.own_part(n)
	return n


## 布棚不投影，不然摊主的脸全黑
func _no_shadow(n: Node3D) -> void:
	for g: Node in [n] + n.find_children("*", "GeometryInstance3D", true, false):
		if g is GeometryInstance3D:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 摆一间铺面：房子、墙，还有台基踏步两边的拦挡：踏步以外的正面不能迈上去，也不能从上面走下来
func _shop(root: Node3D, s: Array, glb: String = GLB) -> void:
	var at := Vector3(s[1], s[3], s[2])
	_part(root, s[0], at, "", 0.0, Vector3.ONE, glb)
	box_col(at + Vector3(0.0, 1.5, -float(s[7]) * 0.5), Vector3(float(s[6]) * 2.0 + 0.3, 3.4, float(s[7])))
	for e: float in [-1.0, 1.0]:
		var w := float(s[6]) + 0.45 - float(s[5]) - MountainKit.CHEEK_W
		box_col(Vector3(float(s[1]) + e * (float(s[5]) + MountainKit.CHEEK_W + w * 0.5), float(s[3]) * 0.5 + 0.7, float(s[2]) + float(s[4]) * 0.5), Vector3(w, float(s[3]) + 1.4, float(s[4])))


## 门前院子（铺面往后退出来的那块地）：x0、x1、北沿 z、南沿 z、高度。走得进去，铺石板，不长草
static func court_height(courts: Array, p: Vector2) -> float:
	for c: Array in courts:
		if p.x > float(c[0]) + 0.4 and p.x < float(c[1]) - 0.4 and p.y > float(c[2]) + 0.3 and p.y < float(c[3]) + 0.3:
			return c[4]
	return -999.0


static func in_court(courts: Array, p: Vector2) -> bool:
	return courts.any(func(c: Array) -> bool: return p.x > float(c[0]) - 0.15 and p.x < float(c[1]) + 0.15 and p.y > float(c[2]) - 0.1 and p.y < float(c[3]) + 0.1)


func _pave_courts(g: Node3D, kit: MountainKit, courts: Array, mat: Material) -> void:
	for c: Array in courts:
		_slab(g, "CourtPave", c[0], c[1], c[2], c[3], c[4], mat, 0.4)
		for x: float in [c[0], c[1]]:
			kit.edging([Vector2(x, c[2]), Vector2(x, c[3])], c[4])


## 一段院墙或者木栅栏，从 a 到 b，按长度分成几截，每截的长短控制在七成到一倍四之间，像素颗粒不走样
func _run(root: Node3D, part: String, a: Vector3, b: Vector3) -> void:
	var unit := 3.0 if part == "LYC_Wall" else 2.0
	var d := b - a
	var n := maxi(roundi(d.length() / unit), 1)
	var yaw := rad_to_deg(atan2(-d.z, d.x))
	for i in range(n):
		_part(root, part, a + d * ((float(i) + 0.5) / float(n)), "LYC_Run_%d" % root.get_child_count(), yaw, Vector3(d.length() / (unit * float(n)), 1.0, 1.0), "lyn_court.glb")
	box_col((a + b) * 0.5 + Vector3(0.0, 1.0, 0.0), Vector3(d.length(), 2.4, 0.6 if part == "LYC_Wall" else 0.3), yaw)


func _wd(root: Node3D, glb: String, part: String, pos: Vector3, box: Vector3, yaw: float = 0.0, scl: Vector3 = Vector3.ONE) -> void:
	MountainKit.own_part(GlbLoader.instantiate_kit_part(glb, part, root, pos, Vector3(0.0, yaw, 0.0), scl, "LYYard_%s_%d" % [part, root.get_child_count()]), true)
	if box != Vector3.ZERO:
		box_col(pos + Vector3(0.0, box.y * 0.5, 0.0), box, yaw)


## 石砌花坛：x0、x1、z0、z1、脚下高度
func _planters(root: Node3D, planters: Array) -> void:
	var stone := MountainKit.world_material("stone_block", 3, Color(0.86, 0.85, 0.80))
	var soil := MountainKit.world_material("wd2_trail", 0, Color(0.72, 0.66, 0.58))
	for r: Array in planters:
		var y := float(r[4])
		_slab(root, "PlanterBody", r[0], r[1], r[2], r[3], y + 0.30, stone, 0.34)
		_slab(root, "PlanterSoil", float(r[0]) + 0.1, float(r[1]) - 0.1, float(r[2]) + 0.1, float(r[3]) - 0.1, y + 0.34, soil, 0.2)
		box_col(Vector3((float(r[0]) + float(r[1])) * 0.5, y + 0.4, (float(r[2]) + float(r[3])) * 0.5), Vector3(float(r[1]) - float(r[0]), 0.9, float(r[3]) - float(r[2])))


func _sprite_mat(prefix: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = prefix
	m.albedo_texture = TextureLoader.load_tex(prefix + "_albedo.png")
	m.normal_enabled = true
	m.normal_texture = TextureLoader.load_tex(prefix + "_normal.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.9
	return m


## 小图立牌：一行 cols 格，每格 size 像素，按统一像素密度摆，不缩放
func _cell(root: Node3D, mat: StandardMaterial3D, cell: int, foot: Vector3, cols: int = 4, size: Vector2 = Vector2(64.0, 64.0)) -> void:
	var m := size * PlayerController.PIXEL_SIZE
	var w := 1.0 / float(cols)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := float(cell) * w
	for v: Array in [[-0.5, 1.0, 0.0, 0.0], [0.5, 1.0, w, 0.0], [0.5, 0.0, w, 1.0], [-0.5, 1.0, 0.0, 0.0], [0.5, 0.0, w, 1.0], [-0.5, 0.0, 0.0, 1.0]]:
		st.set_normal(Vector3.BACK)
		st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
		st.set_uv(Vector2(u + float(v[2]), v[3]))
		st.add_vertex(Vector3(float(v[0]) * m.x, float(v[1]) * m.y, 0.0))
	var mi := MeshInstance3D.new()
	mi.name = "Goods"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = foot
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(mi)


## 门窗的纸、灯笼的绸面换成能发光的材质，入夜亮起来
func _light_paper() -> void:
	var made := {}
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.material_override != null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var src := mi.get_active_material(s)
			if not src is ShaderMaterial:
				continue
			var key := src.resource_name
			var lantern := key.contains("lys_lantern")
			if not lantern and not PAPER.any(func(k: String) -> bool: return key.contains(k)):
				continue
			if not made.has(key):
				var m := StandardMaterial3D.new()
				m.resource_name = key + "_lit"
				m.albedo_texture = (src as ShaderMaterial).get_shader_parameter("albedo_tex")
				m.normal_enabled = true
				m.normal_texture = (src as ShaderMaterial).get_shader_parameter("normal_tex")
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				m.roughness = 0.9
				m.emission_enabled = true
				m.emission = Color.BLACK
				m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
				m.emission_texture = _paper_mask(m.albedo_texture, lantern)
				m.emission_energy_multiplier = 0.0
				made[key] = m
				_glow.append(m)
			mi.set_surface_override_material(s, made[key])


## 贴图里亮的部分是纸，只有它透光
static func _paper_mask(tex: Texture2D, all: bool) -> Texture2D:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			var on := all or c.get_luminance() > 0.5
			img.set_pixel(x, y, Color(1.0, 0.36, 0.16) * c.get_luminance() * 2.2 if on and all else (Color(1.0, 0.70, 0.36) * c.get_luminance() if on else Color.BLACK))
	return ImageTexture.create_from_image(img)
