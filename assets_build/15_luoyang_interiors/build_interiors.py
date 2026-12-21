"""洛阳第一批内景（任务 #19）Blender 5.3 模块化 GLB 建模脚本。

产出 6 个独立 GLB（严格遵守 assets_build/RULES.md、正面朝 -Y/导出 +Z、底贴 Z=0、无压缩 Y-Up、0.0175 m/px）：
  1. ly_int_wuguan_yard.glb    — 中州武馆演武院（青石院落、北演武石台与歇山敞廊「演武堂」、东墙月亮门、夯土瓦顶院墙、木桩石座、南门低槛灯笼）
  2. ly_int_weapon_rack.glb    — 武馆兵器架（枪、朴刀、齐眉棍，带朱红枪缨与精铁刃）
  3. ly_int_inn_hall.glb       — 洛水客栈大堂（暖木地板、L 形柜台与满墙红封酒坛「洛水佳酿」、通往二楼木楼梯与封梯木牌、红灯笼与暖光格窗）
  4. ly_int_inn_table_set.glb  — 客栈八仙木桌四凳套装（含青瓷茶壶、酒坛与碗盏）
  5. ly_int_shuyuan_hall.glb   — 洛邑书院讲堂（浅檀木地板青石边框、高台讲席、墨竹山水四扇屏风、讲案笔架、「明德笃学」匾、6 座高耸古籍书架、格窗暖灯）
  6. ly_int_scholar_desk.glb   — 书院木书案与条凳（含宣纸、书卷、砚台）

运行：
  /opt/homebrew/bin/blender --background --factory-startup --python assets_build/15_luoyang_interiors/build_interiors.py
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

TEX_INT = os.path.join(REPO, "assets_build", "15_luoyang_interiors", "textures")
TEX_LY = os.path.join(REPO, "assets_build", "12_luoyang", "textures")
EXPORTS = os.path.join(REPO, "assets_build", "exports")
GODOT_MODELS = os.path.join(REPO, "demos", "godot-cuihu", "assets", "models")

# 材质表：(材质名, 目录, 贴图前缀, extra kwargs)
# 注意：含 lantern_emissive / lattice_emissive 会在 Godot GlbLoader 中保留发光并支持 Nearest 采样
MAT_SPECS = {
    # 复用 12_luoyang 中原统一材质
    "earth": ("ly_int_rammed_earth", TEX_LY, "ly_rammed_earth", {"roughness": 0.92}),
    "tile": ("ly_int_roof_tile", TEX_LY, "ly_grey_tile", {"roughness": 0.72}),
    "red": ("ly_int_red_lacquer_wood", TEX_LY, "ly_red_lacquer", {"roughness": 0.56}),
    "wood": ("ly_int_dark_wood", TEX_LY, "ly_dark_wood", {"roughness": 0.74}),
    "stone": ("ly_int_stone_base", TEX_LY, "ly_stone", {"roughness": 0.86}),
    "door": ("ly_int_door_red_wood", TEX_LY, "ly_door_red", {"roughness": 0.52}),
    # 本次内景专属材质
    "yard_stone": ("ly_int_yard_stone", TEX_INT, "ly_int_yard_stone", {"roughness": 0.86}),
    "inn_floor": ("ly_int_inn_floor_wood", TEX_INT, "ly_int_inn_floor", {"roughness": 0.72}),
    "sy_floor": ("ly_int_shuyuan_floor_wood", TEX_INT, "ly_int_shuyuan_floor", {"roughness": 0.74}),
    "plaster": ("ly_int_warm_plaster", TEX_INT, "ly_int_warm_plaster", {"roughness": 0.90}),
    "fwood": ("ly_int_furniture_wood", TEX_INT, "ly_int_furniture_wood", {"roughness": 0.68}),
    "swood": ("ly_int_scholar_wood", TEX_INT, "ly_int_scholar_wood", {"roughness": 0.70}),
    "jar": ("ly_int_wine_jar", TEX_INT, "ly_int_wine_jar", {"roughness": 0.48}),
    "porcelain": ("ly_int_porcelain", TEX_INT, "ly_int_porcelain", {"roughness": 0.38}),
    "steel": ("ly_int_steel_metal", TEX_INT, "ly_int_steel", {"roughness": 0.36}),
    "books": ("ly_int_books_wood", TEX_INT, "ly_int_books", {"roughness": 0.84}),
    "paper": ("ly_int_paper", TEX_INT, "ly_int_paper", {"roughness": 0.88}),
    "crimson": ("ly_int_crimson_cloth", TEX_INT, "ly_int_crimson_cloth", {"roughness": 0.88}),
    "lantern": ("ly_int_lantern_emissive", TEX_INT, "ly_int_lantern_emissive", {"emission_strength": 0.85}),
    "lattice": ("ly_int_lattice_emissive", TEX_INT, "ly_int_lattice_emissive", {"emission_strength": 0.42}),
}


def img_size(tdir: str, prefix: str) -> tuple[int, int]:
    img = bpy.data.images.load(os.path.join(tdir, f"{prefix}_albedo.png"), check_existing=True)
    return img.size[0], img.size[1]


class InteriorKit:
    """每个 GLB 资产由一个干净的 bmesh + 材质槽构成。"""

    def __init__(self, name: str, slots: list[str]):
        self.name = name
        self.bm = bmesh.new()
        self.uv = hb.ensure_uv(self.bm)
        self.slots = list(slots)
        self.mats = [self._mat(s) for s in self.slots]

    def _mat(self, slot: str):
        if slot.startswith("art:"):
            prefix = slot.split(":", 1)[1]
            existing = bpy.data.materials.get(prefix)
            if existing is not None:
                return existing
            emis = 0.55 if "plaque" in prefix or "sign" in prefix else 0.0
            return hb.pixel_pbr_material(prefix, TEX_INT, prefix, roughness=0.72, emission_strength=emis)
        mname, tdir, prefix, kw = MAT_SPECS[slot]
        existing = bpy.data.materials.get(mname)
        if existing is not None:
            return existing
        return hb.pixel_pbr_material(mname, tdir, prefix, **kw)

    def idx(self, slot: str) -> int:
        return self.slots.index(slot)

    def tw(self, slot: str) -> int:
        _, tdir, prefix, _ = MAT_SPECS[slot]
        return img_size(tdir, prefix)[0]

    def box(self, slot: str, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float):
        return hb.add_box_eng(self.bm, x0, x1, y0, y1, z0, z1, self.idx(slot), self.uv, self.tw(slot))

    def hexa(self, slot: str, pts):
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

    def column(self, slot: str, cx: float, cz: float, r: float, y0: float, y1: float, seg: int = 8):
        hb.add_lathe_eng(self.bm, [(r, y0), (r, y1)], seg, cx, cz, self.idx(slot), self.uv, self.tw(slot))

    def lathe(self, slot: str, profile, cx: float, cz: float, seg: int = 10):
        hb.add_lathe_eng(self.bm, profile, seg, cx, cz, self.idx(slot), self.uv, self.tw(slot))

    def lantern(self, cx: float, y_top: float, cz: float, scale: float = 1.0):
        s = scale
        prof = [
            (0.04 * s, y_top - 0.56 * s),
            (0.15 * s, y_top - 0.46 * s),
            (0.19 * s, y_top - 0.32 * s),
            (0.15 * s, y_top - 0.18 * s),
            (0.04 * s, y_top - 0.08 * s),
        ]
        self.lathe("lantern", prof, cx, cz, seg=10)
        self.box("wood", cx - 0.016, cx + 0.016, y_top - 0.09 * s, y_top, cz - 0.016, cz + 0.016)
        self.box("wood", cx - 0.06 * s, cx + 0.06 * s, y_top - 0.10 * s, y_top - 0.06 * s, cz - 0.06 * s, cz + 0.06 * s)
        self.box("wood", cx - 0.05 * s, cx + 0.05 * s, y_top - 0.58 * s, y_top - 0.54 * s, cz - 0.05 * s, cz + 0.05 * s)

    def wine_jar(self, cx: float, y0: float, cz: float, scale: float = 1.0):
        s = scale
        prof = [
            (0.10 * s, y0),
            (0.16 * s, y0 + 0.10 * s),
            (0.17 * s, y0 + 0.24 * s),
            (0.12 * s, y0 + 0.34 * s),
            (0.08 * s, y0 + 0.39 * s),
            (0.10 * s, y0 + 0.43 * s),
        ]
        self.lathe("jar", prof, cx, cz, seg=10)

    def plaque_panel(self, slot: str, cx: float, cy: float, z: float, w: float, h: float, depth: float = 0.05, frame_slot: str = "wood"):
        """带木框的整贴图牌匾/画心，正面朝 +Z（引擎）。"""
        self.box(frame_slot, cx - w / 2 - 0.05, cx + w / 2 + 0.05, cy - h / 2 - 0.05, cy + h / 2 + 0.05, z - depth, z)
        zf = z + 0.003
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
        uvs = {vs[0]: (0.0, 0.0), vs[1]: (1.0, 0.0), vs[2]: (1.0, 1.0), vs[3]: (0.0, 1.0)}
        for loop in f.loops:
            loop[self.uv].uv = uvs[loop.vert]

    def roof(self, x0: float, x1: float, z_back: float, z_front: float, y_eave: float, y_ridge: float, over: float = 0.40, thick: float = 0.14):
        zc = (z_back + z_front) / 2.0
        xa, xb = x0 - over, x1 + over
        zf, zb = z_front + over, z_back - over
        ye = y_eave - over * (y_ridge - y_eave) / max(0.05, (z_front - zc))
        for zs, ze in ((zf, zc), (zb, zc)):
            self.hexa("tile", [
                (xa, ye - thick, zs), (xb, ye - thick, zs), (xa, y_ridge - thick, ze), (xb, y_ridge - thick, ze),
                (xa, ye, zs), (xb, ye, zs), (xa, y_ridge, ze), (xb, y_ridge, ze),
            ])
        self.box("tile", xa - 0.04, xb + 0.04, y_ridge - 0.04, y_ridge + 0.14, zc - 0.10, zc + 0.10)

    def wall_cap(self, x0: float, x1: float, z0: float, z1: float, y_base: float):
        """院墙瓦顶压檐（沿 X 或 Z 均可）。"""
        if abs(x1 - x0) >= abs(z1 - z0):
            self.roof(x0, x1, z0, z1, y_base + 0.04, y_base + 0.30, over=0.12, thick=0.09)
        else:
            xc = (x0 + x1) / 2.0
            za, zb = z0 - 0.10, z1 + 0.10
            xa, xb = x0 - 0.12, x1 + 0.12
            ye, yr, t = y_base + 0.02, y_base + 0.28, 0.09
            for xs, xe in ((xa, xc), (xb, xc)):
                self.hexa("tile", [
                    (xs, ye - t, za), (xs, ye - t, zb), (xe, yr - t, za), (xe, yr - t, zb),
                    (xs, ye, za), (xs, ye, zb), (xe, yr, za), (xe, yr, zb),
                ])
            self.box("tile", xc - 0.08, xc + 0.08, yr - 0.04, yr + 0.10, za, zb)

    def finish(self):
        return hb.bmesh_to_object(self.bm, self.name, self.mats)


def export_both(obj, fname: str) -> None:
    for o in bpy.context.scene.objects:
        o.select_set(o == obj)
    bpy.context.view_layer.objects.active = obj
    hb.export_glb(os.path.join(EXPORTS, fname), selected_only=True)
    hb.export_glb(os.path.join(GODOT_MODELS, fname), selected_only=True)


# ===================================================================== 1. 中州武馆 · 演武院
def build_wuguan_yard():
    """半室外青石演武院：宽 11.6m × 深 9.2m。
    - 地面青石铺装（Z in [-4.6, 4.6], X in [-5.8, 5.8]）
    - 北侧演武石台（Y=0.24, Z in [-4.5, -2.0]）+ 敞廊厅檐（「演武堂」匾 + 朱柱 + 红灯笼）
    - 东墙圆拱月亮门（Z in [-1.1, 1.1]，露出院外秋竹视野）+ 西墙夯土瓦顶
    - 院中木桩石底座（X=1.75, Z=0.35）+ 石锁练功石具
    - 南侧低槛敞口大门（留出完整相机视野，两侧矮门墩与红灯笼）
    """
    k = InteriorKit(
        "ly_int_wuguan_yard",
        ["yard_stone", "stone", "earth", "tile", "red", "wood", "plaster", "door", "crimson", "lantern", "art:ly_int_plaque_yanwu"],
    )

    # 1. 青石地基与院落铺地（底面贴 Z=0，表面 y=0.0；主体从 y=0.0 向下做厚 0.0 避免 z_min < 0 -> 铺地做 y in [0.0, 0.04] 与碰撞 0.0 贴齐！）
    # 注意 RULES.md: 底部贴齐 Z=0，所以把地基顶面设在 y=0.02 或地板贴 y=0.00..0.02（角色脚底 0.00 误差仅 2cm 肉眼不可察且绝不穿地/浮空）
    # 更优：把外框石缘放在 y=0.0..0.06，中央地砖做 y=0.0..0.008（厚 8mm，底面正好 0.000，顶面几乎 0.008！）
    k.box("yard_stone", -5.9, 5.9, 0.0, 0.02, -4.7, 4.7)
    # 院外东侧月亮门外延伸的一小片青石过渡地面
    k.box("yard_stone", 5.8, 7.6, 0.0, 0.02, -2.0, 2.0)

    # 2. 北侧演武石台（Y=0.24）与正中两级宽台阶（X in [-1.5, 1.5], Z in [-2.0, -1.4]）
    k.box("stone", -4.6, 4.6, 0.0, 0.24, -4.5, -2.0)
    k.box("stone", -1.55, 1.55, 0.0, 0.16, -2.0, -1.70)
    k.box("stone", -1.55, 1.55, 0.0, 0.08, -1.70, -1.40)
    # 石台中央朱红练武毯微凸装饰
    k.box("crimson", -1.8, 1.8, 0.24, 0.255, -3.5, -2.25)

    # 3. 北侧「演武堂」敞廊正厅（背墙 Z=-4.45，敞檐柱 Z=-3.25，屋顶挑至 Z=-2.45）
    k.box("stone", -4.4, 4.4, 0.24, 0.65, -4.55, -4.15)
    k.box("plaster", -4.3, 4.3, 0.65, 3.35, -4.50, -4.22)
    k.box("wood", -4.35, 4.35, 3.25, 3.50, -4.55, -3.15)
    # 正中朱门板壁与门框
    k.box("wood", -1.15, 1.15, 0.24, 2.55, -4.24, -4.12)
    k.box("door", -0.95, 0.95, 0.26, 2.42, -4.14, -4.08)
    # 四根朱漆廊柱 + 柱础
    for x in (-3.8, -1.45, 1.45, 3.8):
        k.box("stone", x - 0.22, x + 0.22, 0.24, 0.36, -3.47, -3.03)
        k.column("red", x, -3.25, 0.14, 0.36, 3.35, seg=8)
    # 额枋 + 「演武堂」金字匾 + 两盏红灯笼（屋檐抬高确保 16.5° 游戏俯视角 100% 完整露出匾额）
    k.box("red", -4.0, 4.0, 3.05, 3.40, -3.36, -3.14)
    k.plaque_panel("art:ly_int_plaque_yanwu", 0.0, 2.72, -3.04, 1.80, 0.50, depth=0.06)
    k.roof(-4.2, 4.2, -4.55, -2.95, 3.74, 4.92, over=0.36, thick=0.14)
    k.lantern(-2.55, 3.16, -3.02, 0.90)
    k.lantern(2.55, 3.16, -3.02, 0.90)

    # 4. 北侧两侧夯土院墙（衔接正厅至东西转角）
    for xa, xb in ((-5.9, -4.3), (4.3, 5.9)):
        k.box("stone", xa, xb, 0.0, 0.38, -4.65, -4.20)
        k.box("earth", xa, xb, 0.38, 2.35, -4.60, -4.24)
        k.wall_cap(xa, xb, -4.62, -4.22, 2.35)

    # 5. 西侧夯土院墙（X=-5.80, Z in [-4.5, 4.5]）+ 瓦顶
    k.box("stone", -5.98, -5.56, 0.0, 0.38, -4.55, 4.55)
    k.box("earth", -5.94, -5.60, 0.38, 2.35, -4.50, 4.50)
    k.wall_cap(-5.96, -5.58, -4.50, 4.50, 2.35)

    # 6. 东侧院墙 + 标志性圆形月亮门（Moon Gate，中心 Z=0.15，门洞半径 1.05m，圆心 Y=1.22）
    # 北段墙（Z in [-4.5, -1.05]）
    k.box("stone", 5.56, 5.98, 0.0, 0.38, -4.55, -1.05)
    k.box("earth", 5.60, 5.94, 0.38, 2.35, -4.50, -1.05)
    k.wall_cap(5.58, 5.96, -4.50, -1.05, 2.35)
    # 南段墙（Z in [1.35, 4.55]）
    k.box("stone", 5.56, 5.98, 0.0, 0.38, 1.35, 4.55)
    k.box("earth", 5.60, 5.94, 0.38, 2.35, 1.35, 4.50)
    k.wall_cap(5.58, 5.96, 1.35, 4.50, 2.35)
    # 月亮门过梁段（Z in [-1.05, 1.35], 拱顶上方 Y in [2.12, 2.52] + 门框八角石券与青石门槛）
    k.box("stone", 5.54, 6.00, 0.0, 0.14, -1.05, 1.35)
    k.box("earth", 5.60, 5.94, 2.18, 2.52, -1.10, 1.40)
    k.wall_cap(5.58, 5.96, -1.10, 1.40, 2.52)
    # 月亮门圆拱石框（用 10 段梯形石拱沿圆弧包边，干净通透）
    mc_z, mc_y, r_in, r_out = 0.15, 1.12, 0.96, 1.18
    for i in range(10):
        a0 = math.radians(-18 + i * 21.6)
        a1 = math.radians(-18 + (i + 1) * 21.6)
        z_i0, y_i0 = mc_z + math.cos(a0) * r_in, max(0.14, mc_y + math.sin(a0) * r_in)
        z_i1, y_i1 = mc_z + math.cos(a1) * r_in, max(0.14, mc_y + math.sin(a1) * r_in)
        z_o0, y_o0 = mc_z + math.cos(a0) * r_out, max(0.14, mc_y + math.sin(a0) * r_out)
        z_o1, y_o1 = mc_z + math.cos(a1) * r_out, max(0.14, mc_y + math.sin(a1) * r_out)
        k.hexa("stone", [
            (5.53, y_i0, z_i0), (6.01, y_i0, z_i0), (5.53, y_i1, z_i1), (6.01, y_i1, z_i1),
            (5.53, y_o0, z_o0), (6.01, y_o0, z_o0), (5.53, y_o1, z_o1), (6.01, y_o1, z_o1),
        ])
    # 月亮门两侧斜角夯土护肩
    k.box("earth", 5.60, 5.94, 1.80, 2.25, -1.12, -0.78)
    k.box("earth", 5.60, 5.94, 1.80, 2.25, 1.08, 1.42)

    # 7. 南侧剖切低槛（高度 <= 0.65m，绝不挡镜头！两侧矮门墩+石槛提示出口方位）
    for xa, xb in ((-5.95, -1.45), (1.45, 5.95)):
        k.box("stone", xa, xb, 0.0, 0.32, 4.35, 4.72)
    # 出口门柱矮墩 + 石门槛
    k.box("stone", -1.45, 1.45, 0.0, 0.08, 4.42, 4.68)
    for sx in (-1.58, 1.58):
        k.box("stone", sx - 0.24, sx + 0.24, 0.0, 0.56, 4.28, 4.76)
        k.box("wood", sx - 0.14, sx + 0.14, 0.56, 0.92, 4.40, 4.64)
        k.lantern(sx, 0.96, 4.28, 0.54)

    # 8. 院中练功木桩青石底座（X=1.75, Z=0.35）+ 练功石锁两只（X=-3.9, Z=1.8）
    k.lathe("stone", [(0.60, 0.0), (0.56, 0.08), (0.44, 0.10)], 1.75, 0.35, seg=12)
    k.lathe("wood", [(0.45, 0.08), (0.43, 0.11)], 1.75, 0.35, seg=12)
    for idx_s, (sx, sz) in enumerate(((-4.2, 1.55), (-3.5, 2.05))):
        k.box("stone", sx - 0.22, sx + 0.22, 0.0, 0.26, sz - 0.14, sz + 0.14)
        k.box("stone", sx - 0.16, sx + 0.16, 0.26, 0.42, sz - 0.06, sz + 0.06)
        k.box("wood", sx - 0.08, sx + 0.08, 0.32, 0.38, sz - 0.04, sz + 0.04)

    return k.finish()


# ===================================================================== 2. 武馆兵器架
def build_weapon_rack():
    """经典中式双层兵器架：宽 2.2m × 高 1.85m，陈列长枪 3 杆（朱红枪缨）、朴刀 2 口、齐眉棍 2 根。"""
    k = InteriorKit("ly_int_weapon_rack", ["fwood", "wood", "steel", "crimson"])

    # 底座脚墩 + 立柱 + 上下横梁
    for sx in (-1.02, 1.02):
        k.box("wood", sx - 0.10, sx + 0.10, 0.0, 0.12, -0.34, 0.34)
        k.box("fwood", sx - 0.055, sx + 0.055, 0.12, 1.72, -0.055, 0.055)
        k.box("wood", sx - 0.08, sx + 0.08, 1.70, 1.80, -0.08, 0.08)
    k.box("wood", -1.04, 1.04, 0.04, 0.11, -0.06, 0.12)  # 底部兵器托槽横木（所有兵器脚底稳落）
    k.box("fwood", -1.12, 1.12, 0.32, 0.40, -0.05, 0.05)
    k.box("fwood", -1.14, 1.14, 1.18, 1.26, -0.05, 0.05)
    k.box("wood", -1.16, 1.16, 1.62, 1.70, -0.06, 0.06)

    # 3 杆红缨长枪（左侧 X = -0.72, -0.44, -0.16）
    for wx in (-0.72, -0.44, -0.16):
        k.column("fwood", wx, 0.07, 0.022, 0.04, 1.78, seg=6)
        # 朱红枪缨
        k.lathe("crimson", [(0.055, 1.68), (0.045, 1.76), (0.025, 1.82)], wx, 0.07, seg=6)
        # 精铁枪头
        k.lathe("steel", [(0.024, 1.82), (0.042, 1.90), (0.004, 2.12)], wx, 0.07, seg=6)

    # 2 口黑铁朴刀（中右侧 X = 0.18, 0.46）
    for wx in (0.18, 0.46):
        k.column("wood", wx, 0.07, 0.024, 0.10, 0.72, seg=6)
        k.box("steel", wx - 0.06, wx + 0.06, 0.70, 0.75, 0.03, 0.11)  # 刀盘
        k.hexa("steel", [
            (wx - 0.02, 0.75, 0.055), (wx + 0.06, 0.75, 0.055), (wx - 0.02, 1.56, 0.055), (wx + 0.085, 1.50, 0.055),
            (wx - 0.02, 0.75, 0.085), (wx + 0.06, 0.75, 0.085), (wx - 0.02, 1.56, 0.085), (wx + 0.085, 1.50, 0.085),
        ])

    # 2 根齐眉木棍（最右 X = 0.74, 0.88）
    for wx in (0.74, 0.88):
        k.column("fwood", wx, 0.07, 0.025, 0.04, 1.86, seg=6)
        k.column("steel", wx, 0.07, 0.028, 1.78, 1.86, seg=6)

    return k.finish()


# ===================================================================== 3. 洛水客栈 · 大堂
def build_inn_hall():
    """温暖室内客栈大堂：宽 10.4m × 深 7.6m（北东西三面完整墙体 + 窗格 + 南侧剖切低槛）。
    - 西北角 L 形深木柜台（X in [-4.55, -0.55], Z in [-2.65, -1.70]）与高耸酒坛墙（12 只红封酒坛 + 「洛水佳酿」匾）
    - 东北角通往二楼的 10 级木楼梯（X in [2.35, 4.95], Z in [-3.55, -0.25]）+ 二楼平台栏杆 +「二楼修葺」木牌
    - 顶部后半木梁桁架 + 4 盏暖光红灯笼 + 东西暖光格窗
    """
    k = InteriorKit(
        "ly_int_inn_hall",
        [
            "inn_floor", "stone", "plaster", "wood", "fwood", "red", "jar",
            "porcelain", "lantern", "lattice",
            "art:ly_int_plaque_inn", "art:ly_int_sign_upstairs",
        ],
    )

    W, D = 10.4, 7.6
    hx_w, hz_d = W / 2.0, D / 2.0  # 5.2, 3.8

    # 1. 暖木地板与四周地脚线
    k.box("inn_floor", -hx_w, hx_w, 0.0, 0.02, -hz_d, hz_d)

    # 2. 北墙（Z = -3.80，高 3.7m，下半木护墙板 + 上半暖粉墙 + 木柱）
    k.box("wood", -hx_w - 0.18, hx_w + 0.18, 0.0, 1.05, -hz_d - 0.24, -hz_d)
    k.box("plaster", -hx_w - 0.18, hx_w + 0.18, 1.05, 3.70, -hz_d - 0.24, -hz_d)
    k.box("wood", -hx_w - 0.20, hx_w + 0.20, 3.56, 3.80, -hz_d - 0.26, -hz_d + 0.08)

    # 西墙（X = -5.20，带两扇暖光格窗）
    k.box("wood", -hx_w - 0.24, -hx_w, 0.0, 1.05, -hz_d - 0.24, hz_d + 0.16)
    k.box("plaster", -hx_w - 0.24, -hx_w, 1.05, 3.70, -hz_d - 0.24, hz_d + 0.16)
    k.box("wood", -hx_w - 0.26, -hx_w + 0.08, 3.56, 3.80, -hz_d - 0.26, hz_d + 0.16)
    for wz in (-0.95, 1.45):
        k.box("wood", -hx_w - 0.04, -hx_w + 0.06, 1.18, 2.52, wz - 0.72, wz + 0.72)
        k.box("lattice", -hx_w + 0.05, -hx_w + 0.08, 1.28, 2.42, wz - 0.62, wz + 0.62)

    # 东墙（X = +5.20，带一扇暖光格窗）
    k.box("wood", hx_w, hx_w + 0.24, 0.0, 1.05, -hz_d - 0.24, hz_d + 0.16)
    k.box("plaster", hx_w, hx_w + 0.24, 1.05, 3.70, -hz_d - 0.24, hz_d + 0.16)
    k.box("wood", hx_w - 0.08, hx_w + 0.26, 3.56, 3.80, -hz_d - 0.26, hz_d + 0.16)
    k.box("wood", hx_w - 0.06, hx_w + 0.04, 1.18, 2.52, 0.75, 2.25)
    k.box("lattice", hx_w - 0.08, hx_w - 0.05, 1.28, 2.42, 0.85, 2.15)

    # 内部立柱与贴北墙横梁（敞开中空微缩屋顶剖切，绝不遮挡「洛水佳酿」匾额或俯视视线）
    for px in (-5.05, -1.65, 1.65, 5.05):
        k.column("wood", px, -hz_d + 0.14, 0.13, 0.0, 3.60, seg=8)
    for px in (-5.05, 5.05):
        k.column("wood", px, 0.15, 0.13, 0.0, 3.60, seg=8)
        k.column("wood", px, 3.60, 0.13, 0.0, 0.85, seg=8)
    # 贴北墙顶梁 + 两侧挂灯短挑梁
    k.box("wood", -hx_w, hx_w, 3.44, 3.64, -3.72, -3.50)

    # 3. 西北角柜台与满墙酒坛架（X in [-4.55, -0.55]）
    # 后方高酒坛木架（Z in [-3.74, -3.18], 高 2.48m，上方完整留出「洛水佳酿」匾额空间）
    k.box("fwood", -4.65, -0.55, 0.0, 2.48, -3.75, -3.65)
    for sx in (-4.60, -3.28, -1.95, -0.60):
        k.box("wood", sx - 0.06, sx + 0.06, 0.0, 2.48, -3.72, -3.18)
    for sy in (0.12, 0.80, 1.48, 2.16, 2.46):
        k.box("fwood", -4.66, -0.54, sy - 0.035, sy + 0.035, -3.72, -3.18)
    # 18 只红封酒坛排布在酒架三层
    for sy in (0.155, 0.835, 1.515):
        for jx in (-4.18, -3.68, -2.86, -2.36, -1.52, -1.02):
            k.wine_jar(jx, sy, -3.44, 0.90 if sy < 0.8 else 0.80)
    # 「洛水佳酿」匾额挂在酒架正上方，完全不被梁遮挡
    k.plaque_panel("art:ly_int_plaque_inn", -2.60, 2.94, -3.52, 1.80, 0.48, depth=0.06)

    # 前部 L 形掌柜柜台（台面高 1.00m，正面 Z=-1.75，朱漆面板配深木框，西侧回折至 Z=-3.15）
    k.box("fwood", -4.58, -0.55, 0.0, 0.96, -2.18, -1.75)
    k.box("wood", -4.64, -0.48, 0.96, 1.04, -2.24, -1.68)  # 挑出深木台面
    k.box("red", -4.38, -0.74, 0.24, 0.82, -1.76, -1.73)  # 柜台前典雅朱漆面板
    for bx in (-3.50, -2.56, -1.62):
        k.box("wood", bx - 0.04, bx + 0.04, 0.20, 0.86, -1.77, -1.71)  # 柜台竖木棂装饰
    k.box("fwood", -4.58, -4.10, 0.0, 0.96, -3.18, -2.18)
    k.box("wood", -4.64, -4.04, 0.96, 1.04, -3.18, -2.18)
    # 柜台上的账本、茶壶与两只酒坛
    k.box("wood", -1.45, -0.95, 1.04, 1.08, -2.08, -1.80)  # 算盘框
    k.lathe("porcelain", [(0.07, 1.04), (0.11, 1.12), (0.09, 1.22), (0.04, 1.26)], -3.45, -1.94, seg=8)
    k.wine_jar(-4.22, 1.04, -1.96, 0.72)

    # 4. 东北角通往二楼的木楼梯（沿东墙由南向北拾级而上：Z=+0.10 -> Z=-2.40，再接二楼挑台 Z=-2.40..-3.75）
    stair_x0, stair_x1 = 3.20, 4.98
    steps = 9
    for i in range(steps):
        y_top = (i + 1) * 0.24
        z_front = 0.20 - i * 0.29
        z_back = z_front - 0.31
        k.box("fwood", stair_x0, stair_x1, 0.0, y_top, z_back, z_front)
    # 二楼挑台与护栏（Y = 2.16m，X in [1.95, 5.10], Z in [-3.76, -2.40]）
    k.box("wood", 1.95, 5.10, 2.00, 2.20, -3.76, -2.38)
    # 挑台支撑立柱
    k.column("wood", 2.08, -2.50, 0.11, 0.0, 2.02, seg=8)
    # 二楼挑台前栏杆（扶手 Y=3.02）
    k.box("wood", 1.95, 3.25, 2.94, 3.04, -2.46, -2.36)
    for rx in (2.02, 2.42, 2.82, 3.20):
        k.box("fwood", rx - 0.035, rx + 0.035, 2.20, 2.94, -2.44, -2.38)
    # 楼梯内侧斜扶手 + 立柱
    k.box("wood", stair_x0 - 0.06, stair_x0 + 0.06, 0.0, 1.02, 0.10, 0.24)
    k.box("wood", stair_x0 - 0.06, stair_x0 + 0.06, 1.20, 2.20, -1.25, -1.11)
    k.hexa("wood", [
        (stair_x0 - 0.05, 0.94, 0.20), (stair_x0 + 0.05, 0.94, 0.20), (stair_x0 - 0.05, 2.94, -2.42), (stair_x0 + 0.05, 2.94, -2.42),
        (stair_x0 - 0.05, 1.04, 0.20), (stair_x0 + 0.05, 1.04, 0.20), (stair_x0 - 0.05, 3.04, -2.42), (stair_x0 + 0.05, 3.04, -2.42),
    ])
    # 封梯木牌「二楼修葺」横置在楼梯口第 2 级上方
    k.box("wood", stair_x0 + 0.12, stair_x1 - 0.12, 0.88, 0.94, -0.18, -0.12)
    k.plaque_panel("art:ly_int_sign_upstairs", (stair_x0 + stair_x1) * 0.5, 0.96, -0.06, 0.90, 0.34, depth=0.04, frame_slot="fwood")

    # 5. 大堂悬吊暖光红灯笼（北墙挑架 2 盏 + 二楼挑台 1 盏 + 东西墙壁灯 2 盏，全部高悬且绝不遮挡视角）
    for lx in (-4.40, -0.60, 1.30):
        k.box("wood", lx - 0.04, lx + 0.04, 3.22, 3.28, -3.72, -3.02)
        k.lantern(lx, 3.22, -3.05, 0.82)
    k.box("wood", -hx_w, -hx_w + 0.44, 2.75, 2.82, 2.38, 2.46)
    k.lantern(-hx_w + 0.36, 2.75, 2.42, 0.72)
    k.box("wood", hx_w - 0.44, hx_w, 2.75, 2.82, 2.38, 2.46)
    k.lantern(hx_w - 0.36, 2.75, 2.42, 0.72)

    # 6. 南侧剖切低槛与矮门柱墩（高度 <= 0.65m，微缩剖面通透无遮挡，清晰标明出门方位）
    for xa, xb in ((-hx_w - 0.18, -1.22), (1.22, hx_w + 0.18)):
        k.box("wood", xa, xb, 0.0, 0.32, hz_d - 0.04, hz_d + 0.20)
    k.box("stone", -1.22, 1.22, 0.0, 0.08, hz_d - 0.02, hz_d + 0.22)
    for sx in (-1.34, 1.34):
        k.box("stone", sx - 0.16, sx + 0.16, 0.0, 0.18, hz_d - 0.08, hz_d + 0.24)
        k.box("wood", sx - 0.13, sx + 0.13, 0.18, 0.66, hz_d - 0.05, hz_d + 0.20)

    return k.finish()


# ===================================================================== 4. 客栈八仙木桌四凳套装
def build_inn_table_set():
    """八仙木方桌（0.96×0.96×0.76m）+ 四只长方木凳 + 桌上一壶两盏一小坛酒。"""
    k = InteriorKit("ly_int_inn_table_set", ["fwood", "wood", "porcelain", "jar"])

    # 桌面与桌腿
    k.box("fwood", -0.48, 0.48, 0.70, 0.76, -0.48, 0.48)
    k.box("wood", -0.42, 0.42, 0.62, 0.70, -0.42, 0.42)
    for sx in (-0.40, 0.40):
        for sz in (-0.40, 0.40):
            k.box("wood", sx - 0.045, sx + 0.045, 0.0, 0.64, sz - 0.045, sz + 0.045)
    # 桌底横撑
    k.box("wood", -0.38, 0.38, 0.18, 0.23, -0.40, -0.36)
    k.box("wood", -0.38, 0.38, 0.18, 0.23, 0.36, 0.40)

    # 四只木凳（东西南北自然拉开微距）
    stools = [
        (0.0, -0.74, 0.44, 0.24),
        (0.0, 0.74, 0.44, 0.24),
        (-0.74, 0.0, 0.24, 0.44),
        (0.74, 0.0, 0.24, 0.44),
    ]
    for cx, cz, sw, sd in stools:
        k.box("fwood", cx - sw / 2, cx + sw / 2, 0.42, 0.47, cz - sd / 2, cz + sd / 2)
        for lx in (-sw * 0.36, sw * 0.36):
            for lz in (-sd * 0.36, sd * 0.36):
                k.box("wood", cx + lx - 0.03, cx + lx + 0.03, 0.0, 0.42, cz + lz - 0.03, cz + lz + 0.03)

    # 桌面茶壶、两只青瓷碗与小酒坛
    k.lathe("porcelain", [(0.055, 0.76), (0.088, 0.83), (0.075, 0.91), (0.035, 0.95)], -0.14, -0.06, seg=8)
    for bx, bz in ((0.14, 0.14), (-0.12, 0.18)):
        k.lathe("porcelain", [(0.045, 0.76), (0.068, 0.82)], bx, bz, seg=8)
    k.wine_jar(0.18, 0.76, -0.16, 0.52)

    return k.finish()


# ===================================================================== 5. 洛邑书院 · 讲堂
def build_shuyuan_hall():
    """清雅书香书院讲堂：宽 10.4m × 深 7.6m（北东西三面完整墙体 + 暖光格窗 + 南侧剖切低槛）。
    - 北侧高台讲席（Y=0.22, X in [-2.8, 2.8], Z in [-3.6, -1.55]）+ 四扇墨竹山水屏风 + 讲案与挂笔架
    - 「明德笃学」高悬牌匾 + 两扇格窗透入柔和天光
    - 6 座高耸古籍书架（北墙两侧 2 座 + 西墙 2 座 + 东墙 2 座，满载五色线装古籍）
    """
    k = InteriorKit(
        "ly_int_shuyuan_hall",
        [
            "sy_floor", "stone", "plaster", "wood", "swood", "books",
            "paper", "porcelain", "lantern", "lattice",
            "art:ly_int_plaque_shuyuan", "art:ly_int_screen_art",
        ],
    )

    W, D = 10.4, 7.6
    hx_w, hz_d = W / 2.0, D / 2.0

    # 1. 浅檀木地板 + 青石四周镶边
    k.box("sy_floor", -hx_w, hx_w, 0.0, 0.02, -hz_d, hz_d)
    k.box("stone", -hx_w, hx_w, 0.0, 0.03, hz_d - 0.36, hz_d)

    # 2. 北东西粉墙与木框立柱
    k.box("swood", -hx_w - 0.18, hx_w + 0.18, 0.0, 0.92, -hz_d - 0.24, -hz_d)
    k.box("plaster", -hx_w - 0.18, hx_w + 0.18, 0.92, 3.80, -hz_d - 0.24, -hz_d)
    k.box("wood", -hx_w - 0.20, hx_w + 0.20, 3.66, 3.90, -hz_d - 0.26, -hz_d + 0.08)

    # 西墙 + 窗格
    k.box("swood", -hx_w - 0.24, -hx_w, 0.0, 0.92, -hz_d - 0.24, hz_d + 0.16)
    k.box("plaster", -hx_w - 0.24, -hx_w, 0.92, 3.80, -hz_d - 0.24, hz_d + 0.16)
    k.box("wood", -hx_w - 0.26, -hx_w + 0.08, 3.66, 3.90, -hz_d - 0.26, hz_d + 0.16)
    k.box("wood", -hx_w - 0.04, -hx_w + 0.06, 1.35, 2.75, -0.58, 0.58)
    k.box("lattice", -hx_w + 0.05, -hx_w + 0.08, 1.45, 2.65, -0.48, 0.48)

    # 东墙 + 窗格
    k.box("swood", hx_w, hx_w + 0.24, 0.0, 0.92, -hz_d - 0.24, hz_d + 0.16)
    k.box("plaster", hx_w, hx_w + 0.24, 0.92, 3.80, -hz_d - 0.24, hz_d + 0.16)
    k.box("wood", hx_w - 0.08, hx_w + 0.26, 3.66, 3.90, -hz_d - 0.26, hz_d + 0.16)
    k.box("wood", hx_w - 0.06, hx_w + 0.04, 1.35, 2.75, -0.58, 0.58)
    k.box("lattice", hx_w - 0.08, hx_w - 0.05, 1.45, 2.65, -0.48, 0.48)

    # 北墙两侧高窗（讲台匾额左右透出清朗天光）
    for wx in (-2.05, 2.05):
        k.box("wood", wx - 0.62, wx + 0.62, 2.25, 3.30, -hz_d - 0.04, -hz_d + 0.06)
        k.box("lattice", wx - 0.52, wx + 0.52, 2.35, 3.20, -hz_d + 0.05, -hz_d + 0.08)

    # 室内木柱与贴北墙顶梁（无居中横梁遮挡「明德笃学」牌匾！）
    for px in (-5.05, -2.95, 2.95, 5.05):
        k.column("wood", px, -hz_d + 0.14, 0.12, 0.0, 3.70, seg=8)
    k.box("wood", -hx_w, hx_w, 3.56, 3.76, -3.72, -3.50)

    # 3. 北侧高台讲席（Y=0.22）+ 前方台阶 + 四扇墨竹山水屏风 + 「明德笃学」牌匾
    k.box("swood", -2.85, 2.85, 0.0, 0.22, -3.65, -1.55)
    k.box("stone", -1.40, 1.40, 0.0, 0.11, -1.55, -1.20)
    k.plaque_panel("art:ly_int_plaque_shuyuan", 0.0, 2.96, -3.62, 1.90, 0.50, depth=0.06)
    # 墨竹山水屏风（底座 + 3.4m×1.7m 画心）
    k.box("wood", -1.84, 1.84, 0.22, 0.36, -3.32, -3.14)
    k.plaque_panel("art:ly_int_screen_art", 0.0, 1.24, -3.20, 3.40, 1.70, depth=0.07, frame_slot="wood")

    # 讲席主书案 + 宣纸竹简 + 笔架（立于讲台正中 Z=-2.28）
    k.box("swood", -0.85, 0.85, 0.92, 0.98, -2.56, -1.96)
    k.box("wood", -0.78, 0.78, 0.22, 0.92, -2.50, -2.02)
    k.box("paper", -0.45, 0.22, 0.98, 1.00, -2.42, -2.08)
    # 笔架（讲案东侧）
    bx, bz = 0.58, -2.26
    k.box("wood", bx - 0.16, bx + 0.16, 0.98, 1.02, bz - 0.06, bz + 0.06)
    k.box("wood", bx - 0.14, bx - 0.11, 1.02, 1.38, bz - 0.02, bz + 0.02)
    k.box("wood", bx + 0.11, bx + 0.14, 1.02, 1.38, bz - 0.02, bz + 0.02)
    k.box("wood", bx - 0.18, bx + 0.18, 1.36, 1.40, bz - 0.025, bz + 0.025)
    for bpx in (-0.07, 0.0, 0.07):
        k.column("swood", bx + bpx, bz, 0.011, 1.12, 1.36, seg=6)
    # 砚台与青瓷笔洗
    k.box("stone", -0.68, -0.52, 0.98, 1.03, -2.32, -2.14)
    k.lathe("porcelain", [(0.05, 0.98), (0.065, 1.06)], 0.36, -2.12, seg=8)

    # 4. 6 座高耸古籍书架（高度 2.65m）
    def add_bookshelf_ns(cx: float, cz: float, width: float = 1.68):
        """面朝 +Z 的北墙书架。"""
        hw = width / 2.0
        k.box("wood", cx - hw, cx + hw, 0.0, 2.68, cz - 0.34, cz - 0.26)  # 背板
        for sx in (cx - hw, cx, cx + hw):
            k.box("wood", sx - 0.045, sx + 0.045, 0.0, 2.68, cz - 0.32, cz + 0.22)
        for sy in (0.10, 0.62, 1.14, 1.66, 2.18, 2.64):
            k.box("swood", cx - hw - 0.04, cx + hw + 0.04, sy - 0.035, sy + 0.035, cz - 0.32, cz + 0.24)
        # 书脊填充块（稍微内凹 0.06m）
        k.box("books", cx - hw + 0.06, cx + hw - 0.06, 0.14, 2.60, cz - 0.25, cz + 0.14)

    def add_bookshelf_ew(cx: float, cz: float, side_sign: float, length: float = 1.72):
        """贴西墙(side_sign=-1，朝+X)或贴东墙(side_sign=+1，朝-X)的高书架。"""
        hl = length / 2.0
        x_back = cx + side_sign * 0.26
        x_front = cx - side_sign * 0.24
        xb0, xb1 = sorted((x_back, x_back - side_sign * 0.08))
        k.box("wood", xb0, xb1, 0.0, 2.68, cz - hl, cz + hl)
        for sz in (cz - hl, cz, cz + hl):
            k.box("wood", min(x_back, x_front), max(x_back, x_front), 0.0, 2.68, sz - 0.045, sz + 0.045)
        for sy in (0.10, 0.62, 1.14, 1.66, 2.18, 2.64):
            k.box("swood", min(x_back, x_front), max(x_back, x_front), sy - 0.035, sy + 0.035, cz - hl - 0.04, cz + hl + 0.04)
        xf_in = cx - side_sign * 0.14
        k.box("books", min(x_back - side_sign * 0.08, xf_in), max(x_back - side_sign * 0.08, xf_in), 0.14, 2.60, cz - hl + 0.06, cz + hl - 0.06)

    add_bookshelf_ns(-4.02, -3.46, 1.66)
    add_bookshelf_ns(4.02, -3.46, 1.66)
    add_bookshelf_ew(-4.84, -1.78, -1.0, 1.76)
    add_bookshelf_ew(-4.84, 1.88, -1.0, 1.76)
    add_bookshelf_ew(4.84, -1.78, 1.0, 1.76)
    add_bookshelf_ew(4.84, 1.88, 1.0, 1.76)

    # 5. 清雅书院壁灯纸灯笼（北墙讲台两侧 + 东西墙中段，绝不遮挡视线）
    for lx in (-2.75, 2.75):
        k.box("wood", lx - 0.04, lx + 0.04, 3.20, 3.26, -3.72, -3.12)
        k.lantern(lx, 3.20, -3.16, 0.72)
    k.box("wood", -hx_w, -hx_w + 0.42, 2.86, 2.92, -0.04, 0.04)
    k.lantern(-hx_w + 0.34, 2.86, 0.0, 0.68)
    k.box("wood", hx_w - 0.42, hx_w, 2.86, 2.92, -0.04, 0.04)
    k.lantern(hx_w - 0.34, 2.86, 0.0, 0.68)

    # 6. 南侧剖切低槛与书院矮门柱墩（通透微缩剖面，清晰指示出门位）
    for xa, xb in ((-hx_w - 0.18, -1.22), (1.22, hx_w + 0.18)):
        k.box("swood", xa, xb, 0.0, 0.32, hz_d - 0.04, hz_d + 0.20)
    k.box("stone", -1.22, 1.22, 0.0, 0.08, hz_d - 0.02, hz_d + 0.22)
    for sx in (-1.34, 1.34):
        k.box("stone", sx - 0.16, sx + 0.16, 0.0, 0.18, hz_d - 0.08, hz_d + 0.24)
        k.box("wood", sx - 0.13, sx + 0.13, 0.18, 0.66, hz_d - 0.05, hz_d + 0.20)

    return k.finish()


# ===================================================================== 6. 书院木书案与坐凳
def build_scholar_desk():
    """书院双人木书案（1.36×0.56×0.72m）+ 长条凳 + 宣纸、古籍、砚台。"""
    k = InteriorKit("ly_int_scholar_desk", ["swood", "wood", "paper", "books", "stone"])

    # 书案桌面 + 挡板 + 两侧板腿
    k.box("swood", -0.68, 0.68, 0.67, 0.72, -0.28, 0.28)
    k.box("wood", -0.62, 0.62, 0.56, 0.67, -0.24, -0.20)
    for sx in (-0.58, 0.58):
        k.box("wood", sx - 0.04, sx + 0.04, 0.0, 0.67, -0.24, 0.24)
    k.box("wood", -0.56, 0.56, 0.16, 0.21, -0.18, -0.13)

    # 后侧长条坐凳（Z = +0.52）
    k.box("swood", -0.56, 0.56, 0.40, 0.45, 0.39, 0.63)
    for sx in (-0.46, 0.46):
        k.box("wood", sx - 0.035, sx + 0.035, 0.0, 0.40, 0.42, 0.60)
    k.box("wood", -0.44, 0.44, 0.15, 0.19, 0.49, 0.53)

    # 案面：两张宣纸、一摞经卷、砚台
    k.box("paper", -0.46, -0.06, 0.72, 0.735, -0.18, 0.14)
    k.box("paper", 0.06, 0.42, 0.72, 0.735, -0.16, 0.14)
    k.box("books", 0.44, 0.62, 0.72, 0.81, -0.20, 0.08)
    k.box("stone", -0.58, -0.48, 0.72, 0.755, -0.22, -0.08)

    return k.finish()


def main() -> None:
    hb.reset_scene()
    builders = [
        (build_wuguan_yard, "ly_int_wuguan_yard.glb"),
        (build_weapon_rack, "ly_int_weapon_rack.glb"),
        (build_inn_hall, "ly_int_inn_hall.glb"),
        (build_inn_table_set, "ly_int_inn_table_set.glb"),
        (build_shuyuan_hall, "ly_int_shuyuan_hall.glb"),
        (build_scholar_desk, "ly_int_scholar_desk.glb"),
    ]
    for fn, fname in builders:
        hb.reset_scene()
        obj = fn()
        zmin = hb.ground_z_min([obj])
        print(f"[build] {fname}: verts={len(obj.data.vertices)} polys={len(obj.data.polygons)} z_min={zmin:.4f}")
        export_both(obj, fname)


if __name__ == "__main__":
    main()
