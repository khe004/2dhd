"""洛阳北街（任务 #18）6 件 3D 资产建模脚本。

运行（Blender 5.3 无头）：
  /opt/homebrew/bin/blender --background --factory-startup --python assets_build/17_luoyang_north/build_north_street.py

导出 6 个未压缩 Y-up GLB 到 demos/godot-cuihu/assets/models/：
- ly_cloth_shop.glb       织锦布庄（西侧 x=-5.5, z=-14.0, rot_y=+90°）
- ly_escort_bureau.glb    威远镖局（西侧 x=-6.0, z=-25.0, rot_y=+90°）
- ly_liushanmen.glb       六扇门衙署（东侧 x=14.0, z=-25.0, rot_y=-90°）
- ly_apothecary.glb       回春药铺（西侧 x=-5.5, z=-40.5, rot_y=+90°）
- ly_blacksmith.glb       百炼铁匠铺（东侧 x=13.5, z=-40.5, rot_y=-90°）
- ly_north_road.glb       北街青石板路面与 5 铺门前阶坪（底嵌 y=-0.02，主路面 y=0.012，零 Z-fighting）

约定：
- 所有建筑函数用引擎坐标（Y 上、+Z 正立面朝街），底面严贴 y=0.000。
- UV 一律按 0.0175 m/px 投影；匾额与旗幌整贴 UV 1:1 映射。
- 旗幌/晒布一律建双面实体（前后各一张整贴 UV 面），避免背面剔除透空。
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

TEX_BASE = os.path.join(REPO, "assets_build", "12_luoyang", "textures")
TEX_NORTH = os.path.join(REPO, "assets_build", "17_luoyang_north", "textures")
MODEL_OUT = os.path.join(REPO, "demos", "godot-cuihu", "assets", "models")

# (材质名, 贴图目录, 贴图前缀, 参数)
MAT_SPECS = {
    "earth": ("ly_rammed_earth_wall", TEX_BASE, "ly_rammed_earth", {}),
    "brick": ("ly_grey_brick_wall", TEX_BASE, "ly_grey_brick", {"roughness": 0.88}),
    "tile": ("ly_roof_tile", TEX_BASE, "ly_grey_tile", {"roughness": 0.70}),
    "red": ("ly_red_lacquer_wood", TEX_BASE, "ly_red_lacquer", {}),
    "wood": ("ly_dark_wood", TEX_BASE, "ly_dark_wood", {}),
    "raw_wood": ("ly_raw_timber_wood", TEX_NORTH, "ly_raw_timber", {"roughness": 0.84}),
    "stone": ("ly_stone_base", TEX_BASE, "ly_stone", {}),
    "carved_stone": ("ly_carved_stone", TEX_NORTH, "ly_carved_stone", {"roughness": 0.82}),
    "bluestone": ("ly_north_bluestone_stone", TEX_NORTH, "ly_north_bluestone", {"roughness": 0.84}),
    "plaster": ("ly_plaster_wall", TEX_BASE, "ly_plaster", {}),
    "door_red": ("ly_door_red_wood", TEX_BASE, "ly_door_red", {}),
    "escort_door": ("ly_escort_door_wood", TEX_NORTH, "ly_escort_door", {"roughness": 0.48}),
    "lattice": ("ly_lattice_emissive", TEX_BASE, "ly_lattice_emissive", {"emission_strength": 0.0}),
    "lantern": ("ly_lantern_emissive", TEX_BASE, "ly_lantern_emissive", {"emission_strength": 1.6}),
    "ember": ("ly_ember_emissive", TEX_NORTH, "ly_ember_emissive", {"emission_strength": 1.15}),
    "iron": ("ly_forged_iron", TEX_NORTH, "ly_forged_iron", {"roughness": 0.46}),
    "gold": ("ly_gold_trim", TEX_BASE, "ly_gold_trim", {"roughness": 0.68}),
    "cloth_indigo": ("ly_cloth_indigo", TEX_NORTH, "ly_cloth_indigo", {"roughness": 0.86}),
    "cloth_madder": ("ly_cloth_madder", TEX_NORTH, "ly_cloth_madder", {"roughness": 0.86}),
    "cloth_saffron": ("ly_cloth_saffron", TEX_NORTH, "ly_cloth_saffron", {"roughness": 0.86}),
    "herb_cabinet": ("ly_herb_cabinet_wood", TEX_NORTH, "ly_herb_cabinet", {"roughness": 0.72}),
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
            return hb.pixel_pbr_material(prefix, TEX_NORTH, prefix, roughness=0.62, emission_strength=0.0)
        if slot.startswith("sign:"):
            prefix = slot.split(":", 1)[1]
            existing = bpy.data.materials.get(prefix)
            if existing is not None:
                return existing
            m = hb.pixel_pbr_material(prefix, TEX_NORTH, prefix, roughness=0.88, emission_strength=0.0)
            m.use_backface_culling = False
            return m
        mname, tex_dir, prefix, kw = MAT_SPECS[slot]
        existing = bpy.data.materials.get(mname)
        if existing is not None:
            return existing
        return hb.pixel_pbr_material(mname, tex_dir, prefix, **kw)

    def idx(self, slot: str) -> int:
        return self.slots.index(slot)

    def tw(self, slot: str) -> int:
        _, tex_dir, prefix, _ = MAT_SPECS[slot]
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

    def lathe(self, slot, profile, cx, cz, seg=10):
        hb.add_lathe_eng(self.bm, profile, seg, cx, cz, self.idx(slot), self.uv, self.tw(slot))

    def lantern(self, cx, y_top, cz, scale=1.0):
        s = scale
        prof = [
            (0.05 * s, y_top - 0.58 * s),
            (0.16 * s, y_top - 0.48 * s),
            (0.20 * s, y_top - 0.34 * s),
            (0.16 * s, y_top - 0.19 * s),
            (0.05 * s, y_top - 0.10 * s),
        ]
        hb.add_lathe_eng(self.bm, prof, 10, cx, cz, self.idx("lantern"), self.uv, 32)
        self.box("wood", cx - 0.018, cx + 0.018, y_top - 0.10 * s, y_top, cz - 0.018, cz + 0.018)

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

    def banner_vertical(self, slot, cx, y_top, z, w, h, thickness=0.025):
        self.quad_face(slot, cx, y_top - h / 2, z + thickness / 2, w, h, flip_z=False)
        self.quad_face(slot, cx, y_top - h / 2, z - thickness / 2, w, h, flip_z=True)

    def plaque(self, slot, cx, cy, z, w, h, depth=0.06):
        self.box("wood", cx - w / 2 - 0.05, cx + w / 2 + 0.05, cy - h / 2 - 0.05, cy + h / 2 + 0.05, z - depth, z)
        self.quad_face(slot, cx, cy, z + 0.004, w, h, flip_z=False)

    def flag_pole(self, cx, cz, y0, y1, flag_slot, dir_x=1.0, fw=0.72, fh=1.48):
        self.column("wood", cx, cz, 0.055, y0, y1, seg=8)
        self.box("carved_stone", cx - 0.22, cx + 0.22, y0, y0 + 0.42, cz - 0.22, cz + 0.22)
        self.lathe("gold", [(0.075, y1), (0.095, y1 + 0.12), (0.03, y1 + 0.24)], cx, cz, seg=8)
        x_end = cx + dir_x * (fw + 0.16)
        self.box("wood", min(cx, x_end), max(cx, x_end), y1 - 0.18, y1 - 0.10, cz - 0.035, cz + 0.035)
        self.banner_vertical(flag_slot, cx + dir_x * (fw * 0.5 + 0.09), y1 - 0.18, cz, fw, fh)

    def roof_gable(self, x0, x1, z_back, z_front, y_eave, y_ridge, over=0.45, thick=0.14, flare=0.18):
        zc = (z_back + z_front) / 2
        xa, xb = x0 - over, x1 + over
        zf, zb = z_front + over, z_back - over
        ye = y_eave - over * (y_ridge - y_eave) / max(0.01, (z_front - zc))
        for zs, ze in ((zf, zc), (zb, zc)):
            self.hexa("tile", [
                (xa, ye - thick, zs), (xb, ye - thick, zs), (xa, y_ridge - thick, ze), (xb, y_ridge - thick, ze),
                (xa, ye, zs), (xb, ye, zs), (xa, y_ridge, ze), (xb, y_ridge, ze),
            ])
        self.box("tile", xa - 0.04, xb + 0.04, y_ridge - 0.04, y_ridge + 0.16, zc - 0.12, zc + 0.12)
        for x in (xa - 0.04, xb + 0.04):
            sgn = -1 if x < 0 else 1
            self.box("tile", x - 0.11 * (sgn < 0), x + 0.11 * (sgn > 0), y_ridge, y_ridge + 0.34, zc - 0.10, zc + 0.10)
        if flare > 0.01:
            for xs in (xa, xb):
                for zs in (zf, zb):
                    dx = -1 if xs == xa else 1
                    dz = 1 if zs == zf else -1
                    x_in, x_out = xs - dx * 0.45, xs + dx * 0.22
                    z_in, z_out = zs - dz * 0.45, zs + dz * 0.22
                    self.hexa("tile", [
                        (x_in, ye - thick, z_in), (x_out, ye + flare - thick, z_in),
                        (x_in, ye - thick, z_out), (x_out, ye + flare - thick, z_out),
                        (x_in, ye, z_in), (x_out, ye + flare, z_in),
                        (x_in, ye, z_out), (x_out, ye + flare, z_out),
                    ])

    def roof_hip(self, hx_w, hz_d, y_eave, y_ridge, ridge_half_x=1.6, thick=0.16, flare=0.38):
        rx0, rx1 = -ridge_half_x, ridge_half_x
        self.hexa("tile", [
            (-hx_w, y_eave - thick, hz_d), (hx_w, y_eave - thick, hz_d),
            (rx0, y_ridge - thick, 0.0), (rx1, y_ridge - thick, 0.0),
            (-hx_w, y_eave, hz_d), (hx_w, y_eave, hz_d),
            (rx0, y_ridge, 0.0), (rx1, y_ridge, 0.0),
        ])
        self.hexa("tile", [
            (hx_w, y_eave - thick, -hz_d), (-hx_w, y_eave - thick, -hz_d),
            (rx1, y_ridge - thick, 0.0), (rx0, y_ridge - thick, 0.0),
            (hx_w, y_eave, -hz_d), (-hx_w, y_eave, -hz_d),
            (rx1, y_ridge, 0.0), (rx0, y_ridge, 0.0),
        ])
        self.hexa("tile", [
            (-hx_w, y_eave - thick, -hz_d), (-hx_w, y_eave - thick, hz_d),
            (rx0, y_ridge - thick, -0.02), (rx0, y_ridge - thick, 0.02),
            (-hx_w, y_eave, -hz_d), (-hx_w, y_eave, hz_d),
            (rx0, y_ridge, -0.02), (rx0, y_ridge, 0.02),
        ])
        self.hexa("tile", [
            (hx_w, y_eave - thick, hz_d), (hx_w, y_eave - thick, -hz_d),
            (rx1, y_ridge - thick, 0.02), (rx1, y_ridge - thick, -0.02),
            (hx_w, y_eave, hz_d), (hx_w, y_eave, -hz_d),
            (rx1, y_ridge, 0.02), (rx1, y_ridge, -0.02),
        ])
        self.box("tile", rx0 - 0.14, rx1 + 0.14, y_ridge - 0.04, y_ridge + 0.24, -0.15, 0.15)
        for sx in (-1, 1):
            px = rx1 + 0.12 if sx > 0 else rx0 - 0.12
            self.box("tile", px - 0.12, px + 0.12, y_ridge, y_ridge + 0.50, -0.12, 0.12)
        for sx in (-1, 1):
            for sz in (-1, 1):
                xi, xo = sx * (hx_w - 1.15), sx * (hx_w + 0.34)
                zi, zo = sz * (hz_d - 1.15), sz * (hz_d + 0.34)
                x0, x1 = sorted((xi, xo))
                z0, z1 = sorted((zi, zo))
                y00 = y_eave + 0.14 * (1 if (x0 == xi and z0 == zi) else 0) + (flare if (x0 == xo and z0 == zo) else 0.0)
                y10 = y_eave + 0.14 * (1 if (x1 == xi and z0 == zi) else 0) + (flare if (x1 == xo and z0 == zo) else 0.0)
                y01 = y_eave + 0.14 * (1 if (x0 == xi and z1 == zi) else 0) + (flare if (x0 == xo and z1 == zo) else 0.0)
                y11 = y_eave + 0.14 * (1 if (x1 == xi and z1 == zi) else 0) + (flare if (x1 == xo and z1 == zo) else 0.0)
                self.hexa("tile", [
                    (x0, y00 - thick, z0), (x1, y10 - thick, z0), (x0, y01 - thick, z1), (x1, y11 - thick, z1),
                    (x0, y00, z0), (x1, y10, z0), (x0, y01, z1), (x1, y11, z1),
                ])

    def dougong_row(self, x0, x1, y, z, step=1.15):
        n = max(2, int(round((x1 - x0) / step)) + 1)
        for i in range(n):
            cx = x0 + (x1 - x0) * (i / max(1, n - 1))
            self.box("wood", cx - 0.09, cx + 0.09, y, y + 0.14, z - 0.16, z + 0.20)
            self.box("red", cx - 0.13, cx + 0.13, y + 0.14, y + 0.26, z - 0.20, z + 0.30)

    def stone_lion(self, cx, cz, y0=0.0):
        """威武像素石狮剪影（底座 + 踞身 + 狮首 + 鬓毛）。"""
        self.box("carved_stone", cx - 0.38, cx + 0.38, y0, y0 + 0.52, cz - 0.48, cz + 0.48)
        self.box("carved_stone", cx - 0.32, cx + 0.32, y0 + 0.52, y0 + 0.66, cz - 0.40, cz + 0.40)
        # 躯干与胸前挺立前肢
        self.box("carved_stone", cx - 0.22, cx + 0.22, y0 + 0.66, y0 + 1.12, cz - 0.28, cz + 0.22)
        self.box("carved_stone", cx - 0.20, cx - 0.06, y0 + 0.66, y0 + 1.18, cz + 0.08, cz + 0.26)
        self.box("carved_stone", cx + 0.06, cx + 0.20, y0 + 0.66, y0 + 1.18, cz + 0.08, cz + 0.26)
        # 狮头与鬃毛
        self.box("carved_stone", cx - 0.24, cx + 0.24, y0 + 1.12, y0 + 1.54, cz - 0.14, cz + 0.30)
        self.box("carved_stone", cx - 0.16, cx + 0.16, y0 + 1.16, y0 + 1.38, cz + 0.30, cz + 0.40)

    def hitching_post(self, cx, cz, y0=0.0):
        """拴马桩：青石方柱 + 雕饰顶珠。"""
        self.box("carved_stone", cx - 0.18, cx + 0.18, y0, y0 + 0.22, cz - 0.18, cz + 0.18)
        self.box("carved_stone", cx - 0.11, cx + 0.11, y0 + 0.22, y0 + 1.18, cz - 0.11, cz + 0.11)
        self.lathe("carved_stone", [(0.11, y0 + 1.18), (0.14, y0 + 1.30), (0.05, y0 + 1.44)], cx, cz, seg=8)

    def stone_drum(self, cx, cz, y0=0.0):
        """衙署石鼓仪仗（抱鼓石）：方座 + 鼓盘。"""
        self.box("carved_stone", cx - 0.24, cx + 0.24, y0, y0 + 0.34, cz - 0.42, cz + 0.42)
        self.box("carved_stone", cx - 0.14, cx + 0.14, y0 + 0.34, y0 + 0.96, cz - 0.34, cz + 0.34)
        self.box("carved_stone", cx - 0.17, cx + 0.17, y0 + 0.48, y0 + 0.84, cz - 0.22, cz + 0.22)

    def finish(self):
        return hb.bmesh_to_object(self.bm, self.name, self.mats)


def export_one(obj, fname: str) -> None:
    for o in bpy.context.scene.objects:
        o.select_set(o == obj)
    bpy.context.view_layer.objects.active = obj
    hb.export_glb(os.path.join(MODEL_OUT, fname), selected_only=True)


# ============================================================== a) 织锦布庄 ly_cloth_shop
def build_cloth_shop():
    """织锦布庄：6.2 × 4.6 m 双层铺面 + 前挑晒布架（靛青/茜红/姜黄三匹绸缎）+ 彩布幌子 + 匾额。"""
    k = Kit("ly_cloth_shop", [
        "stone", "brick", "plaster", "wood", "lattice", "tile", "lantern",
        "cloth_indigo", "cloth_madder", "cloth_saffron",
        "plaque:ly_plaque_cloth", "sign:ly_sign_cloth",
    ])
    W, D = 6.2, 4.4
    k.box("stone", -W / 2 - 0.2, W / 2 + 0.2, 0.0, 0.28, -D / 2 - 0.15, D / 2 + 0.35)
    k.box("stone", -1.2, 1.2, 0.0, 0.14, D / 2 + 0.35, D / 2 + 0.72)
    # 一层门面：青砖裙墙 + 深木柱枋 + 敞门绸柜 + 两侧绸缎格窗
    zf = D / 2 - 0.45
    k.box("brick", -W / 2, W / 2, 0.28, 1.15, -D / 2, zf - 0.1)
    k.box("plaster", -W / 2, W / 2, 1.15, 2.95, -D / 2, zf - 0.1)
    for x in (-3.0, -1.05, 1.05, 3.0):
        k.column("wood", x, zf + 0.18, 0.12, 0.28, 3.05)
    k.box("wood", -W / 2 - 0.12, W / 2 + 0.12, 2.86, 3.08, zf - 0.1, zf + 0.35)
    k.box("wood", -0.95, 0.95, 0.28, 2.40, zf - 0.12, zf - 0.02)
    k.box("wood", -0.95, 0.95, 0.28, 1.02, zf - 0.02, zf + 0.28)
    for cx, cloth in ((-2.0, "cloth_indigo"), (2.0, "cloth_madder")):
        k.box("wood", cx - 0.72, cx + 0.72, 1.02, 2.38, zf - 0.12, zf - 0.02)
        k.box("lattice", cx - 0.62, cx + 0.62, 1.12, 2.28, zf - 0.02, zf + 0.01)
        # 窗前展示台上的卷布绸缎匹料
        k.box("wood", cx - 0.66, cx + 0.66, 0.28, 0.92, zf + 0.15, zf + 0.62)
        k.box(cloth, cx - 0.46, cx - 0.10, 0.92, 1.14, zf + 0.22, zf + 0.56)
        k.box("cloth_saffron", cx + 0.08, cx + 0.46, 0.92, 1.12, zf + 0.22, zf + 0.56)
    # 披檐
    k.hexa("tile", [
        (-W / 2 - 0.35, 2.66, zf + 0.88), (W / 2 + 0.35, 2.66, zf + 0.88),
        (-W / 2 - 0.35, 3.06, zf + 0.25), (W / 2 + 0.35, 3.06, zf + 0.25),
        (-W / 2 - 0.35, 2.76, zf + 0.88), (W / 2 + 0.35, 2.76, zf + 0.88),
        (-W / 2 - 0.35, 3.16, zf + 0.25), (W / 2 + 0.35, 3.16, zf + 0.25),
    ])
    # 二层粉墙 + 木窗 + 双坡青瓦屋顶
    k.box("plaster", -W / 2 + 0.08, W / 2 - 0.08, 3.05, 4.95, -D / 2 + 0.08, zf + 0.15)
    # 两侧山墙木构架与小格窗（沿街望来不留空白粉墙）
    for sx in (-1, 1):
        gx = sx * (W / 2 + 0.02)
        k.box("wood", gx - 0.07, gx + 0.07, 0.28, 4.95, -D / 2 - 0.04, -D / 2 + 0.12)
        k.box("wood", gx - 0.07, gx + 0.07, 0.28, 4.95, zf - 0.04, zf + 0.12)
        k.box("wood", gx - 0.06, gx + 0.06, 2.86, 3.12, -D / 2 - 0.02, zf + 0.12)
        k.box("wood", gx - 0.06, gx + 0.06, 1.30, 2.38, -0.78, 0.42)
        k.box("lattice", gx - 0.08 if sx < 0 else gx + 0.06, gx - 0.06 if sx < 0 else gx + 0.08, 1.40, 2.28, -0.68, 0.32)
    for x in (-2.95, -1.0, 1.0, 2.95):
        k.box("wood", x - 0.08, x + 0.08, 3.05, 4.95, zf + 0.12, zf + 0.22)
    for cx in (-1.95, 0.0, 1.95):
        k.box("wood", cx - 0.58, cx + 0.58, 3.45, 4.55, zf + 0.12, zf + 0.20)
        k.box("lattice", cx - 0.48, cx + 0.48, 3.55, 4.45, zf + 0.20, zf + 0.22)
    k.roof_gable(-W / 2 + 0.08, W / 2 - 0.08, -D / 2 + 0.08, zf + 0.15, 5.05, 6.20, over=0.52, thick=0.14, flare=0.20)
    # 匾额 + 双灯笼
    k.plaque("plaque:ly_plaque_cloth", 0.0, 2.42, zf + 0.58, 2.10, 0.56)
    k.lantern(-1.55, 2.66, zf + 0.62, 0.88)
    k.lantern(1.55, 2.66, zf + 0.62, 0.88)
    # 前侧木质晒布架（三匹彩绸高挂迎风）
    rx0, rx1, rz = -2.85, -1.35, D / 2 + 0.92
    for rx in (rx0, rx1):
        k.box("wood", rx - 0.06, rx + 0.06, 0.0, 2.15, rz - 0.06, rz + 0.06)
        k.box("stone", rx - 0.12, rx + 0.12, 0.0, 0.16, rz - 0.12, rz + 0.12)
    k.box("wood", rx0 - 0.12, rx1 + 0.12, 2.02, 2.12, rz - 0.05, rz + 0.05)
    for i, cslot in enumerate(("cloth_indigo", "cloth_madder", "cloth_saffron")):
        cx = rx0 + 0.26 + i * 0.48
        k.box(cslot, cx - 0.18, cx + 0.18, 0.72, 2.02, rz - 0.03, rz + 0.03)
    # 东侧挑杆竖幅「布」幌子
    px, pz = W / 2 + 0.35, D / 2 + 0.55
    k.column("wood", px, pz, 0.045, 0.0, 4.15, seg=6)
    k.box("stone", px - 0.14, px + 0.14, 0.0, 0.20, pz - 0.14, pz + 0.14)
    k.box("wood", px - 0.05, px + 0.78, 3.98, 4.05, pz - 0.03, pz + 0.03)
    k.banner_vertical("sign:ly_sign_cloth", px + 0.42, 3.96, pz, 0.56, 1.05)
    return k.finish()


# ============================================================== b) 威远镖局 ly_escort_bureau
def build_escort_bureau():
    """威远镖局：10.0 m 宽气派高墙门楼、黑漆铜钉大门、石狮一对、拴马桩一对、威远镖旗杆、黑底金字匾额。"""
    k = Kit("ly_escort_bureau", [
        "stone", "carved_stone", "brick", "earth", "wood", "red", "escort_door",
        "tile", "gold", "lantern", "plaque:ly_plaque_escort", "sign:ly_flag_escort",
    ])
    # 两侧高墙（高 3.65 m，青砖基 + 夯土壁 + 灰瓦压墙）
    for xa, xb in ((-5.0, -2.05), (2.05, 5.0)):
        k.box("stone", xa, xb, 0.0, 0.55, -0.45, 0.45)
        k.box("brick", xa + 0.02, xb - 0.02, 0.55, 1.55, -0.36, 0.36)
        k.box("earth", xa + 0.04, xb - 0.04, 1.55, 3.60, -0.32, 0.32)
        k.roof_gable(xa + 0.05, xb - 0.05, -0.35, 0.35, 3.65, 4.18, over=0.20, thick=0.11, flare=0.04)
    # 院墙往后包进 5.4 m，侧视绝不露薄片
    for x in (-4.82, 4.82):
        k.box("stone", x - 0.28, x + 0.28, 0.0, 0.50, -5.4, -0.32)
        k.box("earth", x - 0.24, x + 0.24, 0.50, 3.40, -5.4, -0.32)
    # 后院正堂（高耸灰瓦歇山屋脊露在门楼后，层次饱满）
    k.box("stone", -4.2, 4.2, 0.0, 0.50, -5.4, -2.6)
    k.box("brick", -4.0, 4.0, 0.50, 3.85, -5.2, -2.8)
    k.roof_gable(-4.0, 4.0, -5.2, -2.8, 3.95, 5.65, over=0.55, thick=0.15, flare=0.22)

    # 门楼主体：高台基 + 两级阔石阶 + 4 根朱漆大柱 + 黑漆铜钉双门
    k.box("stone", -2.35, 2.35, 0.0, 0.38, -1.05, 1.15)
    k.box("stone", -1.45, 1.45, 0.0, 0.20, 1.15, 1.62)
    k.box("brick", -2.10, -1.30, 0.38, 4.15, -0.50, 0.45)
    k.box("brick", 1.30, 2.10, 0.38, 4.15, -0.50, 0.45)
    k.box("escort_door", -1.32, 1.32, 0.38, 3.10, -0.18, 0.08)
    k.box("wood", -1.42, 1.42, 3.10, 4.15, -0.26, 0.26)
    for x in (-1.92, -1.25, 1.25, 1.92):
        k.column("red", x, 0.78, 0.16, 0.38, 4.15)
        k.box("carved_stone", x - 0.22, x + 0.22, 0.38, 0.54, 0.56, 1.00)
    k.box("gold", -2.18, 2.18, 4.02, 4.30, 0.60, 0.96)
    k.dougong_row(-2.05, 2.05, 4.22, 0.85, step=1.02)
    k.roof_gable(-2.35, 2.35, -1.05, 1.10, 4.55, 5.95, over=0.58, thick=0.16, flare=0.30)

    # 黑底金字「威远镖局」匾额（置于朱柱前缘，清晰醒目）
    k.plaque("plaque:ly_plaque_escort", 0.0, 3.46, 1.04, 2.50, 0.62)
    k.lantern(-2.12, 4.02, 1.12, 1.02)
    k.lantern(2.12, 4.02, 1.12, 1.02)

    # 门前一对石狮（威远气派）
    k.stone_lion(-2.05, 1.72, 0.0)
    k.stone_lion(2.05, 1.72, 0.0)
    # 两侧拴马桩
    k.hitching_post(-3.65, 1.45, 0.0)
    k.hitching_post(3.65, 1.45, 0.0)
    # 高耸「威远」镖旗杆
    k.flag_pole(4.15, 1.65, 0.0, 6.85, "sign:ly_flag_escort", dir_x=1.0, fw=0.72, fh=1.48)
    return k.finish()


# ============================================================== c) 六扇门衙署 ly_liushanmen
def build_liushanmen():
    """六扇门衙署：10.4 × 6.2 m 歇山顶朱柱高台衙门、石阶石鼓、衙灯与「捕」旗、黑底金字「六扇门」匾额。"""
    k = Kit("ly_liushanmen", [
        "stone", "carved_stone", "brick", "plaster", "wood", "red", "escort_door",
        "lattice", "tile", "gold", "lantern",
        "plaque:ly_plaque_liushanmen", "sign:ly_flag_yamen",
    ])
    W, D = 10.2, 5.4
    # 高台石基（0..0.72）+ 三级宽石阶 + 两侧压沿石栏
    k.box("stone", -W / 2 - 0.3, W / 2 + 0.3, 0.0, 0.72, -D / 2 - 0.2, D / 2 + 0.65)
    k.box("stone", -2.35, 2.35, 0.0, 0.48, D / 2 + 0.65, D / 2 + 1.08)
    k.box("stone", -2.35, 2.35, 0.0, 0.24, D / 2 + 1.08, D / 2 + 1.50)
    for sx in (-1, 1):
        bx = sx * 2.52
        k.box("carved_stone", bx - 0.16, bx + 0.16, 0.0, 0.88, D / 2 + 0.55, D / 2 + 1.55)
    # 主体殿墙（青砖裙墙 + 稳重粉墙 + 后院封实）
    zf = D / 2 - 0.45
    k.box("brick", -W / 2 + 0.35, W / 2 - 0.35, 0.72, 1.85, -D / 2, zf - 0.2)
    k.box("plaster", -W / 2 + 0.35, W / 2 - 0.35, 1.85, 4.35, -D / 2, zf - 0.2)
    # 两侧照壁式短翼墙增强官署威严感
    for sx in (-1, 1):
        k.box("brick", sx * 4.8 - 0.3, sx * 4.8 + 0.3, 0.72, 3.35, zf - 0.2, D / 2 + 0.35)
        k.box("tile", sx * 4.8 - 0.38, sx * 4.8 + 0.38, 3.35, 3.55, zf - 0.28, D / 2 + 0.45)

    # 六根朱漆前檐大柱（紧扣「六扇门」主题）
    for x in (-4.4, -2.6, -1.35, 1.35, 2.6, 4.4):
        k.column("red", x, D / 2 + 0.12, 0.17, 0.72, 4.35)
        k.box("carved_stone", x - 0.24, x + 0.24, 0.72, 0.90, D / 2 - 0.12, D / 2 + 0.36)
    # 暗金彩绘额枋 + 斗拱排
    k.box("gold", -W / 2 + 0.1, W / 2 - 0.1, 4.10, 4.42, D / 2 - 0.08, D / 2 + 0.32)
    k.dougong_row(-4.5, 4.5, 4.38, D / 2 + 0.22, step=1.12)

    # 黑漆铜钉公门 + 两侧官衙格窗
    k.box("escort_door", -1.35, 1.35, 0.72, 3.25, zf - 0.22, zf - 0.02)
    k.box("wood", -1.48, 1.48, 3.25, 4.12, zf - 0.24, zf + 0.02)
    for cx in (-3.5, 3.5):
        k.box("wood", cx - 0.78, cx + 0.78, 1.65, 3.25, zf - 0.24, zf - 0.10)
        k.box("lattice", cx - 0.68, cx + 0.68, 1.75, 3.15, zf - 0.10, zf - 0.06)

    # 宏伟重檐歇山屋顶（单主屋坡 + 上抬重檐感）
    k.roof_hip(W / 2 + 0.65, D / 2 + 0.95, 4.65, 6.45, ridge_half_x=2.85, thick=0.18, flare=0.42)
    k.box("brick", -3.2, 3.2, 5.75, 6.55, -1.25, 1.25)
    k.roof_hip(3.95, 2.05, 6.62, 7.75, ridge_half_x=1.85, thick=0.15, flare=0.34)

    # 匾额 + 屋檐衙灯（灯笼外移避开匾额视线）
    k.plaque("plaque:ly_plaque_liushanmen", 0.0, 3.52, D / 2 + 0.42, 2.40, 0.62)
    for lx in (-2.48, 2.48):
        k.lantern(lx, 4.10, D / 2 + 0.44, 1.02)

    # 石鼓仪仗（抱鼓石）+ 双侧落地高衙灯 + 捕旗
    k.stone_drum(-1.95, D / 2 + 0.98, 0.48)
    k.stone_drum(1.95, D / 2 + 0.98, 0.48)
    for sx in (-1, 1):
        lx, lz = sx * 3.55, D / 2 + 1.38
        k.box("carved_stone", lx - 0.22, lx + 0.22, 0.0, 0.32, lz - 0.22, lz + 0.22)
        k.box("wood", lx - 0.07, lx + 0.07, 0.32, 2.65, lz - 0.07, lz + 0.07)
        k.box("wood", min(lx, lx - sx * 0.42), max(lx, lx - sx * 0.42), 2.55, 2.65, lz - 0.05, lz + 0.05)
        k.lantern(lx - sx * 0.34, 2.55, lz, 0.92)
    k.flag_pole(-4.75, D / 2 + 1.10, 0.0, 5.20, "sign:ly_flag_yamen", dir_x=-1.0, fw=0.60, fh=1.15)
    k.flag_pole(4.75, D / 2 + 1.10, 0.0, 5.20, "sign:ly_flag_yamen", dir_x=1.0, fw=0.60, fh=1.15)
    return k.finish()


# ============================================================== d) 回春药铺 ly_apothecary
def build_apothecary():
    """回春药铺：7.2 × 4.6 m 青瓦单檐药铺门面、百子柜格窗、药葫芦幌子、竖幅「药」幌与匾额。"""
    k = Kit("ly_apothecary", [
        "stone", "carved_stone", "brick", "plaster", "wood", "lattice", "herb_cabinet",
        "tile", "lantern", "gold",
        "plaque:ly_plaque_apothecary", "sign:ly_sign_gourd",
    ])
    W, D = 7.2, 4.6
    k.box("stone", -W / 2 - 0.2, W / 2 + 0.2, 0.0, 0.32, -D / 2 - 0.15, D / 2 + 0.42)
    k.box("stone", -1.25, 1.25, 0.0, 0.16, D / 2 + 0.42, D / 2 + 0.80)
    zf = D / 2 - 0.45
    k.box("brick", -W / 2, W / 2, 0.32, 1.05, -D / 2, zf - 0.18)
    k.box("plaster", -W / 2, W / 2, 1.05, 3.65, -D / 2, zf - 0.18)
    for x in (-3.45, -1.15, 1.15, 3.45):
        k.column("wood", x, zf + 0.22, 0.13, 0.32, 3.65)
        k.box("stone", x - 0.20, x + 0.20, 0.32, 0.46, zf + 0.02, zf + 0.42)
    k.box("wood", -W / 2 - 0.15, W / 2 + 0.15, 3.48, 3.74, zf - 0.18, zf + 0.38)
    # 中间敞开式药柜窗口：百子柜清晰可见 + 柜台
    k.box("herb_cabinet", -1.05, 1.05, 0.32, 2.55, zf - 0.22, zf - 0.12)
    k.box("wood", -1.05, 1.05, 0.32, 1.08, zf - 0.12, zf + 0.24)
    # 两侧大格窗 + 下层药柜镶板
    for cx in (-2.30, 2.30):
        k.box("herb_cabinet", cx - 0.86, cx + 0.86, 0.48, 1.18, zf - 0.18, zf - 0.06)
        k.box("wood", cx - 0.88, cx + 0.88, 1.18, 2.60, zf - 0.20, zf - 0.08)
        k.box("lattice", cx - 0.78, cx + 0.78, 1.28, 2.50, zf - 0.08, zf - 0.04)
    # 门口药罐小景
    for jx in (-1.55, 1.55):
        k.lathe("carved_stone", [(0.16, 0.32), (0.24, 0.56), (0.14, 0.76), (0.17, 0.84)], jx, zf + 0.48, seg=8)
    # 两侧山墙木构架与小格窗（从南向北望去层次丰富，不留空白粉墙）
    for sx in (-1, 1):
        gx = sx * (W / 2 + 0.02)
        k.box("wood", gx - 0.07, gx + 0.07, 0.32, 3.65, -D / 2 - 0.04, -D / 2 + 0.12)
        k.box("wood", gx - 0.07, gx + 0.07, 0.32, 3.65, zf - 0.24, zf - 0.08)
        k.box("wood", gx - 0.06, gx + 0.06, 2.08, 2.28, -D / 2 - 0.02, zf - 0.08)
        k.box("wood", gx - 0.06, gx + 0.06, 3.46, 3.70, -D / 2 - 0.02, zf - 0.08)
        k.box("wood", gx - 0.06, gx + 0.06, 1.25, 2.05, -0.68, 0.38)
        k.box("lattice", gx - 0.08 if sx < 0 else gx + 0.06, gx - 0.06 if sx < 0 else gx + 0.08, 1.33, 1.97, -0.58, 0.28)
    # 屋顶 + 匾额 + 双灯笼
    k.roof_gable(-W / 2, W / 2, -D / 2, zf + 0.25, 3.82, 5.25, over=0.58, thick=0.14, flare=0.22)
    k.plaque("plaque:ly_plaque_apothecary", 0.0, 3.04, zf + 0.42, 2.10, 0.56)
    k.lantern(-1.85, 3.48, zf + 0.44, 0.90)
    k.lantern(1.85, 3.48, zf + 0.44, 0.90)

    # 标志性「药葫芦幌」：挑臂吊着双球金色药葫芦
    gx, gz = -W / 2 + 0.30, zf + 0.78
    k.box("wood", gx - 0.04, gx + 0.04, 2.86, 3.48, zf + 0.22, gz + 0.04)
    k.lathe("gold", [
        (0.05, 1.98), (0.22, 2.14), (0.24, 2.30), (0.11, 2.46),
        (0.16, 2.60), (0.14, 2.74), (0.04, 2.86),
    ], gx, gz, seg=10)
    # 右侧「药」字布幌
    px, pz = W / 2 + 0.35, D / 2 + 0.52
    k.column("wood", px, pz, 0.045, 0.0, 4.10, seg=6)
    k.box("stone", px - 0.14, px + 0.14, 0.0, 0.20, pz - 0.14, pz + 0.14)
    k.box("wood", px - 0.05, px + 0.76, 3.92, 4.00, pz - 0.03, pz + 0.03)
    k.banner_vertical("sign:ly_sign_gourd", px + 0.40, 3.90, pz, 0.56, 1.02)
    return k.finish()


# ============================================================== e) 百炼铁匠铺 ly_blacksmith
def build_blacksmith():
    """百炼铁匠铺：7.6 × 5.0 m 半敞口粗木打铁棚，内设炭炉（余烬发光）、风箱、铁砧、淬火桶、兵器架与木匾。"""
    k = Kit("ly_blacksmith", [
        "stone", "brick", "raw_wood", "wood", "tile", "iron", "ember",
        "lantern", "plaque:ly_plaque_blacksmith", "sign:ly_sign_smith",
    ])
    W, D = 7.6, 5.0
    # 铺地石基（前敞后屋）
    k.box("stone", -W / 2 - 0.15, W / 2 + 0.15, 0.0, 0.22, -D / 2 - 0.1, D / 2 + 0.2)
    # 后半部青砖矮墙与工具房
    k.box("brick", -W / 2, W / 2, 0.22, 3.25, -D / 2, -0.35)
    k.box("brick", -W / 2, -W / 2 + 0.35, 0.22, 2.75, -0.35, D / 2 - 0.1)
    k.box("wood", -0.8, 0.8, 0.22, 2.25, -0.37, -0.28)  # 后仓木门
    # 半敞口粗木柱棚
    for x in (-3.55, -1.15, 1.25, 3.55):
        k.box("raw_wood", x - 0.11, x + 0.11, 0.22, 2.95, D / 2 - 0.22, D / 2)
        k.box("stone", x - 0.18, x + 0.18, 0.22, 0.36, D / 2 - 0.28, D / 2 + 0.06)
    k.box("raw_wood", -W / 2 - 0.1, W / 2 + 0.1, 2.86, 3.10, D / 2 - 0.28, D / 2 + 0.12)
    # 前低后高斜坡灰瓦大棚顶
    k.roof_gable(-W / 2, W / 2, -D / 2, D / 2, 3.12, 4.75, over=0.52, thick=0.14, flare=0.12)

    # ---- 棚内核心打铁设施（炭炉移至南侧敞口，从北街走近一眼看到炉火红光！） ----
    # 1. 石砌炭炉 + 发光余烬 + 烟囱（穿出屋顶）
    fx, fz = 1.45, 0.72
    k.box("brick", fx - 0.98, fx + 0.98, 0.22, 1.02, fz - 0.85, fz + 0.78)
    k.box("brick", fx - 0.98, fx - 0.62, 1.02, 1.98, fz - 0.85, fz + 0.78)
    k.box("brick", fx + 0.62, fx + 0.98, 1.02, 1.98, fz - 0.85, fz + 0.78)
    k.box("brick", fx - 0.98, fx + 0.98, 1.02, 1.98, fz - 0.85, fz - 0.42)
    # 炉膛炭火发光块（材质名 ly_ember_emissive，宽敞正面外露，红橘火光直映街面）
    k.box("ember", fx - 0.62, fx + 0.62, 1.02, 1.66, fz - 0.40, fz + 0.74)
    # 铁炉罩与高烟囱
    k.box("iron", fx - 1.00, fx + 1.00, 1.98, 2.48, fz - 0.88, fz + 0.82)
    k.box("brick", fx - 0.44, fx + 0.44, 2.48, 5.45, fz - 0.55, fz + 0.25)
    k.box("stone", fx - 0.52, fx + 0.52, 5.38, 5.56, fz - 0.62, fz + 0.32)

    # 2. 木风箱（位于炭炉旁）
    bx, bz = -0.10, 0.82
    k.box("raw_wood", bx - 0.48, bx + 0.48, 0.22, 1.05, bz - 0.36, bz + 0.36)
    k.box("iron", bx + 0.46, bx + 0.58, 0.66, 0.84, bz - 0.10, bz + 0.10)  # 风口朝炭炉
    k.box("wood", bx - 0.82, bx - 0.48, 0.72, 0.80, bz - 0.05, bz + 0.05)  # 拉杆

    # 3. 铁砧 + 圆木墩（居中靠前）
    ax, az = -0.45, 1.68
    k.lathe("raw_wood", [(0.34, 0.22), (0.31, 0.82)], ax, az, seg=8)
    k.box("iron", ax - 0.28, ax + 0.28, 0.82, 0.98, az - 0.18, az + 0.18)
    k.box("iron", ax - 0.46, ax + 0.44, 0.98, 1.18, az - 0.14, az + 0.14)
    # 淬火木桶
    k.lathe("wood", [(0.28, 0.22), (0.31, 0.80), (0.28, 0.84)], 0.45, 1.72, seg=8)
    k.lathe("iron", [(0.315, 0.42), (0.315, 0.48)], 0.45, 1.72, seg=8)

    # 4. 兵器架（北侧敞口处，立 3 柄锻铁刀剑）
    wx, wz = -2.25, 1.05
    k.box("raw_wood", wx - 0.88, wx - 0.76, 0.22, 1.62, wz - 0.28, wz + 0.28)
    k.box("raw_wood", wx + 0.76, wx + 0.88, 0.22, 1.62, wz - 0.28, wz + 0.28)
    k.box("raw_wood", wx - 0.88, wx + 0.88, 0.48, 0.58, wz - 0.08, wz + 0.08)
    k.box("raw_wood", wx - 0.88, wx + 0.88, 1.25, 1.35, wz - 0.08, wz + 0.08)
    for ox in (-0.48, 0.0, 0.48):
        k.box("iron", wx + ox - 0.04, wx + ox + 0.04, 0.56, 1.85, wz - 0.02, wz + 0.03)
        k.box("wood", wx + ox - 0.14, wx + ox + 0.14, 1.18, 1.24, wz - 0.05, wz + 0.05)

    # 匾额 + 铁匠灯笼 + 「铁」字旌幌（匾额稳挂敞棚前檐下方不遮挡视线）
    k.plaque("plaque:ly_plaque_blacksmith", 0.0, 2.38, D / 2 + 0.16, 2.10, 0.56, depth=0.16)
    k.lantern(-1.95, 2.86, D / 2 + 0.28, 0.88)
    k.lantern(1.95, 2.86, D / 2 + 0.28, 0.88)
    px, pz = -W / 2 - 0.28, D / 2 + 0.45
    k.column("raw_wood", px, pz, 0.05, 0.0, 4.05, seg=6)
    k.box("stone", px - 0.14, px + 0.14, 0.0, 0.20, pz - 0.14, pz + 0.14)
    k.box("raw_wood", px - 0.78, px + 0.05, 3.88, 3.96, pz - 0.03, pz + 0.03)
    k.banner_vertical("sign:ly_sign_smith", px - 0.40, 3.86, pz, 0.56, 1.02)
    return k.finish()


# ============================================================== f) 北街青石板路面 ly_north_road
def build_north_road():
    """北街青石板路面与 5 铺门前阶坪。

    避免与 ly_ground.glb (earth y=-0.02, paving y=0.0) 共面产生 Z-fighting：
    - 主街青石板顶面 y=0.012（x∈[1.6, 6.4], z∈[-48.2, -9.0]）
    - 牌坊通道石板顶面 y=0.012（x∈[2.2, 5.8], z∈[-9.0, -5.35]），门槛石 y=0.014（z∈[-5.35, -4.65]）
    - 北邙门前广场顶面 y=0.014（x∈[0.2, 7.8], z∈[-48.2, -44.6]）
    - 东西两侧门前阶坪严格在主街外侧（x≤1.6 / x≥6.4），顶面 y=0.008（高于夯土 -0.02，绝不与主街重叠）
    - 路缘石顶面 y=0.068，在 5 铺门口位置留出平整通道。
    """
    k = Kit("ly_north_road", ["bluestone", "stone"])
    # 1. 主街青石板（牌坊北口 z=-9.0 至北邙门前 z=-44.6）
    k.box("bluestone", 1.60, 6.40, -0.02, 0.012, -44.60, -9.00)
    # 2. 牌坊通道石板衔接广场
    k.box("bluestone", 2.25, 5.75, -0.02, 0.012, -9.00, -5.35)
    k.box("stone", 2.20, 5.80, -0.02, 0.015, -5.35, -4.65)
    # 3. 北邙门前迎门石坪
    k.box("bluestone", 0.20, 7.80, -0.02, 0.014, -48.20, -44.60)
    # 4. 西侧门前石坪（织锦布庄/威远镖局/回春药铺，严格 x<=1.60）
    k.box("bluestone", -3.40, 1.60, -0.02, 0.008, -44.80, -10.20)
    # 威远镖局门楼前坪略向西延至 -5.10，无缝托住石狮与阔石阶
    k.box("stone", -5.10, -3.40, -0.02, 0.010, -30.20, -19.80)
    # 3 铺门口加厚迎阶垫坪
    for z0, z1 in ((-16.8, -11.2), (-29.2, -20.8), (-43.6, -37.4)):
        k.box("stone", -3.35, 1.50, -0.02, 0.016, z0, z1)
    # 5. 东侧门前石坪（六扇门/百炼铁匠铺，严格 x>=6.40）
    k.box("bluestone", 6.40, 11.40, -0.02, 0.008, -44.80, -19.20)
    for z0, z1 in ((-29.6, -20.4), (-43.8, -37.2)):
        k.box("stone", 6.50, 11.35, -0.02, 0.016, z0, z1)
    # 6. 威远镖局—六扇门中段过街石条带（视觉对轴）
    k.box("stone", 1.65, 6.35, -0.02, 0.015, -26.80, -23.20)
    # 7. 两侧路缘石（在门口位置留缺口方便顺畅通行）
    west_curbs = [(-11.4, -9.2), (-21.2, -16.8), (-37.6, -29.0), (-44.8, -43.4)]
    east_curbs = [(-20.4, -9.2), (-37.4, -29.6), (-44.8, -43.6)]
    for z0, z1 in west_curbs:
        k.box("stone", 1.40, 1.60, -0.02, 0.068, z0, z1)
    for z0, z1 in east_curbs:
        k.box("stone", 6.40, 6.60, -0.02, 0.068, z0, z1)
    return k.finish()


def main():
    hb.reset_scene()
    built = {
        "ly_cloth_shop.glb": build_cloth_shop(),
        "ly_escort_bureau.glb": build_escort_bureau(),
        "ly_liushanmen.glb": build_liushanmen(),
        "ly_apothecary.glb": build_apothecary(),
        "ly_blacksmith.glb": build_blacksmith(),
        "ly_north_road.glb": build_north_road(),
    }
    for fname, obj in built.items():
        export_one(obj, fname)
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        print(f"[ly_north] {fname}: tris={tris} zmin={hb.ground_z_min([obj]):.3f}")
    os.makedirs(os.path.join(REPO, "assets_build", "17_luoyang_north"), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "assets_build", "17_luoyang_north", "luoyang_north.blend"))


if __name__ == "__main__":
    main()
