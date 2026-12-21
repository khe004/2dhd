"""洛阳远景细化（任务 #17）新增 3D 资产建模脚本。

运行（Blender 5.3 无头）：
  /opt/homebrew/bin/blender --background --factory-startup --python assets_build/12_luoyang/build_vista.py

导出（严禁覆盖既有 11 个 GLB，全部增量新增）：
- ly_house_c.glb           青砖硬山民居（5.4 × 4.2 m）
- ly_house_d.glb           二层带檐廊铺面/客舍（6.4 × 5.2 m）
- ly_shop_a.glb            靛青布棚茶食小铺（4.8 × 4.0 m）
- ly_shop_b.glb            赭褐布棚酒肆/布庄（5.4 × 4.2 m）
- ly_watchtower.glb        城墙四角角楼 / 敌楼（8.2 × 8.2 m，高 13.4 m）
- ly_city_gate_detail.glb  强化版重檐歇山城门楼（宽 16.4 m，原点门洞中心，墙沿 X）
- ly_plaque_gate_south.glb 南门匾额「定鼎门」
- ly_plaque_gate_north.glb 北门匾额「北邙门」
- ly_plaque_gate_east.glb  东门匾额「嵩阳门」
- ly_hills_range_a.glb     远层嵩山/邙山主脉起伏剪影（无贴图，交引擎着色器驱动水墨青黛渐变）
- ly_hills_range_b.glb     中远层缓坡丘陵起伏剪影

约定：引擎坐标（Y 上、+Z 朝相机），底面贴齐 Y=0（远山底面嵌入 Y=-2.0 防悬空），UV 按 0.0175 m/px。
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

MAT_SPECS = {
    "earth": ("ly_rammed_earth_wall", "ly_rammed_earth", {}),
    "brick": ("ly_grey_brick_wall", "ly_grey_brick", {"roughness": 0.88}),
    "tile": ("ly_roof_tile", "ly_grey_tile", {"roughness": 0.70}),
    "red": ("ly_red_lacquer_wood", "ly_red_lacquer", {}),
    "wood": ("ly_dark_wood", "ly_dark_wood", {}),
    "stone": ("ly_stone_base", "ly_stone", {}),
    "plaster": ("ly_plaster_wall", "ly_plaster", {}),
    "door": ("ly_door_red_wood", "ly_door_red", {}),
    "lattice": ("ly_lattice_emissive", "ly_lattice_emissive", {"emission_strength": 0.0}),
    "lantern": ("ly_lantern_emissive", "ly_lantern_emissive", {"emission_strength": 1.4}),
    "awning": ("ly_shop_awning", "ly_shop_awning", {"roughness": 0.92}),
    "awning_warm": ("ly_shop_awning_warm", "ly_shop_awning_warm", {"roughness": 0.92}),
    "gold": ("ly_gold_trim", "ly_gold_trim", {"roughness": 0.68}),
}


def img_size(prefix: str) -> tuple[int, int]:
    img = bpy.data.images.load(os.path.join(TEX, f"{prefix}_albedo.png"), check_existing=True)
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
            return hb.pixel_pbr_material(prefix, TEX, prefix, roughness=0.62, emission_strength=0.35)
        if slot.startswith("sign:"):
            prefix = slot.split(":", 1)[1]
            existing = bpy.data.materials.get(prefix)
            if existing is not None:
                return existing
            m = hb.pixel_pbr_material(prefix, TEX, prefix, roughness=0.90, emission_strength=0.0)
            m.use_backface_culling = False
            return m
        if slot.startswith("hill:"):
            _, tag, r, g, b = slot.split(":")
            mname = f"ly_hill_{tag}"
            existing = bpy.data.materials.get(mname)
            if existing is not None:
                return existing
            m = bpy.data.materials.new(name=mname)
            m.use_nodes = True
            bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            bsdf.inputs["Base Color"].default_value = (float(r), float(g), float(b), 1.0)
            bsdf.inputs["Roughness"].default_value = 0.98
            bsdf.inputs["Metallic"].default_value = 0.0
            return m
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

    def lantern(self, cx, y_top, cz, scale=1.0):
        s = scale
        prof = [(0.05 * s, y_top - 0.58 * s), (0.16 * s, y_top - 0.48 * s), (0.20 * s, y_top - 0.34 * s),
                (0.16 * s, y_top - 0.19 * s), (0.05 * s, y_top - 0.10 * s)]
        hb.add_lathe_eng(self.bm, prof, 10, cx, cz, self.idx("lantern"), self.uv, 32)
        self.box("wood", cx - 0.015, cx + 0.015, y_top - 0.10 * s, y_top, cz - 0.015, cz + 0.015)

    def quad_face(self, slot, cx, cy, z, w, h, flip_z=False):
        """正面向 +Z（或 flip_z 朝 -Z）的一张整贴 UV 面。"""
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

    def banner_vertical(self, slot, cx, y_top, z, w, h, thickness=0.02):
        """双面竖挂幌子/旌旗（前后各一张整贴 UV，中间夹薄木心防透空）。"""
        self.quad_face(slot, cx, y_top - h / 2, z + thickness / 2, w, h, flip_z=False)
        self.quad_face(slot, cx, y_top - h / 2, z - thickness / 2, w, h, flip_z=True)

    def plaque(self, slot, cx, cy, z, w, h, depth=0.06):
        self.box("wood", cx - w / 2 - 0.05, cx + w / 2 + 0.05, cy - h / 2 - 0.05, cy + h / 2 + 0.05, z - depth, z)
        self.quad_face(slot, cx, cy, z + 0.004, w, h, flip_z=False)

    def roof_gable(self, x0, x1, z_back, z_front, y_eave, y_ridge, over=0.45, thick=0.14, flare=0.18):
        """两坡硬山/悬山屋顶（脊沿 X）+ 鸱吻 + 四角翘檐。"""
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

    def roof_hip(self, hx_w, hz_d, y_eave, y_ridge, ridge_half_x=0.6, thick=0.16, flare=0.38):
        """四坡歇山/攒尖顶（用于角楼与强化城门楼），四周飞檐上翘 + 正脊与垂脊。"""
        # 四面坡
        rx0, rx1 = -ridge_half_x, ridge_half_x
        # 前坡 (+Z)
        self.hexa("tile", [
            (-hx_w, y_eave - thick, hz_d), (hx_w, y_eave - thick, hz_d),
            (rx0, y_ridge - thick, 0.0), (rx1, y_ridge - thick, 0.0),
            (-hx_w, y_eave, hz_d), (hx_w, y_eave, hz_d),
            (rx0, y_ridge, 0.0), (rx1, y_ridge, 0.0),
        ])
        # 后坡 (-Z)
        self.hexa("tile", [
            (hx_w, y_eave - thick, -hz_d), (-hx_w, y_eave - thick, -hz_d),
            (rx1, y_ridge - thick, 0.0), (rx0, y_ridge - thick, 0.0),
            (hx_w, y_eave, -hz_d), (-hx_w, y_eave, -hz_d),
            (rx1, y_ridge, 0.0), (rx0, y_ridge, 0.0),
        ])
        # 左坡 (-X)
        self.hexa("tile", [
            (-hx_w, y_eave - thick, -hz_d), (-hx_w, y_eave - thick, hz_d),
            (rx0, y_ridge - thick, -0.02), (rx0, y_ridge - thick, 0.02),
            (-hx_w, y_eave, -hz_d), (-hx_w, y_eave, hz_d),
            (rx0, y_ridge, -0.02), (rx0, y_ridge, 0.02),
        ])
        # 右坡 (+X)
        self.hexa("tile", [
            (hx_w, y_eave - thick, hz_d), (hx_w, y_eave - thick, -hz_d),
            (rx1, y_ridge - thick, 0.02), (rx1, y_ridge - thick, -0.02),
            (hx_w, y_eave, hz_d), (hx_w, y_eave, -hz_d),
            (rx1, y_ridge, 0.02), (rx1, y_ridge, -0.02),
        ])
        # 正脊 + 两端鸱吻
        if ridge_half_x > 0.08:
            self.box("tile", rx0 - 0.12, rx1 + 0.12, y_ridge - 0.04, y_ridge + 0.22, -0.14, 0.14)
            for sx in (-1, 1):
                px = rx1 + 0.10 if sx > 0 else rx0 - 0.10
                self.box("tile", px - 0.12, px + 0.12, y_ridge, y_ridge + 0.48, -0.11, 0.11)
        else:
            # 攒尖宝顶
            self.column("gold", 0.0, 0.0, 0.22, y_ridge, y_ridge + 0.26, seg=8)
            self.column("gold", 0.0, 0.0, 0.10, y_ridge + 0.26, y_ridge + 0.62, seg=8)
        # 四角翼角飞檐（内缘深入四坡屋面，顺滑上挑不脱节）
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

    def dougong_row(self, x0, x1, y, z, step=0.95):
        """简化像素斗拱排：檐下均布挑头托木，远景读感极佳。"""
        n = max(2, int(round((x1 - x0) / step)) + 1)
        for i in range(n):
            cx = x0 + (x1 - x0) * (i / max(1, n - 1))
            self.box("wood", cx - 0.09, cx + 0.09, y, y + 0.14, z - 0.16, z + 0.20)
            self.box("red", cx - 0.13, cx + 0.13, y + 0.14, y + 0.26, z - 0.20, z + 0.30)

    def flag_pole(self, cx, cz, y0, y1, flag_slot="sign:ly_flag_luoyang", dir_x=1.0):
        """城楼/角楼旌旗杆 + 横挑 + 竖挂「洛」旗。"""
        self.column("wood", cx, cz, 0.045, y0, y1, seg=6)
        x_end = cx + dir_x * 0.86
        self.box("wood", min(cx, x_end), max(cx, x_end), y1 - 0.16, y1 - 0.08, cz - 0.03, cz + 0.03)
        self.banner_vertical(flag_slot, cx + dir_x * 0.46, y1 - 0.16, cz, 0.72, 1.48)

    def finish(self):
        return hb.bmesh_to_object(self.bm, self.name, self.mats)


def export_one(obj, fname: str) -> None:
    for o in bpy.context.scene.objects:
        o.select_set(o == obj)
    bpy.context.view_layer.objects.active = obj
    hb.export_glb(os.path.join(EXPORTS, fname), selected_only=True)


# ============================================================== 1. 青砖硬山民居 ly_house_c
def build_house_c():
    """青砖硬山民居：5.4 x 4.2 m，青灰砖墙 + 高山墙压脊（硬山马头感）+ 朱褐木门 + 双格窗 + 檐下横梁。"""
    k = Kit("ly_house_c", ["stone", "brick", "wood", "door", "lattice", "tile", "lantern"])
    k.box("stone", -2.8, 2.8, 0.0, 0.35, -2.2, 2.2)
    k.box("brick", -2.7, 2.7, 0.35, 3.05, -2.1, 2.1)
    # 两侧阶梯式硬山山墙（经典两级跌落压脊，比平顶方盒更像中原古民居）
    for sx in (-1, 1):
        xa = sx * 2.58
        # 低级肩墙（覆盖整个进深）
        k.box("brick", xa - 0.18, xa + 0.18, 3.05, 3.82, -2.14, 2.14)
        k.box("tile", xa - 0.24, xa + 0.24, 3.82, 3.98, -2.22, 2.22)
        # 高级脊墙（居中贴脊）
        k.box("brick", xa - 0.18, xa + 0.18, 3.82, 4.52, -1.05, 1.05)
        k.box("tile", xa - 0.24, xa + 0.24, 4.52, 4.68, -1.14, 1.14)
    # 柱枋与门窗
    for x in (-2.68, -0.82, 0.82, 2.68):
        k.box("wood", x - 0.09, x + 0.09, 0.35, 3.05, 2.04, 2.16)
    k.box("wood", -2.76, 2.76, 2.85, 3.08, 2.02, 2.22)
    k.box("door", -0.68, 0.68, 0.35, 2.35, 2.08, 2.14)
    k.box("stone", -0.82, 0.82, 0.0, 0.20, 2.20, 2.52)
    for cx in (-1.75, 1.75):
        k.box("wood", cx - 0.62, cx + 0.62, 1.05, 2.25, 2.06, 2.14)
        k.box("lattice", cx - 0.52, cx + 0.52, 1.15, 2.15, 2.14, 2.16)
    k.lantern(0.0, 2.85, 2.38, 0.82)
    k.roof_gable(-2.55, 2.55, -2.1, 2.1, 3.12, 4.32, over=0.28, thick=0.13, flare=0.06)
    return k.finish()


# ============================================================== 2. 二层带檐廊铺面/客舍 ly_house_d
def build_house_d():
    """二层带檐廊铺面：6.4 x 5.2 m，一层退进檐廊 + 披檐，二层粉墙朱栏回廊 + 三格窗。"""
    k = Kit("ly_house_d", ["stone", "plaster", "brick", "wood", "red", "lattice", "tile", "lantern"])
    W, D = 6.4, 5.0
    k.box("stone", -W / 2 - 0.15, W / 2 + 0.15, 0.0, 0.30, -D / 2 - 0.15, D / 2 + 0.25)
    # 一层青砖墙体略退进留出前廊
    k.box("brick", -W / 2, W / 2, 0.30, 2.85, -D / 2, D / 2 - 0.85)
    for x in (-3.05, -1.05, 1.05, 3.05):
        k.column("red", x, D / 2 - 0.10, 0.12, 0.30, 2.90)
    k.box("wood", -1.1, 1.1, 0.30, 1.10, D / 2 - 0.82, D / 2 - 0.45)  # 柜台
    k.box("wood", -1.05, 1.05, 0.30, 2.35, D / 2 - 0.90, D / 2 - 0.84)  # 暗门背板
    for cx in (-2.1, 2.1):
        k.box("wood", cx - 0.65, cx + 0.65, 1.00, 2.25, D / 2 - 0.88, D / 2 - 0.80)
        k.box("lattice", cx - 0.56, cx + 0.56, 1.10, 2.15, D / 2 - 0.80, D / 2 - 0.78)
    # 前披檐（腰檐）
    k.hexa("tile", [
        (-W / 2 - 0.35, 2.55, D / 2 + 0.55), (W / 2 + 0.35, 2.55, D / 2 + 0.55),
        (-W / 2 - 0.35, 3.05, D / 2 - 0.10), (W / 2 + 0.35, 3.05, D / 2 - 0.10),
        (-W / 2 - 0.35, 2.66, D / 2 + 0.55), (W / 2 + 0.35, 2.66, D / 2 + 0.55),
        (-W / 2 - 0.35, 3.16, D / 2 - 0.10), (W / 2 + 0.35, 3.16, D / 2 - 0.10),
    ])
    # 二层挑台 + 朱栏
    k.box("wood", -W / 2 - 0.12, W / 2 + 0.12, 2.90, 3.16, -D / 2, D / 2 + 0.08)
    k.box("red", -W / 2 - 0.12, W / 2 + 0.12, 3.72, 3.82, D / 2 - 0.02, D / 2 + 0.08)
    for i in range(11):
        rx = -W / 2 + i * (W / 10)
        k.box("red", rx - 0.035, rx + 0.035, 3.16, 3.72, D / 2 - 0.01, D / 2 + 0.06)
    # 二层粉墙 + 三开间格窗 + 深木额枋
    k.box("plaster", -W / 2 + 0.10, W / 2 - 0.10, 3.16, 5.45, -D / 2 + 0.10, D / 2 - 0.40)
    for x in (-3.0, -1.0, 1.0, 3.0):
        k.box("wood", x - 0.09, x + 0.09, 3.16, 5.45, D / 2 - 0.42, D / 2 - 0.30)
    for cx in (-2.0, 0.0, 2.0):
        k.box("wood", cx - 0.62, cx + 0.62, 3.55, 4.95, D / 2 - 0.42, D / 2 - 0.34)
        k.box("lattice", cx - 0.52, cx + 0.52, 3.65, 4.85, D / 2 - 0.34, D / 2 - 0.32)
    k.box("wood", -W / 2 - 0.08, W / 2 + 0.08, 5.32, 5.54, D / 2 - 0.45, D / 2 - 0.20)
    for x in (-2.0, 2.0):
        k.lantern(x, 2.66, D / 2 + 0.26, 0.90)
    k.roof_gable(-W / 2 + 0.1, W / 2 - 0.1, -D / 2 + 0.1, D / 2 - 0.40, 5.55, 6.78, over=0.58, thick=0.14, flare=0.22)
    return k.finish()


# ============================================================== 3. 靛青布棚茶食小铺 ly_shop_a
def build_shop_a():
    """布棚茶食小铺：4.8 x 4.0 m，前挑靛青条纹布棚 + 柜台/木凳 + 竖挂「茶」布幌。"""
    k = Kit("ly_shop_a", ["stone", "earth", "wood", "lattice", "tile", "awning", "lantern", "sign:ly_sign_tea"])
    k.box("stone", -2.5, 2.5, 0.0, 0.26, -2.0, 1.8)
    k.box("earth", -2.4, 2.4, 0.26, 2.90, -1.9, 1.55)
    # 门脸暗木框架 + 敞开式窗格
    k.box("wood", -1.4, 1.4, 0.26, 2.25, 1.52, 1.62)
    k.box("wood", -1.35, 1.35, 0.26, 0.96, 1.62, 2.05)  # 外卖柜台
    k.box("wood", -1.55, 1.55, 0.26, 0.50, 2.35, 2.68)  # 门口长凳
    for cx in (-1.9, 1.9):
        k.box("lattice", cx - 0.36, cx + 0.36, 1.05, 2.05, 1.55, 1.58)
    # 靛青条纹布棚 + 两根前撑木杆
    for sx in (-2.2, 2.2):
        k.column("wood", sx, 2.85, 0.055, 0.0, 2.28, seg=6)
    k.hexa("awning", [
        (-2.38, 2.22, 3.00), (2.38, 2.22, 3.00),
        (-2.38, 2.84, 1.52), (2.38, 2.84, 1.52),
        (-2.38, 2.28, 3.00), (2.38, 2.28, 3.00),
        (-2.38, 2.90, 1.52), (2.38, 2.90, 1.52),
    ])
    # 侧挑「茶」布幌（抬高避开布棚与前杆，文字正反清晰可读）
    k.column("wood", 2.58, 2.30, 0.045, 0.0, 3.98, seg=6)
    k.box("wood", 2.52, 3.30, 3.84, 3.90, 2.27, 2.33)
    k.banner_vertical("sign:ly_sign_tea", 2.94, 3.82, 2.30, 0.56, 0.98)
    k.lantern(-2.12, 2.22, 2.92, 0.78)
    k.roof_gable(-2.4, 2.4, -1.9, 1.55, 3.00, 4.10, over=0.42, thick=0.12, flare=0.16)
    return k.finish()


# ============================================================== 4. 赭褐布棚酒肆/布庄 ly_shop_b
def build_shop_b():
    """酒肆/布庄小铺：5.4 x 4.2 m，青砖矮基 + 粉墙朱柱 + 赭褐布棚 + 「酒」/「布」双幌 + 双灯笼。"""
    k = Kit("ly_shop_b", ["stone", "brick", "plaster", "wood", "red", "lattice", "tile", "awning_warm",
                          "lantern", "sign:ly_sign_wine", "sign:ly_sign_silk"])
    k.box("stone", -2.8, 2.8, 0.0, 0.30, -2.1, 1.9)
    k.box("brick", -2.7, 2.7, 0.30, 1.25, -2.0, 1.65)
    k.box("plaster", -2.7, 2.7, 1.25, 3.25, -2.0, 1.65)
    for x in (-2.55, -0.95, 0.95, 2.55):
        k.column("red", x, 1.72, 0.11, 0.30, 3.20)
    k.box("wood", -0.95, 0.95, 0.30, 2.40, 1.64, 1.70)
    for cx in (-1.75, 1.75):
        k.box("wood", cx - 0.52, cx + 0.52, 1.20, 2.38, 1.64, 1.70)
        k.box("lattice", cx - 0.44, cx + 0.44, 1.28, 2.30, 1.70, 1.72)
    # 赭褐条纹布棚
    for sx in (-2.48, 2.48):
        k.column("wood", sx, 2.95, 0.055, 0.0, 2.38, seg=6)
    k.hexa("awning_warm", [
        (-2.64, 2.34, 3.12), (2.64, 2.34, 3.12),
        (-2.64, 3.00, 1.62), (2.64, 3.00, 1.62),
        (-2.64, 2.40, 3.12), (2.64, 2.40, 3.12),
        (-2.64, 3.06, 1.62), (2.64, 3.06, 1.62),
    ])
    # 双挑幌子（略抬高与赭褐布棚留白）
    for sx, sslot in ((-2.85, "sign:ly_sign_silk"), (2.85, "sign:ly_sign_wine")):
        sgn = -1.0 if sx < 0 else 1.0
        k.column("wood", sx, 2.38, 0.045, 0.0, 4.08, seg=6)
        k.box("wood", min(sx, sx + sgn * 0.74), max(sx, sx + sgn * 0.74), 3.94, 4.00, 2.35, 2.41)
        k.banner_vertical(sslot, sx + sgn * 0.42, 3.92, 2.38, 0.56, 0.98)
    for lx in (-1.2, 1.2):
        k.lantern(lx, 2.36, 3.00, 0.84)
    k.roof_gable(-2.65, 2.65, -2.0, 1.65, 3.35, 4.55, over=0.48, thick=0.13, flare=0.18)
    return k.finish()


# ============================================================== 5. 城墙四角角楼 / 敌楼 ly_watchtower
def build_watchtower():
    """城墙角楼/敌楼：8.2 x 8.2 m 青石/青砖墩台（高 7.2 m，包住 6 m 城墙转角不留缝），
    上方双层歇山重檐角楼 + 朱柱斗拱 + 暗金彩绘额枋 + 双面旌旗，总高约 13.8 m。"""
    k = Kit("ly_watchtower", ["stone", "brick", "earth", "red", "wood", "gold", "lattice", "tile",
                              "lantern", "sign:ly_flag_luoyang"])
    # 墩台（微收分感通过上下两层阶梯表现）
    k.box("stone", -4.1, 4.1, 0.0, 1.1, -4.1, 4.1)
    k.box("brick", -3.85, 3.85, 1.1, 3.8, -3.85, 3.85)
    k.box("earth", -3.65, 3.65, 3.8, 6.8, -3.65, 3.65)
    k.box("stone", -3.95, 3.95, 6.8, 7.2, -3.95, 3.95)
    # 四周垛口（中间留角楼通路）
    for side in (-1, 1):
        for i in range(3):
            t = -2.4 + i * 2.4
            k.box("brick", t - 0.55, t + 0.55, 7.2, 8.05, side * 3.50 - 0.25, side * 3.50 + 0.25)
            k.box("brick", side * 3.50 - 0.25, side * 3.50 + 0.25, 7.2, 8.05, t - 0.55, t + 0.55)
    # 下层楼身 + 朱红廊柱 + 彩绘额枋 + 格窗
    k.box("earth", -2.45, 2.45, 7.2, 9.65, -2.45, 2.45)
    for x in (-2.6, 0.0, 2.6):
        for z in (-2.6, 2.6):
            k.column("red", x, z, 0.16, 7.2, 9.65)
    for z in (-2.6, 2.6):
        k.box("gold", -2.85, 2.85, 9.35, 9.68, z - 0.18, z + 0.18)
    for x in (-2.6, 2.6):
        k.box("gold", x - 0.18, x + 0.18, 9.35, 9.68, -2.85, 2.85)
    for cx in (-1.2, 1.2):
        k.box("lattice", cx - 0.45, cx + 0.45, 7.9, 9.0, 2.45, 2.49)
        k.box("lattice", cx - 0.45, cx + 0.45, 7.9, 9.0, -2.49, -2.45)
    k.dougong_row(-2.6, 2.6, 9.65, 2.6, step=1.3)
    k.dougong_row(-2.6, 2.6, 9.65, -2.6, step=1.3)
    # 第一层重檐
    k.roof_hip(3.65, 3.65, 9.95, 11.20, ridge_half_x=1.2, thick=0.16, flare=0.42)
    # 上层楼身 + 攒尖重檐
    k.box("brick", -1.65, 1.65, 10.65, 12.15, -1.65, 1.65)
    for x in (-1.78, 1.78):
        for z in (-1.78, 1.78):
            k.column("red", x, z, 0.13, 10.65, 12.15)
    for z in (-1.78, 1.78):
        k.box("gold", -1.92, 1.92, 11.90, 12.18, z - 0.12, z + 0.12)
    k.roof_hip(2.55, 2.55, 12.30, 13.55, ridge_half_x=0.0, thick=0.14, flare=0.38)
    # 两面城头旌旗
    k.flag_pole(-3.4, 3.4, 7.2, 10.4, "sign:ly_flag_luoyang", dir_x=-1.0)
    k.flag_pole(3.4, 3.4, 7.2, 10.4, "sign:ly_flag_luoyang", dir_x=1.0)
    k.lantern(-2.55, 9.35, 2.82, 1.0)
    k.lantern(2.55, 9.35, 2.82, 1.0)
    return k.finish()


# ============================================================== 6. 强化版城门楼 ly_city_gate_detail
def build_city_gate_detail():
    """强化版城门楼：宽 16.4 m，原点门洞中心，墙沿 X，正面朝 +Z。
    重檐歇山大城楼 + 斗拱挑梁 + 古铜额枋 + 青砖拱券门洞 + 垛口箭楼 + 双侧「洛」字旌旗。
    匾额拆成独立小 GLB（定鼎门/北邙门/嵩阳门）挂在门洞上方 z=+2.18 处，三门共用同一座城楼网格。"""
    k = Kit("ly_city_gate_detail", ["stone", "brick", "earth", "red", "door", "wood", "gold",
                                    "lattice", "tile", "lantern", "sign:ly_flag_luoyang"])
    # 墩台（左右两段 + 门洞券顶）
    for xa, xb in ((-8.2, -2.5), (2.5, 8.2)):
        k.box("stone", xa, xb, 0.0, 1.0, -2.15, 2.15)
        k.box("brick", xa + 0.04, xb - 0.04, 1.0, 3.2, -2.02, 2.02)
        k.box("earth", xa + 0.08, xb - 0.08, 3.2, 7.0, -1.92, 1.92)
    # 门洞青砖包框与过梁
    k.box("brick", -2.55, -2.20, 0.0, 4.9, -2.05, 2.05)
    k.box("brick", 2.20, 2.55, 0.0, 4.9, -2.05, 2.05)
    k.box("brick", -2.55, 2.55, 4.55, 5.15, -2.05, 2.05)
    k.box("earth", -2.5, 2.5, 5.15, 7.0, -1.92, 1.92)
    # 双扇朱门（微微闭合）
    k.box("door", -2.2, 2.2, 0.0, 4.55, -0.35, -0.05)
    # 城台顶石板沿 + 四周垛口
    k.box("stone", -8.35, 8.35, 7.0, 7.45, -2.22, 2.22)
    for sx in (-1, 1):
        for i in range(2):
            bx = sx * (5.9 + i * 1.7)
            k.box("brick", bx - 0.50, bx + 0.50, 7.45, 8.25, 1.85, 2.20)
            k.box("brick", bx - 0.50, bx + 0.50, 7.45, 8.25, -2.20, -1.85)
    # 城楼下层：朱柱廊 + 彩绘暗金额枋 + 格窗 + 斗拱排
    k.box("earth", -5.2, 5.2, 7.45, 9.85, -1.45, 1.45)
    for x in (-5.0, -2.5, 0.0, 2.5, 5.0):
        k.column("red", x, 1.65, 0.17, 7.45, 9.85)
        k.column("red", x, -1.65, 0.17, 7.45, 9.85)
    for z in (-1.65, 1.65):
        k.box("gold", -5.25, 5.25, 9.52, 9.88, z - 0.16, z + 0.16)
    for cx in (-3.6, -1.2, 1.2, 3.6):
        k.box("lattice", cx - 0.65, cx + 0.65, 8.05, 9.15, 1.45, 1.49)
        k.box("lattice", cx - 0.65, cx + 0.65, 8.05, 9.15, -1.49, -1.45)
    k.dougong_row(-5.0, 5.0, 9.85, 1.65, step=1.25)
    k.dougong_row(-5.0, 5.0, 9.85, -1.65, step=1.25)
    # 下层重檐歇山顶
    k.roof_hip(6.25, 2.65, 10.12, 11.45, ridge_half_x=3.8, thick=0.16, flare=0.42)
    # 上层重檐阁楼
    k.box("brick", -3.65, 3.65, 10.85, 12.25, -1.05, 1.05)
    for x in (-3.55, -1.2, 1.2, 3.55):
        k.column("red", x, 1.18, 0.14, 10.85, 12.25)
        k.column("red", x, -1.18, 0.14, 10.85, 12.25)
    for z in (-1.18, 1.18):
        k.box("gold", -3.72, 3.72, 11.98, 12.28, z - 0.12, z + 0.12)
    k.roof_hip(4.55, 2.05, 12.42, 13.78, ridge_half_x=2.4, thick=0.15, flare=0.40)
    # 两侧城楼旌旗与灯笼
    k.flag_pole(-7.4, 1.75, 7.45, 11.0, "sign:ly_flag_luoyang", dir_x=-1.0)
    k.flag_pole(7.4, 1.75, 7.45, 11.0, "sign:ly_flag_luoyang", dir_x=1.0)
    for lx in (-4.8, -2.4, 2.4, 4.8):
        k.lantern(lx, 9.52, 1.92, 0.95)
    return k.finish()


# ============================================================== 7. 城门匾额独立小件
def build_gate_plaque(name: str, tex_prefix: str):
    k = Kit(name, ["wood", f"plaque:{tex_prefix}"])
    k.plaque(f"plaque:{tex_prefix}", 0.0, 0.31, 0.0, 2.00, 0.62, depth=0.07)
    return k.finish()


# ============================================================== 8. 城外远山天际线（无贴图，交着色器驱动水墨青黛）
def _ridged_fbm(x: float, z: float, seed: float) -> float:
    """确定性斜向山脊分形噪声（营造真实山脊线、山坳与辐射状山麓冲沟，彻底告别光滑三角锥）。"""
    acc = 0.0
    amp = 0.56
    freq = 1.0
    for oct_i in range(4):
        ang = 0.42 + oct_i * 0.78 + seed * 0.31
        ca, sa = math.cos(ang), math.sin(ang)
        rx = (x * ca - z * sa) * freq
        rz = (x * sa + z * ca) * freq
        w = math.sin(rx * 0.145 + seed * 1.9 + math.cos(rz * 0.21) * 1.15)
        r = 1.0 - abs(w)
        # 适度锐化脊线但保持国风起伏节奏
        acc += amp * (r * r)
        freq *= 1.88
        amp *= 0.48
    return acc


def build_hills_range(
    name: str,
    width: float,
    depth: float,
    ridges: list[tuple[float, float, float, float, float]],
    color_rgb: tuple[float, float, float],
    seed: float = 0.0,
    is_far: bool = True,
):
    """生成多山脊、山坳与层叠山麓的国风远山剪影（无贴图，交着色器驱动水墨青黛层染）。

    ridges 每项: (center_x, center_z_norm[-0.35..0.35], height, half_width, skew)
      - skew > 0 表示西陡东缓，skew < 0 表示东陡西缓，打破对称大三角锥感。
    """
    tag = "far" if is_far else "mid"
    k = Kit(name, [f"hill:{tag}:{color_rgb[0]:.3f}:{color_rgb[1]:.3f}:{color_rgb[2]:.3f}"])
    bm = k.bm
    nx, nz = (64, 10) if is_far else (56, 9)
    grid = []
    for iz in range(nz):
        row = []
        v = iz / (nz - 1)
        z = (v - 0.5) * depth
        # 前坡略缓形成层次山麓，后缘自然收落
        env_z = (math.sin(v * math.pi) ** 0.78) * (0.86 + 0.22 * math.sin(v * math.pi * 1.6))
        for ix in range(nx):
            u = ix / (nx - 1)
            x = (u - 0.5) * width
            env_x = math.sin(u * math.pi) ** 0.42
            # 平滑叠加多道错落山脊与山坳（采用 log-sum-exp 软最大值，让脊与脊之间自然衔接成鞍部）
            sum_exp = 0.0
            max_h = 0.0
            for px, pz_n, ph, pw, skew in ridges:
                dx_raw = x - px
                # 非对称坡度：迎阳/背阳两坡斜率不同
                slope_scale = (1.0 - skew) if dx_raw < 0.0 else (1.0 + skew)
                dx = dx_raw / max(3.0, pw * slope_scale)
                dz = (v - (0.5 + pz_n)) / 0.36
                # 细微山脊走向弯曲，避免笔直圆锥
                bend = math.sin(v * 4.2 + px * 0.11 + seed) * 0.22
                d2 = (dx + bend) ** 2 * 1.15 + dz ** 2 * 0.72
                # 宽肩平缓山体 + 适度峰肩
                val = ph * math.exp(-(d2 ** 0.88))
                # 在较低山麓处形成小支脉（裙带感）
                spur = ph * 0.28 * math.exp(-((abs(dx_raw) / max(3.0, pw * 1.65)) ** 1.3)) * (0.55 + 0.45 * math.cos(v * 5.0 + seed))
                cand = max(val, spur)
                max_h = max(max_h, cand)
                sum_exp += math.exp(cand * 0.24)
            soft_h = max(max_h, math.log(max(1.0, sum_exp)) / 0.24) * 0.86 + max_h * 0.14
            # 叠加斜向分形山脊冲沟细节，让轮廓呈现自然高低起伏与碎石脊线
            ridge_detail = _ridged_fbm(x, z, seed)
            crest_wave = (
                0.14 * math.sin(x * 0.19 + seed * 1.7 + z * 0.12)
                + 0.08 * math.cos(x * 0.37 - seed * 2.3 + z * 0.18)
                + 0.05 * math.sin(x * 0.63 + z * 0.35)
            )
            profile = soft_h * (0.76 + 0.30 * ridge_detail + crest_wave)
            # 轻微压平极高尖顶，避免孤立锐锥抢城楼视线
            if is_far:
                profile = min(profile, 18.2 + 2.2 * ridge_detail)
            else:
                profile = min(profile, 10.6 + 1.4 * ridge_detail)
            y = -2.2 + max(0.0, profile) * env_z * env_x
            if iz == 0 or iz == nz - 1 or ix == 0 or ix == nx - 1:
                y = -2.2
            row.append(bm.verts.new(hb.v_eng(x, y, z)))
        grid.append(row)
    for iz in range(nz - 1):
        for ix in range(nx - 1):
            a, b = grid[iz][ix], grid[iz][ix + 1]
            c, d = grid[iz + 1][ix + 1], grid[iz + 1][ix]
            # 交错对角线剖分，减弱规则斜向条纹
            if (ix + iz) % 2 == 0:
                f1 = bm.faces.new((a, d, c))
                f2 = bm.faces.new((a, c, b))
            else:
                f1 = bm.faces.new((a, d, b))
                f2 = bm.faces.new((b, d, c))
            f1.material_index = 0
            f2.material_index = 0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return k.finish()


def main():
    hb.reset_scene()
    built = {
        "ly_house_c.glb": build_house_c(),
        "ly_house_d.glb": build_house_d(),
        "ly_shop_a.glb": build_shop_a(),
        "ly_shop_b.glb": build_shop_b(),
        "ly_watchtower.glb": build_watchtower(),
        "ly_city_gate_detail.glb": build_city_gate_detail(),
        "ly_plaque_gate_south.glb": build_gate_plaque("ly_plaque_gate_south", "ly_plaque_gate_south"),
        "ly_plaque_gate_north.glb": build_gate_plaque("ly_plaque_gate_north", "ly_plaque_gate_north"),
        "ly_plaque_gate_east.glb": build_gate_plaque("ly_plaque_gate_east", "ly_plaque_gate_east"),
        # 远山主脉（嵩山/邙山多山脊层峦）：中段留宽阔山坳，主峰退至两翼，让重檐城楼稳居天际线主角
        "ly_hills_range_a.glb": build_hills_range(
            "ly_hills_range_a", 124.0, 30.0,
            [
                (-46.0, -0.08, 16.2, 18.0, 0.28),
                (-28.0, 0.10, 19.6, 16.5, -0.24),
                (-11.0, -0.14, 13.8, 15.0, 0.22),
                (7.0, 0.08, 12.2, 17.5, -0.18),
                (27.0, -0.10, 18.8, 17.0, 0.26),
                (46.0, 0.12, 15.4, 18.5, -0.22),
            ],
            (0.32, 0.40, 0.44),
            seed=1.3,
            is_far=True,
        ),
        # 中远层缓坡山麓：适度压低（最高 ~11 m），多道平缓丘脊衬托城墙与四角角楼
        "ly_hills_range_b.glb": build_hills_range(
            "ly_hills_range_b", 96.0, 24.0,
            [
                (-34.0, 0.12, 9.6, 16.0, 0.24),
                (-17.0, -0.12, 11.4, 15.0, -0.20),
                (-1.0, 0.16, 8.2, 16.5, 0.15),
                (17.0, -0.08, 11.0, 15.5, 0.25),
                (35.0, 0.10, 8.8, 17.0, -0.22),
            ],
            (0.38, 0.45, 0.46),
            seed=4.7,
            is_far=False,
        ),
    }
    for fname, obj in built.items():
        export_one(obj, fname)
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        print(f"[ly_vista] {fname}: tris={tris} zmin={hb.ground_z_min([obj]):.3f}")
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "assets_build", "12_luoyang", "luoyang_vista.blend"))


if __name__ == "__main__":
    main()
