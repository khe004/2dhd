class_name RegionWudangHall
extends InteriorRoom

## 玉虚宫大殿室内（区域 S05_wudang_hall）：北面神坛上真武坐像，前面供桌、香炉、六个蒲团，
## 两排大柱挂长幡，西钟东鼓，靠墙经柜。

const HALF_W := 10.8
const Z_NORTH := -7.4
const Z_SOUTH := 5.8
const ALTAR := Vector3(0.0, 0.0, -5.9)
const ALTAR_Y := 1.16
const TABLE := Vector3(0.0, 0.0, -3.3)
const CENSER := Vector3(0.0, 0.0, -1.5)
const PILLARS := [Vector3(-5.6, 0.0, -3.2), Vector3(5.6, 0.0, -3.2), Vector3(-5.6, 0.0, 1.6), Vector3(5.6, 0.0, 1.6)]
const CANDLES := [Vector3(-3.0, 0.0, -3.2), Vector3(3.0, 0.0, -3.2), Vector3(-7.4, 0.0, 3.4), Vector3(7.4, 0.0, 3.4)]
const BELL := Vector3(-8.9, 0.0, -6.3)
const DRUM := Vector3(8.9, 0.0, -6.3)
const BOOKS := [[Vector3(-10.9, 0.0, -0.6), 90.0], [Vector3(10.9, 0.0, -0.6), -90.0]]


static func sample_walkable_height(p: Vector2, _is_upper: bool = false) -> float:
	if absf(p.x) > HALF_W or p.y < Z_NORTH or p.y > Z_SOUTH or p.y > 5.4 and absf(p.x) > 1.95:
		return -999.0
	return 0.0


func build() -> Dictionary:
	begin("Region_S05_WudangHall", "RegionS05HallCollisions", ["WH_Pillar_*", "WH_Candles_*"])
	kit_glb = "wd_hall_in.glb"
	var root := group("HallRoom")
	_part(root, "WH_Shell", Vector3.ZERO)
	_part(root, "WH_Altar", ALTAR)
	_build_statue(root)
	_part(root, "WH_Shrine", ALTAR + Vector3(0.0, ALTAR_Y, 1.15))
	_part(root, "WH_Table", TABLE)
	_part(root, "WT_Censer", CENSER, 0.0, "WH_Censer", "wd_taiji.glb")
	_part(root, "WH_Bell", BELL)
	_part(root, "WH_Drum", DRUM)
	for i in range(BOOKS.size()):
		_part(root, "WH_Scriptures", BOOKS[i][0], BOOKS[i][1], "WH_Scriptures_%d" % i)
	for i in range(PILLARS.size()):
		var pillar := _part(root, "WH_Pillar", PILLARS[i], 0.0, "WH_Pillar_%d" % i)
		cyl_col(PILLARS[i], 0.55, 3.0)
		if i < 2:
			_part(pillar, "WH_Banner", Vector3(0.0, 0.6, 0.42), 0.0, "WH_Banner_%d" % i)
	for r in range(2):
		for c in range(3):
			_part(root, "WT_Cushion", Vector3((c - 1) * 1.9, 0.0, 1.0 + r * 1.5), 0.0, "WH_Cushion_%d%d" % [r, c], "wd_taiji.glb")
	var flame := _glow_mat(Color(1.0, 0.72, 0.34), 2.6)
	for i in range(CANDLES.size()):
		var p: Vector3 = CANDLES[i]
		var stand := _part(root, "WH_Candles", p, 0.0, "WH_Candles_%d" % i) # 烛火挂在烛架下，挡镜头时一起隐去
		for t: Array in [[0.72, 1.0, 8], [0.50, 1.55, 6], [0.28, 2.05, 4]]:
			for k in range(int(t[2])):
				var a := TAU * float(k) / float(t[2])
				_glow_box(stand, "Flame_%d_%d" % [int(t[2]), k], Vector3(cos(a) * float(t[0]), float(t[1]) + 0.29, sin(a) * float(t[0])), Vector3(0.05, 0.10, 0.05), flame)
		_omni(root, p + Vector3(0.0, 2.3, 0.7), Color(1.0, 0.74, 0.44), 2.6, 7.5, i < 2)
		cyl_col(p, 0.75, 1.8)
	for s: float in [-0.62, 0.62]:
		_glow_box(root, "TableFlame", TABLE + Vector3(s, 1.90, 0.05), Vector3(0.05, 0.10, 0.05), flame)
	# 佛光：神像前上方一盏，照亮脸和圆光
	_omni(root, ALTAR + Vector3(0.0, 4.4, 2.6), Color(1.0, 0.82, 0.56), 3.4, 6.5)
	root.add_child(puff("CenserSmoke", CENSER + Vector3(0.0, 2.7, 0.0), 26, 4.6, 0.12, Color(0.80, 0.79, 0.76, 0.26), 0.40, Vector3(0.08, 0.05, 0.08)))
	var kit := MountainKit.new(root, collision_root, 75)
	kit.pave_brick(-10.98, 10.98, -7.58, 5.6, 0.0)
	_forecourt(kit, 11.0, 5.6, [-8.0, 0.0, 8.0])
	_wall_cols(11.0, -7.6, 5.6, 2.0)
	box_col(ALTAR + Vector3(0.0, 1.5, 0.0), Vector3(8.8, 3.0, 3.6))
	box_col(TABLE + Vector3(0.0, 0.7, 0.0), Vector3(4.0, 1.4, 1.0))
	cyl_col(CENSER, 0.85, 2.0)
	box_col(BELL + Vector3(0.0, 1.0, 0.0), Vector3(2.6, 2.0, 1.4))
	box_col(DRUM + Vector3(0.0, 1.0, 0.0), Vector3(2.6, 2.0, 1.4))
	for b: Array in BOOKS:
		box_col((b[0] as Vector3) + Vector3(-signf(b[0].x) * 0.3, 1.5, 0.0), Vector3(0.7, 3.0, 3.3))
	for x: float in [-7.6, 0.0, 7.6]: # 殿门透进来的天光，照亮人和两侧的钟鼓
		_omni(root, Vector3(x, 3.6, 4.6), Color(0.86, 0.88, 0.90), 1.7, 9.0)
	for x: float in [-8.6, 8.6]:
		_omni(root, Vector3(x, 3.6, -4.0), Color(1.0, 0.78, 0.50), 2.4, 7.5)
	cyl_col(Vector3(-3.9, 0.0, 0.4), 0.28, 1.6) # 守殿的陈默
	# 人脸朝南，灯都在身后：掌教和蒲团前头补一盏柔光，不投影
	for at: Vector3 in [Vector3(1.9, 2.5, 1.5), Vector3(-2.6, 2.7, 2.6)]:
		_omni(root, at, Color(1.0, 0.90, 0.74), 3.4, 5.2)
	return enclosed_result(0.72, 0.0)


## 真武坐像是一张像素画，和人物一样立在神坛上；镜头朝向固定，看不出是平的
func _build_statue(root: Node3D) -> void:
	var tex := TextureLoader.load_tex("wi_zhenwu_albedo.png")
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.normal_enabled = true
	m.normal_texture = TextureLoader.load_tex("wi_zhenwu_normal.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.62
	m.metallic = 0.15
	var q := QuadMesh.new()
	q.size = Vector2(tex.get_size()) * PlayerController.PIXEL_SIZE
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = "WH_Statue"
	mi.mesh = q
	mi.position = ALTAR + Vector3(0.0, ALTAR_Y + q.size.y * 0.5, 0.25)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	root.add_child(mi)
