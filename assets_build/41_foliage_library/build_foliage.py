#!/usr/bin/env python3
"""Blender 5.3 headless builder for Task #41 Shared HD-2D Foliage Library (19 GLBs).

Outputs:
  demos/godot-cuihu/assets/models/fol_*.glb  (19 self-contained Y-up uncompressed GLBs)
  assets_build/41_foliage_library/metadata.json (exact measured geometry metrics)

Contract:
- Author in Blender Z-Up, front facing -Y (exported Y-up, +Z front in Godot).
- Strict grounding contract:
    Trees (10):       min_z in [-0.10, -0.01]  (target -0.06..-0.075)
    Groundcover (9):  min_z in [-0.04, 0.00]   (target -0.025)
- Pixel density target: 0.0175 m/px (0.71x..1.41x tolerance across every surface).
- Binary alpha cutout via ShaderNodeMath(GREATER_THAN, 0.45) -> glTF alphaMode='MASK'.
- Weeping willow curtains lock v_blender=1.0 at branch hang point (Godot UV.y=0.0).
"""

from __future__ import annotations

import json
import math
import os
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
TEX_DIR = HERE / "textures"
OUT_MODELS_DIR = ROOT / "demos" / "godot-cuihu" / "assets" / "models"
OUT_MODELS_DIR.mkdir(parents=True, exist_ok=True)

TARGET_MPP = 0.0175


# ---------------------------------------------------------------------------
# Scene & Material Helpers
# ---------------------------------------------------------------------------

def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_packed_image(filename: str, colorspace: str) -> bpy.types.Image:
    path = str(TEX_DIR / filename)
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    try:
        img.pack()
    except Exception:
        pass
    return img


def make_foliage_mat(
    name: str,
    albedo_file: str,
    normal_file: str | None = None,
    roughness_file: str | None = None,
    roughness_val: float = 0.88,
    normal_strength: float = 1.0,
    alpha_cutout: bool = False,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (440, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.22
    bsdf.inputs["Roughness"].default_value = roughness_val
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_a = nodes.new("ShaderNodeTexImage")
    tex_a.image = load_packed_image(albedo_file, "sRGB")
    tex_a.interpolation = "Closest"
    tex_a.location = (-440, 240)
    links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])

    if alpha_cutout:
        math_clip = nodes.new("ShaderNodeMath")
        math_clip.operation = "GREATER_THAN"
        math_clip.inputs[1].default_value = 0.45
        math_clip.location = (-160, 80)
        links.new(tex_a.outputs["Alpha"], math_clip.inputs[0])
        links.new(math_clip.outputs["Value"], bsdf.inputs["Alpha"])
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "DITHERED"
        mat.use_backface_culling = False
    else:
        mat.use_backface_culling = True

    if roughness_file:
        tex_r = nodes.new("ShaderNodeTexImage")
        tex_r.image = load_packed_image(roughness_file, "Non-Color")
        tex_r.interpolation = "Closest"
        tex_r.location = (-440, -60)
        links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_file:
        tex_n = nodes.new("ShaderNodeTexImage")
        tex_n.image = load_packed_image(normal_file, "Non-Color")
        tex_n.interpolation = "Closest"
        tex_n.location = (-440, -340)
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nmap.location = (-160, -320)
        links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_bark_mat(prefix: str, normal_strength: float = 1.0) -> bpy.types.Material:
    return make_foliage_mat(
        name=prefix,
        albedo_file=f"{prefix}_albedo.png",
        normal_file=f"{prefix}_normal.png",
        roughness_file=f"{prefix}_roughness.png",
        roughness_val=0.90,
        normal_strength=normal_strength,
        alpha_cutout=False,
    )


def make_leaf_mat(name: str, filename: str) -> bpy.types.Material:
    return make_foliage_mat(
        name=name,
        albedo_file=filename,
        roughness_val=0.86,
        alpha_cutout=True,
    )


def finalize_bmesh(bm: bmesh.types.BMesh, name: str, mat: bpy.types.Material, smooth: bool = True, recalc_normals: bool = True) -> bpy.types.Object:
    bm.normal_update()
    if recalc_normals:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if len(me.polygons) > 0:
        me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


# ---------------------------------------------------------------------------
# Procedural Geometry Primitives (Metric-UV Tubes & Volumetric Curved Cards)
# ---------------------------------------------------------------------------

def add_swept_tube(
    bm: bmesh.types.BMesh,
    uv_layer,
    points: list[Vector],
    radii: list[float],
    sides: int = 8,
    tile_m: float = 1.12,
    flute_amp: float = 0.0,
    flutes: int = 5,
    twist: float = 0.0,
    cap_start: bool = True,
    cap_end: bool = True,
) -> None:
    """Build an organically swept, fluted trunk/branch tube with EXACT metric UVs (0.0175 m/px)."""
    n = len(points)
    if n < 2:
        return
    rings = []
    arc = [0.0]
    for i in range(1, n):
        arc.append(arc[-1] + (points[i] - points[i - 1]).length)

    prev_nrm = Vector((1.0, 0.0, 0.0))
    for i in range(n):
        if i == 0:
            tan = (points[1] - points[0]).normalized()
        elif i == n - 1:
            tan = (points[-1] - points[-2]).normalized()
        else:
            tan = (points[i + 1] - points[i - 1]).normalized()
        if tan.length < 1e-6:
            tan = Vector((0.0, 0.0, 1.0))

        # Parallel transport frame (avoids twisting/pinching kinks!)
        ref = prev_nrm - tan * prev_nrm.dot(tan)
        if ref.length < 1e-4:
            fallback = Vector((0.0, 1.0, 0.0)) if abs(tan.x) > 0.8 else Vector((1.0, 0.0, 0.0))
            ref = fallback - tan * fallback.dot(tan)
        nrm = ref.normalized()
        bnrm = tan.cross(nrm).normalized()
        prev_nrm = nrm

        r = max(0.012, radii[i])
        t_frac = i / (n - 1)
        ring = []
        for s in range(sides):
            ang = (s / sides) * math.tau + twist * t_frac
            flute = 1.0 + flute_amp * (1.0 - t_frac * 0.72) * math.sin(ang * flutes + i * 0.25)
            pos = points[i] + (nrm * math.cos(ang) + bnrm * math.sin(ang)) * (r * flute)
            ring.append(bm.verts.new(pos))
        rings.append((ring, r, arc[i]))

    for i in range(n - 1):
        r0, rad0, s0 = rings[i]
        r1, rad1, s1 = rings[i + 1]
        avg_rad = (rad0 + rad1) * 0.5
        circ_tiles = max(0.08, (math.tau * avg_rad) / tile_m)
        v0 = s0 / tile_m
        v1 = s1 / tile_m
        for s in range(sides):
            sn = (s + 1) % sides
            u0 = (s / sides) * circ_tiles
            u1 = ((s + 1) / sides) * circ_tiles
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
                for loop, uv in zip(f.loops, uvs):
                    loop[uv_layer].uv = uv
            except ValueError:
                pass

    if cap_start:
        c0 = bm.verts.new(points[0])
        for s in range(sides):
            sn = (s + 1) % sides
            try:
                f = bm.faces.new((rings[0][0][sn], rings[0][0][s], c0))
                for loop in f.loops:
                    loop[uv_layer].uv = (0.5, 0.0)
            except ValueError:
                pass
    if cap_end:
        c1 = bm.verts.new(points[-1])
        for s in range(sides):
            sn = (s + 1) % sides
            try:
                f = bm.faces.new((rings[-1][0][s], rings[-1][0][sn], c1))
                for loop in f.loops:
                    loop[uv_layer].uv = (0.5, 0.0)
            except ValueError:
                pass


def add_buttress_roots(
    bm: bmesh.types.BMesh,
    uv_layer,
    base_pos: Vector,
    trunk_r: float,
    root_count: int,
    spread: float,
    min_z: float,
    seed: int,
    tile_m: float = 1.12,
    lean_bias: Vector = Vector((0.0, 0.0, 0.0)),
) -> None:
    """Create gnarled flared buttress roots gripping smoothly into the ground down to min_z."""
    rng = random.Random(seed)
    for i in range(root_count):
        ang = (i / root_count) * math.tau + rng.uniform(-0.28, 0.28)
        dir_xy = Vector((math.cos(ang), math.sin(ang), 0.0))
        length = spread * rng.uniform(0.82, 1.22)
        p0 = base_pos + dir_xy * (trunk_r * 0.42) + Vector((0.0, 0.0, trunk_r * 1.45)) + lean_bias * 0.08
        p1 = base_pos + dir_xy * (trunk_r * 0.85 + length * 0.30) + Vector((0.0, 0.0, trunk_r * 0.45))
        p2 = base_pos + dir_xy * (trunk_r * 0.90 + length * 0.68) + Vector((0.0, 0.0, 0.05))
        tip_r = trunk_r * 0.12
        # Raise endpoint by tip_r so the outer tube ring bottoms right at min_z (never overshooting!)
        p3 = base_pos + dir_xy * (trunk_r * 0.90 + length) + Vector((0.0, 0.0, min_z + tip_r * 1.05))
        radii = [trunk_r * 0.46, trunk_r * 0.36, trunk_r * 0.22, tip_r]
        add_swept_tube(bm, uv_layer, [p0, p1, p2, p3], radii, sides=6, tile_m=tile_m, cap_start=True, cap_end=True)


def add_curved_card(
    bm: bmesh.types.BMesh,
    uv_layer,
    width: float,
    height: float,
    matrix: Matrix,
    nx: int = 2,
    ny: int = 2,
    cup_x: float = 0.12,
    arch_y: float = 0.14,
    pivot: str = "center",
    flip_v: bool = False,
) -> None:
    """Add a gently cupped & arched volumetric foliage card (never a dead-flat quad!).

    Local card space before `matrix`:
      X in [-width/2, +width/2]
      Y depends on pivot:
        'center':  [-height/2, +height/2]
        'bottom':  [0, height]  (v_blender=0 at bottom, 1 at top)
        'top':     [-height, 0] (v_blender=1 at top attachment, 0 at bottom tip -> Godot UV.y=0 locked!)
      Z encodes gentle cupping / arching curvature.
    """
    grid = []
    for j in range(ny + 1):
        vf = j / ny  # 0..1 bottom->top in local card layout
        if pivot == "bottom":
            ly = vf * height
            v_uv = vf
        elif pivot == "top":
            ly = (vf - 1.0) * height
            v_uv = vf
        else:
            ly = (vf - 0.5) * height
            v_uv = vf
        if flip_v:
            v_uv = 1.0 - v_uv

        row = []
        for i in range(nx + 1):
            uf = i / nx
            lx = (uf - 0.5) * width
            dx = (uf - 0.5) * 2.0
            dy = (vf - 0.5) * 2.0
            if pivot == "bottom":
                lz = -cup_x * (dx * dx) * width * 0.45 - arch_y * (vf * vf) * height * 0.45
            elif pivot == "top":
                drop = 1.0 - vf  # 0 at branch top, 1 at drooping tip
                lz = cup_x * (dx * dx) * width * 0.35 + arch_y * (drop * drop) * height * 0.30
            else:
                lz = -cup_x * (dx * dx) * width * 0.5 - arch_y * (dy * dy) * height * 0.5
            pt = matrix @ Vector((lx, ly, lz))
            row.append((bm.verts.new(pt), uf, v_uv))
        grid.append(row)

    for j in range(ny):
        for i in range(nx):
            v00, u00, t00 = grid[j][i]
            v10, u10, t10 = grid[j][i + 1]
            v11, u11, t11 = grid[j + 1][i + 1]
            v01, u01, t01 = grid[j + 1][i]
            f = bm.faces.new((v00, v10, v11, v01))
            for loop, uv in zip(f.loops, [(u00, t00), (u10, t10), (u11, t11), (u01, t01)]):
                loop[uv_layer].uv = uv


def add_pine_cloud_pad(
    bm_top: bmesh.types.BMesh,
    uv_top,
    bm_side: bmesh.types.BMesh,
    uv_side,
    center: Vector,
    radius: float,
    rng: random.Random,
    tilt_deg: float = 6.0,
) -> None:
    """Build a layered Chinese ink-painting pine cloud pad (domed top pad + oblique needle skirts)."""
    card_s = max(0.95, min(1.32, radius * 1.15))
    # Main slightly domed horizontal pad(s)
    n_top = 2 if radius < 1.15 else 3
    for i in range(n_top):
        off = Vector((0.0, 0.0, i * 0.08))
        if n_top > 1:
            ang = (i / n_top) * math.tau + rng.uniform(-0.3, 0.3)
            off.x += math.cos(ang) * radius * 0.28
            off.y += math.sin(ang) * radius * 0.28
        rot = Euler((
            math.radians(rng.uniform(-tilt_deg, tilt_deg)),
            math.radians(rng.uniform(-tilt_deg, tilt_deg)),
            rng.uniform(0, math.tau),
        ), "XYZ").to_matrix().to_4x4()
        mat = Matrix.Translation(center + off) @ rot
        s = card_s * rng.uniform(0.92, 1.08)
        add_curved_card(bm_top, uv_top, s, s, mat, nx=2, ny=2, cup_x=0.22, arch_y=0.22, pivot="center")

    # Ring of angled side-profile pine needle sprays (adds silhouette richness from low & 3/4 angles!)
    n_side = 3 if radius < 1.10 else 4
    for i in range(n_side):
        ang = (i / n_side) * math.tau + rng.uniform(-0.25, 0.25)
        dist = radius * 0.34
        pos = center + Vector((math.cos(ang) * dist, math.sin(ang) * dist, -0.05 + rng.uniform(-0.04, 0.08)))
        # Upright-tilted horizontal spray facing radially outward
        rot = Matrix.Rotation(ang + math.pi * 0.5, 4, "Z") @ Matrix.Rotation(math.radians(rng.uniform(52, 74)), 4, "X")
        mat = Matrix.Translation(pos) @ rot
        w = max(0.92, min(1.30, radius * 1.05 * rng.uniform(0.92, 1.08)))
        add_curved_card(bm_side, uv_side, w, w, mat, nx=2, ny=2, cup_x=0.14, arch_y=0.12, pivot="center")


def catmull_rom_chain(ctrl: list[Vector], samples_per_seg: int = 4) -> list[Vector]:
    if len(ctrl) <= 2:
        return ctrl[:]
    pts = [ctrl[0]]
    ext = [ctrl[0]] + ctrl + [ctrl[-1]]
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for s in range(1, samples_per_seg + 1):
            t = s / samples_per_seg
            t2, t3 = t * t, t * t * t
            p = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            pts.append(p)
    return pts


def lerp_radii(r0: float, r1: float, count: int, power: float = 0.82) -> list[float]:
    return [r0 + (r1 - r0) * ((i / max(1, count - 1)) ** power) for i in range(count)]


# ---------------------------------------------------------------------------
# Export & Exact Asset Metrics
# ---------------------------------------------------------------------------

def measure_and_export(glb_name: str, category: str, species: str, biome_tags: list[str], is_tree: bool) -> dict:
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    # Clamp any root-collar vertex strictly inside grounding contract band without moving canopy
    target_floor = -0.072 if is_tree else -0.028
    raw_min_z = min((o.matrix_world @ v.co).z for o in objs for v in o.data.vertices)
    if raw_min_z < target_floor:
        for o in objs:
            mw_inv = o.matrix_world.inverted()
            for v in o.data.vertices:
                wp = o.matrix_world @ v.co
                if wp.z < target_floor:
                    wp.z = target_floor
                    v.co = mw_inv @ wp
            o.data.update()

    xs, ys, zs = [], [], []
    tri_total = 0
    density_stats: dict[str, list[tuple[float, float]]] = {}

    for obj in objs:
        me = obj.data
        mw = obj.matrix_world
        for v in me.vertices:
            wp = mw @ v.co
            xs.append(wp.x)
            ys.append(wp.y)
            zs.append(wp.z)
        me.calc_loop_triangles()
        tri_total += len(me.loop_triangles)
        uv_layer = me.uv_layers.active
        if uv_layer is not None:
            for tri in me.loop_triangles:
                mat_idx = tri.material_index
                mat = me.materials[mat_idx] if mat_idx < len(me.materials) else None
                if mat is None:
                    continue
                img = None
                for n in mat.node_tree.nodes:
                    if n.type == "TEX_IMAGE" and n.image is not None and "normal" not in n.image.name and "rough" not in n.image.name:
                        img = n.image
                        break
                if img is None:
                    continue
                w, h = img.size[0], img.size[1]
                v0, v1, v2 = [mw @ me.vertices[vi].co for vi in tri.vertices]
                area_w = (v1 - v0).cross(v2 - v0).length * 0.5
                u0, u1, u2 = [uv_layer.data[li].uv for li in tri.loops]
                p0 = Vector((u0.x * w, u0.y * h))
                p1 = Vector((u1.x * w, u1.y * h))
                p2 = Vector((u2.x * w, u2.y * h))
                area_u = abs((p1.x - p0.x) * (p2.y - p0.y) - (p2.x - p0.x) * (p1.y - p0.y)) * 0.5
                if area_u > 1e-4 and area_w > 1e-6:
                    mpp = math.sqrt(area_w / area_u)
                    density_stats.setdefault(mat.name, []).append((mpp, area_w))

    min_z = min(zs)
    max_z = max(zs)
    height_m = max_z - max(0.0, min_z)
    canopy_r = max(math.hypot(x, y) for x, y in zip(xs, ys))
    # Approximate trunk radius from bark mesh vertices near z in [0.25, 0.85]
    trunk_r = 0.0
    if is_tree:
        bark_rs = []
        for obj in objs:
            if "bark" in obj.name.lower():
                mw = obj.matrix_world
                for v in obj.data.vertices:
                    wp = mw @ v.co
                    if 0.25 <= wp.z <= 0.85:
                        bark_rs.append(math.hypot(wp.x, wp.y))
        trunk_r = round(sorted(bark_rs)[len(bark_rs) // 2], 3) if bark_rs else 0.22

    mpp_summary = {}
    for mname, samples in sorted(density_stats.items()):
        samples.sort(key=lambda t: t[0])
        tot = sum(w for _, w in samples)
        acc = 0.0
        med = samples[-1][0]
        for v, w in samples:
            acc += w
            if acc >= tot * 0.5:
                med = v
                break
        mpp_summary[mname] = round(med, 5)

    # Check grounding contract
    if is_tree:
        assert -0.10 <= min_z <= -0.01, f"{glb_name}: tree min_z={min_z:.4f} outside [-0.10, -0.01]!"
    else:
        assert -0.04 <= min_z <= 0.00, f"{glb_name}: groundcover min_z={min_z:.4f} outside [-0.04, 0.00]!"

    out_path = OUT_MODELS_DIR / glb_name
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_draco_mesh_compression_enable=False,
    )
    info = {
        "id": glb_name.replace(".glb", ""),
        "category": category,
        "species": species,
        "biome_tags": biome_tags,
        "height_m": round(max_z, 3),
        "canopy_radius_m": round(canopy_r, 3),
        "trunk_radius_m": trunk_r,
        "embed_depth_m": round(max(0.0, -min_z), 4),
        "min_y": round(min_z, 4),
        "tri_count": tri_total,
        "glb": glb_name,
        "m_per_px": mpp_summary,
    }
    print(f"[EXPORT] {glb_name:26s} h={max_z:.2f}m r={canopy_r:.2f}m min_y={min_z:.4f} tris={tri_total:4d} mpp={mpp_summary}")
    return info


# ---------------------------------------------------------------------------
# 1. PINE (3 forms: tall / gnarled / young)
# ---------------------------------------------------------------------------

def build_pine(variant: str) -> dict:
    reset_scene()
    m_bark = make_bark_mat("fol_pine_bark", 1.15)
    m_top = make_leaf_mat("fol_pine_needles", "fol_pine_needles_albedo.png")
    m_side = make_leaf_mat("fol_pine_needles_b", "fol_pine_needles_b_albedo.png")

    bm_bark = bmesh.new(); uv_bark = bm_bark.loops.layers.uv.new("UVMap")
    bm_top = bmesh.new(); uv_top = bm_top.loops.layers.uv.new("UVMap")
    bm_side = bmesh.new(); uv_side = bm_side.loops.layers.uv.new("UVMap")

    if variant == "tall":
        rng = random.Random(101)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.07)), Vector((0.05, 0.02, 1.3)),
            Vector((-0.14, 0.08, 2.8)), Vector((0.08, -0.06, 4.4)),
            Vector((0.18, 0.02, 5.7)), Vector((0.06, 0.05, 6.45)),
        ]
        trunk_pts = catmull_rom_chain(trunk_ctrl, 4)
        add_swept_tube(bm_bark, uv_bark, trunk_pts, lerp_radii(0.29, 0.075, len(trunk_pts)), sides=9, flute_amp=0.07, flutes=5, twist=0.6)
        add_buttress_roots(bm_bark, uv_bark, Vector((0, 0, 0)), 0.28, 5, 0.62, -0.07, seed=101)
        branches = [
            (Vector((-0.05, 0.05, 2.85)), Vector((-1.05, -0.65, 3.25)), Vector((-1.75, -0.92, 3.32)), 1.05),
            (Vector((0.04, -0.03, 3.65)), Vector((0.95, 0.55, 4.02)), Vector((1.62, 0.85, 4.10)), 1.08),
            (Vector((0.08, -0.06, 4.35)), Vector((-0.85, 0.72, 4.68)), Vector((-1.42, 1.05, 4.78)), 1.00),
            (Vector((0.14, -0.01, 4.95)), Vector((0.78, -0.78, 5.26)), Vector((1.30, -1.08, 5.36)), 0.96),
            (Vector((0.15, 0.02, 5.55)), Vector((-0.55, -0.45, 5.86)), Vector((-0.92, -0.62, 5.95)), 0.88),
            (Vector((0.09, 0.04, 6.10)), Vector((0.38, 0.35, 6.38)), Vector((0.68, 0.50, 6.46)), 0.85),
        ]
        crown_top = (Vector((0.04, 0.04, 6.62)), 1.15)
        name, tags = "fol_pine_tall.glb", ["wudang", "mountain", "cliff", "jiangnan", "wild_road"]

    elif variant == "gnarled":
        rng = random.Random(107)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.075)), Vector((-0.18, -0.08, 0.95)),
            Vector((-0.42, -0.22, 2.05)), Vector((0.08, -0.35, 3.05)),
            Vector((0.55, -0.26, 3.92)), Vector((0.42, -0.10, 4.62)),
        ]
        trunk_pts = catmull_rom_chain(trunk_ctrl, 4)
        add_swept_tube(bm_bark, uv_bark, trunk_pts, lerp_radii(0.32, 0.09, len(trunk_pts)), sides=9, flute_amp=0.10, flutes=5, twist=1.1)
        add_buttress_roots(bm_bark, uv_bark, Vector((0, 0, 0)), 0.30, 5, 0.72, -0.075, seed=107, lean_bias=Vector((-0.2, -0.1, 0)))
        # Dramatic cantilevered sweeping bough (迎客松 gesture!)
        branches = [
            (Vector((-0.34, -0.18, 1.95)), Vector((-1.15, -0.82, 2.28)), Vector((-2.15, -1.25, 2.18)), 1.18),
            (Vector((-0.22, -0.24, 2.45)), Vector((-0.88, 0.48, 2.86)), Vector((-1.55, 0.85, 2.95)), 1.04),
            (Vector((0.20, -0.32, 3.28)), Vector((1.12, -0.88, 3.45)), Vector((1.88, -1.10, 3.42)), 1.12),
            (Vector((0.48, -0.26, 3.85)), Vector((1.18, 0.42, 4.10)), Vector((1.72, 0.68, 4.18)), 0.98),
            (Vector((0.46, -0.14, 4.30)), Vector((-0.32, -0.56, 4.55)), Vector((-0.86, -0.78, 4.62)), 0.94),
        ]
        crown_top = (Vector((0.36, -0.08, 4.78)), 1.12)
        name, tags = "fol_pine_gnarled.glb", ["wudang", "cliff", "mountain", "vista"]

    else:  # young
        rng = random.Random(113)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.055)), Vector((0.06, -0.03, 0.95)),
            Vector((-0.05, 0.04, 1.95)), Vector((0.04, 0.02, 2.95)),
        ]
        trunk_pts = catmull_rom_chain(trunk_ctrl, 4)
        add_swept_tube(bm_bark, uv_bark, trunk_pts, lerp_radii(0.16, 0.05, len(trunk_pts)), sides=8, flute_amp=0.05, flutes=4)
        add_buttress_roots(bm_bark, uv_bark, Vector((0, 0, 0)), 0.16, 4, 0.40, -0.055, seed=113)
        branches = [
            (Vector((0.01, 0.01, 1.55)), Vector((-0.58, -0.45, 1.82)), Vector((-0.96, -0.68, 1.88)), 0.88),
            (Vector((-0.03, 0.03, 2.02)), Vector((0.62, 0.36, 2.28)), Vector((0.98, 0.56, 2.34)), 0.86),
            (Vector((0.01, 0.03, 2.48)), Vector((-0.42, 0.52, 2.74)), Vector((-0.72, 0.72, 2.80)), 0.82),
            (Vector((0.03, 0.02, 2.80)), Vector((0.40, -0.36, 3.00)), Vector((0.64, -0.52, 3.05)), 0.78),
        ]
        crown_top = (Vector((0.04, 0.02, 3.22)), 0.92)
        name, tags = "fol_pine_young.glb", ["wudang", "mountain", "wild_road", "courtyard"]

    for b0, b1, b2, pad_r in branches:
        b_pts = catmull_rom_chain([b0, b1, b2], 3)
        add_swept_tube(bm_bark, uv_bark, b_pts, lerp_radii(0.11, 0.035, len(b_pts)), sides=6)
        add_pine_cloud_pad(bm_top, uv_top, bm_side, uv_side, b2 + Vector((0, 0, 0.10)), pad_r, rng)
        # Secondary fork pad closer to midpoint for layered richness
        mid_pt = b1 + Vector((rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22), 0.18))
        add_pine_cloud_pad(bm_top, uv_top, bm_side, uv_side, mid_pt, pad_r * 0.78, rng)

    add_pine_cloud_pad(bm_top, uv_top, bm_side, uv_side, crown_top[0], crown_top[1], rng)

    finalize_bmesh(bm_bark, f"{name[:-4]}_bark", m_bark, smooth=True)
    finalize_bmesh(bm_top, f"{name[:-4]}_needles", m_top, smooth=True, recalc_normals=False)
    finalize_bmesh(bm_side, f"{name[:-4]}_needles_b", m_side, smooth=True, recalc_normals=False)
    return measure_and_export(name, "tree", "pine", tags, is_tree=True)


# ---------------------------------------------------------------------------
# 2. FIR / CEDAR (2 forms: spire / slender)
# ---------------------------------------------------------------------------

def build_fir(variant: str) -> dict:
    reset_scene()
    m_bark = make_bark_mat("fol_fir_bark", 1.10)
    m_fir = make_leaf_mat("fol_fir_needles", "fol_fir_needles_albedo.png")

    bm_bark = bmesh.new(); uv_bark = bm_bark.loops.layers.uv.new("UVMap")
    bm_leaf = bmesh.new(); uv_leaf = bm_leaf.loops.layers.uv.new("UVMap")

    if variant == "spire":
        rng = random.Random(211)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.07)), Vector((0.04, 0.02, 2.2)),
            Vector((-0.05, 0.04, 4.6)), Vector((0.02, -0.02, 7.1)),
        ]
        trunk_r0, max_h = 0.24, 7.1
        tiers = [
            (1.60, 1.56, 7, 1.32), (2.22, 1.46, 7, 1.28), (2.86, 1.34, 6, 1.24),
            (3.48, 1.22, 6, 1.20), (4.10, 1.08, 6, 1.14), (4.72, 0.94, 5, 1.08),
            (5.32, 0.78, 5, 1.02), (5.88, 0.62, 5, 0.94), (6.40, 0.44, 4, 0.86),
            (6.80, 0.28, 4, 0.78),
        ]
        name, tags = "fol_fir_spire.glb", ["wudang", "mountain", "forest", "wild_road"]
    else:
        rng = random.Random(223)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.065)), Vector((0.10, -0.06, 1.8)),
            Vector((0.18, -0.10, 3.6)), Vector((0.06, -0.04, 5.45)),
        ]
        trunk_r0, max_h = 0.19, 5.45
        tiers = [
            (1.32, 1.24, 6, 1.24), (1.92, 1.14, 6, 1.18), (2.52, 1.02, 5, 1.14),
            (3.12, 0.90, 5, 1.08), (3.70, 0.76, 5, 1.02), (4.24, 0.62, 4, 0.96),
            (4.74, 0.46, 4, 0.88), (5.14, 0.30, 4, 0.80),
        ]
        name, tags = "fol_fir_slender.glb", ["wudang", "mountain", "cliff", "forest"]

    trunk_pts = catmull_rom_chain(trunk_ctrl, 4)
    add_swept_tube(bm_bark, uv_bark, trunk_pts, lerp_radii(trunk_r0, 0.032, len(trunk_pts)), sides=8, flute_amp=0.05, flutes=5)
    add_buttress_roots(bm_bark, uv_bark, Vector((0, 0, 0)), trunk_r0, 5, trunk_r0 * 2.2, -0.07, seed=211)

    for z_tier, span, n_boughs, card_s in tiers:
        t_h = max(0.0, min(1.0, z_tier / max_h))
        f_idx = t_h * (len(trunk_pts) - 1)
        i0 = min(len(trunk_pts) - 2, int(f_idx))
        frac = f_idx - i0
        tc = trunk_pts[i0].lerp(trunk_pts[i0 + 1], frac)
        az_off = rng.uniform(0.0, math.tau)
        for i in range(n_boughs):
            ang = az_off + (i / n_boughs) * math.tau + rng.uniform(-0.20, 0.20)
            d_xy = Vector((math.cos(ang), math.sin(ang), 0.0))
            # Keep wooden bough tucked INSIDE the feathery needle frond span (zero bare sticks poking out!)
            b_len = span * rng.uniform(0.60, 0.76)
            b_pts = [
                tc + Vector((0, 0, 0.04)),
                tc + d_xy * (b_len * 0.58) + Vector((0, 0, -0.10)),
                tc + d_xy * b_len + Vector((0, 0, -0.22)),
            ]
            add_swept_tube(bm_bark, uv_bark, b_pts, [0.042, 0.025, 0.012], sides=5)

            # Attach feathered fir frond radiating OUTWARD along the bough (14°..30° droop from horizontal!)
            attach = tc + d_xy * 0.06 + Vector((0, 0, 0.06))
            frond_len = max(0.84, min(1.38, span * rng.uniform(0.95, 1.15))) if span > 0.75 else card_s * rng.uniform(0.92, 1.08)
            frond_w = min(1.34, max(0.82, card_s * rng.uniform(0.90, 1.05)))
            for dup_roll in (-14.0, 14.0) if span > 0.75 else (0.0,):
                rot = (
                    Matrix.Rotation(ang + math.pi * 0.5 + math.radians(dup_roll * 0.45), 4, "Z")
                    @ Matrix.Rotation(math.radians(rng.uniform(14.0, 30.0)), 4, "X")
                    @ Matrix.Rotation(math.radians(dup_roll), 4, "Y")
                )
                add_curved_card(bm_leaf, uv_leaf, frond_w, frond_len, Matrix.Translation(attach) @ rot, nx=2, ny=2, cup_x=0.16, arch_y=0.22, pivot="top")

    # Pointed conifer leader crown right on the trunk tip (zero floating flat umbrella!)
    apex = trunk_pts[-1] - Vector((0, 0, 0.12))
    for i in range(4):
        ang = (i / 4.0) * math.tau + rng.uniform(-0.2, 0.2)
        rot = Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(math.radians(rng.uniform(52.0, 68.0)), 4, "X")
        add_curved_card(bm_leaf, uv_leaf, 0.78, 0.90, Matrix.Translation(apex + Vector((0, 0, 0.30))) @ rot, nx=2, ny=2, cup_x=0.12, arch_y=0.14, pivot="top")

    finalize_bmesh(bm_bark, f"{name[:-4]}_bark", m_bark, smooth=True)
    finalize_bmesh(bm_leaf, f"{name[:-4]}_needles", m_fir, smooth=True, recalc_normals=False)
    return measure_and_export(name, "tree", "fir", tags, is_tree=True)


# ---------------------------------------------------------------------------
# 3. RED MAPLE (3 forms: full / lean / sapling)
# ---------------------------------------------------------------------------

def add_maple_cluster(bm, uv, center: Vector, spread: float, count: int, card_s: float, rng: random.Random) -> None:
    for i in range(count):
        ang = (i / max(1, count)) * math.tau + rng.uniform(-0.35, 0.35)
        dist = spread * (0.08 + 0.54 * rng.random()) if count > 1 else 0.0
        pos = center + Vector((math.cos(ang) * dist, math.sin(ang) * dist, rng.uniform(-spread * 0.20, spread * 0.34)))
        rot = Euler((
            math.radians(rng.uniform(-54, 54)),
            math.radians(rng.uniform(-48, 48)),
            rng.uniform(0, math.tau),
        ), "XYZ").to_matrix().to_4x4()
        s = card_s * rng.uniform(0.94, 1.16)
        add_curved_card(bm, uv, s, s, Matrix.Translation(pos) @ rot, nx=2, ny=2, cup_x=0.22, arch_y=0.20, pivot="center")


def build_maple(variant: str) -> dict:
    reset_scene()
    m_bark = make_bark_mat("fol_maple_bark", 0.95)
    m_leaf = make_leaf_mat("fol_maple_leaves", "fol_maple_leaves_albedo.png")

    bm_bark = bmesh.new(); uv_bark = bm_bark.loops.layers.uv.new("UVMap")
    bm_leaf = bmesh.new(); uv_leaf = bm_leaf.loops.layers.uv.new("UVMap")

    if variant == "full":
        rng = random.Random(307)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.065)), Vector((0.06, 0.03, 1.15)),
            Vector((-0.05, 0.05, 2.20)), Vector((0.04, 0.02, 2.95)),
        ]
        trunk_pts = catmull_rom_chain(trunk_ctrl, 4)
        add_swept_tube(bm_bark, uv_bark, trunk_pts, lerp_radii(0.24, 0.14, len(trunk_pts)), sides=9, flute_amp=0.06, flutes=5)
        add_buttress_roots(bm_bark, uv_bark, Vector((0, 0, 0)), 0.24, 5, 0.56, -0.065, seed=307)
        limbs = [
            (Vector((-0.02, 0.04, 2.35)), Vector((-0.95, -0.68, 3.25)), Vector((-1.62, -1.05, 3.82)), 0.95, 10),
            (Vector((0.02, 0.03, 2.45)), Vector((0.92, -0.62, 3.32)), Vector((1.55, -0.92, 3.92)), 0.95, 10),
            (Vector((-0.01, 0.04, 2.55)), Vector((-0.78, 0.82, 3.45)), Vector((-1.38, 1.28, 4.08)), 0.92, 9),
            (Vector((0.03, 0.02, 2.60)), Vector((0.76, 0.78, 3.55)), Vector((1.28, 1.18, 4.25)), 0.92, 9),
            (Vector((0.04, 0.02, 2.88)), Vector((0.08, -0.10, 3.85)), Vector((-0.08, 0.08, 4.65)), 1.08, 12),
        ]
        card_s = 1.20
        name, tags = "fol_maple_full.glb", ["wudang", "cuihu", "luoyang", "courtyard", "autumn"]

    elif variant == "lean":
        rng = random.Random(317)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.065)), Vector((0.12, -0.22, 0.95)),
            Vector((0.28, -0.68, 1.95)), Vector((0.16, -1.18, 2.82)),
        ]
        trunk_pts = catmull_rom_chain(trunk_ctrl, 4)
        add_swept_tube(bm_bark, uv_bark, trunk_pts, lerp_radii(0.22, 0.11, len(trunk_pts)), sides=8, flute_amp=0.07, flutes=5, twist=0.7)
        add_buttress_roots(bm_bark, uv_bark, Vector((0, 0, 0)), 0.22, 5, 0.52, -0.065, seed=317, lean_bias=Vector((0.1, -0.2, 0)))
        limbs = [
            (Vector((0.24, -0.64, 1.92)), Vector((-0.68, -1.25, 2.58)), Vector((-1.32, -1.68, 2.95)), 0.92, 9),
            (Vector((0.22, -0.82, 2.25)), Vector((1.05, -1.35, 2.92)), Vector((1.58, -1.72, 3.30)), 0.88, 9),
            (Vector((0.18, -1.06, 2.66)), Vector((0.12, -1.92, 3.22)), Vector((0.08, -2.38, 3.45)), 0.92, 10),
            (Vector((0.22, -0.88, 2.45)), Vector((-0.25, -0.35, 3.28)), Vector((-0.52, 0.10, 3.72)), 0.86, 8),
        ]
        card_s = 1.14
        name, tags = "fol_maple_lean.glb", ["wudang", "cliff", "cuihu", "waterfront", "autumn"]

    else:  # sapling
        rng = random.Random(331)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.05)), Vector((-0.05, 0.02, 0.85)),
            Vector((0.04, -0.04, 1.62)),
        ]
        trunk_pts = catmull_rom_chain(trunk_ctrl, 3)
        add_swept_tube(bm_bark, uv_bark, trunk_pts, lerp_radii(0.11, 0.06, len(trunk_pts)), sides=7)
        add_buttress_roots(bm_bark, uv_bark, Vector((0, 0, 0)), 0.11, 4, 0.30, -0.05, seed=331)
        limbs = [
            (Vector((0.01, -0.01, 1.38)), Vector((-0.48, -0.32, 1.98)), Vector((-0.82, -0.52, 2.28)), 0.68, 7),
            (Vector((0.02, -0.02, 1.48)), Vector((0.46, 0.28, 2.08)), Vector((0.76, 0.48, 2.38)), 0.68, 7),
            (Vector((0.04, -0.04, 1.60)), Vector((-0.08, 0.12, 2.26)), Vector((0.04, -0.04, 2.68)), 0.72, 8),
        ]
        card_s = 1.04
        name, tags = "fol_maple_sapling.glb", ["wudang", "cuihu", "luoyang", "courtyard", "garden"]

    for b0, b1, b2, c_spread, c_cnt in limbs:
        b_pts = catmull_rom_chain([b0, b1, b2], 3)
        add_swept_tube(bm_bark, uv_bark, b_pts, lerp_radii(0.095, 0.028, len(b_pts)), sides=6)
        add_maple_cluster(bm_leaf, uv_leaf, b2, c_spread, c_cnt, card_s, rng)
        add_maple_cluster(bm_leaf, uv_leaf, b1 + Vector((0, 0, 0.28)), c_spread * 0.72, max(4, c_cnt // 2), card_s * 0.94, rng)

    finalize_bmesh(bm_bark, f"{name[:-4]}_bark", m_bark, smooth=True)
    finalize_bmesh(bm_leaf, f"{name[:-4]}_leaves", m_leaf, smooth=True, recalc_normals=False)
    return measure_and_export(name, "tree", "maple", tags, is_tree=True)


# ---------------------------------------------------------------------------
# 4. WEEPING WILLOW (2 forms: weeping / bank)
# UV.y contract: v_blender=1.0 at branch top -> exported UV.y=0.0 LOCKED!
# ---------------------------------------------------------------------------

def build_willow(variant: str) -> dict:
    reset_scene()
    m_bark = make_bark_mat("fol_willow_bark", 1.15)
    m_leaf = make_leaf_mat("fol_willow_leaves", "fol_willow_leaves_albedo.png")
    m_crown = make_leaf_mat("fol_willow_leaves_crown", "fol_willow_crown_albedo.png")

    bm_bark = bmesh.new(); uv_bark = bm_bark.loops.layers.uv.new("UVMap")
    bm_leaf = bmesh.new(); uv_leaf = bm_leaf.loops.layers.uv.new("UVMap")
    bm_crown = bmesh.new(); uv_crown = bm_crown.loops.layers.uv.new("UVMap")

    if variant == "weeping":
        rng = random.Random(409)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.08)), Vector((-0.14, 0.04, 1.35)),
            Vector((-0.08, -0.10, 2.75)), Vector((0.08, -0.08, 3.85)),
        ]
        trunk_pts = catmull_rom_chain(trunk_ctrl, 4)
        add_swept_tube(bm_bark, uv_bark, trunk_pts, lerp_radii(0.34, 0.16, len(trunk_pts)), sides=9, flute_amp=0.09, flutes=6, twist=0.8)
        add_buttress_roots(bm_bark, uv_bark, Vector((0, 0, 0)), 0.32, 6, 0.72, -0.08, seed=409)
        boughs = [
            (Vector((0.02, -0.08, 3.45)), Vector((-1.15, -0.92, 4.42)), Vector((-2.12, -1.38, 4.10))),
            (Vector((0.05, -0.08, 3.55)), Vector((1.20, -0.82, 4.48)), Vector((2.15, -1.22, 4.18))),
            (Vector((0.00, -0.06, 3.60)), Vector((-1.02, 1.02, 4.55)), Vector((-1.92, 1.60, 4.25))),
            (Vector((0.06, -0.05, 3.65)), Vector((1.00, 1.08, 4.60)), Vector((1.84, 1.66, 4.30))),
            (Vector((0.08, -0.08, 3.82)), Vector((0.15, -1.25, 4.95)), Vector((0.18, -2.02, 4.58))),
            (Vector((0.06, -0.06, 3.82)), Vector((-0.12, 1.15, 5.02)), Vector((-0.18, 1.88, 4.66))),
        ]
        curtain_w, curtain_h = 1.16, 2.12
        crown_center = Vector((0.04, -0.04, 4.68))
        crown_spread = 1.55
        name, tags = "fol_willow_weeping.glb", ["cuihu", "jiangnan", "waterfront", "luoyang"]

    else:  # bank (dramatically overhanging toward -Y Blender / +Z Godot)
        rng = random.Random(421)
        trunk_ctrl = [
            Vector((0.0, 0.0, -0.08)), Vector((0.08, -0.35, 1.10)),
            Vector((0.16, -1.05, 2.30)), Vector((0.10, -1.78, 3.25)),
        ]
        trunk_pts = catmull_rom_chain(trunk_ctrl, 4)
        add_swept_tube(bm_bark, uv_bark, trunk_pts, lerp_radii(0.30, 0.14, len(trunk_pts)), sides=9, flute_amp=0.09, flutes=6, twist=0.9)
        add_buttress_roots(bm_bark, uv_bark, Vector((0, 0, 0)), 0.28, 5, 0.68, -0.08, seed=421, lean_bias=Vector((0, -0.25, 0)))
        boughs = [
            (Vector((0.14, -1.35, 2.75)), Vector((-1.05, -1.95, 3.60)), Vector((-1.90, -2.32, 3.28))),
            (Vector((0.14, -1.45, 2.85)), Vector((1.10, -1.98, 3.68)), Vector((1.92, -2.36, 3.38))),
            (Vector((0.10, -1.72, 3.22)), Vector((0.12, -2.60, 3.96)), Vector((0.08, -3.22, 3.64))),
            (Vector((0.12, -1.42, 2.95)), Vector((-0.78, -0.68, 3.86)), Vector((-1.40, -0.25, 3.68))),
            (Vector((0.12, -1.42, 3.00)), Vector((0.86, -0.62, 3.94)), Vector((1.44, -0.22, 3.74))),
        ]
        curtain_w, curtain_h = 1.12, 2.06
        crown_center = Vector((0.08, -1.55, 3.76))
        crown_spread = 1.48
        name, tags = "fol_willow_bank.glb", ["cuihu", "waterfront", "riverbank", "jiangnan"]

    for b0, b1, b2 in boughs:
        b_pts = catmull_rom_chain([b0, b1, b2], 3)
        add_swept_tube(bm_bark, uv_bark, b_pts, lerp_radii(0.11, 0.032, len(b_pts)), sides=6)

        # Hang staggered willow curtains nestled slightly under the arching bough shoulder
        for anchor, h_mul, n_ring in [(b1 + Vector((0, 0, -0.06)), 0.96, 2), (b2 + Vector((0, 0, -0.08)), 1.05, 3)]:
            for k in range(n_ring):
                ang = rng.uniform(0.0, math.tau)
                off = Vector((math.cos(ang) * 0.22, math.sin(ang) * 0.22, rng.uniform(-0.14, 0.04)))
                rot = Matrix.Rotation(ang + (k * 1.05), 4, "Z") @ Matrix.Rotation(math.radians(90.0 + rng.uniform(-10.0, 12.0)), 4, "X")
                cw = curtain_w * rng.uniform(0.92, 1.10)
                ch = curtain_h * h_mul * rng.uniform(0.90, 1.12)
                add_curved_card(bm_leaf, uv_leaf, cw, ch, Matrix.Translation(anchor + off) @ rot, nx=2, ny=3, cup_x=0.14, arch_y=0.06, pivot="top")

        # Soft arched feathery crown foliage caps directly over bough shoulders (hides curtain hang points!)
        for anchor, cs in [(b1 + Vector((0, 0, 0.06)), 1.14), (b2 + Vector((0, 0, 0.04)), 1.04)]:
            ang = math.atan2(anchor.y - crown_center.y, anchor.x - crown_center.x)
            rot = (
                Matrix.Rotation(ang + math.pi * 0.5, 4, "Z")
                @ Matrix.Rotation(math.radians(rng.uniform(22.0, 38.0)), 4, "X")
                @ Matrix.Rotation(math.radians(rng.uniform(-14.0, 14.0)), 4, "Y")
            )
            add_curved_card(bm_crown, uv_crown, cs, cs, Matrix.Translation(anchor) @ rot, nx=2, ny=2, cup_x=0.22, arch_y=0.24, pivot="center")

    # Layered organic rounded dome cap at apex (zero flat boxy horizontal line!)
    for k in range(7):
        ang = (k / 7.0) * math.tau + rng.uniform(-0.22, 0.22)
        rr = crown_spread * rng.uniform(0.18, 0.52)
        h_off = 0.26 * (1.0 - rr / crown_spread) + rng.uniform(-0.08, 0.10)
        pos = crown_center + Vector((math.cos(ang) * rr, math.sin(ang) * rr, h_off))
        rot = Euler((
            math.radians(rng.uniform(-28.0, 28.0)),
            math.radians(rng.uniform(-28.0, 28.0)),
            ang + rng.uniform(-0.4, 0.4),
        ), "XYZ").to_matrix().to_4x4()
        cs = rng.uniform(1.06, 1.24)
        add_curved_card(bm_crown, uv_crown, cs, cs, Matrix.Translation(pos) @ rot, nx=2, ny=2, cup_x=0.24, arch_y=0.26, pivot="center")

    # Topmost single soft rounded cap tuft
    rot_top = Euler((math.radians(rng.uniform(-12, 12)), math.radians(rng.uniform(-12, 12)), rng.uniform(0, math.tau)), "XYZ").to_matrix().to_4x4()
    add_curved_card(bm_crown, uv_crown, 1.18, 1.18, Matrix.Translation(crown_center + Vector((0, 0, 0.36))) @ rot_top, nx=2, ny=2, cup_x=0.26, arch_y=0.26, pivot="center")

    finalize_bmesh(bm_bark, f"{name[:-4]}_bark", m_bark, smooth=True)
    finalize_bmesh(bm_leaf, f"{name[:-4]}_leaves", m_leaf, smooth=True, recalc_normals=False)
    finalize_bmesh(bm_crown, f"{name[:-4]}_crown", m_crown, smooth=True, recalc_normals=False)
    return measure_and_export(name, "tree", "willow", tags, is_tree=True)


# ---------------------------------------------------------------------------
# 5. BUSHES (3 forms: round / sprawl / berry)
# ---------------------------------------------------------------------------

def build_bush(variant: str) -> dict:
    reset_scene()
    m_bark = make_bark_mat("fol_shrub_bark", 0.95)
    leaf_tex = "fol_shrub_berry_leaves_albedo.png" if variant == "berry" else "fol_shrub_leaves_albedo.png"
    leaf_mat_name = "fol_shrub_berry_leaves" if variant == "berry" else "fol_shrub_leaves"
    m_leaf = make_leaf_mat(leaf_mat_name, leaf_tex)

    bm_bark = bmesh.new(); uv_bark = bm_bark.loops.layers.uv.new("UVMap")
    bm_leaf = bmesh.new(); uv_leaf = bm_leaf.loops.layers.uv.new("UVMap")

    if variant == "round":
        rng = random.Random(503)
        stems = [
            [Vector((0, 0, -0.025)), Vector((0.08, 0.06, 0.28)), Vector((0.20, 0.16, 0.56))],
            [Vector((0, 0, -0.025)), Vector((-0.10, 0.05, 0.26)), Vector((-0.24, 0.12, 0.54))],
            [Vector((0, 0, -0.025)), Vector((0.04, -0.10, 0.25)), Vector((0.12, -0.22, 0.50))],
        ]
        n_outer, n_inner = 8, 5
        card_s, spread_r, z_outer, z_inner = 0.84, 0.30, 0.08, 0.26
        name, tags = "fol_bush_round.glb", ["cuihu", "wudang", "luoyang", "wild_road", "courtyard"]
    elif variant == "sprawl":
        rng = random.Random(517)
        stems = [
            [Vector((0, 0, -0.025)), Vector((0.20, 0.10, 0.16)), Vector((0.44, 0.22, 0.28))],
            [Vector((0, 0, -0.025)), Vector((-0.22, 0.08, 0.16)), Vector((-0.46, 0.18, 0.26))],
            [Vector((0, 0, -0.025)), Vector((0.02, -0.20, 0.15)), Vector((0.06, -0.44, 0.24))],
        ]
        n_outer, n_inner = 9, 5
        card_s, spread_r, z_outer, z_inner = 0.86, 0.44, 0.04, 0.14
        name, tags = "fol_bush_sprawl.glb", ["wudang", "cliff", "wild_road", "forest"]
    else:  # berry
        rng = random.Random(529)
        stems = [
            [Vector((0, 0, -0.025)), Vector((0.09, -0.05, 0.30)), Vector((0.22, -0.14, 0.62))],
            [Vector((0, 0, -0.025)), Vector((-0.09, 0.08, 0.28)), Vector((-0.24, 0.18, 0.58))],
            [Vector((0, 0, -0.025)), Vector((0.02, 0.11, 0.28)), Vector((0.06, 0.26, 0.56))],
        ]
        n_outer, n_inner = 8, 6
        card_s, spread_r, z_outer, z_inner = 0.86, 0.32, 0.09, 0.30
        name, tags = "fol_bush_berry.glb", ["cuihu", "wudang", "wild_road", "autumn", "winter"]

    for spts in stems:
        add_swept_tube(bm_bark, uv_bark, spts, [0.038, 0.024, 0.014], sides=5, tile_m=0.56)

    # Outer fanning cupped spray cards
    for i in range(n_outer):
        ang = (i / n_outer) * math.tau + rng.uniform(-0.22, 0.22)
        pos = Vector((math.cos(ang) * spread_r * rng.uniform(0.6, 1.0), math.sin(ang) * spread_r * rng.uniform(0.6, 1.0), z_outer))
        pitch = math.radians(rng.uniform(22, 40)) if variant == "sprawl" else math.radians(rng.uniform(54, 76))
        rot = Matrix.Rotation(ang + math.pi * 0.5, 4, "Z") @ Matrix.Rotation(pitch, 4, "X")
        cs = card_s * rng.uniform(0.90, 1.08)
        add_curved_card(bm_leaf, uv_leaf, cs, cs, Matrix.Translation(pos) @ rot, nx=2, ny=2, cup_x=0.20, arch_y=0.18, pivot="bottom")

    # Inner upright cards filling the crown naturally (never a flat hollow donut!)
    for i in range(n_inner):
        ang = (i / n_inner) * math.tau + rng.uniform(-0.35, 0.35)
        pos = Vector((math.cos(ang) * spread_r * 0.28, math.sin(ang) * spread_r * 0.28, z_inner))
        pitch = math.radians(rng.uniform(34, 48)) if variant == "sprawl" else math.radians(rng.uniform(68, 86))
        rot = Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(pitch, 4, "X")
        cs = card_s * rng.uniform(0.86, 1.02)
        add_curved_card(bm_leaf, uv_leaf, cs, cs, Matrix.Translation(pos) @ rot, nx=2, ny=2, cup_x=0.18, arch_y=0.16, pivot="bottom")

    finalize_bmesh(bm_bark, f"{name[:-4]}_bark", m_bark, smooth=True)
    finalize_bmesh(bm_leaf, f"{name[:-4]}_leaves", m_leaf, smooth=True, recalc_normals=False)
    return measure_and_export(name, "bush", f"bush_{variant}", tags, is_tree=False)


# ---------------------------------------------------------------------------
# 6. WILDFLOWERS (2), TALL GRASS & REED (2), FERNS (2)
# ---------------------------------------------------------------------------

def build_wildflower(color: str) -> dict:
    reset_scene()
    mat_name = f"fol_wildflower_{color}"
    m = make_leaf_mat(mat_name, f"{mat_name}_albedo.png")
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(607 if color == "white" else 619)
    n_cards = 6 if color == "white" else 7
    for i in range(n_cards):
        ang = (i / n_cards) * math.tau + rng.uniform(-0.28, 0.28)
        dist = rng.uniform(0.02, 0.16)
        pos = Vector((math.cos(ang) * dist, math.sin(ang) * dist, -0.022))
        rot = Matrix.Rotation(ang + math.pi * 0.5, 4, "Z") @ Matrix.Rotation(math.radians(rng.uniform(66, 86)), 4, "X")
        cs = rng.uniform(0.50, 0.60)  # 32px * 0.0175 = 0.56m exact!
        add_curved_card(bm, uv, cs, cs, Matrix.Translation(pos) @ rot, nx=2, ny=2, cup_x=0.14, arch_y=0.22, pivot="bottom")
    finalize_bmesh(bm, mat_name, m, smooth=True, recalc_normals=False)
    tags = ["cuihu", "wild_road", "meadow", "wudang", "courtyard"]
    return measure_and_export(f"{mat_name}.glb", "flower", f"wildflower_{color}", tags, is_tree=False)


def build_tallgrass(kind: str) -> dict:
    reset_scene()
    mat_name = f"fol_tallgrass_{kind}"
    m = make_leaf_mat(mat_name, f"{mat_name}_albedo.png")
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap")
    if kind == "clump":
        rng = random.Random(701)
        for i in range(7):
            ang = (i / 7.0) * math.tau + rng.uniform(-0.25, 0.25)
            dist = rng.uniform(0.02, 0.16)
            pos = Vector((math.cos(ang) * dist, math.sin(ang) * dist, -0.025))
            rot = Matrix.Rotation(ang + math.pi * 0.5, 4, "Z") @ Matrix.Rotation(math.radians(rng.uniform(64, 86)), 4, "X")
            cs = rng.uniform(0.76, 0.90)  # 48px * 0.0175 = 0.84m exact!
            add_curved_card(bm, uv, cs, cs, Matrix.Translation(pos) @ rot, nx=2, ny=2, cup_x=0.16, arch_y=0.26, pivot="bottom")
        tags = ["wild_road", "meadow", "wudang", "cuihu", "forest"]
    else:  # reed
        rng = random.Random(733)
        for i in range(6):
            ang = (i / 6.0) * math.tau + rng.uniform(-0.26, 0.26)
            dist = rng.uniform(0.04, 0.22)
            pos = Vector((math.cos(ang) * dist, math.sin(ang) * dist, -0.028))
            rot = Matrix.Rotation(ang + math.pi * 0.5, 4, "Z") @ Matrix.Rotation(math.radians(rng.uniform(76, 92)), 4, "X")
            cw = rng.uniform(0.52, 0.60)  # 32px * 0.0175 = 0.56m
            ch = rng.uniform(1.56, 1.76)  # 96px * 0.0175 = 1.68m
            add_curved_card(bm, uv, cw, ch, Matrix.Translation(pos) @ rot, nx=2, ny=3, cup_x=0.12, arch_y=0.16, pivot="bottom")
        tags = ["cuihu", "waterfront", "riverbank", "jiangnan", "wild_road"]

    finalize_bmesh(bm, mat_name, m, smooth=True, recalc_normals=False)
    return measure_and_export(f"{mat_name}.glb", "grass", f"tallgrass_{kind}", tags, is_tree=False)


def build_fern(variant: str) -> dict:
    reset_scene()
    mat_name = f"fol_fern_{variant}"
    m = make_leaf_mat(mat_name, f"{mat_name}_albedo.png")
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap")
    if variant == "broad":
        rng = random.Random(809)
        tiers = [(7, 0.86, 26.0, 42.0, -0.024), (4, 0.78, 52.0, 68.0, 0.02)]
    else:
        rng = random.Random(823)
        tiers = [(5, 0.58, 22.0, 38.0, -0.020), (3, 0.52, 48.0, 64.0, 0.01)]

    for n_f, card_s, p_lo, p_hi, z0 in tiers:
        az_off = rng.uniform(0, math.tau)
        for i in range(n_f):
            ang = az_off + (i / n_f) * math.tau + rng.uniform(-0.20, 0.20)
            pos = Vector((math.cos(ang) * 0.04, math.sin(ang) * 0.04, z0))
            rot = Matrix.Rotation(ang + math.pi * 0.5, 4, "Z") @ Matrix.Rotation(math.radians(rng.uniform(p_lo, p_hi)), 4, "X")
            cs = card_s * rng.uniform(0.92, 1.08)
            # Positive arch_y arches gracefully DOWN & OUTWARD like a real drooping fern frond!
            add_curved_card(bm, uv, cs, cs, Matrix.Translation(pos) @ rot, nx=2, ny=3, cup_x=0.14, arch_y=0.32, pivot="bottom")

    finalize_bmesh(bm, mat_name, m, smooth=True, recalc_normals=False)
    tags = ["forest", "wudang", "cliff", "cuihu", "shade"]
    return measure_and_export(f"{mat_name}.glb", "fern", f"fern_{variant}", tags, is_tree=False)


def main() -> None:
    results = []
    # Pines (3)
    for v in ("tall", "gnarled", "young"):
        results.append(build_pine(v))
    # Firs (2)
    for v in ("spire", "slender"):
        results.append(build_fir(v))
    # Maples (3)
    for v in ("full", "lean", "sapling"):
        results.append(build_maple(v))
    # Willows (2)
    for v in ("weeping", "bank"):
        results.append(build_willow(v))
    # Bushes (3)
    for v in ("round", "sprawl", "berry"):
        results.append(build_bush(v))
    # Wildflowers (2)
    for c in ("white", "gold"):
        results.append(build_wildflower(c))
    # Tall Grass & Reed (2)
    for k in ("clump", "reed"):
        results.append(build_tallgrass(k))
    # Ferns (2)
    for v in ("broad", "small"):
        results.append(build_fern(v))

    assert len(results) == 19, f"Expected 19 assets, got {len(results)}"
    meta_path = HERE / "metadata.json"
    meta_path.write_text(json.dumps(results, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"\nALL 19 foliage GLBs built & exported to {OUT_MODELS_DIR}")
    print(f"Metadata written to {meta_path}")


if __name__ == "__main__":
    main()
