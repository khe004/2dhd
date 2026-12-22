"""洛阳西坊与夜间暗市（任务 #21）模块化 3D 资产建模脚本（Blender 5.3 无头）。

运行：
  /opt/homebrew/bin/blender --background --factory-startup --python assets_build/21_luoyang_west/build_west_quarter.py
导出未压缩 Y-up GLB 到 demos/godot-cuihu/assets/models/（并备份到 assets_build/21_luoyang_west/exports/）。

严格遵守项目约定：
- 引擎坐标输入（Y 上、+Z 朝南/朝默认相机），原点位于占地底面中心。
- UV 一律按 0.0175 m/px 投影（hb.box_uv）；匾额整张贴图按实物尺寸 × 57 px/m 生成。
- 发光材质命名包含 lattice_emissive / lantern_emissive / ghost_lantern_emissive，便于 GlbLoader 与 RegionLuoyangCity 昼夜联动。
"""
from __future__ import annotations

import os
import shutil
import sys

import bmesh
import bpy

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "hd2d", "blender"))
import hd2d_blender as hb  # noqa: E402

TEX_BASE = os.path.join(REPO, "assets_build", "12_luoyang", "textures")
TEX_WEST = os.path.join(REPO, "assets_build", "21_luoyang_west", "textures")
OUT_EXPORTS = os.path.join(REPO, "assets_build", "21_luoyang_west", "exports")
GODOT_MODELS = os.path.join(REPO, "demos", "godot-cuihu", "assets", "models")

MAT_SPECS = {
    "earth": ("ly_rammed_earth_wall", TEX_BASE, "ly_rammed_earth", {}),
    "brick": ("ly_grey_brick_wall", TEX_BASE, "ly_grey_brick", {"roughness": 0.88}),
    "tile": ("ly_roof_tile", TEX_BASE, "ly_grey_tile", {"roughness": 0.72}),
    "red": ("ly_red_lacquer_wood", TEX_BASE, "ly_red_lacquer", {}),
    "wood": ("ly_dark_wood", TEX_BASE, "ly_dark_wood", {}),
    "stone": ("ly_stone_base", TEX_BASE, "ly_stone", {}),
    "plaster": ("ly_plaster_wall", TEX_BASE, "ly_plaster", {}),
    "door_red": ("ly_door_red_wood", TEX_BASE, "ly_door_red", {}),
    "cloth": ("ly_cloth", TEX_BASE, "ly_cloth", {}),
    "lattice": ("ly_lattice_emissive", TEX_BASE, "ly_lattice_emissive", {"emission_strength": 0.0}),
    "lantern": ("ly_lantern_emissive", TEX_BASE, "ly_lantern_emissive", {"emission_strength": 0.4}),
    "bluestone": ("ly_west_bluestone_paving", TEX_WEST, "ly_west_bluestone", {"roughness": 0.82}),
    "dark_door": ("ly_west_dark_door_wood", TEX_WEST, "ly_west_dark_door", {"roughness": 0.68}),
    "ghost_lantern": ("ly_west_ghost_lantern_emissive", TEX_WEST, "ly_west_ghost_lantern_emissive", {"emission_strength": 0.0}),
    "bark": ("ly_west_tree_bark", TEX_WEST, "ly_west_bark", {"roughness": 0.92}),
}


def img_size(tdir: str, prefix: str) -> tuple[int, int]:
    img = bpy.data.images.load(os.path.join(tdir, f"{prefix}_albedo.png"), check_existing=True)
    return img.size[0], img.size[1]


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_foliage_mat():
    name = "ly_west_foliage_leaves"
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.88
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(os.path.join(TEX_WEST, "ly_west_foliage_albedo.png"), check_existing=True)
    img.colorspace_settings.name = "sRGB"
    tex.image = img
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mat.use_backface_culling = False
    return mat


class Kit:
    def __init__(self, name: str, slots: list[str]):
        self.name = name
        self.bm = bmesh.new()
        self.uv = hb.ensure_uv(self.bm)
        self.slots = list(slots)
        self.mats = [self._mat(s) for s in self.slots]

    def _mat(self, slot: str):
        if slot.startswith("plaque:"):
            prefix = slot.split(":", 1)[1]
            tdir = TEX_WEST if prefix.startswith("ly_west_") else TEX_BASE
            return hb.pixel_pbr_material(prefix, tdir, prefix, roughness=0.62, emission_strength=0.35)
        if slot == "foliage":
            return make_foliage_mat()
        mname, tdir, prefix, kw = MAT_SPECS[slot]
        existing = bpy.data.materials.get(mname)
        if existing is not None:
            return existing
        return hb.pixel_pbr_material(mname, tdir, prefix, **kw)

    def idx(self, slot: str) -> int:
        return self.slots.index(slot)

    def tw(self, slot: str) -> int:
        if slot == "foliage":
            return 32
        _, tdir, prefix, _ = MAT_SPECS[slot]
        return img_size(tdir, prefix)[0]

    def box(self, slot, x0, x1, y0, y1, z0, z1):
        return hb.add_box_eng(self.bm, x0, x1, y0, y1, z0, z1, self.idx(slot), self.uv, self.tw(slot))

    def hexa(self, slot, pts):
        vs = [self.bm.verts.new(hb.v_eng(*p)) for p in pts]
        quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        faces = []
        for q in quads:
            try:
                faces.append(self.bm.faces.new([vs[i] for i in q]))
            except ValueError:
                pass
        for f in faces:
            f.material_index = self.idx(slot)
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)
        hb.box_uv(faces, self.uv, self.tw(slot))
        return faces

    def column(self, slot, cx, cz, r, y0, y1, seg=8):
        hb.add_lathe_eng(self.bm, [(r, y0), (r, y1)], seg, cx, cz, self.idx(slot), self.uv, self.tw(slot))

    def lantern(self, cx, y_top, cz, slot="lantern", scale=1.0):
        s = scale
        prof = [
            (0.05 * s, y_top - 0.58 * s),
            (0.16 * s, y_top - 0.48 * s),
            (0.20 * s, y_top - 0.34 * s),
            (0.16 * s, y_top - 0.19 * s),
            (0.05 * s, y_top - 0.09 * s),
        ]
        hb.add_lathe_eng(self.bm, prof, 10, cx, cz, self.idx(slot), self.uv, 32)
        self.box("wood", cx - 0.015, cx + 0.015, y_top - 0.09 * s, y_top, cz - 0.015, cz + 0.015)

    def plaque(self, slot, cx, cy, z, w, h, depth=0.06):
        self.box("wood", cx - w / 2 - 0.05, cx + w / 2 + 0.05, cy - h / 2 - 0.05, cy + h / 2 + 0.05, z - depth, z)
        zf = z + 0.018
        vs = [
            self.bm.verts.new(hb.v_eng(x, y, zf))
            for x, y in (
                (cx - w / 2, cy - h / 2),
                (cx + w / 2, cy - h / 2),
                (cx + w / 2, cy + h / 2),
                (cx - w / 2, cy + h / 2),
            )
        ]
        f = self.bm.faces.new(vs)
        f.material_index = self.idx(slot)
        f.normal_update()
        if f.normal.y > 0:
            f.normal_flip()
        uvs = {vs[0]: (0, 0), vs[1]: (1, 0), vs[2]: (1, 1), vs[3]: (0, 1)}
        for loop in f.loops:
            loop[self.uv].uv = uvs[loop.vert]

    def roof(self, x0, x1, z_back, z_front, y_eave, y_ridge, over=0.45, thick=0.14, flare=0.18):
        zc = (z_back + z_front) / 2
        xa, xb = x0 - over, x1 + over
        zf, zb = z_front + over, z_back - over
        ye = y_eave - over * (y_ridge - y_eave) / max(0.01, (z_front - zc))
        for zs, ze in ((zf, zc), (zb, zc)):
            self.hexa(
                "tile",
                [
                    (xa, ye - thick, zs), (xb, ye - thick, zs), (xa, y_ridge - thick, ze), (xb, y_ridge - thick, ze),
                    (xa, ye, zs), (xb, ye, zs), (xa, y_ridge, ze), (xb, y_ridge, ze),
                ],
            )
        self.box("tile", xa - 0.04, xb + 0.04, y_ridge - 0.04, y_ridge + 0.14, zc - 0.11, zc + 0.11)
        for x in (xa - 0.04, xb + 0.04):
            sgn = -1 if x < 0 else 1
            self.box("tile", x - 0.10 * (sgn < 0), x + 0.10 * (sgn > 0), y_ridge, y_ridge + 0.28, zc - 0.09, zc + 0.09)
        if flare > 0.01:
            for xs in (xa, xb):
                for zs in (zf, zb):
                    dx = -1 if xs == xa else 1
                    dz = 1 if zs == zf else -1
                    x_in, x_out = xs - dx * 0.45, xs + dx * 0.16
                    z_in, z_out = zs - dz * 0.45, zs + dz * 0.16
                    self.hexa(
                        "tile",
                        [
                            (x_in, ye - thick, z_in), (x_out, ye + flare - thick, z_in),
                            (x_in, ye - thick, z_out), (x_out, ye + flare - thick, z_out),
                            (x_in, ye, z_in), (x_out, ye + flare, z_in),
                            (x_in, ye, z_out), (x_out, ye + flare, z_out),
                        ],
                    )

    def quad_card(self, slot, pts_4):
        vs = [self.bm.verts.new(hb.v_eng(*p)) for p in pts_4]
        f = self.bm.faces.new(vs)
        f.material_index = self.idx(slot)
        uvs = {vs[0]: (0, 0), vs[1]: (1, 0), vs[2]: (1, 1), vs[3]: (0, 1)}
        for loop in f.loops:
            loop[self.uv].uv = uvs[loop.vert]
        return f

    def finish(self):
        obj = hb.bmesh_to_object(self.bm, self.name, self.mats)
        # Ensure plaque front faces strictly point outward (Blender -Y = engine +Z)
        for p in obj.data.polygons:
            if p.material_index < len(self.slots) and self.slots[p.material_index].startswith("plaque:"):
                if p.normal.y > 0.5:
                    p.flip()
        obj.data.update()
        return obj


def export_one(obj, fname: str) -> None:
    os.makedirs(OUT_EXPORTS, exist_ok=True)
    os.makedirs(GODOT_MODELS, exist_ok=True)
    for o in bpy.context.scene.objects:
        o.select_set(o == obj)
    bpy.context.view_layer.objects.active = obj
    out_path = os.path.join(OUT_EXPORTS, fname)
    hb.export_glb(out_path, selected_only=True)
    shutil.copy2(out_path, os.path.join(GODOT_MODELS, fname))
    print("exported:", fname)


# 1. 西大街与偏巷青石板地坪（无缝衔接中央广场 x=-15.0，顶面 y=0.002，零重叠）
def build_west_ground():
    k = Kit("ly_west_ground", ["bluestone", "stone"])
    # 西大街主路 x ∈ [-47.8, -15.0], z ∈ [-3.2, 3.8]
    k.box("bluestone", -47.8, -15.0, -0.18, 0.002, -3.2, 3.8)
    # 路缘青灰条石
    k.box("stone", -47.8, -15.0, -0.08, 0.09, 3.55, 3.92)
    k.box("stone", -47.8, -38.8, -0.08, 0.09, -3.35, -2.95)
    k.box("stone", -34.8, -15.0, -0.08, 0.09, -3.35, -2.95)
    # 偏巷青石板 x ∈ [-39.0, -34.6], z ∈ [-28.0, -3.1]
    k.box("bluestone", -39.0, -34.6, -0.18, 0.002, -28.0, -3.1)
    k.box("stone", -39.25, -38.85, -0.08, 0.09, -28.0, -3.1)
    k.box("stone", -34.75, -34.35, -0.08, 0.09, -28.0, -3.1)
    # 暗市门前小石坪台阶
    k.box("stone", -38.8, -34.8, 0.0, 0.06, -28.2, -26.2)
    return k.finish()


# 2. 西坊老当铺（街北侧，正立面朝南 +Z）
def build_west_pawnshop():
    k = Kit("ly_west_pawnshop", ["stone", "brick", "earth", "wood", "red", "tile", "lattice", "lantern", "plaque:ly_west_plaque_pawn"])
    W, D = 6.2, 4.6
    # 台基
    k.box("stone", -W / 2 - 0.15, W / 2 + 0.15, 0.0, 0.28, -D / 2, D / 2 + 0.35)
    # 一层青砖墙 + 二层夯土墙
    k.box("brick", -W / 2, W / 2, 0.28, 3.05, -D / 2, D / 2)
    k.box("earth", -W / 2 + 0.05, W / 2 - 0.05, 3.05, 5.25, -D / 2 + 0.05, D / 2 - 0.15)
    # 门前高柜窗栅 + 两扇夜亮暖黄格栅窗
    k.box("wood", -2.35, -0.75, 0.95, 2.35, D / 2 - 0.04, D / 2 + 0.10)
    k.box("lattice", -2.20, -0.90, 1.12, 2.22, D / 2 + 0.04, D / 2 + 0.11)
    # 当铺木栅栏
    for bx in (-2.00, -1.70, -1.40, -1.10):
        k.box("wood", bx - 0.03, bx + 0.03, 1.10, 2.25, D / 2 + 0.11, D / 2 + 0.15)
    # 东侧入口木门
    k.box("red", 0.55, 2.25, 0.28, 2.55, D / 2 - 0.02, D / 2 + 0.10)
    k.box("wood", 0.70, 2.10, 0.28, 2.38, D / 2 + 0.04, D / 2 + 0.12)
    # 二层三扇暖黄格栅窗
    for wx in (-1.9, 0.0, 1.9):
        k.box("wood", wx - 0.62, wx + 0.62, 3.55, 4.68, D / 2 - 0.16, D / 2 - 0.06)
        k.box("lattice", wx - 0.50, wx + 0.50, 3.68, 4.55, D / 2 - 0.08, D / 2 - 0.03)
    # 挑檐 + 匾额 + 一对灯笼
    k.roof(-W / 2, W / 2, D / 2 - 0.35, D / 2 + 0.65, 2.86, 3.22, over=0.28, thick=0.10, flare=0.10)
    k.plaque("plaque:ly_west_plaque_pawn", 0.0, 2.98, D / 2 + 0.74, 1.26, 0.42)
    k.column("red", -2.85, D / 2 + 0.25, 0.12, 0.28, 2.86)
    k.column("red", 2.85, D / 2 + 0.25, 0.12, 0.28, 2.86)
    k.lantern(-2.15, 2.68, D / 2 + 0.58, "lantern", 0.92)
    k.lantern(2.15, 2.68, D / 2 + 0.58, "lantern", 0.92)
    # 主屋顶
    k.roof(-W / 2, W / 2, -D / 2, D / 2 - 0.15, 5.20, 6.45, over=0.50, thick=0.14, flare=0.20)
    return k.finish()


# 3. 西坊杂货铺（街北侧，正立面朝南 +Z）
def build_west_grocer():
    k = Kit("ly_west_grocer", ["stone", "plaster", "wood", "cloth", "tile", "lattice", "lantern", "plaque:ly_west_plaque_grocer"])
    W, D = 5.8, 4.4
    k.box("stone", -W / 2 - 0.12, W / 2 + 0.12, 0.0, 0.22, -D / 2, D / 2 + 0.35)
    k.box("plaster", -W / 2, W / 2, 0.22, 2.88, -D / 2, D / 2)
    # 敞开木质铺面柜台 + 后墙暖窗格
    k.box("wood", -2.4, 2.4, 0.22, 0.95, D / 2 - 0.05, D / 2 + 0.28)
    for px in (-2.55, -0.85, 0.85, 2.55):
        k.box("wood", px - 0.10, px + 0.10, 0.22, 2.85, D / 2 + 0.02, D / 2 + 0.22)
    k.box("lattice", -2.25, -1.05, 1.15, 2.28, D / 2 + 0.00, D / 2 + 0.06)
    k.box("lattice", -0.60, 0.60, 1.15, 2.28, D / 2 + 0.00, D / 2 + 0.06)
    k.box("lattice", 1.05, 2.25, 1.15, 2.28, D / 2 + 0.00, D / 2 + 0.06)
    # 铺前倾斜布棚 + 匾额 + 红灯笼
    k.hexa(
        "cloth",
        [
            (-2.65, 2.22, D / 2 + 1.05), (2.65, 2.22, D / 2 + 1.05),
            (-2.65, 2.75, D / 2 + 0.05), (2.65, 2.75, D / 2 + 0.05),
            (-2.65, 2.28, D / 2 + 1.05), (2.65, 2.28, D / 2 + 1.05),
            (-2.65, 2.81, D / 2 + 0.05), (2.65, 2.81, D / 2 + 0.05),
        ],
    )
    k.box("wood", -2.55, -2.45, 0.22, 2.24, D / 2 + 0.92, D / 2 + 1.02)
    k.box("wood", 2.45, 2.55, 0.22, 2.24, D / 2 + 0.92, D / 2 + 1.02)
    k.plaque("plaque:ly_west_plaque_grocer", 0.0, 2.72, D / 2 + 0.62, 1.40, 0.42)
    k.lantern(-1.95, 2.32, D / 2 + 0.95, "lantern", 0.85)
    k.lantern(1.95, 2.32, D / 2 + 0.95, "lantern", 0.85)
    # 二层阁楼小窗
    k.box("plaster", -W / 2 + 0.08, W / 2 - 0.08, 2.88, 4.15, -D / 2 + 0.1, D / 2 - 0.15)
    for wx in (-1.35, 1.35):
        k.box("wood", wx - 0.50, wx + 0.50, 3.15, 3.88, D / 2 - 0.16, D / 2 - 0.07)
        k.box("lattice", wx - 0.40, wx + 0.40, 3.24, 3.79, D / 2 - 0.08, D / 2 - 0.04)
    k.roof(-W / 2, W / 2, -D / 2, D / 2, 4.10, 5.25, over=0.46, thick=0.13, flare=0.16)
    return k.finish()


# 4. 西坊民居院门（街北侧西端，青砖院墙 + 朱木院门 + 抱鼓石 + 侧窗 + 灯笼）
def build_west_courtyard_gate():
    k = Kit("ly_west_courtyard_gate", ["stone", "brick", "earth", "wood", "door_red", "tile", "lattice", "lantern"])
    W = 5.4
    k.box("stone", -W / 2, W / 2, 0.0, 0.35, -0.35, 0.35)
    # 两侧青砖院墙
    for xa, xb in ((-W / 2, -1.15), (1.15, W / 2)):
        k.box("brick", xa, xb, 0.35, 2.65, -0.26, 0.26)
        k.roof(xa, xb, -0.30, 0.30, 2.68, 2.98, over=0.15, thick=0.09, flare=0.0)
    # 墙上漏窗/暖黄格栅小窗
    k.box("wood", -2.25, -1.45, 1.30, 2.12, 0.22, 0.30)
    k.box("lattice", -2.14, -1.56, 1.40, 2.02, 0.28, 0.32)
    k.box("wood", 1.45, 2.25, 1.30, 2.12, 0.22, 0.30)
    k.box("lattice", 1.56, 2.14, 1.40, 2.02, 0.28, 0.32)
    # 正中门楼 + 抱鼓石
    k.box("stone", -1.35, 1.35, 0.0, 0.26, -0.60, 0.72)
    k.box("stone", -1.10, -0.78, 0.26, 0.78, 0.38, 0.70)
    k.box("stone", 0.78, 1.10, 0.26, 0.78, 0.38, 0.70)
    k.box("wood", -1.20, -0.95, 0.26, 3.05, -0.26, 0.26)
    k.box("wood", 0.95, 1.20, 0.26, 3.05, -0.26, 0.26)
    k.box("door_red", -0.95, 0.95, 0.26, 2.65, -0.06, 0.08)
    k.box("wood", -1.28, 1.28, 2.65, 3.08, -0.35, 0.35)
    k.roof(-1.35, 1.35, -0.60, 0.65, 3.12, 3.85, over=0.35, thick=0.12, flare=0.16)
    k.lantern(-1.05, 2.65, 0.56, "lantern", 0.78)
    k.lantern(1.05, 2.65, 0.56, "lantern", 0.78)
    # 墙后民居矮檐露出层次
    k.box("earth", -2.35, 2.35, 0.0, 3.35, -4.4, -1.6)
    k.box("lattice", -0.75, 0.75, 1.70, 2.55, -1.62, -1.56)
    k.roof(-2.45, 2.45, -4.5, -1.5, 3.30, 4.45, over=0.36, thick=0.12, flare=0.12)
    return k.finish()


# 5. 偏巷石拱牌门（跨偏巷入口，内净宽 3.4 m）
def build_west_lane_arch():
    k = Kit("ly_west_lane_arch", ["stone", "brick", "wood", "tile", "lantern", "plaque:ly_west_plaque_lane"])
    # 左右厚石墩
    for sgn in (-1, 1):
        xa, xb = sorted((sgn * 1.72, sgn * 2.55))
        k.box("stone", xa, xb, 0.0, 0.65, -0.58, 0.58)
        k.box("brick", xa + 0.04, xb - 0.04, 0.65, 3.35, -0.48, 0.48)
    # 顶部过梁 + 拱券斜切角
    k.box("stone", -1.95, 1.95, 3.18, 3.62, -0.52, 0.52)
    for sgn in (-1, 1):
        k.box("stone", sgn * 1.38 - 0.34 * (sgn > 0), sgn * 1.38 + 0.34 * (sgn < 0), 2.86, 3.20, -0.50, 0.50)
    k.box("brick", -2.55, 2.55, 3.55, 4.18, -0.46, 0.46)
    k.plaque("plaque:ly_west_plaque_lane", 0.0, 3.84, 0.49, 0.98, 0.42)
    k.roof(-2.60, 2.60, -0.65, 0.65, 4.18, 4.92, over=0.38, thick=0.12, flare=0.18)
    k.lantern(-1.90, 2.95, 0.58, "lantern", 0.80)
    k.lantern(1.90, 2.95, 0.58, "lantern", 0.80)
    return k.finish()


# 6. 偏巷青砖院墙段（模块长 6 m）
def build_west_lane_wall():
    k = Kit("ly_west_lane_wall", ["stone", "brick", "tile"])
    k.box("stone", -3.0, 3.0, 0.0, 0.36, -0.28, 0.28)
    k.box("brick", -3.0, 3.0, 0.36, 2.48, -0.22, 0.22)
    k.roof(-3.0, 3.0, -0.28, 0.28, 2.50, 2.82, over=0.14, thick=0.09, flare=0.0)
    return k.finish()


# 7. 青砖影壁（封西大街尽头西缘）
def build_west_screen_wall():
    k = Kit("ly_west_screen_wall", ["stone", "brick", "plaster", "tile"])
    k.box("stone", -2.5, 2.5, 0.0, 0.48, -0.42, 0.42)
    k.box("brick", -2.35, 2.35, 0.48, 2.95, -0.28, 0.28)
    # 中央粉墙影壁心框
    k.box("plaster", -1.65, 1.65, 0.92, 2.48, 0.25, 0.31)
    k.box("stone", -1.78, 1.78, 0.82, 0.95, 0.26, 0.35)
    k.box("stone", -1.78, 1.78, 2.45, 2.58, 0.26, 0.35)
    k.roof(-2.45, 2.45, -0.42, 0.42, 2.98, 3.60, over=0.28, thick=0.11, flare=0.14)
    return k.finish()


# 8. 古树（老干 + 分层秋叶十字像素簇）
def build_west_old_tree():
    k = Kit("ly_west_old_tree", ["bark", "foliage"])
    k.column("bark", 0.0, 0.0, 0.32, 0.0, 1.6, 8)
    k.column("bark", 0.08, -0.04, 0.24, 1.4, 3.1, 8)
    k.column("bark", -0.28, 0.12, 0.15, 2.0, 3.5, 6)
    k.column("bark", 0.38, -0.15, 0.14, 2.1, 3.4, 6)
    # 树冠使用 1.0x 尺寸面片，严格匹配 32x32 贴图 * 0.0175 = 0.56 m 的 2x..2.2x？
    # 为了严格通过 0.0175 m/px (0.7x..1.45x)，每张 32x32 叶簇控制在 0.68m x 0.68m -> 0.021 m/px (1.21x)！
    clusters = [
        (0.0, 3.6, 0.0, 0.72),
        (-0.55, 3.35, 0.18, 0.68),
        (0.58, 3.42, -0.12, 0.68),
        (0.08, 3.95, 0.22, 0.66),
        (-0.22, 3.72, -0.35, 0.68),
        (0.32, 3.18, 0.36, 0.66),
        (-0.48, 3.05, -0.24, 0.64),
        (0.52, 3.78, 0.24, 0.64),
        (0.0, 3.25, -0.42, 0.66),
    ]
    for cx, cy, cz, sz in clusters:
        h = sz * 0.5
        k.quad_card("foliage", [(cx - h, cy - h, cz), (cx + h, cy - h, cz), (cx + h, cy + h, cz), (cx - h, cy + h, cz)])
        k.quad_card("foliage", [(cx, cy - h, cz - h), (cx, cy - h, cz + h), (cx, cy + h, cz + h), (cx, cy + h, cz - h)])
        k.quad_card("foliage", [(cx - h * 0.72, cy - h, cz - h * 0.72), (cx + h * 0.72, cy - h, cz + h * 0.72), (cx + h * 0.72, cy + h, cz + h * 0.72), (cx - h * 0.72, cy + h, cz - h * 0.72)])
    return k.finish()


# 9. 暗市门框 + 幽青鬼灯（偏巷北端尽头；门扉单独导出做昼闭夜半启双态旋转！）
def build_dark_market_frame():
    k = Kit("ly_dark_market_frame", ["stone", "brick", "wood", "tile", "ghost_lantern", "plaque:ly_west_plaque_dark"])
    # 两侧封巷砖墙
    for sgn in (-1, 1):
        xa, xb = sorted((sgn * 1.12, sgn * 2.55))
        k.box("stone", xa, xb, 0.0, 0.45, -0.52, 0.52)
        k.box("brick", xa, xb, 0.45, 3.35, -0.46, 0.46)
    # 门框木柱与门槛
    k.box("stone", -1.25, 1.25, 0.0, 0.14, -0.36, 0.36)
    k.box("wood", -1.24, -1.04, 0.14, 2.76, -0.26, 0.26)
    k.box("wood", 1.04, 1.24, 0.14, 2.76, -0.26, 0.26)
    k.box("stone", -2.55, 2.55, 2.76, 3.65, -0.50, 0.50)
    k.box("brick", -2.60, 2.60, 3.65, 4.18, -0.46, 0.46)
    # 门洞后方暗室玄壁（避免门半启时看穿到虚空）
    k.box("brick", -1.65, 1.65, 0.0, 3.20, -1.65, -1.35)
    k.box("brick", -1.65, -1.35, 0.0, 3.20, -1.65, -0.30)
    k.box("brick", 1.35, 1.65, 0.0, 3.20, -1.65, -0.30)
    k.roof(-2.70, 2.70, -1.75, 0.68, 4.15, 5.02, over=0.38, thick=0.12, flare=0.16)
    k.plaque("plaque:ly_west_plaque_dark", 0.0, 3.34, 0.53, 0.98, 0.35)
    # 一对暗市幽青鬼灯（铁架挂出）
    for sgn in (-1, 1):
        k.box("wood", sgn * 1.48 - 0.04, sgn * 1.48 + 0.04, 2.48, 2.56, 0.42, 0.88)
        k.lantern(sgn * 1.48, 2.50, 0.82, "ghost_lantern", 0.92)
    return k.finish()


# 10. 暗市单扇厚木门扉（铰链在 x = 0，向右延伸 1.04 m，方便 Godot 绕 Y 旋转开关）
def build_dark_market_door_leaf():
    k = Kit("ly_dark_market_door_leaf", ["dark_door", "wood"])
    k.box("dark_door", 0.0, 1.04, 0.14, 2.74, -0.06, 0.06)
    k.box("wood", -0.03, 0.05, 0.12, 2.76, -0.075, 0.075)
    return k.finish()


def main() -> None:
    clear_scene()
    builders = [
        (build_west_ground, "ly_west_ground.glb"),
        (build_west_pawnshop, "ly_west_pawnshop.glb"),
        (build_west_grocer, "ly_west_grocer.glb"),
        (build_west_courtyard_gate, "ly_west_courtyard_gate.glb"),
        (build_west_lane_arch, "ly_west_lane_arch.glb"),
        (build_west_lane_wall, "ly_west_lane_wall.glb"),
        (build_west_screen_wall, "ly_west_screen_wall.glb"),
        (build_west_old_tree, "ly_west_old_tree.glb"),
        (build_dark_market_frame, "ly_dark_market_frame.glb"),
        (build_dark_market_door_leaf, "ly_dark_market_door_leaf.glb"),
    ]
    for fn, fname in builders:
        obj = fn()
        export_one(obj, fname)
    blend_path = os.path.join(REPO, "assets_build", "21_luoyang_west", "luoyang_west.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("saved:", blend_path)


if __name__ == "__main__":
    main()
