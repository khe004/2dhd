class_name BattleGrid
extends Node3D

# 15x11 Tactical Grid Controller & Renderer (《逸剑风云决》 style):
# - Never draws full-screen noisy wireframe grid lines; instead every cell shows a faint translucent
#   outlined base slab (state 6, task #3) so the board stays readable without clutter
# - Renders ONLY inset rounded translucent tile slabs at Y=0.735 (MultiMeshInstance3D, zero Z-fighting)
# - Automatic BFS Manhattan diamond with occupation cutout (occupied ally/enemy/obstacle cells carved out!)
# - Shortest A* path calculation + glowing path stepping dots & destination reticle on blue-tile hover
# - Gold skill range + live vermilion AOE impact tiles
# - Crisp pale-gold directional facing chevron under wooden dummies matching arm orientation

enum TileState {
	HIDDEN = 0,
	MOVE_BLUE = 1,
	RANGE_GOLD = 2,
	AOE_CRIMSON = 3,
	QINGGONG_CYAN = 4,
	SELF_JADE = 5,
	BASE_OUTLINE = 6, # 全场常驻的半透明描边底格（只在着色器里画，不写进 _tile_states）
}

const TILE_Y: float = BattleStage.GRID_Y + 0.015       # 0.735m -> crisp above 0.72 bluestone, zero Z-fighting
const FACING_Y: float = BattleStage.GRID_Y + 0.022     # 0.742m -> facing triangle clearly above tiles
const PATH_Y: float = BattleStage.GRID_Y + 0.028       # 0.748m -> A* path stepping dots crisp on top
const INVALID_CELL := Vector2i(-1, -1)

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(0, 1),   # 0: front (+Z)
	Vector2i(-1, 0),  # 1: left  (-X)
	Vector2i(1, 0),   # 2: right (+X)
	Vector2i(0, -1),  # 3: back  (-Z)
]

var _tiles_mm: MultiMeshInstance3D
var _tiles_mat: ShaderMaterial
var _tile_states: PackedInt32Array = PackedInt32Array()
var _tile_seeds: PackedFloat32Array = PackedFloat32Array()
var _hovered_cell: Vector2i = INVALID_CELL

var _path_root: Node3D
var _path_dots: Array[MeshInstance3D] = []
var _path_dest_marker: MeshInstance3D
var _path_dot_mat: StandardMaterial3D
var _path_dest_mat: StandardMaterial3D

var _facing_root: Node3D
var _facing_markers: Dictionary = {} # unit_id -> MeshInstance3D
var _facing_chevron_mesh: ArrayMesh
var _facing_mat_enemy: StandardMaterial3D
var _facing_mat_hero: StandardMaterial3D
var _cinematic_hidden: bool = false
var show_base_grid: bool = true
var _rendered_states: PackedInt32Array = PackedInt32Array() # 实际送进着色器的状态（无头模式读不回 MultiMesh 自定义数据）

var _elapsed: float = 0.0


func _ready() -> void:
	_build_tile_multimesh()
	_build_path_visuals()
	_build_facing_assets()
	clear_all_tiles()


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	if _tiles_mat != null:
		_tiles_mat.set_shader_parameter("anim_time", _elapsed)
	if _path_dest_marker != null and _path_dest_marker.visible:
		var s := 1.0 + 0.07 * sin(_elapsed * 5.2)
		_path_dest_marker.scale = Vector3(s, 1.0, s)


func sync_atmosphere(is_dusk: bool, snow_amt: float) -> void:
	if _tiles_mat != null:
		_tiles_mat.set_shader_parameter("is_dusk", 1.0 if is_dusk else 0.0)
		_tiles_mat.set_shader_parameter("snow_amount", snow_amt)


static func cell_index(cell: Vector2i) -> int:
	return cell.y * BattleStage.COLS + cell.x


static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


# Raycast mouse screen coordinate onto horizontal arena plane Y = GRID_Y
func pick_cell_from_camera(cam: Camera3D, screen_pos: Vector2) -> Vector2i:
	if cam == null:
		return INVALID_CELL
	var ray_orig := cam.project_ray_origin(screen_pos)
	var ray_dir := cam.project_ray_normal(screen_pos)
	if absf(ray_dir.y) < 0.0001:
		return INVALID_CELL
	var t := (BattleStage.GRID_Y - ray_orig.y) / ray_dir.y
	if t <= 0.0:
		return INVALID_CELL
	var hit := ray_orig + ray_dir * t
	var cell := BattleStage.world_to_grid(hit)
	if not BattleStage.is_in_bounds(cell):
		return INVALID_CELL
	# Confirm hit actually lies within cell bounds (prevents selecting edge cell far outside arena)
	var center := BattleStage.grid_to_world(cell)
	var half := BattleStage.CELL_SIZE * 0.5
	if absf(hit.x - center.x) > half or absf(hit.z - center.z) > half:
		return INVALID_CELL
	return cell


const PRESSED_COST := 3 # 从敌人贴身的格子走开要几点行动力（走进去还是 1 点）


# 能走到的格子。pressed 是被敌人贴身盯着的格子，从那里走开要 PRESSED_COST 点；有人的格子穿不过去
func compute_reachable_cells(start: Vector2i, max_steps: int, occupied: Dictionary, pressed: Dictionary = {}) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if max_steps <= 0 or not BattleStage.is_in_bounds(start):
		return result

	var dist := {start: 0}
	var rings: Array[Array] = [] # 第 i 圈是花 i 点能到的格子，一圈圈往外算
	for i in range(max_steps + 1):
		rings.append([])
	rings[0].append(start)
	for d in range(max_steps + 1):
		for cur: Vector2i in rings[d]:
			if int(dist[cur]) != d: # 后来找到更省的走法，已经算过了
				continue
			if cur != start:
				result.append(cur)
			var nd := d + (PRESSED_COST if pressed.has(cur) else 1)
			if nd > max_steps:
				continue
			for step_dir in CARDINAL_DIRS:
				var nxt := cur + step_dir
				if not BattleStage.is_in_bounds(nxt) or occupied.has(nxt) or int(dist.get(nxt, 999999)) <= nd:
					continue
				dist[nxt] = nd
				rings[nd].append(nxt)
	return result


# Shortest A* path from start to goal avoiding all occupied cells (returns Array[Vector2i] starting with first step, ending at goal)
func find_astar_path(start: Vector2i, goal: Vector2i, occupied: Dictionary, max_steps: int = 99, pressed: Dictionary = {}) -> Array[Vector2i]:
	if start == goal:
		return []
	if not BattleStage.is_in_bounds(start) or not BattleStage.is_in_bounds(goal):
		return []
	if occupied.has(goal):
		return []

	var open: Array[Vector2i] = [start]
	var came_from := {}
	var g_score := {start: 0}
	var f_score := {start: manhattan(start, goal)}
	var closed := {}

	while not open.is_empty():
		var best_idx := 0
		var best_f: int = int(f_score.get(open[0], 999999))
		for i in range(1, open.size()):
			var fi: int = int(f_score.get(open[i], 999999))
			if fi < best_f:
				best_f = fi
				best_idx = i

		var cur := open[best_idx]
		open.remove_at(best_idx)

		if cur == goal:
			var path: Array[Vector2i] = []
			var node := goal
			while node != start:
				path.append(node)
				node = came_from[node]
			path.reverse()
			return path if int(g_score[goal]) <= max_steps else ([] as Array[Vector2i])

		closed[cur] = true
		var cur_g: int = int(g_score[cur])
		if cur_g >= max_steps:
			continue

		for step_dir in CARDINAL_DIRS:
			var nxt := cur + step_dir
			if not BattleStage.is_in_bounds(nxt) or closed.has(nxt):
				continue
			if occupied.has(nxt):
				continue
			var cand_g := cur_g + (PRESSED_COST if pressed.has(cur) else 1)
			if cand_g < int(g_score.get(nxt, 999999)):
				came_from[nxt] = cur
				g_score[nxt] = cand_g
				f_score[nxt] = cand_g + manhattan(nxt, goal)
				if not open.has(nxt):
					open.append(nxt)

	return []


func clear_all_tiles() -> void:
	var total := BattleStage.COLS * BattleStage.ROWS
	_tile_states.resize(total)
	_tile_seeds.resize(total)
	_tile_states.fill(TileState.HIDDEN)
	_tile_seeds.fill(0.0)
	_hovered_cell = INVALID_CELL
	_flush_tiles()
	clear_path_preview()


func set_tiles(tile_map: Dictionary, origin_cell: Vector2i = Vector2i(0, 0), hovered: Vector2i = INVALID_CELL) -> void:
	var total := BattleStage.COLS * BattleStage.ROWS
	if _tile_states.size() != total:
		_tile_states.resize(total)
		_tile_seeds.resize(total)
	_tile_states.fill(TileState.HIDDEN)
	_tile_seeds.fill(0.0)
	_hovered_cell = hovered

	for cell_var in tile_map.keys():
		var cell: Vector2i = cell_var
		if not BattleStage.is_in_bounds(cell):
			continue
		var idx := cell_index(cell)
		_tile_states[idx] = int(tile_map[cell])
		_tile_seeds[idx] = float(manhattan(cell, origin_cell))
	_flush_tiles()


func set_hovered_cell(cell: Vector2i) -> void:
	if _hovered_cell == cell:
		return
	_hovered_cell = cell
	_flush_tiles()


func get_tile_state(cell: Vector2i) -> int:
	if not BattleStage.is_in_bounds(cell):
		return TileState.HIDDEN
	var idx := cell_index(cell)
	if idx < 0 or idx >= _tile_states.size():
		return TileState.HIDDEN
	return _tile_states[idx]


func set_base_grid_visible(enabled: bool) -> void:
	show_base_grid = enabled
	_flush_tiles()


## 门禁用：读回某格实际送进着色器的状态（底格是 6）
func get_rendered_tile_state(cell: Vector2i) -> int:
	var idx := cell_index(cell)
	if not BattleStage.is_in_bounds(cell) or idx >= _rendered_states.size():
		return 0
	return _rendered_states[idx]


func get_tiles_material() -> ShaderMaterial:
	return _tiles_mat


func set_cinematic_hidden(hidden: bool) -> void:
	_cinematic_hidden = hidden
	if _tiles_mm != null:
		_tiles_mm.visible = not hidden
	if _path_root != null:
		_path_root.visible = not hidden
	if _facing_root != null:
		_facing_root.visible = not hidden


func is_cinematic_hidden() -> bool:
	return _cinematic_hidden


func get_visible_tile_count(filter_state: int = -1) -> int:
	if _cinematic_hidden:
		return 0
	var cnt := 0
	for s in _tile_states:
		if filter_state < 0:
			if s != TileState.HIDDEN:
				cnt += 1
		elif s == filter_state:
			cnt += 1
	return cnt


func show_path_preview(start_cell: Vector2i, path: Array[Vector2i], is_qinggong: bool = false) -> void:
	clear_path_preview()
	if path.is_empty():
		return

	var dot_col := Color(0.70, 0.98, 1.00, 0.94) if is_qinggong else Color(0.86, 0.96, 1.00, 0.92)
	_path_dot_mat.albedo_color = dot_col
	_path_dest_mat.albedo_color = Color(0.62, 0.98, 1.00, 0.96) if is_qinggong else Color(0.95, 0.98, 1.00, 0.96)

	# Build dense luminous stepping stones between consecutive cells along A* path
	var pts: Array[Vector3] = []
	var prev_w := BattleStage.grid_to_world(start_cell)
	for step_idx in range(path.size()):
		var cur_w := BattleStage.grid_to_world(path[step_idx])
		if is_qinggong and step_idx == 0 and path.size() == 1:
			# Curved leap dots from start to destination
			for sub in [0.22, 0.44, 0.66, 0.84]:
				var p := prev_w.lerp(cur_w, sub)
				p.y = PATH_Y + sin(sub * PI) * 0.22
				pts.append(p)
		else:
			var mid := prev_w.lerp(cur_w, 0.50)
			mid.y = PATH_Y
			pts.append(mid)
			if step_idx < path.size() - 1:
				pts.append(Vector3(cur_w.x, PATH_Y, cur_w.z))
		prev_w = cur_w

	for i in range(pts.size()):
		if i >= _path_dots.size():
			_path_dots.append(_spawn_path_dot(i))
		var dot := _path_dots[i]
		dot.position = pts[i]
		dot.visible = true

	var dest_w := BattleStage.grid_to_world(path[path.size() - 1])
	_path_dest_marker.position = Vector3(dest_w.x, PATH_Y + 0.002, dest_w.z)
	_path_dest_marker.visible = true


func clear_path_preview() -> void:
	for d in _path_dots:
		if is_instance_valid(d):
			d.visible = false
	if _path_dest_marker != null:
		_path_dest_marker.visible = false


func get_visible_path_dot_count() -> int:
	if _cinematic_hidden:
		return 0
	var c := 0
	for d in _path_dots:
		if is_instance_valid(d) and d.visible:
			c += 1
	return c


# Update pale-gold facing chevron markers under all living units (strictly aligned with grid facing_dir!)
func sync_unit_facing_markers(units: Array) -> void:
	var active_ids := {}
	for u in units:
		if u == null or not u.is_alive:
			continue
		var uid: String = u.unit_id
		active_ids[uid] = true
		var marker: MeshInstance3D = _facing_markers.get(uid)
		if marker == null:
			marker = MeshInstance3D.new()
			marker.name = "FacingChevron_" + uid
			marker.mesh = _facing_chevron_mesh
			marker.material_override = _facing_mat_hero if u.is_friend() else _facing_mat_enemy
			marker.layers = WaterSystem.LAYER_MAIN_ONLY
			marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_facing_root.add_child(marker)
			_facing_markers[uid] = marker

		var wp := BattleStage.grid_to_world(u.grid_cell)
		var fdir: Vector2i = u.facing_dir
		# Place pale-gold chevron right at the front edge of the unit's tile pointing outward along facing_dir
		var yaw_deg := _facing_dir_to_yaw_deg(fdir)
		marker.position = Vector3(wp.x + float(fdir.x) * 0.39, FACING_Y, wp.z + float(fdir.y) * 0.39)
		marker.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
		marker.visible = true

	for uid in _facing_markers.keys():
		if not active_ids.has(uid):
			var m: MeshInstance3D = _facing_markers[uid]
			if is_instance_valid(m):
				m.visible = false


static func _facing_dir_to_yaw_deg(d: Vector2i) -> float:
	# Chevron mesh tip points along local +Z
	if d == Vector2i(0, 1):
		return 0.0
	if d == Vector2i(1, 0):
		return 90.0
	if d == Vector2i(0, -1):
		return 180.0
	if d == Vector2i(-1, 0):
		return -90.0
	return 0.0


## 野外棋盘的常驻底格只画细线，不填色
func set_line_only(on: bool) -> void:
	_tiles_mat.set_shader_parameter("base_line_only", 1.0 if on else 0.0)


func _build_tile_multimesh() -> void:
	var total := BattleStage.COLS * BattleStage.ROWS
	_tile_states.resize(total)
	_tile_seeds.resize(total)
	_tile_states.fill(TileState.HIDDEN)
	_tile_seeds.fill(0.0)

	var quad := QuadMesh.new()
	quad.size = Vector2(BattleStage.CELL_SIZE, BattleStage.CELL_SIZE)

	_tiles_mat = ShaderMaterial.new()
	_tiles_mat.shader = load("res://shaders/battle_grid.gdshader") as Shader
	_tiles_mat.render_priority = 0
	# 显式写入半透明参数，门禁和运行时都能读到
	_tiles_mat.set_shader_parameter("fill_scale", 0.72)
	_tiles_mat.set_shader_parameter("base_fill_alpha", 0.035)
	_tiles_mat.set_shader_parameter("base_rim_alpha", 0.24)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = total

	var rot_x := Basis(Vector3.RIGHT, -PI * 0.5)
	for r in range(BattleStage.ROWS):
		for c in range(BattleStage.COLS):
			var cell := Vector2i(c, r)
			var idx := cell_index(cell)
			var w := BattleStage.grid_to_world(cell)
			w.y = TILE_Y
			mm.set_instance_transform(idx, Transform3D(rot_x, w))
			mm.set_instance_custom_data(idx, Color(0.0, 0.0, 0.0, 0.0))

	_tiles_mm = MultiMeshInstance3D.new()
	_tiles_mm.name = "BattleGridTiles"
	_tiles_mm.multimesh = mm
	_tiles_mm.material_override = _tiles_mat
	_tiles_mm.layers = WaterSystem.LAYER_MAIN_ONLY
	_tiles_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tiles_mm)


func _flush_tiles() -> void:
	if _tiles_mm == null or _tiles_mm.multimesh == null:
		return
	var mm := _tiles_mm.multimesh
	_rendered_states.resize(BattleStage.COLS * BattleStage.ROWS)
	for r in range(BattleStage.ROWS):
		for c in range(BattleStage.COLS):
			var cell := Vector2i(c, r)
			var idx := cell_index(cell)
			var st := _tile_states[idx]
			if st == TileState.HIDDEN:
				if show_base_grid:
					mm.set_instance_custom_data(idx, Color(float(TileState.BASE_OUTLINE), 0.0, 0.0, 1.0))
					_rendered_states[idx] = TileState.BASE_OUTLINE
				else:
					mm.set_instance_custom_data(idx, Color(0.0, 0.0, 0.0, 0.0))
					_rendered_states[idx] = TileState.HIDDEN
			else:
				var hov := 1.0 if cell == _hovered_cell else 0.0
				mm.set_instance_custom_data(idx, Color(float(st), hov, _tile_seeds[idx], 1.0))
				_rendered_states[idx] = st


func _build_path_visuals() -> void:
	_path_root = Node3D.new()
	_path_root.name = "AStarPathPreview"
	add_child(_path_root)

	_path_dot_mat = StandardMaterial3D.new()
	_path_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_path_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_path_dot_mat.albedo_color = Color(0.88, 0.96, 1.00, 0.92)
	_path_dot_mat.no_depth_test = false
	_path_dot_mat.render_priority = 2

	_path_dest_mat = StandardMaterial3D.new()
	_path_dest_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_path_dest_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_path_dest_mat.albedo_color = Color(0.95, 0.99, 1.00, 0.96)
	_path_dest_mat.render_priority = 3

	for i in range(16):
		_path_dots.append(_spawn_path_dot(i))

	# Crisp diamond destination reticle on hovered destination tile
	_path_dest_marker = MeshInstance3D.new()
	_path_dest_marker.name = "PathDestReticle"
	_path_dest_marker.mesh = _build_diamond_ring_mesh(0.21, 0.31)
	_path_dest_marker.material_override = _path_dest_mat
	_path_dest_marker.layers = WaterSystem.LAYER_MAIN_ONLY
	_path_dest_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_path_dest_marker.visible = false
	_path_root.add_child(_path_dest_marker)


func _spawn_path_dot(idx: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "PathDot_%02d" % idx
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	mi.mesh = q
	mi.material_override = _path_dot_mat
	mi.rotation_degrees = Vector3(-90.0, 45.0, 0.0) # Crisp luminous diamond stepping stone!
	mi.layers = WaterSystem.LAYER_MAIN_ONLY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	_path_root.add_child(mi)
	return mi


func _build_facing_assets() -> void:
	_facing_root = Node3D.new()
	_facing_root.name = "UnitFacingMarkers"
	add_child(_facing_root)

	_facing_chevron_mesh = _build_chevron_mesh()

	_facing_mat_enemy = StandardMaterial3D.new()
	_facing_mat_enemy.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_facing_mat_enemy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_facing_mat_enemy.cull_mode = BaseMaterial3D.CULL_DISABLED
	_facing_mat_enemy.albedo_color = Color(0.98, 0.85, 0.44, 0.90) # Warm pale-gold triangle chevron
	_facing_mat_enemy.render_priority = 2

	_facing_mat_hero = StandardMaterial3D.new()
	_facing_mat_hero.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_facing_mat_hero.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_facing_mat_hero.cull_mode = BaseMaterial3D.CULL_DISABLED
	_facing_mat_hero.albedo_color = Color(0.74, 0.96, 1.00, 0.80) # Subtle jade-white chevron under hero
	_facing_mat_hero.render_priority = 2


func _build_chevron_mesh() -> ArrayMesh:
	# Sleek classical arrowhead pointing toward +Z
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.0, 0.0, 0.17)
	var left := Vector3(-0.14, 0.0, -0.05)
	var right := Vector3(0.14, 0.0, -0.05)
	var notch := Vector3(0.0, 0.0, 0.02)

	st.set_normal(Vector3.UP)
	st.add_vertex(tip); st.add_vertex(right); st.add_vertex(notch)
	st.add_vertex(tip); st.add_vertex(notch); st.add_vertex(left)
	return st.commit()


func _build_diamond_ring_mesh(inner_r: float, outer_r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirs := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]
	for i in range(4):
		var d0: Vector3 = dirs[i]
		var d1: Vector3 = dirs[(i + 1) % 4]
		var i0 := d0 * inner_r
		var o0 := d0 * outer_r
		var i1 := d1 * inner_r
		var o1 := d1 * outer_r
		st.set_normal(Vector3.UP)
		st.add_vertex(i0); st.add_vertex(o0); st.add_vertex(o1)
		st.add_vertex(i0); st.add_vertex(o1); st.add_vertex(i1)
	return st.commit()
