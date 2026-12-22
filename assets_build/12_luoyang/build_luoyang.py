"""洛阳城（任务 #12）地标建模：牌坊、武馆门楼院墙、书院、客栈、布告栏。

运行（Blender 5.3 无头）：
  /opt/homebrew/bin/blender --background --factory-startup --python assets_build/12_luoyang/build_luoyang.py
导出到 assets_build/exports/ly_*.glb，再由 Godot 场景 scenes/luoyang_city.tscn 摆放。

约定（见 assets_build/RULES.md、docs/hd2d-playbook/02-blender-modeling.md）：
- 函数参数全部用引擎坐标（Y 上、+Z 朝相机），每个资产的原点在占地底面中心，正立面朝 +Z（Blender -Y）。
- UV 一律按 0.0175 m/px 投影（hb.box_uv）；匾额 / 布告整张贴一次，贴图本身按实物尺寸 × 57 px/m 出图，密度一致。
- 摆放位置和碰撞盒写在 demos/godot-cuihu/scripts/luoyang_city.gd 的 LANDMARKS 常量里，改尺寸时两边一起改。
"""
from __future__ import annotations

import math
import os
import sys

import bmesh
import bpy

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "hd2d", "blender"))
import hd2d_blender as hb  # noqa: E402

TEX = os.path.join(REPO, "assets_build", "12_luoyang", "textures")
EXPORTS = os.path.join(REPO, "assets_build", "exports")

# 材质槽：名字里的关键字给引擎分流用（lattice_emissive / lantern_emissive 夜里发光）
MAT_SPECS = {
    "earth": ("ly_rammed_earth_wall", "ly_rammed_earth", {}),
    "tile": ("ly_roof_tile", "ly_grey_tile", {"roughness": 0.7}),
    "red": ("ly_red_lacquer_wood", "ly_red_lacquer", {}),
    "wood": ("ly_dark_wood", "ly_dark_wood", {}),
    "stone": ("ly_stone_base", "ly_stone", {}),
    "plaster": ("ly_plaster_wall", "ly_plaster", {}),
    "door": ("ly_door_red_wood", "ly_door_red", {}),
    "lattice": ("ly_lattice_emissive", "ly_lattice_emissive", {"emission_strength": 0.0}),
    "lantern": ("ly_lantern_emissive", "ly_lantern_emissive", {"emission_strength": 2.0}),
    "cloth": ("ly_cloth", "ly_cloth", {}),
    "paving": ("ly_paving_stone", "ly_paving", {"roughness": 0.85}),
}


def img_size(prefix: str) -> tuple[int, int]:
    img = bpy.data.images.load(os.path.join(TEX, f"{prefix}_albedo.png"), check_existing=True)
    return img.size[0], img.size[1]


class Kit:
    """一个资产 = 一个 bmesh + 若干材质槽。"""

    def __init__(self, name: str, slots: list[str]):
        self.name = name
        self.bm = bmesh.new()
        self.uv = hb.ensure_uv(self.bm)
        self.slots = list(slots)
        self.mats = [self._mat(s) for s in self.slots]

    def _mat(self, slot: str):
        if slot.startswith("plaque:"):
            prefix = slot.split(":", 1)[1]
            return hb.pixel_pbr_material(prefix, TEX, prefix, roughness=0.6, emission_strength=0.6)
        mname, prefix, kw = MAT_SPECS[slot]
        existing = bpy.data.materials.get(mname)
        if existing is not None:
            return existing
        return hb.pixel_pbr_material(mname, TEX, prefix, **kw)

    def idx(self, slot: str) -> int:
        return self.slots.index(slot)

    def tw(self, slot: str) -> int:
        prefix = MAT_SPECS[slot][1]
        return img_size(prefix)[0]

    # ---------------------------------------------------------- 图元
    def box(self, slot, x0, x1, y0, y1, z0, z1):
        return hb.add_box_eng(self.bm, x0, x1, y0, y1, z0, z1, self.idx(slot), self.uv, self.tw(slot))

    def hexa(self, slot, pts):
        """8 个引擎坐标点：底面 (x0z0, x1z0, x0z1, x1z1)，顶面同序。"""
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

    def lantern(self, cx, y_top, cz, scale=1.0):
        s = scale
        prof = [(0.05 * s, y_top - 0.62 * s), (0.17 * s, y_top - 0.52 * s), (0.21 * s, y_top - 0.36 * s),
                (0.17 * s, y_top - 0.2 * s), (0.05 * s, y_top - 0.1 * s)]
        hb.add_lathe_eng(self.bm, prof, 10, cx, cz, self.idx("lantern"), self.uv, 32)
        self.box("wood", cx - 0.015, cx + 0.015, y_top - 0.1 * s, y_top, cz - 0.015, cz + 0.015)

    def plaque(self, slot, cx, cy, z, w, h, depth=0.06):
        """匾额：底板盒子 + 正面一张整贴 UV 的面（略微凸出 2 mm 防 Z-fighting）。"""
        self.box("wood", cx - w / 2 - 0.05, cx + w / 2 + 0.05, cy - h / 2 - 0.05, cy + h / 2 + 0.05, z - depth, z)
        zf = z + 0.002
        vs = [self.bm.verts.new(hb.v_eng(x, y, zf)) for x, y in
              ((cx - w / 2, cy - h / 2), (cx + w / 2, cy - h / 2), (cx + w / 2, cy + h / 2), (cx - w / 2, cy + h / 2))]
        f = self.bm.faces.new(vs)
        f.material_index = self.idx(slot)
        f.normal_update()
        if f.normal.y > 0:  # 正面要朝 Blender -Y（引擎 +Z）
            f.normal_flip()
        uvs = {vs[0]: (0, 0), vs[1]: (1, 0), vs[2]: (1, 1), vs[3]: (0, 1)}
        for loop in f.loops:
            loop[self.uv].uv = uvs[loop.vert]

    def roof(self, x0, x1, z_back, z_front, y_eave, y_ridge, over=0.45, thick=0.16, flare=0.22):
        """两坡屋顶（脊沿 X）+ 屋脊 + 四角翘檐。"""
        zc = (z_back + z_front) / 2
        xa, xb = x0 - over, x1 + over
        zf, zb = z_front + over, z_back - over
        ye = y_eave - over * (y_ridge - y_eave) / max(0.01, (z_front - zc))
        for zs, ze in ((zf, zc), (zb, zc)):
            self.hexa("tile", [
                (xa, ye - thick, zs), (xb, ye - thick, zs), (xa, y_ridge - thick, ze), (xb, y_ridge - thick, ze),
                (xa, ye, zs), (xb, ye, zs), (xa, y_ridge, ze), (xb, y_ridge, ze),
            ])
        self.box("tile", xa - 0.05, xb + 0.05, y_ridge - 0.04, y_ridge + 0.16, zc - 0.12, zc + 0.12)
        # 脊两端微翘的鸱吻块
        for x in (xa - 0.05, xb + 0.05):
            sgn = -1 if x < 0 else 1
            self.box("tile", x - 0.12 * (sgn < 0), x + 0.12 * (sgn > 0), y_ridge, y_ridge + 0.34, zc - 0.1, zc + 0.1)
        # 四角翘檐：从檐口角往外上挑
        for xs in (xa, xb):
            for zs in (zf, zb):
                dx = -1 if xs == xa else 1
                dz = 1 if zs == zf else -1
                x_in, x_out = xs - dx * 0.5, xs + dx * 0.18
                z_in, z_out = zs - dz * 0.5, zs + dz * 0.18
                self.hexa("tile", [
                    (x_in, ye - thick, z_in), (x_out, ye + flare - thick, z_in), (x_in, ye - thick, z_out), (x_out, ye + flare - thick, z_out),
                    (x_in, ye, z_in), (x_out, ye + flare, z_in), (x_in, ye, z_out), (x_out, ye + flare, z_out),
                ])

    def finish(self):
        obj = hb.bmesh_to_object(self.bm, self.name, self.mats)
        return obj


def export_one(obj, fname: str) -> None:
    for o in bpy.context.scene.objects:
        o.select_set(o == obj)
    bpy.context.view_layer.objects.active = obj
    hb.export_glb(os.path.join(EXPORTS, fname), selected_only=True)


# ============================================================== 牌坊
def build_paifang():
    """三间四柱牌坊，总宽 6.4 m，中间开间 2.8 m，高约 5.3 m。正中「洛阳」匾。"""
    k = Kit("ly_paifang", ["stone", "red", "wood", "tile", "plaque:ly_plaque_luoyang"])
    xs = [-3.0, -1.4, 1.4, 3.0]
    for x in xs:
        k.box("stone", x - 0.34, x + 0.34, 0.0, 0.55, -0.34, 0.34)          # 夹杆石
        k.column("red", x, 0.0, 0.17, 0.55, 3.9 if abs(x) < 2 else 3.1)
    # 中间开间：上下两道额枋 + 匾 + 屋顶
    k.box("wood", -1.6, 1.6, 3.05, 3.3, -0.16, 0.16)
    k.box("red", -1.6, 1.6, 3.75, 3.95, -0.14, 0.14)
    # 匾挑出额枋、低于檐口：镜头俯看时屋檐会挡住紧贴额枋的匾
    for x in (-0.5, 0.5):
        k.box("wood", x - 0.05, x + 0.05, 3.10, 3.20, 0.16, 0.66)
    k.plaque("plaque:ly_plaque_luoyang", 0.0, 3.22, 0.72, 1.40, 0.56)
    k.box("wood", -1.6, 1.6, 3.95, 4.15, -0.32, 0.32)
    k.roof(-1.55, 1.55, -0.45, 0.45, 4.35, 5.05, over=0.38, thick=0.14)
    # 两侧次间
    for sgn in (-1, 1):
        xa, xb = sorted((sgn * 1.4, sgn * 3.0))
        k.box("wood", xa - 0.1, xb + 0.1, 2.45, 2.65, -0.15, 0.15)
        k.box("red", xa, xb, 2.95, 3.1, -0.13, 0.13)
        k.box("wood", xa - 0.1, xb + 0.1, 3.1, 3.28, -0.28, 0.28)
        k.roof(xa + 0.05, xb - 0.05, -0.38, 0.38, 3.45, 3.95, over=0.3, thick=0.12, flare=0.16)
    return k.finish()


# ============================================================== 武馆
def build_wuguan():
    """武馆：9 m 宽夯土院墙（瓦顶压墙），正中门楼（朱门 + 「中州武馆」匾 + 台阶），墙后露出正厅屋顶。"""
    k = Kit("ly_wuguan", ["earth", "tile", "stone", "red", "door", "wood", "lantern", "plaque:ly_plaque_wuguan"])
    W, wall_h = 9.0, 2.5
    # 院墙（门楼两侧）+ 墙顶瓦
    for xa, xb in ((-W / 2, -1.6), (1.6, W / 2)):
        k.box("stone", xa, xb, 0.0, 0.35, -0.3, 0.3)
        k.box("earth", xa + 0.02, xb - 0.02, 0.35, wall_h, -0.24, 0.24)
        k.roof(xa + 0.1, xb - 0.1, -0.26, 0.26, wall_h + 0.05, wall_h + 0.42, over=0.18, thick=0.1, flare=0.0)
    # 两侧院墙往后延伸 6 m（3/4 俯视能看到院子进深）
    for x in (-W / 2, W / 2):
        k.box("earth", x - 0.24, x + 0.24, 0.0, wall_h - 0.2, -6.0, -0.24)
    # 门楼：台基 + 两级台阶 + 4 根朱柱 + 门 + 匾 + 屋顶
    k.box("stone", -1.9, 1.9, 0.0, 0.3, -0.9, 0.9)
    k.box("stone", -1.2, 1.2, 0.0, 0.15, 0.9, 1.25)
    for x in (-1.5, -0.95, 0.95, 1.5):
        k.column("red", x, 0.55, 0.13, 0.3, 3.55)
    k.box("earth", -1.6, -1.0, 0.3, 3.55, -0.2, 0.2)
    k.box("earth", 1.0, 1.6, 0.3, 3.55, -0.2, 0.2)
    k.box("door", -0.95, 0.95, 0.3, 2.55, -0.1, 0.06)
    k.box("red", -1.0, 1.0, 2.55, 3.55, -0.14, 0.1)
    k.plaque("plaque:ly_plaque_wuguan", 0.0, 2.82, 0.76, 2.10, 0.56)   # 挂在朱柱前面，不和柱子穿插
    k.box("wood", -1.8, 1.8, 3.55, 3.75, -0.95, 0.95)
    k.roof(-1.75, 1.75, -0.9, 0.9, 4.0, 4.9, over=0.42)
    k.lantern(-1.72, 3.5, 0.75, 1.0)
    k.lantern(1.72, 3.5, 0.75, 1.0)
    # 院内正厅（只做墙体和屋顶，墙后能看到）
    k.box("stone", -3.4, 3.4, 0.0, 0.4, -6.0, -3.2)
    k.box("earth", -3.2, 3.2, 0.4, 3.2, -5.8, -3.6)
    for x in (-2.6, -1.2, 1.2, 2.6):
        k.column("red", x, -3.4, 0.14, 0.4, 2.95)   # 柱顶压在前坡瓦下面，不穿出屋面
    k.box("door", -0.9, 0.9, 0.4, 2.6, -3.62, -3.55)
    k.roof(-3.2, 3.2, -5.8, -3.4, 3.4, 4.7, over=0.5)
    return k.finish()


# ============================================================== 书院
def build_shuyuan():
    """书院：7 m 面阔、4 m 进深的单檐厅堂，粉墙 + 深木柱 + 格窗，正中「洛邑书院」匾，前有三级石阶。"""
    k = Kit("ly_shuyuan", ["stone", "plaster", "wood", "lattice", "tile", "red", "plaque:ly_plaque_shuyuan"])
    W, D = 7.0, 4.0
    k.box("stone", -W / 2 - 0.3, W / 2 + 0.3, 0.0, 0.45, -D / 2 - 0.3, D / 2 + 0.5)
    for i, (z0, z1) in enumerate(((D / 2 + 0.5, D / 2 + 0.85), (D / 2 + 0.85, D / 2 + 1.2))):
        k.box("stone", -1.3, 1.3, 0.0, 0.3 - i * 0.15, z0, z1)
    k.box("plaster", -W / 2, W / 2, 0.45, 3.45, -D / 2, D / 2 - 0.55)
    # 前檐廊柱
    for x in (-3.3, -1.1, 1.1, 3.3):
        k.column("wood", x, D / 2 - 0.1, 0.13, 0.45, 3.45)
        k.box("stone", x - 0.2, x + 0.2, 0.45, 0.55, D / 2 - 0.3, D / 2 + 0.1)
    k.box("wood", -W / 2 - 0.1, W / 2 + 0.1, 3.25, 3.5, D / 2 - 0.25, D / 2 + 0.05)
    # 正面：中门 + 两侧格窗
    zf = D / 2 - 0.55
    k.box("wood", -0.9, 0.9, 0.45, 2.5, zf - 0.02, zf + 0.06)
    k.box("lattice", -0.8, 0.8, 0.6, 2.4, zf + 0.06, zf + 0.08)
    for cx in (-2.3, 2.3):
        k.box("wood", cx - 0.95, cx + 0.95, 1.05, 2.45, zf - 0.02, zf + 0.06)
        k.box("lattice", cx - 0.85, cx + 0.85, 1.15, 2.35, zf + 0.06, zf + 0.08)
    # 匾挂到檐口正下方：再往里收，镜头俯看时会被屋檐挡住
    for x in (-0.7, 0.7):
        k.box("wood", x - 0.04, x + 0.04, 2.96, 3.30, D / 2 + 0.44, D / 2 + 0.50)
        k.box("wood", x - 0.04, x + 0.04, 3.24, 3.30, D / 2 + 0.05, D / 2 + 0.50)
    k.plaque("plaque:ly_plaque_shuyuan", 0.0, 2.68, D / 2 + 0.50, 2.10, 0.56)
    k.roof(-W / 2, W / 2, -D / 2, D / 2, 3.6, 5.0, over=0.55)
    return k.finish()


# ============================================================== 客栈
def build_inn():
    """客栈：6 m 面阔两层，一层敞门柜台，二层挑出回廊栏杆 + 格窗，「洛水客栈」匾、酒旗与灯笼。"""
    k = Kit("ly_inn", ["stone", "wood", "lattice", "tile", "plaster", "lantern",
                       "plaque:ly_plaque_inn", "plaque:ly_plaque_banner"])
    W, D = 6.0, 4.4
    k.box("stone", -W / 2 - 0.2, W / 2 + 0.2, 0.0, 0.25, -D / 2 - 0.2, D / 2 + 0.3)
    # 一层：两侧实墙 + 中间敞门（门洞后面是暗色柜台）
    zf = D / 2 - 0.4
    k.box("plaster", -W / 2, W / 2, 0.25, 2.9, -D / 2, zf - 0.6)
    k.box("wood", -W / 2, -1.3, 0.25, 2.9, zf - 0.6, zf)
    k.box("wood", 1.3, W / 2, 0.25, 2.9, zf - 0.6, zf)
    k.box("wood", -1.3, 1.3, 2.3, 2.9, zf - 0.6, zf)
    k.box("wood", -1.0, 1.0, 0.25, 1.15, zf - 0.55, zf - 0.25)   # 柜台
    k.box("wood", -1.3, 1.3, 0.25, 2.3, zf - 0.62, zf - 0.58)    # 门洞里的深色板壁，不再露出空白
    for cx in (-2.15, 2.15):
        k.box("lattice", cx - 0.6, cx + 0.6, 1.0, 2.2, zf, zf + 0.02)
    for x in (-2.95, -1.3, 1.3, 2.95):
        k.column("wood", x, zf + 0.25, 0.12, 0.25, 3.15)
    # 二层挑台 + 栏杆
    k.box("wood", -W / 2 - 0.15, W / 2 + 0.15, 2.9, 3.15, -D / 2, zf + 0.55)
    k.box("wood", -W / 2 - 0.15, W / 2 + 0.15, 3.15, 3.25, zf + 0.45, zf + 0.55)
    k.box("wood", -W / 2 - 0.15, W / 2 + 0.15, 3.85, 3.95, zf + 0.45, zf + 0.55)
    for i in range(13):
        x = -W / 2 + i * (W / 12)
        k.box("wood", x - 0.03, x + 0.03, 3.25, 3.85, zf + 0.47, zf + 0.53)
    # 二层墙身 + 格窗
    k.box("plaster", -W / 2 + 0.1, W / 2 - 0.1, 3.15, 5.3, -D / 2 + 0.1, zf - 0.1)
    for cx in (-1.9, 0.0, 1.9):
        k.box("wood", cx - 0.72, cx + 0.72, 3.5, 4.9, zf - 0.12, zf - 0.06)
        k.box("lattice", cx - 0.62, cx + 0.62, 3.6, 4.8, zf - 0.06, zf - 0.04)
    k.plaque("plaque:ly_plaque_inn", 0.0, 2.02, zf + 0.62, 2.10, 0.56)
    k.roof(-W / 2 + 0.1, W / 2 - 0.1, -D / 2 + 0.1, zf - 0.1, 5.4, 6.5, over=0.6)
    # 腰檐（一二层之间的小披檐）
    k.hexa("tile", [
        (-W / 2 - 0.4, 2.62, zf + 1.0), (W / 2 + 0.4, 2.62, zf + 1.0), (-W / 2 - 0.4, 2.98, zf + 0.5), (W / 2 + 0.4, 2.98, zf + 0.5),
        (-W / 2 - 0.4, 2.72, zf + 1.0), (W / 2 + 0.4, 2.72, zf + 1.0), (-W / 2 - 0.4, 3.08, zf + 0.5), (W / 2 + 0.4, 3.08, zf + 0.5),
    ])
    # 酒旗：立杆 + 竖幅「客栈」
    px = W / 2 + 0.7
    k.column("wood", px, zf + 0.6, 0.06, 0.0, 5.0, seg=6)
    k.box("wood", px - 0.9, px + 0.05, 4.82, 4.9, zf + 0.57, zf + 0.63)
    k.plaque("plaque:ly_plaque_banner", px - 0.52, 4.16, zf + 0.62, 0.52, 1.22, depth=0.01)
    for x in (-1.6, 1.6):
        k.lantern(x, 2.88, zf + 0.62, 1.0)
    return k.finish()


# ============================================================== 布告栏
def build_notice_board():
    """布告栏：两根立柱 + 小披檐，1.6 x 1.0 m 告示板（悬赏、门派招徒都贴这里）。"""
    k = Kit("ly_notice_board", ["stone", "wood", "tile", "plaque:ly_notice_board"])
    for x in (-0.95, 0.95):
        k.box("stone", x - 0.14, x + 0.14, 0.0, 0.18, -0.14, 0.14)
        k.box("wood", x - 0.07, x + 0.07, 0.18, 2.55, -0.07, 0.07)
    k.box("wood", -0.95, 0.95, 0.75, 0.85, -0.05, 0.05)
    k.plaque("plaque:ly_notice_board", 0.0, 1.38, 0.06, 1.6, 1.0, depth=0.05)
    k.roof(-0.95, 0.95, -0.3, 0.3, 2.5, 2.85, over=0.22, thick=0.08, flare=0.1)
    return k.finish()


# ============================================================== 地面
# 场景布局（引擎坐标，和 scripts/luoyang_city.gd 的常量保持一致）：
# 广场 x ∈ [-15, 15]、z ∈ [-9, 7]；南侧（+Z）是出城官道，北侧沿街摆建筑。
def build_ground():
    """全城地面：夯土地铺满城内外，青石板广场 + 十字主街铺到四座城门，石砌路缘。地面顶面 y = 0。
    广场 x ∈ [-15, 15]、z ∈ [-9, 7]；城墙 x ∈ [-52, 52]、z ∈ [-50, 32]（见 docs/LUOYANG_MAP.md）。"""
    k = Kit("ly_ground", ["paving", "earth", "stone"])
    k.box("earth", -70.0, 70.0, -0.3, -0.02, -70.0, 50.0)
    k.box("paving", -15.0, 15.0, -0.3, 0.0, -9.0, 7.0)
    k.box("paving", -2.2, 2.2, -0.3, 0.0, 7.0, 34.0)      # 南大街 → 南门
    k.box("paving", 2.0, 6.0, -0.3, 0.0, -52.0, -9.0)     # 北街 → 北门
    k.box("paving", 15.0, 54.0, -0.3, 0.0, -2.0, 2.0)     # 东大街 → 东门
    k.box("paving", -54.0, -15.0, -0.3, 0.0, -2.0, 2.0)   # 西大街
    k.box("paving", -40.0, -37.0, -0.3, 0.0, -30.0, -2.0)  # 西坊偏巷
    for xa, xb, za, zb in ((-15.2, -2.2, 6.95, 7.2), (2.2, 15.2, 6.95, 7.2), (-15.2, -15.0, -9.0, -2.0),
                           (-15.2, -15.0, 2.0, 7.2), (15.0, 15.2, -9.0, -2.0), (15.0, 15.2, 2.0, 7.2)):
        k.box("stone", xa, xb, -0.05, 0.08, za, zb)
    return k.finish()


# ============================================================== 补景：民居、城墙、城门（不可走，只做景）
def build_house_a():
    """平房民居：5 x 4 m，粉墙木门格窗，硬山灰瓦。"""
    k = Kit("ly_house_a", ["stone", "plaster", "wood", "lattice", "tile"])
    k.box("stone", -2.6, 2.6, 0.0, 0.3, -2.1, 2.1)
    k.box("plaster", -2.5, 2.5, 0.3, 2.7, -2.0, 2.0)
    for x in (-2.5, 2.5):
        for z in (-2.0, 2.0):
            k.box("wood", x - 0.12, x + 0.12, 0.3, 2.7, z - 0.12, z + 0.12)
    k.box("wood", -0.55, 0.55, 0.3, 2.1, 1.98, 2.06)
    for cx in (-1.6, 1.6):
        k.box("wood", cx - 0.55, cx + 0.55, 1.0, 2.0, 1.98, 2.04)
        k.box("lattice", cx - 0.47, cx + 0.47, 1.08, 1.92, 2.04, 2.06)
    k.roof(-2.5, 2.5, -2.0, 2.0, 2.85, 3.9, over=0.4, thick=0.12, flare=0.12)
    return k.finish()


def build_house_b():
    """两层铺面：6 x 5 m，一层木板门面，二层夯土墙 + 格窗。"""
    k = Kit("ly_house_b", ["stone", "earth", "wood", "lattice", "tile"])
    k.box("stone", -3.1, 3.1, 0.0, 0.3, -2.6, 2.6)
    k.box("wood", -3.0, 3.0, 0.3, 2.6, -2.5, 2.5)
    for i in range(7):
        x = -3.0 + i * 1.0
        k.box("earth", x - 0.04, x + 0.04, 0.3, 2.6, 2.5, 2.56)
    k.box("wood", -3.2, 3.2, 2.6, 2.8, -2.6, 2.9)
    k.box("earth", -2.9, 2.9, 2.8, 5.0, -2.4, 2.4)
    for cx in (-1.5, 1.5):
        k.box("wood", cx - 0.7, cx + 0.7, 3.3, 4.5, 2.38, 2.44)
        k.box("lattice", cx - 0.6, cx + 0.6, 3.4, 4.4, 2.44, 2.46)
    k.roof(-2.9, 2.9, -2.4, 2.4, 5.1, 6.3, over=0.5, thick=0.14)
    return k.finish()


def build_wall_seg():
    """城墙段：长 10 m（沿 X），厚 3 m，高 6 m，墙顶垛口 + 内侧瓦檐。"""
    k = Kit("ly_wall_seg", ["earth", "stone", "tile"])
    k.box("stone", -5.0, 5.0, 0.0, 0.8, -1.6, 1.6)
    k.box("earth", -5.0, 5.0, 0.8, 6.0, -1.5, 1.5)
    for i in range(5):
        x = -4.5 + i * 2.0
        k.box("earth", x - 0.5, x + 0.5, 6.0, 6.7, 1.1, 1.5)
        k.box("earth", x - 0.5, x + 0.5, 6.0, 6.7, -1.5, -1.1)
    return k.finish()


def build_city_gate():
    """南门城楼：两段墩台 + 城门洞（宽 4.4 m，朱门）+ 门楼重檐。原点在门洞中心，墙沿 X。"""
    k = Kit("ly_city_gate", ["earth", "stone", "red", "door", "wood", "tile"])
    for xa, xb in ((-8.0, -2.4), (2.4, 8.0)):
        k.box("stone", xa, xb, 0.0, 0.8, -2.0, 2.0)
        k.box("earth", xa, xb, 0.8, 7.0, -1.9, 1.9)
    k.box("earth", -2.4, 2.4, 4.6, 7.0, -1.9, 1.9)
    k.box("door", -2.2, 2.2, 0.0, 4.6, -0.2, 0.0)
    k.box("stone", -8.2, 8.2, 7.0, 7.4, -2.1, 2.1)
    k.box("earth", -5.0, 5.0, 7.4, 9.4, -1.4, 1.4)
    for x in (-4.6, -1.6, 1.6, 4.6):
        k.column("red", x, 1.6, 0.16, 7.4, 9.4)
    k.roof(-5.0, 5.0, -1.4, 1.4, 9.5, 10.6, over=0.8)
    k.roof(-3.6, 3.6, -0.9, 0.9, 10.9, 12.0, over=0.5)
    return k.finish()


def build_well():
    """古井：八角石井栏 + 木辘轳架 + 小瓦顶，摆在广场中央。"""
    k = Kit("ly_well", ["stone", "wood", "tile"])
    hb.add_lathe_eng(k.bm, [(0.62, 0.0), (0.62, 0.62), (0.5, 0.62), (0.5, 0.1)], 8, 0.0, 0.0,
                     k.idx("stone"), k.uv, k.tw("stone"))
    for x in (-0.66, 0.66):
        k.box("wood", x - 0.06, x + 0.06, 0.0, 1.7, -0.06, 0.06)
    k.box("wood", -0.7, 0.7, 1.15, 1.25, -0.05, 0.05)
    k.roof(-0.7, 0.7, -0.45, 0.45, 1.7, 2.05, over=0.18, thick=0.07, flare=0.08)
    return k.finish()


def main():
    """`-- ly_inn ly_shuyuan` 只重导列出的几件（不存 .blend），不带参数则全部重建。"""
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    hb.reset_scene()
    built = {
        "ly_paifang.glb": build_paifang(),
        "ly_wuguan.glb": build_wuguan(),
        "ly_shuyuan.glb": build_shuyuan(),
        "ly_inn.glb": build_inn(),
        "ly_notice_board.glb": build_notice_board(),
        "ly_ground.glb": build_ground(),
        "ly_well.glb": build_well(),
        "ly_house_a.glb": build_house_a(),
        "ly_house_b.glb": build_house_b(),
        "ly_wall_seg.glb": build_wall_seg(),
        "ly_city_gate.glb": build_city_gate(),
    }
    # 摆开距离便于预览，导出时只导出选中物体（各自原点仍在底面中心）
    for fname, obj in built.items():
        if only and fname.removesuffix(".glb") not in only:
            continue
        export_one(obj, fname)
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        print(f"[ly] {fname}: tris={tris} zmin={hb.ground_z_min([obj]):.3f}")
    if not only:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "assets_build", "12_luoyang", "luoyang.blend"))


if __name__ == "__main__":
    main()
