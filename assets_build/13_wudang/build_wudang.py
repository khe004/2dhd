#!/usr/bin/env python3
"""Build 5 incremental Wudang Mountain HD-2D landmark GLBs with Blender 5.3.

Assets (all facing -Y in Blender -> +Z in Godot, Z_min = 0.0, Y-Up uncompressed GLB):
  1. wd_yuxu_hall.glb      - 玉虚宫主体道观大殿（歇山灰瓦飞檐、丹木梁柱、黑底金字匾额、暖光窗格）
  2. wd_taiji_plaza.glb    - 太极白石广场与八角石栏/阴阳太极地砖拼花
  3. wd_alchemy_room.glb   - 武当丹房建筑 + 铜质三足八卦炼丹炉与药架
  4. wd_cliff_pavilion.glb - 悬崖静室/云崖问道亭（六角攒尖飞檐、坐榻香炉、观崖石栏）
  5. wd_pine_steps.glb     - 九曲松道山门石牌坊、青石阶、古松与道旗（可拆件复用）

Metric UVs target 0.0175 m/px (128px = 2.24m) directly to align with the project pixel standard.
"""
import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))
import materials as M  # noqa: E402

REPO_ROOT = SCRIPT_DIR.parents[1]
EXPORT_DIR = REPO_ROOT / "assets_build" / "exports"
GODOT_MODELS_DIR = REPO_ROOT / "demos" / "godot-cuihu" / "assets" / "models"
BLEND_DIR = SCRIPT_DIR / "blends"
EXPORT_DIR.mkdir(parents=True, exist_ok=True)
GODOT_MODELS_DIR.mkdir(parents=True, exist_ok=True)
BLEND_DIR.mkdir(parents=True, exist_ok=True)

# 0.0175 m/px metric UV tile widths
UV_128 = 128 * 0.0175  # 2.24 m per repeat
UV_64 = 64 * 0.0175    # 1.12 m per repeat


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    M.reset_cache()


def create_obj(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, parent=None) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    if mat is not None:
        obj.data.materials.append(mat)
    if parent is not None:
        obj.parent = parent
    return obj


def apply_box_uv(bm: bmesh.types.BMesh, tile_m: float = UV_128, scale_x: float = 1.0, scale_y: float = 1.0) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    inv = 1.0 / max(tile_m, 0.05)
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * inv * scale_x, co.y * inv * scale_y
            elif ax >= ay:
                u, v = co.y * inv * scale_x, co.z * inv * scale_y
            else:
                u, v = co.x * inv * scale_x, co.z * inv * scale_y
            loop[uv_layer].uv = (u, v)


def apply_planar_uv(bm: bmesh.types.BMesh, x0: float, x1: float, y0: float, y1: float, axis: str = "Z") -> None:
    uv_layer = bm.loops.layers.uv.verify()
    dx = max(x1 - x0, 1e-4)
    dy = max(y1 - y0, 1e-4)
    for f in bm.faces:
        for loop in f.loops:
            co = loop.vert.co
            if axis == "Z":
                u = (co.x - x0) / dx
                v = (co.y - y0) / dy
            elif axis == "Y":
                u = (co.x - x0) / dx
                v = (co.z - y0) / dy
            else:
                u = (co.y - x0) / dx
                v = (co.z - y0) / dy
            loop[uv_layer].uv = (u, v)


def add_box(bm: bmesh.types.BMesh, center: tuple, size: tuple, rot_euler=(0.0, 0.0, 0.0)) -> None:
    mat = Matrix.Translation(center) @ Matrix.Rotation(rot_euler[2], 4, "Z") @ Matrix.Rotation(rot_euler[1], 4, "Y") @ Matrix.Rotation(rot_euler[0], 4, "X") @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def add_cyl(bm: bmesh.types.BMesh, center: tuple, r_bottom: float, r_top: float, height: float, segs: int = 12, rot_euler=(0.0, 0.0, 0.0)) -> None:
    mat = Matrix.Translation(center) @ Matrix.Rotation(rot_euler[2], 4, "Z") @ Matrix.Rotation(rot_euler[1], 4, "Y") @ Matrix.Rotation(rot_euler[0], 4, "X")
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bottom, radius2=r_top, depth=height, matrix=mat)


def add_oct_slab(bm: bmesh.types.BMesh, center_z: float, r_outer: float, height: float, r_inner: float = 0.0) -> None:
    """Create a solid octagonal prism with flat faces aligned on X and Y axes."""
    z0, z1 = center_z - height * 0.5, center_z + height * 0.5
    ang0 = math.pi / 8.0
    if r_inner <= 0.0:
        bot = [bm.verts.new((math.cos(ang0 + i * math.pi / 4.0) * r_outer, math.sin(ang0 + i * math.pi / 4.0) * r_outer, z0)) for i in range(8)]
        top = [bm.verts.new((math.cos(ang0 + i * math.pi / 4.0) * r_outer, math.sin(ang0 + i * math.pi / 4.0) * r_outer, z1)) for i in range(8)]
        bm.faces.new(list(reversed(bot)))
        bm.faces.new(top)
        for i in range(8):
            j = (i + 1) % 8
            bm.faces.new([bot[i], bot[j], top[j], top[i]])
    else:
        add_cyl(bm, (0.0, 0.0, center_z), r_outer, r_outer, height, 8)


def add_curved_hip_roof(
    bm: bmesh.types.BMesh,
    center: tuple,
    half_x: float,
    half_y: float,
    ridge_half_x: float,
    height: float,
    thickness: float = 0.14,
    flare_z: float = 0.42,
    flare_xy: float = 0.46,
    nx: int = 10,
    ny: int = 6,
) -> None:
    """Solid Chinese upturned-eave hip/gable roof (歇山/庑殿飞檐) with underside slab."""
    cx, cy, cz = center
    top_grid = []
    bot_grid = []
    for iy in range(ny + 1):
        tv = iy / ny  # 0=front/back eave -> 1=ridge
        row_t = []
        row_b = []
        for ix in range(nx + 1):
            tu = (ix / nx) * 2.0 - 1.0  # -1 .. +1
            edge_u = abs(tu)
            # Sweeping concave curve from ridge down to eave
            y_abs = half_y * (1.0 - tv)
            # Slight horizontal eave flare near corners
            corner = (edge_u ** 2.2) * ((1.0 - tv) ** 1.6)
            x = tu * (half_x * (1.0 - tv) + ridge_half_x * tv) + math.copysign(flare_xy * corner, tu)
            # Concave sag + upturned flying corner eaves
            z_curve = height * (tv ** 1.35) + flare_z * corner
            # Clamp ridge X neatly
            row_t.append((cx + x, cy - y_abs, cz + z_curve))
            row_b.append((cx + x, cy - y_abs, cz + z_curve - thickness))
        top_grid.append(row_t)
        bot_grid.append(row_b)

    for side in (-1.0, 1.0):
        tv_grid = []
        bv_grid = []
        for iy in range(ny + 1):
            rt = []
            rb = []
            for ix in range(nx + 1):
                px, py, pz = top_grid[iy][ix]
                bx, by, bz = bot_grid[iy][ix]
                if side > 0:
                    py = cy + (cy - py)
                    by = cy + (cy - by)
                rt.append(bm.verts.new((px, py, pz)))
                rb.append(bm.verts.new((bx, by, bz)))
            tv_grid.append(rt)
            bv_grid.append(rb)
        for iy in range(ny):
            for ix in range(nx):
                t00, t10 = tv_grid[iy][ix], tv_grid[iy][ix + 1]
                t01, t11 = tv_grid[iy + 1][ix], tv_grid[iy + 1][ix + 1]
                b00, b10 = bv_grid[iy][ix], bv_grid[iy][ix + 1]
                b01, b11 = bv_grid[iy + 1][ix], bv_grid[iy + 1][ix + 1]
                if side < 0:
                    bm.faces.new([t00, t10, t11, t01])
                    bm.faces.new([b00, b01, b11, b10])
                else:
                    bm.faces.new([t00, t01, t11, t10])
                    bm.faces.new([b00, b10, b11, b01])
        # Close outer eave lip & side gable edges
        for ix in range(nx):
            bm.faces.new([tv_grid[0][ix], bv_grid[0][ix], bv_grid[0][ix + 1], tv_grid[0][ix + 1]])
        for iy in range(ny):
            bm.faces.new([tv_grid[iy][0], tv_grid[iy + 1][0], bv_grid[iy + 1][0], bv_grid[iy][0]])
            bm.faces.new([tv_grid[iy][nx], bv_grid[iy][nx], bv_grid[iy + 1][nx], tv_grid[iy + 1][nx]])


def add_hex_pagoda_roof(bm: bmesh.types.BMesh, center_z: float, r_eave: float, height: float, sides: int = 6, flare_z: float = 0.28, thickness: float = 0.11, rings: int = 5) -> None:
    """Sweeping concave hexagonal/octagonal pavilion roof with upturned eaves."""
    top_rings = []
    bot_rings = []
    for ir in range(rings + 1):
        t = ir / rings  # 0=eave -> 1=apex
        r = max(0.06, r_eave * (1.0 - t) ** 0.92 + (0.20 * (1.0 - t) ** 2.2))
        z = center_z + height * (t ** 1.38) + flare_z * ((1.0 - t) ** 2.1)
        rt = []
        rb = []
        for s in range(sides):
            ang = s * (2.0 * math.pi / sides) + math.pi / sides
            x, y = math.cos(ang) * r, math.sin(ang) * r
            rt.append(bm.verts.new((x, y, z)))
            rb.append(bm.verts.new((x, y, z - thickness)))
        top_rings.append(rt)
        bot_rings.append(rb)
    for ir in range(rings):
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new([top_rings[ir][s], top_rings[ir][sn], top_rings[ir + 1][sn], top_rings[ir + 1][s]])
            bm.faces.new([bot_rings[ir][s], bot_rings[ir + 1][s], bot_rings[ir + 1][sn], bot_rings[ir][sn]])
    # Close eaves lip
    for s in range(sides):
        sn = (s + 1) % sides
        bm.faces.new([top_rings[0][s], bot_rings[0][s], bot_rings[0][sn], top_rings[0][sn]])
    # Cap apex
    bm.faces.new(top_rings[-1])
    bm.faces.new(list(reversed(bot_rings[-1])))


def add_hanging_lantern(bm_wood: bmesh.types.BMesh, bm_glow: bmesh.types.BMesh, pos: tuple) -> None:
    x, y, z = pos
    add_cyl(bm_wood, (x, y, z + 0.16), 0.02, 0.02, 0.24, 6)
    add_cyl(bm_wood, (x, y, z + 0.04), 0.11, 0.08, 0.05, 8)
    add_cyl(bm_glow, (x, y, z - 0.12), 0.13, 0.13, 0.28, 8)
    add_cyl(bm_wood, (x, y, z - 0.28), 0.08, 0.11, 0.05, 8)
    add_cyl(bm_wood, (x, y, z - 0.37), 0.025, 0.015, 0.14, 6)


def add_plaque_quad(bm: bmesh.types.BMesh, center: tuple, width: float, height: float, facing_neg_y: bool = True) -> None:
    """Create a clean front-facing quad with exact [0,1] UVs so gold lettering never mirrors."""
    cx, cy, cz = center
    hw, hh = width * 0.5, height * 0.5
    v0 = bm.verts.new((cx - hw, cy, cz - hh))
    v1 = bm.verts.new((cx + hw, cy, cz - hh))
    v2 = bm.verts.new((cx + hw, cy, cz + hh))
    v3 = bm.verts.new((cx - hw, cy, cz + hh))
    f = bm.faces.new([v0, v1, v2, v3] if facing_neg_y else [v1, v0, v3, v2])
    uv_layer = bm.loops.layers.uv.verify()
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(f.loops, uvs):
        loop[uv_layer].uv = uv


def export_glb(filename: str, objs: list[bpy.types.Object], blend_name: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    # Save .blend for studio preview rendering
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_DIR / f"{blend_name}.blend"))

    for out_dir in (EXPORT_DIR, GODOT_MODELS_DIR):
        out_path = out_dir / filename
        bpy.ops.export_scene.gltf(
            filepath=str(out_path),
            use_selection=True,
            export_format="GLB",
            export_yup=True,
            export_apply=True,
            export_materials="EXPORT",
            export_texcoords=True,
            export_normals=True,
            export_draco_mesh_compression_enable=False,
        )
    print(f"[EXPORTED] {filename} -> exports/ & godot models/")


# ------------------------------------------------------------------ 1. wd_yuxu_hall.glb
def build_yuxu_hall() -> None:
    clear_scene()
    mat_blue = M.get_pbr_mat("wd_bluestone", "wd_bluestone", roughness_fallback=0.86)
    mat_white = M.get_pbr_mat("wd_white_stone", "wd_white_stone", roughness_fallback=0.78)
    mat_roof = M.get_pbr_mat("wd_roof_tile", "wd_roof_tile", roughness_fallback=0.68)
    mat_wood = M.get_pbr_mat("wd_timber", "wd_timber", roughness_fallback=0.70)
    mat_plaster = M.get_pbr_mat("wd_plaster", "wd_plaster", roughness_fallback=0.90)
    mat_bronze = M.get_pbr_mat("wd_bronze_metal", "wd_bronze_metal", metallic=0.85, roughness_fallback=0.36)
    mat_lattice = M.get_emissive_mat("wd_lattice_emissive", "wd_lattice_emissive_albedo.png", "wd_lattice_emissive_emission.png", strength=2.2)
    mat_lantern = M.get_emissive_mat("wd_lantern_emissive", "wd_lantern_emissive_albedo.png", "wd_lantern_emissive_emission.png", strength=3.0)
    mat_plaque = M.get_plaque_mat("wd_plaque_yuxu", "wd_plaque_yuxu_albedo.png")

    bm_blue = bmesh.new()
    bm_white = bmesh.new()
    bm_roof = bmesh.new()
    bm_wood = bmesh.new()
    bm_plaster = bmesh.new()
    bm_bronze = bmesh.new()
    bm_lattice = bmesh.new()
    bm_lantern = bmesh.new()
    bm_plaque = bmesh.new()

    # Grounded bluestone plinth: X in [-4.5, 4.5], Y in [-2.6, 2.8], Z in [0.0, 0.72]
    add_box(bm_blue, (0.0, 0.1, 0.36), (9.0, 5.4, 0.72))
    # Coping border trim on top of plinth
    add_box(bm_white, (0.0, 0.1, 0.71), (9.16, 5.56, 0.08))
    # Grand front stairs facing -Y: 4 steps descending from Y=-2.6 to Y=-3.9
    for s in range(4):
        sh = 0.72 * (1.0 - s / 4.0)
        sy = -2.60 - (s + 0.5) * 0.32
        add_box(bm_blue, (0.0, sy, sh * 0.5), (2.90, 0.34, sh))
    # Side carved cheek walls flanking stairs (垂带石, grounded cleanly >= 0.0)
    for sx in (-1.58, 1.58):
        for s in range(4):
            sh = 0.72 * (1.0 - s / 4.0) + 0.16
            sy = -2.60 - (s + 0.5) * 0.32
            add_box(bm_white, (sx, sy, sh * 0.5), (0.24, 0.34, sh))
        add_box(bm_blue, (sx, -3.90, 0.24), (0.28, 0.28, 0.48))
        add_cyl(bm_white, (sx, -3.90, 0.55), 0.10, 0.04, 0.14, 8)

    # Front & side plinth stone balustrades (open center for grand stairs!)
    for sx in (-3.05, 3.05):
        add_box(bm_white, (sx, -2.52, 1.12), (2.72, 0.16, 0.09))
        add_box(bm_white, (sx, -2.52, 0.88), (2.72, 0.14, 0.18))
    for px in (-4.38, -2.95, -1.62, 1.62, 2.95, 4.38):
        add_box(bm_white, (px, -2.52, 1.05), (0.20, 0.20, 0.66))
        add_cyl(bm_white, (px, -2.52, 1.44), 0.09, 0.04, 0.12, 8)
    for sx in (-4.38, 4.38):
        add_box(bm_white, (sx, -0.05, 1.12), (0.16, 4.90, 0.09))
        add_box(bm_white, (sx, -0.05, 0.88), (0.14, 4.90, 0.18))

    # Hall enclosure walls sitting on plinth Z=0.72..3.72
    add_box(bm_plaster, (0.0, 2.25, 2.22), (7.50, 0.28, 3.00))  # rear wall
    add_box(bm_plaster, (-3.62, 0.45, 2.22), (0.28, 3.80, 3.00))  # west wall
    add_box(bm_plaster, (3.62, 0.45, 2.22), (0.28, 3.80, 3.00))   # east wall
    add_box(bm_plaster, (-2.30, -1.28, 2.22), (2.82, 0.28, 3.00))  # front left
    add_box(bm_plaster, (2.30, -1.28, 2.22), (2.82, 0.28, 3.00))   # front right
    add_box(bm_plaster, (0.0, -1.28, 3.30), (1.84, 0.28, 0.86))    # transom wall over door

    # Warm glowing interior door recess + lattice windows
    add_box(bm_wood, (0.0, -1.26, 1.82), (1.76, 0.34, 2.18))
    add_box(bm_lattice, (0.0, -1.435, 1.80), (1.42, 0.04, 1.88))
    # Twin open wooden door leaves framing the glowing doorway (angled outward clearly)
    add_box(bm_wood, (-0.98, -1.68, 1.78), (0.10, 0.58, 2.08), (0.0, 0.0, -0.58))
    add_box(bm_wood, (0.98, -1.68, 1.78), (0.10, 0.58, 2.08), (0.0, 0.0, 0.58))
    # Glowing front & side lattice windows
    for wx in (-2.42, 2.42):
        add_box(bm_wood, (wx, -1.42, 2.15), (1.48, 0.12, 1.38))
        add_box(bm_lattice, (wx, -1.485, 2.15), (1.28, 0.03, 1.18))
    for sx in (-3.76, 3.76):
        add_box(bm_wood, (sx, 0.45, 2.20), (0.12, 1.56, 1.28))
        add_box(bm_lattice, (sx * 1.018, 0.45, 2.20), (0.03, 1.34, 1.08))

    # 丹木 colonnade & stone drum bases (front veranda + rear corners)
    col_xs = [-3.65, -1.75, -0.92, 0.92, 1.75, 3.65]
    for cx in col_xs:
        add_cyl(bm_white, (cx, -2.02, 0.84), 0.22, 0.19, 0.22, 10)
        add_cyl(bm_wood, (cx, -2.02, 2.26), 0.135, 0.125, 2.66, 10)
    for cx in (-3.65, 3.65):
        for cy in (-0.25, 2.15):
            add_cyl(bm_white, (cx, cy, 0.84), 0.22, 0.19, 0.22, 10)
            add_cyl(bm_wood, (cx, cy, 2.26), 0.135, 0.125, 2.66, 10)
    # Main front eave lintel & simplified bracket beam (额枋 / 斗拱)
    add_box(bm_wood, (0.0, -2.02, 3.60), (7.95, 0.30, 0.28))
    for bx in (-3.6, -2.6, -1.6, -0.6, 0.6, 1.6, 2.6, 3.6):
        add_box(bm_wood, (bx, -2.20, 3.74), (0.28, 0.34, 0.18))
        add_box(bm_wood, (bx, -2.30, 3.86), (0.42, 0.38, 0.12))

    # Double-eave 歇山灰瓦飞檐 roof (lower skirt + upper core + ridge & bronze finials)
    add_curved_hip_roof(bm_roof, (0.0, -0.05, 3.82), half_x=4.85, half_y=3.15, ridge_half_x=3.15, height=1.18, thickness=0.16, flare_z=0.38, flare_xy=0.45, nx=12, ny=5)
    # Upper clerestory drum & second eaves
    add_box(bm_wood, (0.0, 0.10, 4.78), (5.80, 3.10, 0.72))
    add_box(bm_plaster, (0.0, 0.10, 4.76), (5.50, 2.86, 0.56))
    add_curved_hip_roof(bm_roof, (0.0, 0.10, 5.12), half_x=4.10, half_y=2.35, ridge_half_x=2.05, height=1.55, thickness=0.16, flare_z=0.48, flare_xy=0.52, nx=12, ny=6)
    # Main roof ridge & subtle bronze dragon-horn finials (屋脊吻兽) + hip ridge caps
    add_box(bm_blue, (0.0, 0.10, 6.72), (4.35, 0.28, 0.28))
    add_cyl(bm_bronze, (-2.15, 0.10, 6.98), 0.10, 0.04, 0.42, 8)
    add_cyl(bm_bronze, (2.15, 0.10, 6.98), 0.10, 0.04, 0.42, 8)
    add_cyl(bm_bronze, (0.0, 0.10, 7.05), 0.14, 0.03, 0.52, 8)
    # 4 corner bronze wind bells/eave ornaments on lower & upper eaves
    for ex in (-4.82, 4.82):
        for ey in (-3.15, 3.05):
            add_cyl(bm_bronze, (ex, ey, 4.10), 0.07, 0.02, 0.22, 6)

    # Prominent hanging black-and-gold 「玉虚宫」 plaque under lower front eave!
    add_box(bm_wood, (0.0, -2.26, 3.30), (2.22, 0.12, 0.88))
    add_plaque_quad(bm_plaque, (0.0, -2.33, 3.30), 2.08, 0.76, facing_neg_y=True)

    # Warm palace lanterns flanking the main entrance & outer eaves
    for lx in (-1.35, 1.35):
        add_hanging_lantern(bm_wood, bm_lantern, (lx, -2.18, 3.22))
    for lx in (-3.25, 3.25):
        add_hanging_lantern(bm_wood, bm_lantern, (lx, -2.35, 3.28))

    # Small bronze incense censer standing centered on front veranda threshold
    add_cyl(bm_blue, (0.0, -2.05, 0.84), 0.34, 0.32, 0.22, 8)
    add_cyl(bm_bronze, (0.0, -2.05, 1.15), 0.22, 0.28, 0.36, 10)
    add_cyl(bm_bronze, (0.0, -2.05, 1.36), 0.30, 0.24, 0.08, 10)

    apply_box_uv(bm_blue, UV_128)
    apply_box_uv(bm_white, UV_128)
    apply_box_uv(bm_roof, UV_128)
    apply_box_uv(bm_wood, UV_128)
    apply_box_uv(bm_plaster, UV_128)
    apply_box_uv(bm_bronze, UV_128)
    apply_box_uv(bm_lattice, UV_64)
    apply_box_uv(bm_lantern, 0.56)

    objs = [
        create_obj("Yuxu_PlinthStone", bm_blue, mat_blue),
        create_obj("Yuxu_WhiteTrim", bm_white, mat_white),
        create_obj("Yuxu_RoofTiles", bm_roof, mat_roof),
        create_obj("Yuxu_TimberFrame", bm_wood, mat_wood),
        create_obj("Yuxu_PlasterWalls", bm_plaster, mat_plaster),
        create_obj("Yuxu_BronzeDetails", bm_bronze, mat_bronze),
        create_obj("Yuxu_LatticeGlow", bm_lattice, mat_lattice),
        create_obj("Yuxu_LanternGlow", bm_lantern, mat_lantern),
        create_obj("Yuxu_Plaque", bm_plaque, mat_plaque),
    ]
    export_glb("wd_yuxu_hall.glb", objs, "wd_yuxu_hall")


# ------------------------------------------------------------------ 2. wd_taiji_plaza.glb
def build_taiji_plaza() -> None:
    clear_scene()
    mat_blue = M.get_pbr_mat("wd_bluestone", "wd_bluestone", roughness_fallback=0.86)
    mat_white = M.get_pbr_mat("wd_white_stone", "wd_white_stone", roughness_fallback=0.76)
    mat_taiji = M.get_pbr_mat("wd_taiji_floor", "wd_taiji_floor", roughness_fallback=0.72)

    bm_blue = bmesh.new()
    bm_white = bmesh.new()
    bm_taiji = bmesh.new()

    # Raised octagonal stone platform base: radius ~5.15m, Z in [0.0, 0.24]
    add_oct_slab(bm_blue, 0.10, 5.20, 0.20)
    add_oct_slab(bm_white, 0.215, 5.05, 0.05)

    # Top Yin-Yang Taiji inlaid stone medallion quad (exact 1:1 planar UV so crisp & symmetrical!)
    # Sits 0.008m above slab top (Z=0.248) so zero z-fighting!
    r_med = 3.85
    segs = 24
    center_v = bm_taiji.verts.new((0.0, 0.0, 0.248))
    ring_vs = []
    for i in range(segs):
        ang = i * (2.0 * math.pi / segs)
        ring_vs.append(bm_taiji.verts.new((math.cos(ang) * r_med, math.sin(ang) * r_med, 0.248)))
    for i in range(segs):
        j = (i + 1) % segs
        bm_taiji.faces.new([center_v, ring_vs[i], ring_vs[j]])
    # Thin outer bevel skirt so medallion has clean stone rim
    apply_planar_uv(bm_taiji, -r_med, r_med, -r_med, r_med, axis="Z")

    # Octagonal carved white-stone balustrades ONLY on the 4 diagonal sides!
    # That leaves 4 generous wide cardinal openings: South (-Y), North (+Y), East (+X), West (-X)!
    r_rail = 4.68
    for diag_idx in range(4):
        ang_mid = math.pi / 4.0 + diag_idx * (math.pi / 2.0)
        ca, sa = math.cos(ang_mid), math.sin(ang_mid)
        cx, cy = ca * r_rail, sa * r_rail
        yaw = ang_mid + math.pi / 2.0
        # Bottom curb, carved stone panel, top handrail
        add_box(bm_white, (cx, cy, 0.34), (3.68, 0.22, 0.20), (0.0, 0.0, yaw))
        add_box(bm_blue, (cx, cy, 0.62), (3.40, 0.14, 0.38), (0.0, 0.0, yaw))
        add_box(bm_white, (cx, cy, 0.88), (3.68, 0.24, 0.12), (0.0, 0.0, yaw))
        # Corner望柱 lotus-bud posts at both ends + midpoint
        for off in (-1.78, 0.0, 1.78):
            tx, ty = -sa * off, ca * off
            px, py = cx + tx, cy + ty
            add_box(bm_white, (px, py, 0.66), (0.26, 0.26, 0.86), (0.0, 0.0, yaw))
            add_cyl(bm_white, (px, py, 1.16), 0.12, 0.04, 0.18, 8)

    apply_box_uv(bm_blue, UV_128)
    apply_box_uv(bm_white, UV_128)

    objs = [
        create_obj("Taiji_BaseStone", bm_blue, mat_blue),
        create_obj("Taiji_Balustrades", bm_white, mat_white),
        create_obj("Taiji_Medallion", bm_taiji, mat_taiji),
    ]
    export_glb("wd_taiji_plaza.glb", objs, "wd_taiji_plaza")


# ------------------------------------------------------------------ 3. wd_alchemy_room.glb
def build_alchemy_room() -> None:
    clear_scene()
    mat_blue = M.get_pbr_mat("wd_bluestone", "wd_bluestone", roughness_fallback=0.86)
    mat_white = M.get_pbr_mat("wd_white_stone", "wd_white_stone", roughness_fallback=0.78)
    mat_roof = M.get_pbr_mat("wd_roof_tile", "wd_roof_tile", roughness_fallback=0.68)
    mat_wood = M.get_pbr_mat("wd_timber", "wd_timber", roughness_fallback=0.70)
    mat_plaster = M.get_pbr_mat("wd_plaster", "wd_plaster", roughness_fallback=0.90)
    mat_bronze = M.get_pbr_mat("wd_bronze_metal", "wd_bronze_metal", metallic=0.88, roughness_fallback=0.34)
    mat_lattice = M.get_emissive_mat("wd_lattice_emissive", "wd_lattice_emissive_albedo.png", "wd_lattice_emissive_emission.png", strength=2.2)
    mat_lantern = M.get_emissive_mat("wd_lantern_emissive", "wd_lantern_emissive_albedo.png", "wd_lantern_emissive_emission.png", strength=2.8)
    mat_ember = M.get_emissive_mat("wd_ember_emissive", "wd_ember_emission.png", "wd_ember_emission.png", strength=4.2)
    mat_herb = M.get_pbr_mat("wd_herb_shelf", "wd_herb_shelf", roughness_fallback=0.80)

    bm_blue = bmesh.new()
    bm_white = bmesh.new()
    bm_roof = bmesh.new()
    bm_wood = bmesh.new()
    bm_plaster = bmesh.new()
    bm_bronze = bmesh.new()
    bm_lattice = bmesh.new()
    bm_lantern = bmesh.new()
    bm_ember = bmesh.new()
    bm_herb = bmesh.new()

    # Stone courtyard plinth: X in [-3.2, 3.2], Y in [-2.8, 2.2], Z in [0.0, 0.36]
    add_box(bm_blue, (0.0, -0.3, 0.18), (6.4, 5.0, 0.36))
    add_box(bm_white, (0.0, -0.3, 0.35), (6.52, 5.12, 0.06))
    # Two front step treads facing -Y
    add_box(bm_blue, (0.0, -2.96, 0.12), (2.4, 0.36, 0.24))

    # Open-front alchemy hall (rear & side walls enclose room; open front veranda frames the cauldron!)
    add_box(bm_plaster, (0.0, 1.85, 1.72), (5.2, 0.26, 2.72))   # rear wall
    add_box(bm_plaster, (-2.55, 0.55, 1.72), (0.26, 2.86, 2.72))  # west wall
    add_box(bm_plaster, (2.55, 0.55, 1.72), (0.26, 2.86, 2.72))   # east wall
    # Side warm lattice windows
    for sx in (-2.69, 2.69):
        add_box(bm_wood, (sx, 0.55, 1.72), (0.10, 1.32, 1.12))
        add_box(bm_lattice, (sx * 1.022, 0.55, 1.72), (0.03, 1.14, 0.94))

    # 丹木 pillars flanking open front so interior cauldron & herb racks are clearly visible
    for px in (-2.55, -1.25, 1.25, 2.55):
        add_cyl(bm_white, (px, -0.82, 0.44), 0.17, 0.15, 0.16, 8)
        add_cyl(bm_wood, (px, -0.82, 1.74), 0.115, 0.105, 2.48, 8)
    # Low stone chimney + front carved beam bracket accents + pill gourd tray beside cauldron
    add_box(bm_wood, (0.0, -0.82, 2.98), (5.60, 0.24, 0.24))
    for bx in (-2.5, -1.25, 0.0, 1.25, 2.5):
        add_box(bm_wood, (bx, -0.96, 3.10), (0.24, 0.28, 0.14))
    # Small low herb stool & gourd bottle right next to cauldron hearth
    add_box(bm_wood, (1.42, -1.48, 0.58), (0.64, 0.46, 0.06))
    for lx in (1.16, 1.68):
        add_box(bm_wood, (lx, -1.48, 0.46), (0.07, 0.36, 0.20))
    add_cyl(bm_bronze, (1.36, -1.48, 0.72), 0.08, 0.04, 0.22, 8)
    add_cyl(bm_white, (1.56, -1.48, 0.69), 0.06, 0.06, 0.16, 8)

    # Curved grey-tile pitched roof + small stone flue chimney on east back corner
    add_curved_hip_roof(bm_roof, (0.0, 0.48, 3.04), half_x=3.55, half_y=2.35, ridge_half_x=2.25, height=1.35, thickness=0.14, flare_z=0.32, flare_xy=0.34, nx=10, ny=5)
    add_box(bm_blue, (0.0, 0.48, 4.42), (4.65, 0.22, 0.22))
    add_cyl(bm_bronze, (-2.28, 0.48, 4.66), 0.08, 0.03, 0.34, 8)
    add_cyl(bm_bronze, (2.28, 0.48, 4.66), 0.08, 0.03, 0.34, 8)
    # Smoke chimney stack
    add_box(bm_blue, (1.85, 1.45, 3.85), (0.58, 0.58, 1.65))
    add_box(bm_white, (1.85, 1.45, 4.70), (0.70, 0.70, 0.12))

    # Two warm hanging lanterns on open eaves
    add_hanging_lantern(bm_wood, bm_lantern, (-1.85, -0.96, 2.66))
    add_hanging_lantern(bm_wood, bm_lantern, (1.85, -0.96, 2.66))

    # Prominent Hero Prop: Bronze Tripod Bagua Alchemy Cauldron (铜质三足八卦炼丹炉)
    # Centered in front courtyard at (0.0, -1.65, 0.36) so crystal clear from explore camera!
    cx, cy = 0.0, -1.62
    add_cyl(bm_blue, (cx, cy, 0.43), 0.88, 0.84, 0.14, 8)  # octagonal stone hearth pad
    add_cyl(bm_ember, (cx, cy, 0.55), 0.32, 0.26, 0.12, 10)  # glowing firebox embers!
    # 3 curved bronze tripod legs
    for i in range(3):
        ang = i * (2.0 * math.pi / 3.0) + math.pi / 2.0
        lx = cx + math.cos(ang) * 0.46
        ly = cy + math.sin(ang) * 0.46
        add_cyl(bm_bronze, (lx, ly, 0.76), 0.09, 0.12, 0.56, 8)
        add_box(bm_bronze, (lx, ly, 0.52), (0.20, 0.20, 0.08))
    # Bulging cauldron belly & wide rim collar
    add_cyl(bm_bronze, (cx, cy, 1.05), 0.42, 0.62, 0.44, 14)
    add_cyl(bm_bronze, (cx, cy, 1.38), 0.62, 0.52, 0.24, 14)
    add_cyl(bm_bronze, (cx, cy, 1.54), 0.54, 0.58, 0.08, 14)
    # Twin upright bronze dragon/loop handles
    for sx in (-0.64, 0.64):
        add_box(bm_bronze, (cx + sx, cy, 1.56), (0.14, 0.08, 0.32))
        add_box(bm_bronze, (cx + sx * 1.12, cy, 1.72), (0.16, 0.08, 0.08))
    # Tiered pagoda furnace lid with golden gourd finial
    add_cyl(bm_bronze, (cx, cy, 1.70), 0.52, 0.34, 0.26, 12)
    add_cyl(bm_bronze, (cx, cy, 1.92), 0.22, 0.10, 0.20, 10)
    add_cyl(bm_bronze, (cx, cy, 2.08), 0.09, 0.03, 0.16, 8)

    # Apothecary herb medicine rack (百草药架) on rear-left wall & small side prep table
    add_box(bm_wood, (-1.45, 1.48, 1.24), (1.72, 0.48, 1.76))
    add_plaque_quad(bm_herb, (-1.45, 1.23, 1.24), 1.58, 1.62, facing_neg_y=True)
    # Right-side herb table + celadon mortar
    add_box(bm_wood, (1.58, 1.22, 0.72), (1.35, 0.68, 0.08))
    for lx in (1.02, 2.14):
        for ly in (0.96, 1.48):
            add_box(bm_wood, (lx, ly, 0.54), (0.08, 0.08, 0.36))
    add_cyl(bm_white, (1.38, 1.22, 0.84), 0.12, 0.15, 0.18, 8)
    add_cyl(bm_bronze, (1.82, 1.22, 0.86), 0.09, 0.07, 0.22, 8)

    apply_box_uv(bm_blue, UV_128)
    apply_box_uv(bm_white, UV_128)
    apply_box_uv(bm_roof, UV_128)
    apply_box_uv(bm_wood, UV_128)
    apply_box_uv(bm_plaster, UV_128)
    apply_box_uv(bm_bronze, UV_128)
    apply_box_uv(bm_lattice, UV_64)
    apply_box_uv(bm_lantern, 0.56)
    apply_box_uv(bm_ember, 0.56)

    objs = [
        create_obj("Alchemy_BaseStone", bm_blue, mat_blue),
        create_obj("Alchemy_WhiteTrim", bm_white, mat_white),
        create_obj("Alchemy_RoofTiles", bm_roof, mat_roof),
        create_obj("Alchemy_TimberFrame", bm_wood, mat_wood),
        create_obj("Alchemy_PlasterWalls", bm_plaster, mat_plaster),
        create_obj("Alchemy_BronzeCauldron", bm_bronze, mat_bronze),
        create_obj("Alchemy_LatticeGlow", bm_lattice, mat_lattice),
        create_obj("Alchemy_LanternGlow", bm_lantern, mat_lantern),
        create_obj("Alchemy_EmberGlow", bm_ember, mat_ember),
        create_obj("Alchemy_HerbShelf", bm_herb, mat_herb),
    ]
    export_glb("wd_alchemy_room.glb", objs, "wd_alchemy_room")


# ------------------------------------------------------------------ 4. wd_cliff_pavilion.glb
def build_cliff_pavilion() -> None:
    clear_scene()
    mat_blue = M.get_pbr_mat("wd_bluestone", "wd_bluestone", roughness_fallback=0.86)
    mat_white = M.get_pbr_mat("wd_white_stone", "wd_white_stone", roughness_fallback=0.78)
    mat_roof = M.get_pbr_mat("wd_roof_tile", "wd_roof_tile", roughness_fallback=0.68)
    mat_wood = M.get_pbr_mat("wd_timber", "wd_timber", roughness_fallback=0.70)
    mat_bronze = M.get_pbr_mat("wd_bronze_metal", "wd_bronze_metal", metallic=0.85, roughness_fallback=0.36)
    mat_lantern = M.get_emissive_mat("wd_lantern_emissive", "wd_lantern_emissive_albedo.png", "wd_lantern_emissive_emission.png", strength=2.8)

    bm_blue = bmesh.new()
    bm_white = bmesh.new()
    bm_roof = bmesh.new()
    bm_wood = bmesh.new()
    bm_bronze = bmesh.new()
    bm_lantern = bmesh.new()

    # Hexagonal stone terrace Z in [0.0, 0.32]
    add_cyl(bm_blue, (0.0, 0.0, 0.14), 2.38, 2.32, 0.28, 6)
    add_cyl(bm_white, (0.0, 0.0, 0.30), 2.26, 2.26, 0.05, 6)

    # 6 丹木 pillars on stone drum bases
    r_col = 1.88
    for i in range(6):
        ang = i * (math.pi / 3.0) + math.pi / 6.0
        px, py = math.cos(ang) * r_col, math.sin(ang) * r_col
        add_cyl(bm_white, (px, py, 0.40), 0.17, 0.15, 0.16, 8)
        add_cyl(bm_wood, (px, py, 1.56), 0.105, 0.095, 2.24, 8)
        # Perimeter tie beam + low wooden seat railing (SKIP East side i==0/5? Wait: East=+X -> angle=0 between i=5 and i=0)
        ang_n = (i + 1) * (math.pi / 3.0) + math.pi / 6.0
        nx, ny = math.cos(ang_n) * r_col, math.sin(ang_n) * r_col
        mx, my = (px + nx) * 0.5, (py + ny) * 0.5
        seg_len = math.hypot(nx - px, ny - py)
        yaw = math.atan2(ny - py, nx - px)
        # Upper tie beam on all 6 sides
        add_box(bm_wood, (mx, my, 2.58), (seg_len, 0.14, 0.18), (0.0, 0.0, yaw))
        # Leave East (+X) entrance open (i==5 connects 330° to 30°, midpoint is +X!)
        if i != 5:
            add_box(bm_white, (mx, my, 0.58), (seg_len - 0.12, 0.34, 0.10), (0.0, 0.0, yaw))  # bench seat
            add_box(bm_wood, (mx, my, 0.90), (seg_len - 0.12, 0.10, 0.10), (0.0, 0.0, yaw))   # backrest rail

    # Center stone meditation table & small bronze incense burner
    add_cyl(bm_white, (0.0, 0.0, 0.56), 0.18, 0.15, 0.46, 8)
    add_cyl(bm_white, (0.0, 0.0, 0.80), 0.54, 0.54, 0.08, 8)
    add_cyl(bm_bronze, (0.0, 0.0, 0.94), 0.14, 0.17, 0.22, 8)

    # Sweeping hexagonal 黛青 tile roof + bronze lotus finial + 6 corner eave caps
    add_hex_pagoda_roof(bm_roof, 2.68, r_eave=2.82, height=1.68, sides=6, flare_z=0.34, thickness=0.14, rings=5)
    for i in range(6):
        ang = i * (math.pi / 3.0) + math.pi / 6.0
        add_cyl(bm_bronze, (math.cos(ang) * 2.86, math.sin(ang) * 2.86, 2.98), 0.06, 0.02, 0.20, 6)
    add_cyl(bm_bronze, (0.0, 0.0, 4.46), 0.20, 0.10, 0.24, 8)
    add_cyl(bm_bronze, (0.0, 0.0, 4.72), 0.09, 0.02, 0.38, 8)

    # Two warm hanging lanterns framing the cliffside silhouette
    add_hanging_lantern(bm_wood, bm_lantern, (1.42, -0.92, 2.34))
    add_hanging_lantern(bm_wood, bm_lantern, (-1.42, -0.92, 2.34))

    apply_box_uv(bm_blue, UV_128)
    apply_box_uv(bm_white, UV_128)
    apply_box_uv(bm_roof, UV_128)
    apply_box_uv(bm_wood, UV_128)
    apply_box_uv(bm_bronze, UV_128)
    apply_box_uv(bm_lantern, 0.56)

    objs = [
        create_obj("Pavilion_BaseStone", bm_blue, mat_blue),
        create_obj("Pavilion_WhiteTrim", bm_white, mat_white),
        create_obj("Pavilion_RoofTiles", bm_roof, mat_roof),
        create_obj("Pavilion_TimberFrame", bm_wood, mat_wood),
        create_obj("Pavilion_BronzeFinial", bm_bronze, mat_bronze),
        create_obj("Pavilion_LanternGlow", bm_lantern, mat_lantern),
    ]
    export_glb("wd_cliff_pavilion.glb", objs, "wd_cliff_pavilion")


# ------------------------------------------------------------------ 5. wd_pine_steps.glb
def _build_ancient_pine_mesh(bm_bark: bmesh.types.BMesh, bm_leaf: bmesh.types.BMesh, offset=(0.0, 0.0, 0.0)) -> None:
    """Gnarled low-poly Wudang cliff pine with lush dimensional dome needle pads (Z_min=0)."""
    ox, oy, oz = offset
    # Grounded flared root collar strictly at Z=0.0
    add_cyl(bm_bark, (ox, oy, oz + 0.20), 0.38, 0.28, 0.40, 8)
    # Twisted rising trunk segments
    pts = [
        (0.0, 0.0, 0.22, 0.28),
        (0.18, -0.06, 0.95, 0.23),
        (0.52, -0.14, 1.85, 0.19),
        (0.28, -0.08, 2.78, 0.15),
        (-0.22, 0.06, 3.65, 0.12),
        (-0.56, 0.10, 4.35, 0.08),
    ]
    for i in range(len(pts) - 1):
        p0 = Vector((ox + pts[i][0], oy + pts[i][1], oz + pts[i][2]))
        p1 = Vector((ox + pts[i + 1][0], oy + pts[i + 1][1], oz + pts[i + 1][2]))
        mid = (p0 + p1) * 0.5
        vec = p1 - p0
        q = Vector((0, 0, 1)).rotation_difference(vec.normalized())
        mat = Matrix.Translation(mid) @ q.to_matrix().to_4x4()
        bmesh.ops.create_cone(bm_bark, cap_ends=True, cap_tris=False, segments=7, radius1=pts[i][3], radius2=pts[i + 1][3], depth=vec.length * 1.08, matrix=mat)

    # Welcoming horizontal boughs reaching outward
    branches = [
        (Vector((ox + 0.45, oy - 0.12, oz + 2.05)), Vector((ox + 1.65, oy - 0.32, oz + 2.38)), 0.10),
        (Vector((ox + 0.15, oy - 0.05, oz + 2.90)), Vector((ox - 1.35, oy - 0.20, oz + 3.18)), 0.09),
        (Vector((ox - 0.35, oy + 0.08, oz + 3.90)), Vector((ox + 0.65, oy + 0.20, oz + 4.12)), 0.07),
    ]
    for p0, p1, r0 in branches:
        mid = (p0 + p1) * 0.5
        vec = p1 - p0
        q = Vector((0, 0, 1)).rotation_difference(vec.normalized())
        mat = Matrix.Translation(mid) @ q.to_matrix().to_4x4()
        bmesh.ops.create_cone(bm_bark, cap_ends=True, cap_tris=False, segments=6, radius1=r0, radius2=0.04, depth=vec.length, matrix=mat)

    # Lush multi-angle intersecting needle pads (horizontal + ±32° front/side fanned cards so full volume from eye-level!)
    uv_layer = bm_leaf.loops.layers.uv.verify()
    pads = [
        (ox + 1.55, oy - 0.30, oz + 2.52, 2.35, 1.95),
        (ox + 1.38, oy - 0.22, oz + 2.84, 1.80, 1.55),
        (ox - 1.28, oy - 0.18, oz + 3.30, 2.25, 1.85),
        (ox - 1.10, oy - 0.10, oz + 3.60, 1.70, 1.45),
        (ox + 0.55, oy + 0.18, oz + 4.24, 2.05, 1.70),
        (ox - 0.45, oy + 0.05, oz + 4.56, 2.45, 2.05),
        (ox - 0.38, oy + 0.02, oz + 4.92, 1.80, 1.55),
    ]
    for px, py, pz, sx, sy in pads:
        for tilt_x, tilt_y, z_off, sc in (
            (0.08, 0.0, 0.0, 1.0),
            (0.56, 0.08, 0.06, 0.90),
            (-0.48, -0.10, 0.10, 0.88),
            (0.14, 0.48, 0.14, 0.82),
        ):
            hw, hh = sx * 0.5 * sc, sy * 0.5 * sc
            m = Matrix.Translation((px, py, pz + z_off)) @ Matrix.Rotation(tilt_x, 4, "X") @ Matrix.Rotation(tilt_y, 4, "Y")
            vs = [
                bm_leaf.verts.new(m @ Vector((-hw, -hh, 0.0))),
                bm_leaf.verts.new(m @ Vector((hw, -hh, 0.0))),
                bm_leaf.verts.new(m @ Vector((hw, hh, 0.0))),
                bm_leaf.verts.new(m @ Vector((-hw, hh, 0.0))),
            ]
            f = bm_leaf.faces.new(vs)
            for loop, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
                loop[uv_layer].uv = uv


def build_pine_steps_kit() -> None:
    clear_scene()
    mat_blue = M.get_pbr_mat("wd_bluestone", "wd_bluestone", roughness_fallback=0.86)
    mat_white = M.get_pbr_mat("wd_white_stone", "wd_white_stone", roughness_fallback=0.78)
    mat_roof = M.get_pbr_mat("wd_roof_tile", "wd_roof_tile", roughness_fallback=0.68)
    mat_wood = M.get_pbr_mat("wd_timber", "wd_timber", roughness_fallback=0.70)
    mat_plaque = M.get_plaque_mat("wd_plaque_gate", "wd_plaque_gate_albedo.png")
    mat_bark = M.get_pbr_mat("wd_pine_bark", "wd_pine_bark", roughness_fallback=0.90)
    mat_leaf = M.get_alpha_leaves_mat("wd_pine_leaves", "wd_pine_leaves.png")
    mat_banner = M.get_banner_mat("wd_banner", "wd_banner_albedo.png")

    root_objs = []

    # Part A: WD_GatePaifang (mountain gate stone archway centered at origin)
    p_gate = bpy.data.objects.new("WD_GatePaifang", None)
    bpy.context.scene.collection.objects.link(p_gate)
    bm_gb = bmesh.new()
    bm_gw = bmesh.new()
    bm_gr = bmesh.new()
    bm_gp = bmesh.new()
    for px in (-2.95, -1.55, 1.55, 2.95):
        h = 4.45 if abs(px) < 2.0 else 3.55
        add_box(bm_gw, (px, 0.0, 0.24), (0.56, 0.72, 0.48))
        add_box(bm_gb, (px, 0.0, h * 0.5), (0.34, 0.34, h))
    # Cross lintels (额枋)
    add_box(bm_gw, (0.0, 0.0, 3.65), (3.45, 0.26, 0.38))
    add_box(bm_gb, (-2.25, 0.0, 2.92), (1.65, 0.22, 0.28))
    add_box(bm_gb, (2.25, 0.0, 2.92), (1.65, 0.22, 0.28))
    # Upper & flanking grey-tile upturned roofs
    add_curved_hip_roof(bm_gr, (0.0, 0.0, 4.38), half_x=2.35, half_y=0.92, ridge_half_x=1.45, height=0.72, thickness=0.12, flare_z=0.28, flare_xy=0.30, nx=8, ny=3)
    for sx in (-2.38, 2.38):
        add_curved_hip_roof(bm_gr, (sx, 0.0, 3.45), half_x=1.12, half_y=0.74, ridge_half_x=0.62, height=0.48, thickness=0.10, flare_z=0.20, flare_xy=0.22, nx=6, ny=3)
    # Plaque「武当山」centered over main arch facing -Y
    add_box(bm_gb, (0.0, -0.16, 4.02), (1.76, 0.12, 0.68))
    add_plaque_quad(bm_gp, (0.0, -0.23, 4.02), 1.62, 0.58, facing_neg_y=True)
    apply_box_uv(bm_gb, UV_128)
    apply_box_uv(bm_gw, UV_128)
    apply_box_uv(bm_gr, UV_128)
    root_objs.append(p_gate)
    for nm, bm, mt in [
        ("Gate_BlueStone", bm_gb, mat_blue),
        ("Gate_WhiteStone", bm_gw, mat_white),
        ("Gate_RoofTiles", bm_gr, mat_roof),
        ("Gate_Plaque", bm_gp, mat_plaque),
    ]:
        root_objs.append(create_obj(nm, bm, mt, parent=p_gate))

    # Part B: WD_StoneStair (modular wide carved stone stair flight: 3.6m W x 3.2m D x 0.80m H)
    p_stair = bpy.data.objects.new("WD_StoneStair", None)
    bpy.context.scene.collection.objects.link(p_stair)
    p_stair.location = (0.0, 4.0, 0.0)
    bm_sb = bmesh.new()
    bm_sw = bmesh.new()
    steps = 6
    step_d = 3.2 / steps
    for s in range(steps):
        sh = 0.80 * ((s + 1) / steps)
        sy = -1.6 + (s + 0.5) * step_d
        add_box(bm_sb, (0.0, sy, sh * 0.5), (3.40, step_d + 0.04, sh))
    for sx in (-1.82, 1.82):
        # Stepped carved cheek blocks strictly grounded >= 0.0 (zero QA ground deviation!)
        for s in range(steps):
            sh = 0.80 * ((s + 1) / steps) + 0.24
            sy = -1.6 + (s + 0.5) * step_d
            add_box(bm_sw, (sx, sy, sh * 0.5), (0.28, step_d + 0.04, sh))
        add_box(bm_sw, (sx, -1.64, 0.34), (0.34, 0.34, 0.68))
        add_box(bm_sw, (sx, 1.64, 0.62), (0.34, 0.34, 1.24))
    apply_box_uv(bm_sb, UV_128)
    apply_box_uv(bm_sw, UV_128)
    root_objs.append(p_stair)
    root_objs.append(create_obj("Stair_Steps", bm_sb, mat_blue, parent=p_stair))
    root_objs.append(create_obj("Stair_Cheeks", bm_sw, mat_white, parent=p_stair))

    # Part C: WD_AncientPine (gnarled welcoming pine tree)
    p_pine = bpy.data.objects.new("WD_AncientPine", None)
    bpy.context.scene.collection.objects.link(p_pine)
    p_pine.location = (-4.6, 0.8, 0.0)
    bm_pb = bmesh.new()
    bm_pl = bmesh.new()
    _build_ancient_pine_mesh(bm_pb, bm_pl)
    apply_box_uv(bm_pb, UV_64)
    root_objs.append(p_pine)
    root_objs.append(create_obj("Pine_Bark", bm_pb, mat_bark, parent=p_pine))
    root_objs.append(create_obj("Pine_Needles", bm_pl, mat_leaf, parent=p_pine))

    # Part D: WD_TaoBanner (tall weathered Taoist pennant banner)
    p_ban = bpy.data.objects.new("WD_TaoBanner", None)
    bpy.context.scene.collection.objects.link(p_ban)
    p_ban.location = (4.2, 0.6, 0.0)
    bm_bw = bmesh.new()
    bm_bs = bmesh.new()
    bm_bf = bmesh.new()
    add_cyl(bm_bs, (0.0, 0.0, 0.22), 0.28, 0.24, 0.44, 8)
    add_cyl(bm_bw, (0.0, 0.0, 2.05), 0.055, 0.042, 3.65, 8)
    add_box(bm_bw, (0.36, 0.0, 3.55), (0.76, 0.06, 0.06))
    # Swallowtail cloth quad facing -Y
    uv_layer = bm_bf.loops.layers.uv.verify()
    vs = [
        bm_bf.verts.new((0.12, -0.02, 1.85)),
        bm_bf.verts.new((0.68, -0.02, 1.85)),
        bm_bf.verts.new((0.68, -0.02, 3.52)),
        bm_bf.verts.new((0.12, -0.02, 3.52)),
    ]
    f = bm_bf.faces.new(vs)
    for loop, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        loop[uv_layer].uv = uv
    apply_box_uv(bm_bw, UV_128)
    apply_box_uv(bm_bs, UV_128)
    root_objs.append(p_ban)
    root_objs.append(create_obj("Banner_Pole", bm_bw, mat_wood, parent=p_ban))
    root_objs.append(create_obj("Banner_Base", bm_bs, mat_white, parent=p_ban))
    root_objs.append(create_obj("Banner_Cloth", bm_bf, mat_banner, parent=p_ban))

    export_glb("wd_pine_steps.glb", root_objs, "wd_pine_steps")


def main() -> None:
    build_yuxu_hall()
    build_taiji_plaza()
    build_alchemy_room()
    build_cliff_pavilion()
    build_pine_steps_kit()
    print("[DONE] All 5 Wudang GLB assets built & exported!")


if __name__ == "__main__":
    main()
