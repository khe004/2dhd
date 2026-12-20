class_name PixelDensityAudit
extends RefCounted
## 场景像素密度审计（通用版，来自 2dhd 任务 #1）：统计每个材质贴图在世界空间里"一个贴图像素 = 多少米"，
## 与角色精灵的 PIXEL_SIZE 对比。用于 --verify-pixel-density 门禁，
## 以及给 tools/hd2d/pixel/pixel_unify.py 导出 JSON（--dump-pixel-density）。
## 换项目时在启动门禁前改下面几个 static var 即可，不用改代码。

static var TARGET_M_PER_PX := 0.0175
## 允许的偏差倍数：贴图只按 2 的整数次幂缩放（保证图集分区与平铺对齐），
## 所以 0.7x ~ 1.45x 视为同一像素档位（最多差半档，屏幕上颗粒基本一致）
static var MIN_RATIO := 0.7
static var MAX_RATIO := 1.45
## 招牌文字按角色密度会糊成一团，单独豁免（和 pixel_unify.py 的 --skip 保持一致）
static var EXEMPT: Array[String] = []
## 角色/敌人精灵与 UI 图标本身就是基准，不参与场景审计（按文件名前缀精确匹配）
static var SPRITE_PREFIXES: Array[String] = ["char_", "enemy_", "icon_", "portrait_"]


## 返回 {材质名: {"tex": 路径, "w": int, "h": int, "m_per_px": float, "area": float, "triplanar": bool}}
static func collect(root: Node) -> Dictionary:
	var acc: Dictionary = {}
	_walk(root, acc)
	var out: Dictionary = {}
	for key in acc.keys():
		var e: Dictionary = acc[key]
		var m_per_px := 0.0
		if e["triplanar"]:
			m_per_px = e["tri_m_per_px"]
		elif not (e["samples"] as Array).is_empty():
			m_per_px = _weighted_median(e["samples"])
		if m_per_px <= 0.0:
			continue
		out[key] = {
			"tex": e["tex"], "w": e["w"], "h": e["h"],
			"m_per_px": m_per_px, "area": e["world_area"], "triplanar": e["triplanar"],
		}
	return out


static func _walk(n: Node, acc: Dictionary) -> void:
	# 不看 visible：探索态下隐藏的战斗场地（BattleStage）也要一起审计
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				_accumulate(mi.mesh, s, mi.get_active_material(s), mi.global_transform, acc)
	for c in n.get_children():
		_walk(c, acc)


static func _tex_info(mat: Material) -> Dictionary:
	var tex: Texture2D = null
	var triplanar := false
	var uv_scale := Vector3.ONE
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		tex = sm.albedo_texture
		triplanar = sm.uv1_triplanar
		uv_scale = sm.uv1_scale
	elif mat is ShaderMaterial:
		var sh := mat as ShaderMaterial
		var t: Variant = sh.get_shader_parameter("albedo_tex")
		if t is Texture2D:
			tex = t
		var tp: Variant = sh.get_shader_parameter("use_triplanar")
		triplanar = tp != null and float(tp) > 0.5
		var us: Variant = sh.get_shader_parameter("uv1_scale")
		if us is Vector3:
			uv_scale = us
	return {"tex": tex, "triplanar": triplanar, "uv_scale": uv_scale}


static func _accumulate(mesh: Mesh, s: int, mat: Material, xf: Transform3D, acc: Dictionary) -> void:
	if mat == null:
		return
	var info := _tex_info(mat)
	var tex: Texture2D = info["tex"]
	if tex == null:
		return
	var path := tex.resource_path
	if path == "":
		path = mat.resource_name
	# 角色/敌人精灵和特效不在场景审计范围（它们本身就是基准）
	var file := path.get_file()
	for prefix in SPRITE_PREFIXES:
		if file.begins_with(prefix):
			return
	var key := path.get_file()
	if EXEMPT.has(key):
		return
	if info["triplanar"]:
		# 同一张贴图可能被多个三平面材质用不同 uv1_scale 平铺，分开统计
		key += "@tri%.3f" % (info["uv_scale"] as Vector3).x
	var w := tex.get_width()
	var h := tex.get_height()
	var uv_scale: Vector3 = info["uv_scale"]
	if not acc.has(key):
		acc[key] = {"tex": path, "w": w, "h": h, "world_area": 0.0, "uv_area_px": 0.0,
			"triplanar": info["triplanar"], "tri_m_per_px": 0.0, "samples": []}
	var e: Dictionary = acc[key]
	if info["triplanar"]:
		# world triplanar: 1 米 = uv1_scale 次平铺 → 1 贴图像素 = 1 / (scale * w) 米
		e["tri_m_per_px"] = 1.0 / maxf(uv_scale.x * float(w), 0.0001)
		e["world_area"] = float(e["world_area"]) + 1.0
		return
	var arrays := mesh.surface_get_arrays(s)
	if arrays.is_empty():
		return
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs_v: Variant = arrays[Mesh.ARRAY_TEX_UV]
	if uvs_v == null:
		return
	var uvs: PackedVector2Array = uvs_v
	if uvs.size() != verts.size():
		return
	var idx_v: Variant = arrays[Mesh.ARRAY_INDEX]
	var idx: PackedInt32Array = idx_v if idx_v != null else PackedInt32Array()
	if idx.is_empty():
		idx.resize(verts.size())
		for i in range(verts.size()):
			idx[i] = i
	var wa := 0.0
	var ua := 0.0
	var px_scale := Vector2(float(w) * uv_scale.x, float(h) * uv_scale.y)
	for t in range(0, idx.size() - 2, 3):
		var a := xf * verts[idx[t]]
		var b := xf * verts[idx[t + 1]]
		var c := xf * verts[idx[t + 2]]
		var tri_w := (b - a).cross(c - a).length() * 0.5
		var ua2 := uvs[idx[t]] * px_scale
		var ub2 := uvs[idx[t + 1]] * px_scale
		var uc2 := uvs[idx[t + 2]] * px_scale
		var tri_u := absf((ub2 - ua2).cross(uc2 - ua2)) * 0.5
		# 跳过 UV 退化（整面压成一个点/一条线的纯色块）三角形
		if tri_u < 0.0001:
			continue
		if tri_w < 0.000001:
			continue
		wa += tri_w
		ua += tri_u
		# [每像素米数, 世界面积权重]：按面积加权取中位数，避免小零件把大面的密度带偏
		(e["samples"] as Array).append(Vector2(sqrt(tri_w / tri_u), tri_w))
	e["world_area"] = float(e["world_area"]) + wa
	e["uv_area_px"] = float(e["uv_area_px"]) + ua


static func _weighted_median(samples: Array) -> float:
	samples.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var total := 0.0
	for v in samples:
		total += (v as Vector2).y
	var acc := 0.0
	for v in samples:
		acc += (v as Vector2).y
		if acc >= total * 0.5:
			return (v as Vector2).x
	return (samples[samples.size() - 1] as Vector2).x


static func to_json(report: Dictionary) -> String:
	return JSON.stringify(report, "  ", true)


## 门禁用：返回超出 [MIN_RATIO, MAX_RATIO] 的条目 {key: ratio}
static func out_of_range(report: Dictionary) -> Dictionary:
	var bad := {}
	for key in report.keys():
		var r := float(report[key]["m_per_px"]) / TARGET_M_PER_PX
		if r < MIN_RATIO or r > MAX_RATIO:
			bad[key] = r
	return bad
