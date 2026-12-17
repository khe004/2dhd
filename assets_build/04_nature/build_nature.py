#!/usr/bin/env python3
"""Blender 5.3 headless builder for 04_nature assets:
- willow_left.glb
- willow_right.glb
- bamboo_cluster.glb
- cliff_kit.glb (Cliff_Left, Cliff_Gorge, Cliff_Right)
- shrub_kit.glb (Shrub_01, Shrub_02, Shrub_03)

Coordinate contract (RULES.md / parts.json):
- Author in Blender Z-Up, front facing -Y (becomes +Z in glTF/Godot/Three.js).
- Grounded at Z = 0.000 (except willow flared roots descending to Z = -0.15).
- Pixel-art textures packed with Closest interpolation and strict sRGB / Non-Color spaces.
- Alpha-cutout foliage uses ShaderNodeMath GREATER_THAN(0.45) so glTF exports alphaMode='MASK'.
"""

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

BASE_DIR = "/Users/kaihe/projects/2dhd/assets_build/04_nature"
TEX_DIR = os.path.join(BASE_DIR, "textures")
EXPORT_DIR = "/Users/kaihe/projects/2dhd/assets_build/exports"
os.makedirs(EXPORT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_packed_image(filename: str, colorspace: str):
    path = os.path.join(TEX_DIR, filename)
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    img.pack()
    return img


def make_pbr_material(
    name: str,
    albedo_file: str,
    normal_file: str = None,
    roughness_file: str = None,
    roughness_val: float = 0.85,
    normal_strength: float = 1.0,
    alpha_cutout: bool = False,
    double_sided: bool = False,
):
    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links

    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Specular IOR Level"].default_value = 0.25
    bsdf.inputs["Roughness"].default_value = roughness_val

    img_albedo = load_packed_image(albedo_file, "sRGB")
    tex_albedo = nodes.new("ShaderNodeTexImage")
    tex_albedo.image = img_albedo
    tex_albedo.interpolation = "Closest"
    tex_albedo.location = (-450, 260)
    links.new(tex_albedo.outputs["Color"], bsdf.inputs["Base Color"])

    if alpha_cutout:
        math_clip = nodes.new("ShaderNodeMath")
        math_clip.operation = "GREATER_THAN"
        math_clip.inputs[1].default_value = 0.45
        math_clip.location = (-180, 100)
        links.new(tex_albedo.outputs["Alpha"], math_clip.inputs[0])
        links.new(math_clip.outputs["Value"], bsdf.inputs["Alpha"])
        mat.surface_render_method = "DITHERED"

    if roughness_file:
        img_rough = load_packed_image(roughness_file, "Non-Color")
        tex_rough = nodes.new("ShaderNodeTexImage")
        tex_rough.image = img_rough
        tex_rough.interpolation = "Closest"
        tex_rough.location = (-450, -60)
        links.new(tex_rough.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_file:
        img_norm = load_packed_image(normal_file, "Non-Color")
        tex_norm = nodes.new("ShaderNodeTexImage")
        tex_norm.image = img_norm
        tex_norm.interpolation = "Closest"
        tex_norm.location = (-450, -340)
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nmap.location = (-180, -340)
        links.new(tex_norm.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    mat.use_backface_culling = not double_sided
    return mat


def finalize_bmesh_to_object(
    bm: bmesh.types.BMesh,
    name: str,
    mat,
    smooth: bool = True,
    auto_smooth_deg: float = None,
    location=(0.0, 0.0, 0.0),
    recalc_normals: bool = True,
):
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
    obj.location = Vector(location)
    obj.data.materials.append(mat)

    if auto_smooth_deg is not None and smooth:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(auto_smooth_deg))

    return obj


def export_current_scene_glb(filename: str):
    out_path = os.path.join(EXPORT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_draco_mesh_compression_enable=False,
    )
    print(f"Exported {out_path}")


def add_swept_tube(
    bm: bmesh.types.BMesh,
    uv_layer,
    points,
    radii,
    sides: int = 8,
    cap_start: bool = True,
    cap_end: bool = True,
    bark_flute_amp: float = 0.0,
    bark_flutes: int = 5,
    twist_rate: float = 0.35,
    u_scale: float = 1.0,
    v_scale: float = 0.65,
    seed: int = 0,
):
    """Build a closed or open organic swept tube with UV mapping."""
    rings = []
    cum_len = 0.0
    prev_up = Vector((0.0, 1.0, 0.0))

    for i, pt in enumerate(points):
        p = Vector(pt)
        if i > 0:
            cum_len += (p - Vector(points[i - 1])).length

        if i == 0:
            tangent = (Vector(points[1]) - p).normalized()
        elif i == len(points) - 1:
            tangent = (p - Vector(points[i - 1])).normalized()
        else:
            tangent = (Vector(points[i + 1]) - Vector(points[i - 1])).normalized()

        # Parallel transport frame
        if abs(tangent.dot(prev_up)) > 0.94:
            ref = Vector((1.0, 0.0, 0.0))
        else:
            ref = prev_up
        side_x = tangent.cross(ref).normalized()
        side_y = side_x.cross(tangent).normalized()
        prev_up = side_y

        r_base = radii[i]
        ring_verts = []
        for s in range(sides + 1):
            # Duplicate seam vertex for clean cylindrical UV wrap
            u = s / sides
            ang = u * math.tau + cum_len * twist_rate
            flute = 0.0
            if bark_flute_amp > 0.0:
                flute = math.sin(ang * bark_flutes + seed) * bark_flute_amp * r_base
                flute += math.cos(ang * (bark_flutes * 2 - 1) - cum_len * 1.4) * bark_flute_amp * 0.4 * r_base
            rad = max(0.012, r_base + flute)
            pos = p + (side_x * math.cos(ang) + side_y * math.sin(ang)) * rad
            if s < sides:
                v = bm.verts.new(pos)
                ring_verts.append((v, u, cum_len * v_scale))
            else:
                ring_verts.append((ring_verts[0][0], 1.0 * u_scale, cum_len * v_scale))
        rings.append(ring_verts)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(sides):
            v00, u00, w00 = r0[s]
            v01, u01, w01 = r0[s + 1]
            v11, u11, w11 = r1[s + 1]
            v10, u10, w10 = r1[s]
            if v00 == v01 or v10 == v11:
                continue
            f = bm.faces.new((v00, v01, v11, v10))
            uvs = [(u00 * u_scale, w00), (u01 * u_scale, w01), (u11 * u_scale, w11), (u10 * u_scale, w10)]
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv

    if cap_start and len(rings) > 0:
        f = bm.faces.new([rv[0] for rv in reversed(rings[0][:-1])])
        for loop in f.loops:
            loop[uv_layer].uv = (0.5, 0.0)
    if cap_end and len(rings) > 0:
        f = bm.faces.new([rv[0] for rv in rings[-1][:-1]])
        for loop in f.loops:
            loop[uv_layer].uv = (0.5, 1.0)


def add_curved_frond_ribbon(
    bm: bmesh.types.BMesh,
    uv_layer,
    origin: Vector,
    azimuth: float,
    width: float,
    length: float,
    arch_out: float,
    top_pitch: float,
    cup_depth: float,
    sway_x: float = 0.0,
    cols: int = 3,
    rows: int = 5,
):
    """Build a 3D arched & horizontally cupped weeping willow frond mesh.

    Top edge arches smoothly outward/downward from the bough anchor (NO flat horizontal curtain!).
    """
    ca, sa = math.cos(azimuth), math.sin(azimuth)
    # Local basis: radial outward vector = (ca, sa, 0), tangent = (-sa, ca, 0)
    rad_dir = Vector((ca, sa, 0.0))
    tan_dir = Vector((-sa, ca, 0.0))

    grid = []
    for r in range(rows + 1):
        tv = r / rows  # 0 at top crown, 1 at bottom tendril tip
        # Arched shoulder: moves outward smoothly then hangs nearly vertically
        out_dist = arch_out * math.sin(min(1.0, tv * 1.45) * math.pi * 0.5)
        # Vertical drop: gentle arch slope near top (controlled by top_pitch), steeper downward drape below
        drop = length * (0.28 * math.sin(tv * math.pi * 0.5) * math.sin(top_pitch) + 0.72 * (tv ** 1.15))
        # Subtle outward flare at bottom tips
        flare = 0.14 * arch_out * (tv ** 2)
        row_verts = []
        for c in range(cols + 1):
            tu = c / cols  # 0..1 across width
            u_centered = (tu - 0.5) * 2.0  # -1..1
            # Taper width slightly near very top & very tip for soft natural silhouette
            w_scale = 0.85 + 0.15 * math.sin(tv * math.pi)
            lat = u_centered * (width * 0.5) * w_scale
            # Horizontal cup/bow so frond catches light from 360 deg and never reads as a flat strip
            cup = cup_depth * (1.0 - u_centered * u_centered)
            # Crown arch droop at outer columns
            crown_drop = 0.10 * length * (u_centered * u_centered) * (1.0 - tv)

            pos = (
                origin
                + rad_dir * (out_dist + flare + cup)
                + tan_dir * (lat + sway_x * tv)
                + Vector((0.0, 0.0, -drop - crown_drop))
            )
            v = bm.verts.new(pos)
            # Blender UV v=1 is image top, v=0 is image bottom
            row_verts.append((v, tu, 1.0 - tv))
        grid.append(row_verts)

    for r in range(rows):
        for c in range(cols):
            v00, u00, w00 = grid[r][c]
            v01, u01, w01 = grid[r][c + 1]
            v11, u11, w11 = grid[r + 1][c + 1]
            v10, u10, w10 = grid[r + 1][c]
            f = bm.faces.new((v00, v01, v11, v10))
            for loop, uv in zip(f.loops, [(u00, w00), (u01, w01), (u11, w11), (u10, w10)]):
                loop[uv_layer].uv = uv


def build_willow(variant: str):
    """Build willow_left.glb or willow_right.glb."""
    reset_scene()
    mat_bark = make_pbr_material(
        "mat_willow_bark",
        "willow_bark_albedo.png",
        "willow_bark_normal.png",
        "willow_bark_roughness.png",
        normal_strength=1.25,
    )
    mat_leaves = make_pbr_material(
        "mat_willow_leaves",
        "willow_leaves.png",
        roughness_val=0.84,
        alpha_cutout=True,
        double_sided=True,
    )

    is_left = variant == "left"
    rng = random.Random(101 if is_left else 202)

    bm_bark = bmesh.new()
    uv_bark = bm_bark.loops.layers.uv.new("UVMap")

    # Both willows lean slightly toward (-X, +Z_engine) => (-X, -Y_blender)
    if is_left:
        trunk_pts = [
            (0.05, 0.05, -0.05),
            (0.00, 0.02, 0.55),
            (-0.14, -0.08, 1.25),
            (-0.34, -0.18, 2.00),
            (-0.46, -0.22, 2.75),
            (-0.42, -0.18, 3.35),
        ]
        trunk_r = [0.42, 0.31, 0.27, 0.24, 0.19, 0.12]
        # Keep all bough & twig tips tucked inside the canopy dome (Z <= 4.35)
        boughs = [
            ([(-0.42, -0.20, 2.65), (-0.90, -0.42, 3.35), (-1.35, -0.50, 3.72), (-1.62, -0.52, 3.68)], [0.16, 0.12, 0.08, 0.035]),
            ([(-0.45, -0.20, 2.85), (-0.65, 0.32, 3.55), (-0.92, 0.80, 3.92), (-1.12, 1.12, 3.85)], [0.15, 0.11, 0.075, 0.032]),
            ([(-0.42, -0.18, 3.05), (-0.18, -0.60, 3.72), (0.10, -0.98, 4.02), (0.28, -1.22, 3.92)], [0.14, 0.10, 0.068, 0.030]),
            ([(-0.42, -0.18, 3.15), (0.15, -0.05, 3.82), (0.68, 0.12, 4.08), (1.05, 0.20, 3.98)], [0.14, 0.105, 0.068, 0.030]),
            ([(-0.44, -0.18, 3.15), (-0.50, -0.12, 3.85), (-0.58, -0.08, 4.28)], [0.12, 0.08, 0.038]),
        ]
        crown_center = Vector((-0.45, -0.18, 4.15))
        canopy_r = 2.45
        crown_top_z = 5.20
    else:
        trunk_pts = [
            (0.10, 0.08, -0.05),
            (0.02, 0.02, 0.68),
            (-0.22, -0.12, 1.50),
            (-0.50, -0.24, 2.38),
            (-0.62, -0.26, 3.18),
            (-0.52, -0.20, 3.78),
        ]
        trunk_r = [0.46, 0.34, 0.29, 0.25, 0.20, 0.13]
        # Keep all bough & twig tips tucked inside the canopy dome (Z <= 4.65)
        boughs = [
            ([(-0.50, -0.22, 2.85), (-1.05, -0.42, 3.58), (-1.62, -0.52, 3.98), (-1.92, -0.56, 3.92)], [0.17, 0.13, 0.085, 0.038]),
            ([(-0.56, -0.22, 3.10), (-0.82, 0.35, 3.82), (-1.08, 0.92, 4.18), (-1.28, 1.25, 4.12)], [0.15, 0.11, 0.075, 0.032]),
            ([(-0.52, -0.20, 3.35), (-0.22, -0.68, 4.02), (0.12, -1.12, 4.30), (0.35, -1.38, 4.20)], [0.15, 0.11, 0.072, 0.032]),
            ([(-0.50, -0.18, 3.45), (0.18, -0.05, 4.10), (0.82, 0.18, 4.38), (1.22, 0.30, 4.28)], [0.14, 0.105, 0.070, 0.032]),
            ([(-0.52, -0.18, 3.50), (-0.60, -0.10, 4.20), (-0.66, -0.05, 4.62)], [0.13, 0.09, 0.042]),
        ]
        crown_center = Vector((-0.54, -0.18, 4.48))
        canopy_r = 2.72
        crown_top_z = 5.62

    # Main trunk
    add_swept_tube(
        bm_bark, uv_bark, trunk_pts, trunk_r, sides=10,
        bark_flute_amp=0.14, bark_flutes=6, twist_rate=0.45, v_scale=0.65, seed=1 if is_left else 7
    )

    # 5 flared root spurs gripping down to Z = -0.15 (parts.json: flared root base y=-0.15..0.40)
    for r_i in range(5):
        ang = (r_i / 5.0) * math.tau + (0.2 if is_left else 0.7)
        rx, ry = math.cos(ang), math.sin(ang)
        root_pts = [
            (trunk_pts[0][0] + rx * 0.16, trunk_pts[0][1] + ry * 0.16, 0.42),
            (trunk_pts[0][0] + rx * 0.36, trunk_pts[0][1] + ry * 0.36, 0.12),
            (trunk_pts[0][0] + rx * 0.58, trunk_pts[0][1] + ry * 0.58, -0.06),
            (trunk_pts[0][0] + rx * 0.72, trunk_pts[0][1] + ry * 0.72, -0.13),
        ]
        root_rad = [0.14, 0.11, 0.065, 0.022]
        add_swept_tube(
            bm_bark, uv_bark, root_pts, root_rad, sides=6,
            bark_flute_amp=0.08, bark_flutes=4, v_scale=0.8, seed=r_i + 10
        )

    # Primary boughs & secondary twigs
    for b_idx, (b_pts, b_rad) in enumerate(boughs):
        add_swept_tube(
            bm_bark, uv_bark, b_pts, b_rad, sides=7,
            bark_flute_amp=0.09, bark_flutes=5, v_scale=0.8, seed=b_idx + 20
        )
        # Forked secondary twig arcing slightly outward/downward inside the canopy
        p_mid = Vector(b_pts[2])
        p_end = Vector(b_pts[-1])
        side_v = (p_end - p_mid).cross(Vector((0.0, 0.0, 1.0))).normalized()
        sign = 1.0 if (b_idx % 2 == 0) else -1.0
        twig_end = p_mid + (p_end - p_mid) * 0.65 + side_v * (0.42 * sign) - Vector((0.0, 0.0, 0.12))
        add_swept_tube(
            bm_bark, uv_bark,
            [tuple(p_mid), tuple((p_mid + twig_end) * 0.5 + Vector((0, 0, 0.05))), tuple(twig_end)],
            [b_rad[2] * 0.72, b_rad[2] * 0.45, 0.020], sides=5, v_scale=0.9
        )

    # Build multi-tiered DOMED arched willow frond clusters (ZERO flat-top curtains!)
    bm_leaf = bmesh.new()
    uv_leaf = bm_leaf.loops.layers.uv.new("UVMap")

    # Tier 1: Crown Dome Caps (rounded top canopy dome so top silhouette is pillowy & arched)
    n_crown = 8
    for i in range(n_crown):
        ang = (i / n_crown) * math.tau + (0.25 if is_left else 0.55)
        r_off = 0.28 + (i % 2) * 0.24
        orig = Vector((
            crown_center.x + math.cos(ang) * r_off,
            crown_center.y + math.sin(ang) * r_off,
            crown_top_z - 0.12 - (i % 2) * 0.16,
        ))
        add_curved_frond_ribbon(
            bm_leaf, uv_leaf,
            origin=orig,
            azimuth=ang,
            width=1.48,
            length=2.15 + rng.uniform(-0.15, 0.20),
            arch_out=1.05,
            top_pitch=0.72,
            cup_depth=0.22,
            sway_x=rng.uniform(-0.12, 0.12),
            cols=3, rows=5,
        )

    # Tier 2: Mid Canopy Skirt (layered arched fronds draping around bough tips)
    n_mid = 14
    for i in range(n_mid):
        ang = (i / n_mid) * math.tau + rng.uniform(-0.12, 0.12)
        r_off = canopy_r * rng.uniform(0.32, 0.54)
        # Dome height falloff: higher near center, slightly lower toward outer shoulder
        z_anchor = crown_top_z - 0.45 - (r_off / canopy_r) * 0.65 + rng.uniform(-0.15, 0.15)
        orig = Vector((
            crown_center.x + math.cos(ang) * r_off,
            crown_center.y + math.sin(ang) * r_off,
            z_anchor,
        ))
        add_curved_frond_ribbon(
            bm_leaf, uv_leaf,
            origin=orig,
            azimuth=ang,
            width=1.35 + rng.uniform(-0.12, 0.18),
            length=2.55 + rng.uniform(-0.25, 0.35),
            arch_out=0.88 + rng.uniform(-0.10, 0.18),
            top_pitch=0.55,
            cup_depth=0.20,
            sway_x=rng.uniform(-0.15, 0.15),
            cols=3, rows=5,
        )

    # Tier 3: Lower Asymmetric Cascading Tendrils (long slender fronds with airy gaps)
    tendril_angles = [0.15, 0.85, 1.55, 2.35, 3.10, 3.95, 4.75, 5.55]
    for idx, base_ang in enumerate(tendril_angles):
        ang = base_ang + (0.18 if is_left else -0.22)
        r_off = canopy_r * (0.58 if idx % 2 == 0 else 0.45)
        z_anchor = crown_top_z - 1.15 - (idx % 3) * 0.18
        orig = Vector((
            crown_center.x + math.cos(ang) * r_off,
            crown_center.y + math.sin(ang) * r_off,
            z_anchor,
        ))
        add_curved_frond_ribbon(
            bm_leaf, uv_leaf,
            origin=orig,
            azimuth=ang,
            width=1.18 + rng.uniform(-0.1, 0.15),
            length=2.55 + rng.uniform(-0.2, 0.35),
            arch_out=0.62,
            top_pitch=0.38,
            cup_depth=0.16,
            sway_x=rng.uniform(-0.18, 0.18),
            cols=2, rows=5,
        )

    # Also add 4 cross-angled inner fronds to fill silhouette from side/overhead views
    for idx in range(4):
        ang = idx * math.pi * 0.5 + 0.4
        orig = Vector((
            crown_center.x + math.cos(ang) * 0.35,
            crown_center.y + math.sin(ang) * 0.35,
            crown_top_z - 0.55,
        ))
        add_curved_frond_ribbon(
            bm_leaf, uv_leaf,
            origin=orig,
            azimuth=ang + 0.65,
            width=1.35,
            length=2.45,
            arch_out=0.48,
            top_pitch=0.45,
            cup_depth=0.15,
            cols=2, rows=4,
        )

    prefix = "Willow_Left" if is_left else "Willow_Right"
    finalize_bmesh_to_object(bm_bark, f"{prefix}_Trunk", mat_bark, smooth=True, auto_smooth_deg=55)
    # Do NOT recalc_face_normals on open double-sided foliage ribbons (keeps consistent outward curl normals)
    finalize_bmesh_to_object(bm_leaf, f"{prefix}_Foliage", mat_leaves, smooth=True, recalc_normals=False)
    export_current_scene_glb(f"willow_{variant}.glb")


def add_bamboo_culm_with_nodes(
    bm_stalk: bmesh.types.BMesh,
    uv_stalk,
    bm_leaf: bmesh.types.BMesh,
    uv_leaf,
    base_xy,
    height: float,
    base_r: float,
    lean_vec: Vector,
    seed: int,
):
    """Build one tapered bamboo culm with sculpted 3D nodal rings, fine side twigs, and arched leaf sprays."""
    rng = random.Random(seed)
    n_internodes = max(8, int(round(height / 0.62)))
    seg_h = height / n_internodes
    sides = 7

    # Build culm ring by ring: at each node, add a sculpted raised nodal ridge ring!
    ring_specs = []  # (z, center_xy, radius, v_coord)
    for k in range(n_internodes):
        t0 = k / n_internodes
        t1 = (k + 1) / n_internodes
        z0 = k * seg_h
        z1 = (k + 1) * seg_h
        r0 = base_r * (1.0 - 0.56 * (t0 ** 1.15))
        r1 = base_r * (1.0 - 0.56 * (t1 ** 1.15))
        c0 = Vector((base_xy[0], base_xy[1], z0)) + lean_vec * (t0 ** 1.45)
        c1 = Vector((base_xy[0], base_xy[1], z1)) + lean_vec * (t1 ** 1.45)

        if k == 0:
            ring_specs.append((c0, r0 * 1.08, 0.08))
        # Mid-internode slight concave waist for authentic culm taper
        c_mid = (c0 + c1) * 0.5
        ring_specs.append((c_mid, (r0 + r1) * 0.49, 0.50))
        # Just below node collar
        ring_specs.append((c1 - Vector((0, 0, 0.025)), r1 * 1.02, 0.88))
        # Sculpted protruding nodal ridge ring!
        ring_specs.append((c1, r1 * 1.24, 0.94))
        # Just above node groove
        if k < n_internodes - 1:
            ring_specs.append((c1 + Vector((0, 0, 0.022)), r1 * 1.01, 0.06))

    # Build mesh rings
    rings = []
    for pos, rad, v_coord in ring_specs:
        ring = []
        for s in range(sides + 1):
            u = s / sides
            ang = u * math.tau
            p = pos + Vector((math.cos(ang) * rad, math.sin(ang) * rad, 0.0))
            if s < sides:
                ring.append((bm_stalk.verts.new(p), u, v_coord))
            else:
                ring.append((ring[0][0], 1.0, v_coord))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r_a, r_b = rings[i], rings[i + 1]
        for s in range(sides):
            v00, u00, w00 = r_a[s]
            v01, u01, w01 = r_a[s + 1]
            v11, u11, w11 = r_b[s + 1]
            v10, u10, w10 = r_b[s]
            f = bm_stalk.faces.new((v00, v01, v11, v10))
            for loop, uv in zip(f.loops, [(u00, w00), (u01, w01), (u11, w11), (u10, w10)]):
                loop[uv_stalk].uv = uv

    # Cap top & bottom
    bm_stalk.faces.new([rv[0] for rv in reversed(rings[0][:-1])])
    bm_stalk.faces.new([rv[0] for rv in rings[-1][:-1]])

    # Add fine side twigs and arched layered bamboo leaf clusters on upper 50% of nodes (airier Chinese ink rhythm)
    start_node = max(4, int(n_internodes * 0.50))
    for k in range(start_node, n_internodes):
        t = (k + 1) / n_internodes
        node_pos = Vector((base_xy[0], base_xy[1], (k + 1) * seg_h)) + lean_vec * (t ** 1.45)
        n_twigs = 2 if (k % 2 == 0 or k >= n_internodes - 2) else 1
        for tw in range(n_twigs):
            az = (k * 2.35 + tw * math.pi * 0.92 + seed * 0.7) % math.tau
            twig_len = rng.uniform(0.55, 0.95) * (1.15 - 0.30 * (t - 0.5))
            pitch = rng.uniform(0.45, 0.78)  # upward/outward angle
            dir_v = Vector((math.cos(az) * math.cos(pitch), math.sin(az) * math.cos(pitch), math.sin(pitch)))
            p_mid = node_pos + dir_v * (twig_len * 0.52) + Vector((0, 0, 0.06))
            p_tip = node_pos + dir_v * twig_len - Vector((0, 0, 0.05))

            add_swept_tube(
                bm_stalk, uv_stalk,
                [tuple(node_pos), tuple(p_mid), tuple(p_tip)],
                [0.015, 0.010, 0.006],
                sides=4, cap_start=False, cap_end=True, v_scale=1.2
            )

            # Attach 2 crossed/arched curved bamboo leaf spray cards at twig tip
            card_size = rng.uniform(1.10, 1.45)
            for cross_i in range(2):
                card_az = az + (cross_i - 0.5) * 1.15
                add_curved_bamboo_leaf_card(
                    bm_leaf, uv_leaf,
                    anchor=p_tip,
                    azimuth=card_az,
                    tilt=rng.uniform(0.30, 0.65) + cross_i * 0.14,
                    width=card_size,
                    height=card_size * 0.92,
                    cup=0.16,
                )


def add_curved_bamboo_leaf_card(
    bm: bmesh.types.BMesh,
    uv_layer,
    anchor: Vector,
    azimuth: float,
    tilt: float,
    width: float,
    height: float,
    cup: float = 0.15,
):
    """Build a 2x2 arched & slightly folded bamboo leaf spray card anchored near its stem."""
    ca, sa = math.cos(azimuth), math.sin(azimuth)
    out_xy = Vector((ca, sa, 0.0))
    tan_xy = Vector((-sa, ca, 0.0))
    up_dir = (Vector((0.0, 0.0, 1.0)) * math.cos(tilt) + out_xy * math.sin(tilt)).normalized()
    fwd_n = tan_xy.cross(up_dir).normalized()

    grid = []
    for r in range(3):
        tv = r / 2.0  # 0 at stem base, 1 at top plume
        # Gentle gravity arch droop toward top
        droop = 0.22 * height * (tv ** 2)
        row = []
        for c in range(3):
            tu = c / 2.0
            u_c = (tu - 0.5) * 2.0  # -1..1
            # Slight fold along midrib & vertical arch
            fold = cup * (1.0 - abs(u_c)) + 0.08 * height * math.sin(tv * math.pi)
            pos = (
                anchor
                + up_dir * ((tv - 0.12) * height)
                + tan_xy * (u_c * width * 0.5)
                + fwd_n * (fold - droop)
            )
            row.append((bm.verts.new(pos), tu, tv))
        grid.append(row)

    for r in range(2):
        for c in range(2):
            v00, u00, w00 = grid[r][c]
            v01, u01, w01 = grid[r][c + 1]
            v11, u11, w11 = grid[r + 1][c + 1]
            v10, u10, w10 = grid[r + 1][c]
            f = bm.faces.new((v00, v01, v11, v10))
            for loop, uv in zip(f.loops, [(u00, w00), (u01, w01), (u11, w11), (u10, w10)]):
                loop[uv_layer].uv = uv


def build_bamboo_cluster():
    """Build bamboo_cluster.glb: 5 varied culms (5.5..8.2m) grounded at Z=0."""
    reset_scene()
    mat_stalk = make_pbr_material(
        "mat_bamboo_stalk",
        "bamboo_stalk_albedo.png",
        "bamboo_stalk_normal.png",
        "bamboo_stalk_roughness.png",
        normal_strength=1.0,
    )
    mat_leaves = make_pbr_material(
        "mat_bamboo_leaves",
        "bamboo_leaves.png",
        roughness_val=0.80,
        alpha_cutout=True,
        double_sided=True,
    )

    bm_stalk = bmesh.new()
    uv_stalk = bm_stalk.loops.layers.uv.new("UVMap")
    bm_leaf = bmesh.new()
    uv_leaf = bm_leaf.loops.layers.uv.new("UVMap")

    # 5 varied culms in an asymmetric natural cluster footprint
    culm_specs = [
        ((-0.28, -0.18), 5.65, 0.056, Vector((-0.28, -0.22, 0.0)), 11),
        ((0.26, -0.24),  6.55, 0.064, Vector((0.30, -0.18, 0.0)),  22),
        ((0.02, 0.05),   8.15, 0.074, Vector((-0.14, 0.16, 0.0)),  33),
        ((-0.34, 0.28),  7.25, 0.068, Vector((-0.34, 0.24, 0.0)),  44),
        ((0.35, 0.22),   5.95, 0.058, Vector((0.26, 0.28, 0.0)),   55),
    ]
    for base_xy, h, rad, lean, seed in culm_specs:
        add_bamboo_culm_with_nodes(bm_stalk, uv_stalk, bm_leaf, uv_leaf, base_xy, h, rad, lean, seed)

    finalize_bmesh_to_object(bm_stalk, "Bamboo_Culms", mat_stalk, smooth=True, auto_smooth_deg=50)
    finalize_bmesh_to_object(bm_leaf, "Bamboo_Leaves", mat_leaves, smooth=True, recalc_normals=False)
    export_current_scene_glb("bamboo_cluster.glb")


def build_rock_buttress(
    bm_rock: bmesh.types.BMesh,
    uv_rock,
    bm_moss: bmesh.types.BMesh,
    uv_moss,
    offset_xy,
    width_x: float,
    depth_y: float,
    height_z: float,
    seed: int,
    gorge_notch: bool = False,
):
    """Build one craggy near-vertical Chinese limestone buttress with vertical joint fissures,
    a real flat/sloped upper rock terrace, and a thick natural mossy grass cap covering the top plateau.
    """
    rng = random.Random(seed)
    n_ang = 18
    ox, oy = offset_xy

    # Steep craggy rock walls (0.94..0.72) -> distinct rock shelf -> vertical upper crag -> broad mossy plateau
    tiers = [
        (0.00, 1.06),  # grounded footing at Z=0
        (0.18, 0.96),
        (0.38, 0.90),
        (0.55, 0.85),  # near-vertical cliff wall
        (0.66, 0.78),
        (0.80, 0.72),  # upper shoulder
        (0.92, 0.64),
        (1.00, 0.56),  # broad rocky plateau top (NOT a sharp pyramid cone!)
    ]

    fissure_angles = [rng.uniform(0, math.tau) for _ in range(5)]

    def rock_radius_mod(ang: float, z_frac: float) -> float:
        m = 1.0 + 0.18 * math.cos(ang * 3.0 + seed * 0.8) + 0.13 * math.sin(ang * 5.0 - seed * 0.5)
        m += 0.08 * math.cos(ang * 7.0 + z_frac * 1.8)
        for fa in fissure_angles:
            d_ang = abs((ang - fa + math.pi) % math.tau - math.pi)
            if d_ang < 0.34:
                m -= 0.28 * (1.0 - d_ang / 0.34) ** 1.3
        if gorge_notch:
            d_front = abs((ang + math.pi * 0.5 + math.pi) % math.tau - math.pi)
            if d_front < 0.80:
                m -= 0.30 * (1.0 - d_front / 0.80) ** 1.2
        return max(0.36, m)

    rings = []
    rx_half = width_x * 0.5
    ry_half = depth_y * 0.5
    for t_idx, (zf, s_xy) in enumerate(tiers):
        z_base = zf * height_z
        ring_verts = []
        shift_x = 0.08 * width_x * math.sin(zf * 2.0 + seed)
        shift_y = 0.06 * depth_y * math.cos(zf * 1.8 + seed)
        for a_idx in range(n_ang):
            ang = (a_idx / n_ang) * math.tau
            rmod = rock_radius_mod(ang, zf)
            px = ox + math.cos(ang) * rx_half * s_xy * rmod + shift_x
            py = oy + math.sin(ang) * ry_half * s_xy * rmod + shift_y
            if t_idx == 0:
                pz = 0.0
            else:
                # Sloped craggy plateau top (tilted slightly toward -Y camera so moss cap is clearly visible!)
                cam_slope = -0.10 * height_z * math.sin(ang) if zf > 0.85 else 0.0
                pz = z_base + cam_slope + 0.16 * math.sin(ang * 3.0 + t_idx + seed) * (1.0 - zf * 0.25)
                pz = max(0.05, pz)
            ring_verts.append(bm_rock.verts.new((px, py, pz)))
        rings.append(ring_verts)

    for r_i in range(len(rings) - 1):
        ra, rb = rings[r_i], rings[r_i + 1]
        for a_i in range(n_ang):
            a_next = (a_i + 1) % n_ang
            f = bm_rock.faces.new((ra[a_i], ra[a_next], rb[a_next], rb[a_i]))
            for loop in f.loops:
                co = loop.vert.co
                u_cyl = math.atan2(co.y - oy, co.x - ox) / math.tau * 3.4
                loop[uv_rock].uv = (u_cyl + co.x * 0.16, co.z * 0.30)

    bm_rock.faces.new(list(reversed(rings[0])))
    top_f = bm_rock.faces.new(rings[-1])
    for loop in top_f.loops:
        loop[uv_rock].uv = (loop.vert.co.x * 0.3, loop.vert.co.y * 0.3)

    # Thick sculpted mossy turf slope covering the top plateau (cleanly seated on top ring!)
    top_ring = rings[-1]
    center = sum((v.co for v in top_ring), Vector()) / len(top_ring)
    outer_bot = []
    outer_mid = []
    outer_top = []
    for a_idx, v in enumerate(top_ring):
        radial = Vector((v.co.x - center.x, v.co.y - center.y, 0.0))
        if radial.length > 1e-4:
            radial.normalize()
        ang = (a_idx / n_ang) * math.tau
        turf_var = 0.08 * math.sin(ang * 4.0 + seed)
        p_bot = Vector((v.co.x, v.co.y, v.co.z - 0.16 + turf_var)) + radial * 0.12
        p_mid = Vector((v.co.x, v.co.y, v.co.z + 0.14 + turf_var * 0.5)) + radial * 0.16
        p_top = Vector((v.co.x, v.co.y, v.co.z + 0.34)) - radial * 0.18
        outer_bot.append(bm_moss.verts.new(p_bot))
        outer_mid.append(bm_moss.verts.new(p_mid))
        outer_top.append(bm_moss.verts.new(p_top))
    peak_v = bm_moss.verts.new((center.x, center.y, center.z + 0.52))

    for i in range(n_ang):
        nxt = (i + 1) % n_ang
        for f_quad in (
            (outer_bot[i], outer_bot[nxt], outer_mid[nxt], outer_mid[i]),
            (outer_mid[i], outer_mid[nxt], outer_top[nxt], outer_top[i]),
        ):
            f = bm_moss.faces.new(f_quad)
            for loop in f.loops:
                loop[uv_moss].uv = (loop.vert.co.x * 0.34, loop.vert.co.z * 0.34)
        f_top = bm_moss.faces.new((outer_top[i], outer_top[nxt], peak_v))
        for loop in f_top.loops:
            loop[uv_moss].uv = (loop.vert.co.x * 0.34, loop.vert.co.y * 0.34)
    bm_moss.faces.new(list(reversed(outer_bot)))


def build_sculpted_cliff_piece(
    name: str,
    location,
    buttresses,
    mat_rock,
    mat_moss,
):
    """Compose a multi-buttress terraced Chinese cliff formation grounded at Z = 0.000."""
    bm_rock = bmesh.new()
    uv_rock = bm_rock.loops.layers.uv.new("UVMap")
    bm_moss = bmesh.new()
    uv_moss = bm_moss.loops.layers.uv.new("UVMap")

    for offset_xy, wx, dy, hz, seed, notch in buttresses:
        build_rock_buttress(bm_rock, uv_rock, bm_moss, uv_moss, offset_xy, wx, dy, hz, seed, gorge_notch=notch)

    bm_rock.normal_update()
    bmesh.ops.recalc_face_normals(bm_rock, faces=bm_rock.faces[:])
    bm_moss.normal_update()
    bmesh.ops.recalc_face_normals(bm_moss, faces=bm_moss.faces[:])

    me_rock = bpy.data.meshes.new(name)
    bm_rock.to_mesh(me_rock)
    bm_rock.free()
    me_rock.polygons.foreach_set("use_smooth", [False] * len(me_rock.polygons))

    me_moss = bpy.data.meshes.new(f"{name}_moss")
    bm_moss.to_mesh(me_moss)
    bm_moss.free()
    me_moss.polygons.foreach_set("use_smooth", [True] * len(me_moss.polygons))

    obj_rock = bpy.data.objects.new(name, me_rock)
    obj_rock.data.materials.append(mat_rock)
    obj_moss = bpy.data.objects.new(f"{name}_moss_obj", me_moss)
    obj_moss.data.materials.append(mat_moss)
    bpy.context.scene.collection.objects.link(obj_rock)
    bpy.context.scene.collection.objects.link(obj_moss)

    bpy.ops.object.select_all(action="DESELECT")
    obj_rock.select_set(True)
    obj_moss.select_set(True)
    bpy.context.view_layer.objects.active = obj_rock
    bpy.ops.object.join()
    obj_rock.data.name = name
    obj_rock.location = Vector(location)
    return obj_rock


def build_cliff_kit():
    """Build cliff_kit.glb containing Cliff_Left, Cliff_Gorge, Cliff_Right grounded at Z=0."""
    reset_scene()
    mat_rock = make_pbr_material(
        "mat_cliff_rock",
        "cliff_rock_albedo.png",
        "cliff_rock_normal.png",
        "cliff_rock_roughness.png",
        normal_strength=1.35,
    )
    mat_moss = make_pbr_material(
        "mat_cliff_moss",
        "cliff_moss_albedo.png",
        "cliff_moss_normal.png",
        "cliff_moss_roughness.png",
        normal_strength=1.1,
    )

    # Multi-buttress terraced cliff formations (high main crag + stepped lower mossy shoulders)
    build_sculpted_cliff_piece(
        "Cliff_Left", (-9.0, 0.0, 0.0),
        buttresses=[
            ((-0.8, 0.4),  4.6, 4.2, 7.6, 301, False),  # main tall rear crag
            ((1.4, -0.5),  3.8, 3.4, 4.8, 302, False),  # stepped mid-right mossy terrace
            ((-2.1, -0.8), 3.0, 3.0, 3.2, 303, False),  # lower left rocky spur
        ],
        mat_rock=mat_rock, mat_moss=mat_moss,
    )
    build_sculpted_cliff_piece(
        "Cliff_Gorge", (0.0, 0.0, 0.0),
        buttresses=[
            ((0.0, 0.6),   5.4, 3.8, 6.4, 401, True),   # central waterfall gorge backing
            ((-2.3, -0.2), 3.2, 3.4, 4.2, 402, False),  # left gorge terrace wall
            ((2.4, -0.1),  3.4, 3.4, 4.6, 403, False),  # right gorge terrace wall
        ],
        mat_rock=mat_rock, mat_moss=mat_moss,
    )
    build_sculpted_cliff_piece(
        "Cliff_Right", (9.0, 0.0, 0.0),
        buttresses=[
            ((0.8, 0.5),   4.8, 4.4, 8.6, 501, False),  # towering right massif
            ((-1.5, -0.4), 3.8, 3.6, 5.4, 502, False),  # stepped mid-left mossy shelf
            ((2.2, -0.7),  3.2, 3.2, 3.6, 503, False),  # right foreground buttress
        ],
        mat_rock=mat_rock, mat_moss=mat_moss,
    )
    export_current_scene_glb("cliff_kit.glb")


def add_curved_shrub_tuft_card(
    bm: bmesh.types.BMesh,
    uv_layer,
    center: Vector,
    azimuth: float,
    tilt_out: float,
    width: float,
    height: float,
    cup_depth: float,
):
    """Build a 2x2 curved organic shrub leaf-tuft card anchored cleanly at Z >= 0."""
    ca, sa = math.cos(azimuth), math.sin(azimuth)
    out_dir = Vector((ca, sa, 0.0))
    tan_dir = Vector((-sa, ca, 0.0))
    up_vec = (Vector((0.0, 0.0, 1.0)) * math.cos(tilt_out) + out_dir * math.sin(tilt_out)).normalized()
    n_vec = tan_dir.cross(up_vec).normalized()

    grid = []
    for r in range(3):
        tv = r / 2.0  # 0 at base, 1 at top
        arch_z = height * tv
        row = []
        for c in range(3):
            tu = c / 2.0
            u_c = (tu - 0.5) * 2.0
            # Cup outward in middle, tuck edges inward for spherical-free botanical volume
            cup = cup_depth * math.sin(tv * math.pi * 0.85) * (1.0 - 0.5 * u_c * u_c)
            pos = center + tan_dir * (u_c * width * 0.5) + up_vec * arch_z + n_vec * cup
            pos.z = max(0.0, pos.z)
            row.append((bm.verts.new(pos), tu, tv))
        grid.append(row)

    for r in range(2):
        for c in range(2):
            v00, u00, w00 = grid[r][c]
            v01, u01, w01 = grid[r][c + 1]
            v11, u11, w11 = grid[r + 1][c + 1]
            v10, u10, w10 = grid[r + 1][c]
            f = bm.faces.new((v00, v01, v11, v10))
            for loop, uv in zip(f.loops, [(u00, w00), (u01, w01), (u11, w11), (u10, w10)]):
                loop[uv_layer].uv = uv


def build_single_shrub(name: str, location, width: float, height: float, seed: int, mat_shrub):
    """Build one dense organic multi-layered leaf-card shrub (NO sphere blobs, NO hollow core!). Grounded at Z=0."""
    rng = random.Random(seed)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Tier 1: Outer skirt cards around perimeter (7 cards)
    for i in range(7):
        az = (i / 7.0) * math.tau + rng.uniform(-0.15, 0.15)
        r_off = width * 0.16
        c_pos = Vector((math.cos(az) * r_off, math.sin(az) * r_off, 0.0))
        add_curved_shrub_tuft_card(
            bm, uv,
            center=c_pos,
            azimuth=az,
            tilt_out=rng.uniform(0.28, 0.48),
            width=width * rng.uniform(0.66, 0.80),
            height=height * rng.uniform(0.64, 0.78),
            cup_depth=0.14,
        )

    # Tier 2: Inner crossing upright cards right through the core (4 cards -> eliminates donut hole!)
    for i in range(4):
        az = (i / 4.0) * math.pi + 0.25 + rng.uniform(-0.1, 0.1)
        c_pos = Vector((math.cos(az) * 0.03, math.sin(az) * 0.03, 0.02))
        add_curved_shrub_tuft_card(
            bm, uv,
            center=c_pos,
            azimuth=az,
            tilt_out=rng.uniform(0.06, 0.18),
            width=width * rng.uniform(0.84, 0.96),
            height=height * rng.uniform(0.88, 1.00),
            cup_depth=0.11,
        )

    # Tier 3: Mid-upper angled crown dome cards crossing over center (4 cards)
    for i in range(4):
        az = (i / 4.0) * math.tau + 0.55
        c_pos = Vector((-math.cos(az) * width * 0.14, -math.sin(az) * width * 0.14, height * 0.30))
        add_curved_shrub_tuft_card(
            bm, uv,
            center=c_pos,
            azimuth=az,
            tilt_out=rng.uniform(0.75, 0.95),  # pitches inward across the center crown
            width=width * 0.72,
            height=height * 0.68,
            cup_depth=0.12,
        )

    finalize_bmesh_to_object(bm, name, mat_shrub, smooth=True, location=location, recalc_normals=False)


def build_shrub_kit():
    """Build shrub_kit.glb containing Shrub_01, Shrub_02, Shrub_03 grounded at Z=0."""
    reset_scene()
    mat_shrub = make_pbr_material(
        "mat_shrub_leaves",
        "shrub_leaves.png",
        roughness_val=0.88,
        alpha_cutout=True,
        double_sided=True,
    )
    build_single_shrub("Shrub_01", (-1.5, 0.0, 0.0), width=0.78, height=0.58, seed=601, mat_shrub=mat_shrub)
    build_single_shrub("Shrub_02", (0.0, 0.0, 0.0),  width=1.08, height=0.66, seed=602, mat_shrub=mat_shrub)
    build_single_shrub("Shrub_03", (1.5, 0.0, 0.0),  width=0.92, height=0.78, seed=603, mat_shrub=mat_shrub)
    export_current_scene_glb("shrub_kit.glb")


if __name__ == "__main__":
    build_willow("left")
    build_willow("right")
    build_bamboo_cluster()
    build_cliff_kit()
    build_shrub_kit()
    print("All 5 GLB assets built successfully.")
