#!/usr/bin/env python3
"""洛阳东市与街市生活（看板 #20）无头 Blender 5.3 建模脚本。

导出未压缩 Y-up GLB 到 assets_build/18_luoyang_east/exports/：
  - ly_teahouse.glb       清茗茶楼（两层飞檐木构茶楼 + 门前露天茶桌茶凳 + 匾额/茶旗/暖窗/灯笼）
  - ly_stall_fruit.glb    果蔬竹筐摊
  - ly_stall_snack.glb    茶水点心蒸笼摊
  - ly_stall_curio.glb    字画古玩摊
  - ly_stall_silk.glb     绸布香囊摊
  - ly_east_road.glb      东大街肩坪、茶楼阶坪与摊贩街青石板路面（与 ly_ground.glb 零重叠防 Z-fighting）

运行：
  /opt/homebrew/bin/blender --background --factory-startup --python assets_build/18_luoyang_east/build_east_market.py
"""
from __future__ import annotations

import os
import sys

import bmesh
import bpy

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "hd2d", "blender"))
import hd2d_blender as hb  # noqa: E402

TEX_BASE = os.path.join(REPO, "assets_build", "12_luoyang", "textures")
TEX_EAST = os.path.join(REPO, "assets_build", "18_luoyang_east", "textures")
EXPORTS = os.path.join(REPO, "assets_build", "18_luoyang_east", "exports")
BLEND_OUT = os.path.join(REPO, "assets_build", "18_luoyang_east", "luoyang_east.blend")

MAT_SPECS = {
    "stone": (TEX_BASE, "ly_stone_base", "ly_stone", {"roughness": 0.86}),
    "paving": (TEX_BASE, "ly_paving_stone", "ly_paving", {"roughness": 0.88}),
    "earth": (TEX_BASE, "ly_rammed_earth_wall", "ly_rammed_earth", {"roughness": 0.92}),
    "plaster": (TEX_BASE, "ly_plaster_wall", "ly_plaster", {"roughness": 0.90}),
    "tile": (TEX_BASE, "ly_roof_tile", "ly_grey_tile", {"roughness": 0.70}),
    "wood": (TEX_BASE, "ly_dark_wood", "ly_dark_wood", {"roughness": 0.76}),
    "red": (TEX_BASE, "ly_red_lacquer_wood", "ly_red_lacquer", {"roughness": 0.56}),
    "gold": (TEX_BASE, "ly_gold_trim", "ly_gold_trim", {"roughness": 0.66}),
    "lantern": (TEX_BASE, "ly_lantern_emissive", "ly_lantern_emissive", {"emission_strength": 0.65}),
    "lattice": (TEX_EAST, "ly_east_lattice_emissive", "ly_east_lattice", {"emission_strength": 0.42}),
    "bamboo": (TEX_EAST, "ly_east_bamboo", "ly_east_bamboo", {"roughness": 0.86}),
    "produce": (TEX_EAST, "ly_east_produce", "ly_east_produce", {"roughness": 0.80}),
    "steamer": (TEX_EAST, "ly_east_steamer", "ly_east_steamer", {"roughness": 0.85}),
    "silk": (TEX_EAST, "ly_east_silk", "ly_east_silk", {"roughness": 0.68}),
    "awning_fruit": (TEX_EAST, "ly_east_awning_fruit", "ly_east_awning_fruit", {"roughness": 0.92}),
    "awning_snack": (TEX_EAST, "ly_east_awning_snack", "ly_east_awning_snack", {"roughness": 0.92}),
    "awning_curio": (TEX_EAST, "ly_east_awning_curio", "ly_east_awning_curio", {"roughness": 0.92}),
    "awning_silk": (TEX_EAST, "ly_east_awning_silk", "ly_east_awning_silk", {"roughness": 0.92}),
}


def img_size(tex_dir: str, prefix: str) -> tuple[int, int]:
    img = bpy.data.images.load(os.path.join(tex_dir, f"{prefix}_albedo.png"), check_existing=True)
    return img.size[0], img.size[1]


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
            existing = bpy.data.materials.get(prefix)
            if existing is not None:
                return existing
            return hb.pixel_pbr_material(prefix, TEX_EAST, prefix, roughness=0.60, emission_strength=0.45)
        if slot.startswith("sign:"):
            prefix = slot.split(":", 1)[1]
            existing = bpy.data.materials.get(prefix)
            if existing is not None:
                return existing
            m = hb.pixel_pbr_material(prefix, TEX_EAST, prefix, roughness=0.88, emission_strength=0.0)
            m.use_backface_culling = False
            return m
        tex_dir, mname, prefix, kw = MAT_SPECS[slot]
        existing = bpy.data.materials.get(mname)
        if existing is not None:
            return existing
        return hb.pixel_pbr_material(mname, tex_dir, prefix, **kw)

    def idx(self, slot: str) -> int:
        return self.slots.index(slot)

    def tw(self, slot: str) -> int:
        tex_dir, _, prefix, _ = MAT_SPECS[slot]
        return img_size(tex_dir, prefix)[0]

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

    def pot(self, slot, cx, cz, y0, scale=1.0):
        s = scale
        prof = [
            (0.05 * s, y0),
            (0.11 * s, y0 + 0.08 * s),
            (0.12 * s, y0 + 0.16 * s),
            (0.06 * s, y0 + 0.24 * s),
            (0.07 * s, y0 + 0.27 * s),
        ]
        hb.add_lathe_eng(self.bm, prof, 8, cx, cz, self.idx(slot), self.uv, self.tw(slot))

    def lantern(self, cx, y_top, cz, scale=1.0):
        s = scale
        prof = [
            (0.05 * s, y_top - 0.56 * s),
            (0.16 * s, y_top - 0.46 * s),
            (0.20 * s, y_top - 0.32 * s),
            (0.16 * s, y_top - 0.18 * s),
            (0.05 * s, y_top - 0.09 * s),
        ]
        hb.add_lathe_eng(self.bm, prof, 10, cx, cz, self.idx("lantern"), self.uv, 32)
        self.box("wood", cx - 0.015, cx + 0.015, y_top - 0.09 * s, y_top, cz - 0.015, cz + 0.015)

    def quad_face(self, slot, cx, cy, z, w, h, flip_z=False):
        xs = (cx - w / 2, cx + w / 2)
        if flip_z:
            pts = [(xs[1], cy - h / 2, z), (xs[0], cy - h / 2, z), (xs[0], cy + h / 2, z), (xs[1], cy + h / 2, z)]
        else:
            pts = [(xs[0], cy - h / 2, z), (xs[1], cy - h / 2, z), (xs[1], cy + h / 2, z), (xs[0], cy + h / 2, z)]
        vs = [self.bm.verts.new(hb.v_eng(*p)) for p in pts]
        f = self.bm.faces.new(vs)
        f.material_index = self.idx(slot)
        f.normal_update()
        target_ny = 1.0 if flip_z else -1.0
        if f.normal.y * target_ny < 0:
            f.normal_flip()
        uvs = {vs[0]: (0, 0), vs[1]: (1, 0), vs[2]: (1, 1), vs[3]: (0, 1)}
        for loop in f.loops:
            loop[self.uv].uv = uvs[loop.vert]

    def banner_vertical(self, slot, cx, y_top, z, w, h, thick=0.02):
        self.quad_face(slot, cx, y_top - h / 2, z + thick / 2, w, h, flip_z=False)
        self.quad_face(slot, cx, y_top - h / 2, z - thick / 2, w, h, flip_z=True)

    def plaque(self, slot, cx, cy, z, w, h, depth=0.06):
        self.box("wood", cx - w / 2 - 0.05, cx + w / 2 + 0.05, cy - h / 2 - 0.05, cy + h / 2 + 0.05, z - depth, z)
        self.quad_face(slot, cx, cy, z + 0.004, w, h, flip_z=False)

    def roof_gable(self, x0, x1, z_back, z_front, y_eave, y_ridge, over=0.55, thick=0.15, flare=0.28):
        zc = (z_back + z_front) / 2
        xa, xb = x0 - over, x1 + over
        zf, zb = z_front + over, z_back - over
        ye = y_eave - over * (y_ridge - y_eave) / max(0.01, (z_front - zc))
        for zs, ze in ((zf, zc), (zb, zc)):
            self.hexa("tile", [
                (xa, ye - thick, zs), (xb, ye - thick, zs),
                (xa, y_ridge - thick, ze), (xb, y_ridge - thick, ze),
                (xa, ye, zs), (xb, ye, zs),
                (xa, y_ridge, ze), (xb, y_ridge, ze),
            ])
        self.box("tile", xa - 0.05, xb + 0.05, y_ridge - 0.04, y_ridge + 0.16, zc - 0.12, zc + 0.12)
        for x in (xa - 0.05, xb + 0.05):
            sgn = -1 if x < 0 else 1
            self.box("tile", x - 0.12 * (sgn < 0), x + 0.12 * (sgn > 0), y_ridge, y_ridge + 0.36, zc - 0.11, zc + 0.11)
        if flare > 0.01:
            for xs in (xa, xb):
                for zs in (zf, zb):
                    dx = -1 if xs == xa else 1
                    dz = 1 if zs == zf else -1
                    x_in, x_out = xs - dx * 0.55, xs + dx * 0.25
                    z_in, z_out = zs - dz * 0.55, zs + dz * 0.25
                    self.hexa("tile", [
                        (x_in, ye - thick, z_in), (x_out, ye + flare - thick, z_in),
                        (x_in, ye - thick, z_out), (x_out, ye + flare - thick, z_out),
                        (x_in, ye, z_in), (x_out, ye + flare, z_in),
                        (x_in, ye, z_out), (x_out, ye + flare, z_out),
                    ])

    def tea_table_set(self, cx: float, cz: float) -> None:
        """门前露天八仙茶桌 + 左右茶凳 + 小茶壶与茶盏。"""
        # 桌面与桌腿
        self.box("wood", cx - 0.52, cx + 0.52, 0.72, 0.78, cz - 0.42, cz + 0.42)
        for dx in (-0.42, 0.42):
            for dz in (-0.32, 0.32):
                self.box("wood", cx + dx - 0.04, cx + dx + 0.04, 0.0, 0.72, cz + dz - 0.04, cz + dz + 0.04)
        # 茶壶 + 两只小茶碗
        self.pot("stone", cx - 0.10, cz, 0.78, scale=0.65)
        self.box("plaster", cx + 0.14, cx + 0.22, 0.78, 0.84, cz - 0.12, cz - 0.04)
        self.box("plaster", cx + 0.12, cx + 0.20, 0.78, 0.84, cz + 0.08, cz + 0.16)
        # 左右两条长凳
        for sgn in (-1, 1):
            bx = cx + sgn * 0.76
            self.box("wood", bx - 0.15, bx + 0.15, 0.40, 0.46, cz - 0.36, cz + 0.36)
            for dz in (-0.28, 0.28):
                self.box("wood", bx - 0.10, bx + 0.10, 0.0, 0.40, cz + dz - 0.03, cz + dz + 0.03)

    def finish(self):
        return hb.bmesh_to_object(self.bm, self.name, self.mats)


def export_one(obj, fname: str) -> None:
    for o in bpy.context.scene.objects:
        o.select_set(o == obj)
    bpy.context.view_layer.objects.active = obj
    hb.export_glb(os.path.join(EXPORTS, fname), selected_only=True)


# ================================================================ 1. 清茗茶楼
def build_teahouse():
    """两层飞檐木构茶楼，面阔 8.4m，进深 4.8m，门前带两桌露天茶座与「清茗茶楼」黑底金字匾额。"""
    k = Kit("ly_teahouse", [
        "stone", "plaster", "wood", "red", "gold", "lattice", "tile", "lantern",
        "plaque:ly_east_plaque_teahouse", "sign:ly_east_flag_tea",
    ])
    W, D = 8.4, 4.8
    zf = D / 2 - 0.3
    # 台基 + 前台阶
    k.box("stone", -W / 2 - 0.35, W / 2 + 0.35, 0.0, 0.30, -D / 2 - 0.25, D / 2 + 0.55)
    k.box("stone", -1.45, 1.45, 0.0, 0.15, D / 2 + 0.55, D / 2 + 0.92)
    # 一层主体墙 + 敞门 + 门内茶柜
    k.box("plaster", -W / 2, W / 2, 0.30, 3.10, -D / 2, zf - 0.55)
    k.box("wood", -W / 2, -1.4, 0.30, 3.10, zf - 0.55, zf)
    k.box("wood", 1.4, W / 2, 0.30, 3.10, zf - 0.55, zf)
    k.box("wood", -1.4, 1.4, 2.40, 3.10, zf - 0.55, zf)
    k.box("wood", -1.4, 1.4, 0.30, 2.40, zf - 0.58, zf - 0.54)   # 暗色门后背板
    k.box("wood", -1.05, 1.05, 0.30, 1.15, zf - 0.52, zf - 0.20)  # 茶柜台
    # 一层暖窗格（左右各一扇大窗）
    for cx in (-2.75, 2.75):
        k.box("wood", cx - 0.85, cx + 0.85, 1.05, 2.38, zf - 0.02, zf + 0.04)
        k.box("lattice", cx - 0.75, cx + 0.75, 1.15, 2.28, zf + 0.04, zf + 0.06)
    # 一层前檐廊柱（朱柱配石础）
    for x in (-4.0, -1.45, 1.45, 4.0):
        k.box("stone", x - 0.20, x + 0.20, 0.30, 0.42, zf + 0.15, zf + 0.55)
        k.column("red", x, zf + 0.35, 0.13, 0.42, 3.20)
    k.box("gold", -W / 2 - 0.1, W / 2 + 0.1, 2.95, 3.15, zf + 0.20, zf + 0.48)
    # 二层挑台与雕花木凭栏
    k.box("wood", -W / 2 - 0.20, W / 2 + 0.20, 3.10, 3.35, -D / 2, zf + 0.72)
    k.box("wood", -W / 2 - 0.20, W / 2 + 0.20, 3.35, 3.45, zf + 0.62, zf + 0.72)
    k.box("wood", -W / 2 - 0.20, W / 2 + 0.20, 4.06, 4.16, zf + 0.62, zf + 0.72)
    for i in range(17):
        x = -W / 2 + i * (W / 16)
        k.box("wood", x - 0.035, x + 0.035, 3.45, 4.06, zf + 0.64, zf + 0.70)
    # 二层两侧柱与三面暖光格窗
    k.box("plaster", -W / 2 + 0.15, W / 2 - 0.15, 3.35, 5.75, -D / 2 + 0.15, zf - 0.10)
    for x in (-3.95, -1.35, 1.35, 3.95):
        k.column("red", x, zf - 0.02, 0.11, 3.35, 5.75)
    for cx in (-2.65, 0.0, 2.65):
        k.box("wood", cx - 0.78, cx + 0.78, 3.75, 5.20, zf - 0.12, zf - 0.06)
        k.box("lattice", cx - 0.68, cx + 0.68, 3.85, 5.10, zf - 0.06, zf - 0.03)
    # 额枋 + 腰檐 + 重檐飞檐大屋顶
    k.box("gold", -W / 2, W / 2, 5.55, 5.78, zf - 0.16, zf + 0.08)
    k.hexa("tile", [
        (-W / 2 - 0.55, 2.86, zf + 1.15), (W / 2 + 0.55, 2.86, zf + 1.15),
        (-W / 2 - 0.55, 3.24, zf + 0.55), (W / 2 + 0.55, 3.24, zf + 0.55),
        (-W / 2 - 0.55, 2.98, zf + 1.15), (W / 2 + 0.55, 2.98, zf + 1.15),
        (-W / 2 - 0.55, 3.36, zf + 0.55), (W / 2 + 0.55, 3.36, zf + 0.55),
    ])
    k.roof_gable(-W / 2 + 0.15, W / 2 - 0.15, -D / 2 + 0.15, zf - 0.05, 5.88, 7.25, over=0.72, thick=0.16, flare=0.36)
    # 黑底金字「清茗茶楼」匾额（悬于前檐醒目处）
    k.plaque("plaque:ly_east_plaque_teahouse", 0.0, 2.52, zf + 0.58, 2.24, 0.52)
    # 门前与二层灯笼
    for x in (-1.85, 1.85):
        k.lantern(x, 2.92, zf + 0.78, 1.0)
    for x in (-3.65, 3.65):
        k.lantern(x, 5.65, zf + 0.25, 0.90)
    # 东侧竖挂「茗茶」茶旗酒幌
    px = W / 2 + 0.78
    k.box("stone", px - 0.18, px + 0.18, 0.0, 0.28, zf + 0.32, zf + 0.68)
    k.column("wood", px, zf + 0.50, 0.06, 0.28, 5.15, seg=6)
    k.box("wood", px - 0.92, px + 0.06, 4.92, 5.00, zf + 0.47, zf + 0.53)
    k.banner_vertical("sign:ly_east_flag_tea", px - 0.52, 4.90, zf + 0.50, 0.56, 1.12)
    # 门前左右两组露天茶桌茶凳（正中留出宽 3.2m 进门通道）
    k.tea_table_set(-2.95, D / 2 + 1.48)
    k.tea_table_set(2.95, D / 2 + 1.48)
    return k.finish()


# ================================================================ 2. 四组差异化市井摊位
def _stall_frame(k: Kit, awning_slot: str, w: float = 2.8, d: float = 1.65, h_back: float = 2.45, h_front: float = 2.15):
    """通用木构摊位骨架 + 倾斜粗布帆棚 + 前柜台。"""
    hw, hd = w / 2, d / 2
    for x in (-hw + 0.08, hw - 0.08):
        k.box("wood", x - 0.05, x + 0.05, 0.0, h_back, -hd + 0.06, -hd + 0.16)
        k.box("wood", x - 0.05, x + 0.05, 0.0, h_front, hd - 0.16, hd - 0.06)
        # 顶梁
        k.hexa("wood", [
            (x - 0.04, h_back - 0.06, -hd - 0.15), (x + 0.04, h_back - 0.06, -hd - 0.15),
            (x - 0.04, h_front - 0.06, hd + 0.35), (x + 0.04, h_front - 0.06, hd + 0.35),
            (x - 0.04, h_back + 0.02, -hd - 0.15), (x + 0.04, h_back + 0.02, -hd - 0.15),
            (x - 0.04, h_front + 0.02, hd + 0.35), (x + 0.04, h_front + 0.02, hd + 0.35),
        ])
    # 遮阳斜棚
    k.hexa(awning_slot, [
        (-hw - 0.18, h_back + 0.02, -hd - 0.18), (hw + 0.18, h_back + 0.02, -hd - 0.18),
        (-hw - 0.18, h_front + 0.02, hd + 0.42), (hw + 0.18, h_front + 0.02, hd + 0.42),
        (-hw - 0.18, h_back + 0.09, -hd - 0.18), (hw + 0.18, h_back + 0.09, -hd - 0.18),
        (-hw - 0.18, h_front + 0.09, hd + 0.42), (hw + 0.18, h_front + 0.09, hd + 0.42),
    ])
    # 前柜台 + 横挡
    k.box("wood", -hw + 0.08, hw - 0.08, 0.78, 0.85, -hd + 0.18, hd - 0.06)
    k.box("bamboo", -hw + 0.12, hw - 0.12, 0.06, 0.78, hd - 0.14, hd - 0.08)
    k.box("wood", -hw + 0.12, hw - 0.12, 0.06, 0.78, -hd + 0.12, -hd + 0.18)
    # 挂灯笼
    k.lantern(hw - 0.18, h_front, hd + 0.25, 0.65)


def build_stall_fruit():
    """果蔬竹筐摊：青橄榄布棚 + 四只满载秋柿秋梨的竹筐。"""
    k = Kit("ly_stall_fruit", ["wood", "bamboo", "produce", "awning_fruit", "lantern"])
    _stall_frame(k, "awning_fruit")
    for cx, cz in ((-0.86, 0.12), (-0.28, 0.15), (0.30, 0.12), (0.86, 0.16)):
        k.box("bamboo", cx - 0.24, cx + 0.24, 0.85, 1.08, cz - 0.24, cz + 0.24)
        k.box("produce", cx - 0.21, cx + 0.21, 1.06, 1.15, cz - 0.21, cz + 0.21)
    # 地上前排大筐
    for cx in (-0.75, 0.75):
        k.box("bamboo", cx - 0.28, cx + 0.28, 0.0, 0.36, 0.88, 1.32)
        k.box("produce", cx - 0.24, cx + 0.24, 0.34, 0.43, 0.92, 1.28)
    return k.finish()


def build_stall_snack():
    """茶水点心蒸笼摊：赭红布棚 + 叠层竹蒸笼 + 陶壶茶碗 + 「茶点」竖幌。"""
    k = Kit("ly_stall_snack", ["wood", "bamboo", "steamer", "stone", "plaster", "awning_snack", "lantern", "sign:ly_east_flag_snack"])
    _stall_frame(k, "awning_snack")
    # 左侧两组叠层竹蒸笼
    for cx, layers in ((-0.88, 4), (-0.34, 3)):
        for i in range(layers):
            y0 = 0.85 + i * 0.15
            k.box("bamboo", cx - 0.22, cx + 0.22, y0, y0 + 0.14, -0.05, 0.39)
        k.box("steamer", cx - 0.23, cx + 0.23, 0.85 + layers * 0.15, 0.89 + layers * 0.15, -0.06, 0.40)
    # 右侧陶茶壶 + 点心木盘
    k.pot("stone", 0.38, 0.15, 0.85, scale=1.05)
    k.box("wood", 0.70, 1.18, 0.85, 0.90, -0.02, 0.36)
    k.box("plaster", 0.76, 0.92, 0.90, 0.97, 0.06, 0.22)
    k.box("plaster", 0.96, 1.12, 0.90, 0.97, 0.10, 0.26)
    # 左侧「茶点」布幌
    k.box("wood", -1.48, -1.35, 2.02, 2.08, 0.96, 1.04)
    k.banner_vertical("sign:ly_east_flag_snack", -1.52, 2.02, 1.00, 0.48, 0.90)
    return k.finish()


def build_stall_curio():
    """字画古玩摊：靛青布棚 + 后排三幅挂轴 + 台面瓷瓶古鼎 + 「古玩」竖幌。"""
    k = Kit("ly_stall_curio", ["wood", "bamboo", "stone", "plaster", "gold", "awning_curio", "lantern", "sign:ly_east_flag_curio", "sign:ly_east_scroll"])
    _stall_frame(k, "awning_curio")
    # 后排木背板 + 三幅挂轴
    k.box("wood", -1.25, 1.25, 0.85, 2.28, -0.74, -0.68)
    for cx in (-0.78, 0.0, 0.78):
        k.quad_face("sign:ly_east_scroll", cx, 1.62, -0.66, 0.56, 0.96, flip_z=False)
    # 柜台瓷瓶、玉镇、古铜鼎
    k.pot("plaster", -0.82, 0.15, 0.85, scale=1.15)
    k.pot("stone", -0.25, 0.22, 0.85, scale=0.85)
    k.box("gold", 0.20, 0.52, 0.85, 1.06, 0.04, 0.34)
    k.pot("gold", 0.84, 0.16, 0.85, scale=0.95)
    # 左侧「古玩」竖幌
    k.banner_vertical("sign:ly_east_flag_curio", -1.52, 2.02, 1.00, 0.48, 0.90)
    return k.finish()


def build_stall_silk():
    """绸布香囊摊：暮梅赭色布棚 + 多色布匹架 + 整齐布卷 + 挂饰香囊。"""
    k = Kit("ly_stall_silk", ["wood", "bamboo", "silk", "red", "gold", "awning_silk", "lantern"])
    _stall_frame(k, "awning_silk")
    # 柜台上三叠绸缎布卷
    for cx, zc, h_top in ((-0.82, 0.18, 1.18), (-0.18, 0.15, 1.26), (0.48, 0.22, 1.15)):
        k.box("silk", cx - 0.26, cx + 0.26, 0.85, h_top, zc - 0.18, zc + 0.18)
    # 后排横杆垂挂锦缎
    k.box("wood", -1.25, 1.25, 1.98, 2.06, -0.58, -0.50)
    for cx in (-0.75, 0.0, 0.75):
        k.box("silk", cx - 0.24, cx + 0.24, 1.08, 1.98, -0.56, -0.52)
    # 檐下挂一排小香囊
    for cx in (-0.95, -0.55, -0.15, 0.25, 0.65):
        k.box("red", cx - 0.05, cx + 0.05, 1.88, 2.02, 0.92, 1.00)
        k.box("gold", cx - 0.02, cx + 0.02, 2.02, 2.15, 0.95, 0.98)
    return k.finish()


# ================================================================ 3. 东市青石板路面
def build_east_road():
    """东市石板路面：顶面严格 y=0.0，严避 ly_ground.glb 的东大街主带 (x∈[15,54], z∈[-2,2]) 零 Z-fighting！"""
    k = Kit("ly_east_road", ["paving", "stone"])
    # 东大街南北肩坪（衔接 z=±2.0 到 z=±2.6）
    k.box("paving", 15.0, 48.0, -0.18, 0.0, -2.6, -2.0)
    k.box("paving", 15.0, 48.0, -0.18, 0.0, 2.0, 2.6)
    # 茶楼阶坪广场 (x∈[23.6,36.4], z∈[-12.6,-2.6])
    k.box("paving", 23.6, 36.4, -0.18, 0.0, -12.6, -2.6)
    # 北侧摊位台坪（西侧果蔬摊 x∈[18.8,23.6]，东侧点心/古玩/绸布摊 x∈[36.4,47.4]）
    k.box("paving", 18.8, 23.6, -0.18, 0.0, -5.8, -2.6)
    k.box("paving", 36.4, 47.4, -0.18, 0.0, -5.8, -2.6)
    # 东市南坪石板市集广场 (x∈[20.6,47.4], z∈[2.6,11.8])
    k.box("paving", 20.6, 47.4, -0.18, 0.0, 2.6, 11.8)
    # 外圈青石路缘（略高出 0.06m，位于可走区外缘，界定东市边界）
    k.box("stone", 15.0, 18.8, -0.04, 0.06, -2.8, -2.6)
    k.box("stone", 18.6, 18.8, -0.04, 0.06, -6.0, -2.6)
    k.box("stone", 18.6, 23.6, -0.04, 0.06, -6.0, -5.8)
    k.box("stone", 36.4, 47.6, -0.04, 0.06, -6.0, -5.8)
    k.box("stone", 47.4, 47.6, -0.04, 0.06, -6.0, -2.6)
    k.box("stone", 15.0, 20.6, -0.04, 0.06, 2.6, 2.8)
    k.box("stone", 20.4, 20.6, -0.04, 0.06, 2.6, 12.0)
    k.box("stone", 47.4, 47.6, -0.04, 0.06, 2.6, 12.0)
    k.box("stone", 20.4, 47.6, -0.04, 0.06, 11.8, 12.0)
    return k.finish()


def main():
    os.makedirs(EXPORTS, exist_ok=True)
    hb.reset_scene()
    built = {
        "ly_teahouse.glb": build_teahouse(),
        "ly_stall_fruit.glb": build_stall_fruit(),
        "ly_stall_snack.glb": build_stall_snack(),
        "ly_stall_curio.glb": build_stall_curio(),
        "ly_stall_silk.glb": build_stall_silk(),
        "ly_east_road.glb": build_east_road(),
    }
    qa_errors = 0
    for fname, obj in built.items():
        export_one(obj, fname)
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        zmin = hb.ground_z_min([obj])
        bad_faces = sum(1 for p in obj.data.polygons if p.area < 1e-7)
        if bad_faces > 0:
            qa_errors += 1
        print(f"[ly_east] {fname}: tris={tris} zmin={zmin:.3f} bad_faces={bad_faces}")
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"[ly_east] saved {BLEND_OUT} qa_errors={qa_errors}")
    if qa_errors > 0:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
