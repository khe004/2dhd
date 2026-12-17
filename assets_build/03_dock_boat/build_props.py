"""Build prop_crate.glb, prop_barrel.glb, and prop_fence_seg.glb in headless Blender 5.3."""

import math
import os
import sys
import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common_materials import (
    EXPORTS_DIR,
    add_box_uv,
    add_cylinder_uv,
    clear_scene,
    export_glb,
    finalize_bmesh_object,
    make_pbr_material,
)


def build_prop_crate():
    """Build ~0.50m wooden crate grounded at Z=0 with recessed planks, corner battens, and hemp rope."""
    clear_scene()
    mat_crate = make_pbr_material(
        "mat_prop_crate",
        "crate_wood_albedo.png",
        "crate_wood_normal.png",
        "crate_wood_roughness.png",
    )
    mat_rope = make_pbr_material(
        "mat_rope_hemp",
        "rope_hemp_albedo.png",
        "rope_hemp_normal.png",
        "rope_hemp_roughness.png",
    )

    bm = bmesh.new()
    # Center at (0, 0, 0.25), outer bounds X,Y in [-0.25, 0.25], Z in [0.0, 0.50]
    # Recessed inner crate core (0.44m cube) -> leaves 3cm deep recess behind corner battens
    add_box_uv(bm, (0.0, 0.0, 0.25), (0.444, 0.444, 0.444), uv_rect=(0.0, 0.47, 1.0, 0.98), bevel_width=0.002)

    # 4 vertical corner posts (Z in [0.0, 0.50])
    off = 0.222
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box_uv(
                bm,
                (sx * off, sy * off, 0.25),
                (0.056, 0.056, 0.50),
                uv_rect=(0.0, 0.02, 1.0, 0.42),
                bevel_width=0.004,
            )

    # Top & bottom perimeter rim battens (4 along X, 4 along Y)
    for zc in (0.026, 0.474):
        for sy in (-1, 1):
            add_box_uv(
                bm,
                (0.0, sy * off, zc),
                (0.392, 0.052, 0.052),
                uv_rect=(0.0, 0.02, 1.0, 0.42),
                bevel_width=0.004,
            )
        for sx in (-1, 1):
            add_box_uv(
                bm,
                (sx * off, 0.0, zc),
                (0.052, 0.392, 0.052),
                uv_rect=(0.0, 0.02, 1.0, 0.42),
                bevel_width=0.004,
            )

    # Diagonal cross brace battens on all 4 vertical sides
    diag_len = 0.485
    for sy in (-1, 1):
        add_box_uv(
            bm,
            (0.0, sy * 0.230, 0.25),
            (diag_len, 0.024, 0.044),
            uv_rect=(0.0, 0.02, 1.0, 0.42),
            bevel_width=0.003,
            rot_euler=(0.0, math.radians(45.0 * sy), 0.0),
        )
    for sx in (-1, 1):
        add_box_uv(
            bm,
            (sx * 0.230, 0.0, 0.25),
            (0.024, diag_len, 0.044),
            uv_rect=(0.0, 0.02, 1.0, 0.42),
            bevel_width=0.003,
            rot_euler=(math.radians(-45.0 * sx), 0.0, 0.0),
        )

    # Top & bottom lid recessed plank slats (for crisp top-down detail)
    for idx, py in enumerate((-0.125, 0.0, 0.125)):
        add_box_uv(
            bm,
            (0.0, py, 0.480),
            (0.39, 0.112, 0.020),
            uv_rect=(0.0, 0.48 + (idx % 2) * 0.12, 1.0, 0.96),
            bevel_width=0.002,
        )

    finalize_bmesh_object("PropCrate", bm, [mat_crate])

    # Hemp rope band strapped around crate + top tie loop
    bm_rope = bmesh.new()
    # Vertical rope strap loop around X=0 plane (tightly hugging outer battens at 0.254)
    strap_segs = [
        ((0.0, 0.0, 0.496), (0.022, 0.514, 0.016)),   # top
        ((0.0, -0.252, 0.25), (0.022, 0.016, 0.500)), # front (-Y)
        ((0.0, 0.252, 0.25), (0.022, 0.016, 0.500)),  # back (+Y)
        ((0.0, 0.0, 0.008), (0.022, 0.514, 0.014)),   # bottom (sits >= 0.001 so Z_min stays 0.0!)
    ]
    for pos, size in strap_segs:
        add_box_uv(bm_rope, pos, size, uv_rect=(0.0, 0.0, 1.0, 1.0), bevel_width=0.003, uv_scale=(2.0, 1.0))
    # Horizontal mid belly rope band
    for pos, size in [
        ((0.0, -0.251, 0.25), (0.508, 0.015, 0.022)),
        ((0.0, 0.251, 0.25), (0.508, 0.015, 0.022)),
        ((-0.251, 0.0, 0.25), (0.015, 0.508, 0.022)),
        ((0.251, 0.0, 0.25), (0.015, 0.508, 0.022)),
    ]:
        add_box_uv(bm_rope, pos, size, uv_rect=(0.0, 0.0, 1.0, 1.0), bevel_width=0.003, uv_scale=(2.0, 1.0))
    # Rope knot on front-top edge
    add_cylinder_uv(bm_rope, (0.0, 0.0, 0.504), 0.026, 0.022, 0.018, segments=8)
    finalize_bmesh_object("PropCrateRope", bm_rope, [mat_rope], smooth_angle_deg=45)

    export_glb(os.path.join(EXPORTS_DIR, "prop_crate.glb"))


def barrel_radius(z, h=0.46, r_max=0.22, r_end=0.180):
    t = (z / h) * 2.0 - 1.0  # -1..1
    return r_end + (r_max - r_end) * (1.0 - t * t)


def build_prop_barrel():
    """Build curved stave oak barrel (h=0.46m, r=0.22m, Z=0..0.46) with 2 iron hoops & wood lid."""
    clear_scene()
    mat_barrel = make_pbr_material(
        "mat_prop_barrel",
        "barrel_oak_albedo.png",
        "barrel_oak_normal.png",
        "barrel_oak_roughness.png",
    )
    mat_iron = make_pbr_material(
        "mat_iron_hoop",
        "iron_hoop_albedo.png",
        "iron_hoop_normal.png",
        "iron_hoop_roughness.png",
        metallic=0.85,
    )

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    h = 0.46
    segs = 16
    # Profile rings (z, radius, v_uv) including recessed bottom & recessed top lid with chime rim
    r_top_out = barrel_radius(h)
    r_top_in = r_top_out - 0.020
    r_bot_out = barrel_radius(0.0)
    r_bot_in = r_bot_out - 0.020

    profile = [
        (0.028, 0.0, 0.04),          # bottom center
        (0.028, r_bot_in, 0.06),     # bottom inner chime
        (0.000, r_bot_in, 0.03),     # bottom lip inner
        (0.000, r_bot_out, 0.02),    # bottom lip outer (Z = 0.0!)
        (0.075, barrel_radius(0.075), 0.18),
        (0.155, barrel_radius(0.155), 0.34),
        (0.230, barrel_radius(0.230), 0.50),  # belly r=0.22m
        (0.305, barrel_radius(0.305), 0.66),
        (0.385, barrel_radius(0.385), 0.82),
        (0.460, r_top_out, 0.98),    # top lip outer
        (0.460, r_top_in, 0.95),     # top lip inner
        (0.432, r_top_in, 0.90),     # recessed top lid rim
        (0.432, 0.0, 0.92),          # top lid center
    ]

    rings = []
    for pz, pr, pv in profile:
        if pr == 0.0:
            v = bm.verts.new((0.0, 0.0, pz))
            rings.append(([v], pv, True))
        else:
            ring = []
            for j in range(segs):
                ang = (j / float(segs)) * 2.0 * math.pi
                ring.append(bm.verts.new((math.cos(ang) * pr, math.sin(ang) * pr, pz)))
            rings.append((ring, pv, False))

    for i in range(len(rings) - 1):
        r0, v0, c0 = rings[i]
        r1, v1, c1 = rings[i + 1]
        if c0 and not c1:
            vc = r0[0]
            for j in range(segs):
                jn = (j + 1) % segs
                f = bm.faces.new((vc, r1[jn], r1[j]))
                for loop in f.loops:
                    co = loop.vert.co
                    loop[uv_layer].uv = (0.5 + co.x / (2.0 * max(0.05, r_bot_in)), 0.5 + co.y / (2.0 * max(0.05, r_bot_in)))
        elif not c0 and c1:
            vc = r1[0]
            for j in range(segs):
                jn = (j + 1) % segs
                f = bm.faces.new((r0[j], r0[jn], vc))
                for loop in f.loops:
                    co = loop.vert.co
                    loop[uv_layer].uv = (0.5 + co.x / (2.0 * max(0.05, r_top_in)), 0.5 + co.y / (2.0 * max(0.05, r_top_in)))
        else:
            for j in range(segs):
                jn = (j + 1) % segs
                f = bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
                u0, u1 = j / float(segs), (j + 1) / float(segs)
                for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                    loop[uv_layer].uv = uv

    # Small wooden bung / stopper on top lid
    add_cylinder_uv(bm, (0.06, -0.04, 0.438), 0.017, 0.015, 0.016, segments=8, uv_rect=(0.1, 0.3, 0.3, 0.6))
    finalize_bmesh_object("PropBarrelBody", bm, [mat_barrel], smooth_angle_deg=42)

    # 2 Forged Iron Hoops (around z=0.115 and z=0.345)
    bm_hoop = bmesh.new()
    uv_h = bm_hoop.loops.layers.uv.verify()
    for hz in (0.115, 0.345):
        z0 = hz - 0.018
        z1 = hz + 0.018
        r0_in = barrel_radius(z0) - 0.002
        r1_in = barrel_radius(z1) - 0.002
        r0_out = r0_in + 0.009
        r1_out = r1_in + 0.009

        h_prof = [
            (z0, r0_in, 0.05),
            (z0, r0_out, 0.10),
            (z1, r1_out, 0.90),
            (z1, r1_in, 0.95),
        ]
        hrings = []
        for pz, pr, pv in h_prof:
            ring = []
            for j in range(segs):
                ang = (j / float(segs)) * 2.0 * math.pi
                ring.append(bm_hoop.verts.new((math.cos(ang) * pr, math.sin(ang) * pr, pz)))
            hrings.append((ring, pv))
        for k in range(4):
            kn = (k + 1) % 4
            ra, va = hrings[k]
            rb, vb = hrings[kn]
            for j in range(segs):
                jn = (j + 1) % segs
                f = bm_hoop.faces.new((ra[j], ra[jn], rb[jn], rb[j]))
                u0, u1 = (j / float(segs)) * 2.0, ((j + 1) / float(segs)) * 2.0
                for loop, uv in zip(f.loops, [(u0, va), (u1, va), (u1, vb), (u0, vb)]):
                    loop[uv_h].uv = uv

    finalize_bmesh_object("PropBarrelHoops", bm_hoop, [mat_iron], smooth_angle_deg=42)
    export_glb(os.path.join(EXPORTS_DIR, "prop_barrel.glb"))


def build_prop_fence_seg():
    """Build 1.50m rustic wooden fence segment (X in [-0.75, 0.75], h=0.62m, Z_min=0.0)."""
    clear_scene()
    mat_fence = make_pbr_material(
        "mat_prop_fence",
        "fence_wood_albedo.png",
        "fence_wood_normal.png",
        "fence_wood_roughness.png",
    )
    mat_rope = make_pbr_material(
        "mat_rope_hemp",
        "rope_hemp_albedo.png",
        "rope_hemp_normal.png",
        "rope_hemp_roughness.png",
    )

    bm = bmesh.new()
    # 3 rustic timber posts (varying slightly in height 0.58..0.62m and organic tilt)
    posts = [
        (-0.68, 0.0, 0.60, (0.015, -0.02, 0.06)),
        (0.00, 0.012, 0.62, (-0.012, 0.018, -0.08)),
        (0.68, -0.008, 0.58, (0.010, 0.022, 0.04)),
    ]
    for px, py, ph, rot in posts:
        # Main vertical split post grounded cleanly at z=0.0 (no Z tilt drop below 0!)
        # Keep bottom face firmly at Z=0 by placing vertical cylinder from 0..ph and small bevel cap
        add_cylinder_uv(
            bm,
            (px, py, ph * 0.5 - 0.02),
            0.044,
            0.038,
            ph - 0.04,
            segments=7,
            uv_rect=(0.0, 0.0, 1.0, 0.92),
        )
        # Tapered weathered top tip
        add_cylinder_uv(
            bm,
            (px, py, ph - 0.02),
            0.038,
            0.018,
            0.04,
            segments=7,
            uv_rect=(0.0, 0.72, 1.0, 1.0),
        )

    # 2 rustic horizontal split timber rails spanning 1.50m (X in [-0.75, 0.75])
    # Slightly staggered organic heights & subtle yaw/roll for countryside feel
    add_box_uv(
        bm,
        (0.0, 0.028, 0.44),
        (1.50, 0.044, 0.062),
        uv_rect=(0.0, 0.25, 1.0, 0.95),
        bevel_width=0.005,
        rot_euler=(0.02, math.radians(-1.1), 0.0),
        uv_scale=(2.0, 1.0),
    )
    add_box_uv(
        bm,
        (0.0, 0.024, 0.21),
        (1.50, 0.046, 0.064),
        uv_rect=(0.0, 0.25, 1.0, 0.95),
        bevel_width=0.005,
        rot_euler=(-0.02, math.radians(0.9), 0.0),
        uv_scale=(2.0, 1.0),
    )
    finalize_bmesh_object("PropFenceWood", bm, [mat_fence], smooth_angle_deg=42)

    # Hemp rope lashings tying rails to the 3 posts (criss-cross wrapped cordage)
    bm_rope = bmesh.new()
    for px, py, _, _ in posts:
        for rz in (0.21, 0.44):
            for tilt in (-22.0, 22.0):
                add_box_uv(
                    bm_rope,
                    (px, py + 0.014, rz),
                    (0.092, 0.088, 0.022),
                    uv_rect=(0.0, 0.0, 1.0, 1.0),
                    bevel_width=0.004,
                    rot_euler=(math.radians(tilt), math.radians(tilt * 0.6), 0.0),
                    uv_scale=(2.0, 1.0),
                )
    finalize_bmesh_object("PropFenceLashings", bm_rope, [mat_rope], smooth_angle_deg=45)

    export_glb(os.path.join(EXPORTS_DIR, "prop_fence_seg.glb"))


if __name__ == "__main__":
    build_prop_crate()
    build_prop_barrel()
    build_prop_fence_seg()
