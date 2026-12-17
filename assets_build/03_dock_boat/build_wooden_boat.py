"""Build wooden_boat.glb in headless Blender 5.3 strictly matching parts.json."""

import math
import os
import sys
import bmesh
import bpy
from mathutils import Matrix, Vector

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

HALF_LEN = 1.275  # total length 2.55m along Blender Y (engine Z)


def boat_envelope(y):
    """Return (top_half_w, bot_half_w, keel_z, gunwale_z) at longitudinal station y."""
    t = max(-1.0, min(1.0, y / HALF_LEN))
    at = abs(t)
    top_hw = 0.105 + 0.365 * ((1.0 - t * t) ** 0.78)   # max beam = 0.94m at t=0
    bot_hw = 0.045 + 0.255 * ((1.0 - t * t) ** 0.85)
    keel_z = -0.10 + 0.195 * (at ** 2.35)               # keel -0.10m midships, rises at bow/stern
    gun_z = 0.255 + 0.165 * (at ** 2.15)                # gunwale 0.255m midships, 0.42m at bow/stern
    return top_hw, bot_hw, keel_z, gun_z


def hull_profile_pts(y, inset=0.0):
    """7-point cross-section from port sheer -> port bilge -> keel -> stbd bilge -> stbd sheer."""
    tw, bw, kz, gz = boat_envelope(y)
    tw_i = max(0.02, tw - inset)
    bw_i = max(0.01, bw - inset * 0.85)
    kz_i = kz + inset * 0.95
    gz_i = gz - inset * 0.15
    mid_z = kz_i + (gz_i - kz_i) * 0.36
    mid_w = bw_i + (tw_i - bw_i) * 0.56
    return [
        Vector((-tw_i, y, gz_i)),
        Vector((-mid_w, y, mid_z)),
        Vector((-bw_i, y, kz_i + 0.025)),
        Vector((0.0, y, kz_i)),
        Vector((bw_i, y, kz_i + 0.025)),
        Vector((mid_w, y, mid_z)),
        Vector((tw_i, y, gz_i)),
    ]


def hull_uv_v(z, is_outer=True):
    """Map hull vertex height into boat_wood_albedo.png bands (waterline wet vs dry planks)."""
    if is_outer and z < 0.045:
        # Wet waterline band V in [0.02, 0.24]
        t = max(0.0, min(1.0, (z + 0.10) / 0.145))
        return 0.02 + t * 0.22
    # Dry hull strake planks V in [0.27, 0.66]
    t = max(0.0, min(1.0, (z - 0.045) / 0.375))
    return 0.27 + t * 0.39


def build_boat_hull(bm):
    """Build closed thick double-curved hull shell with outer, inner, and sheer rim faces."""
    uv_layer = bm.loops.layers.uv.verify()
    n_stations = 20
    ys = [-HALF_LEN + (2.0 * HALF_LEN) * i / float(n_stations) for i in range(n_stations + 1)]
    thickness = 0.028

    outer_rings = []
    inner_rings = []
    for y in ys:
        o_pts = hull_profile_pts(y, inset=0.0)
        i_pts = hull_profile_pts(y, inset=thickness)
        outer_rings.append([bm.verts.new(p) for p in o_pts])
        inner_rings.append([bm.verts.new(p) for p in i_pts])

    n_prof = len(outer_rings[0])  # 7

    def add_quad_uv(v0, v1, v2, v3, uvs):
        f = bm.faces.new((v0, v1, v2, v3))
        for loop, uv in zip(f.loops, uvs):
            loop[uv_layer].uv = uv

    for i in range(n_stations):
        u0 = (ys[i] + HALF_LEN) * 0.85
        u1 = (ys[i + 1] + HALF_LEN) * 0.85
        o0, o1 = outer_rings[i], outer_rings[i + 1]
        n0, n1 = inner_rings[i], inner_rings[i + 1]

        for j in range(n_prof - 1):
            # Outer hull strake (outward normal)
            va0 = hull_uv_v(o0[j].co.z, True)
            va1 = hull_uv_v(o0[j + 1].co.z, True)
            vb0 = hull_uv_v(o1[j].co.z, True)
            vb1 = hull_uv_v(o1[j + 1].co.z, True)
            add_quad_uv(o0[j], o0[j + 1], o1[j + 1], o1[j], [(u0, va0), (u0, va1), (u1, vb1), (u1, vb0)])

            # Inner hull planking (inward normal)
            iva0 = hull_uv_v(n0[j].co.z, False)
            iva1 = hull_uv_v(n0[j + 1].co.z, False)
            ivb0 = hull_uv_v(n1[j].co.z, False)
            ivb1 = hull_uv_v(n1[j + 1].co.z, False)
            add_quad_uv(n0[j + 1], n0[j], n1[j], n1[j + 1], [(u0, iva1), (u0, iva0), (u1, ivb0), (u1, ivb1)])

        # Port & starboard gunwale thickness top edge
        add_quad_uv(o0[0], o1[0], n1[0], n0[0], [(u0, 0.72), (u1, 0.72), (u1, 0.82), (u0, 0.82)])
        add_quad_uv(n0[-1], n1[-1], o1[-1], o0[-1], [(u0, 0.72), (u1, 0.72), (u1, 0.82), (u0, 0.82)])

    # Cap bow (y = -HALF_LEN) and stern (y = +HALF_LEN) transom faces cleanly
    for end_idx, flip in ((0, False), (n_stations, True)):
        orng = outer_rings[end_idx]
        irng = inner_rings[end_idx]
        for j in range(n_prof - 1):
            quad = (orng[j], irng[j], irng[j + 1], orng[j + 1])
            if flip:
                quad = (orng[j + 1], irng[j + 1], irng[j], orng[j])
            add_quad_uv(*quad, [(0.1, 0.72), (0.1, 0.82), (0.3, 0.82), (0.3, 0.72)])


def add_gunwale_rails(bm):
    """Add thick sculpted dark-oak gunwale molding strips along port & starboard sheer."""
    uv_layer = bm.loops.layers.uv.verify()
    n_seg = 20
    ys = [-HALF_LEN + (2.0 * HALF_LEN) * i / float(n_seg) for i in range(n_seg + 1)]

    for side in (-1.0, 1.0):
        rings = []
        for y in ys:
            tw, _, _, gz = boat_envelope(y)
            cx = side * (tw - 0.010)
            cz = gz + 0.006
            # Rectangular beveled gunwale section (w=0.050, h=0.036)
            hw, hh = 0.025, 0.018
            pts = [
                Vector((cx - hw, y, cz - hh)),
                Vector((cx + hw, y, cz - hh)),
                Vector((cx + hw, y, cz + hh)),
                Vector((cx - hw, y, cz + hh)),
            ]
            rings.append([bm.verts.new(p) for p in pts])

        for i in range(n_seg):
            r0, r1 = rings[i], rings[i + 1]
            u0, u1 = (ys[i] + HALF_LEN) * 0.9, (ys[i + 1] + HALF_LEN) * 0.9
            for j in range(4):
                jn = (j + 1) % 4
                f = bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
                for loop, uv in zip(f.loops, [(u0, 0.70), (u0, 0.83), (u1, 0.83), (u1, 0.70)]):
                    loop[uv_layer].uv = uv
        # Cap ends
        f_start = bm.faces.new((rings[0][3], rings[0][2], rings[0][1], rings[0][0]))
        f_end = bm.faces.new((rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3]))
        for f in (f_start, f_end):
            for loop in f.loops:
                loop[uv_layer].uv = (0.5, 0.76)


def add_interior_ribs(bm):
    """Add 7 curved U-shaped interior timber ribs hugging the inner hull."""
    uv_layer = bm.loops.layers.uv.verify()
    rib_ys = [-0.81, -0.54, -0.27, 0.0, 0.27, 0.54, 0.81]
    rib_w = 0.028  # along Y
    rib_thick = 0.024  # inward

    for ry in rib_ys:
        pts_out = hull_profile_pts(ry, inset=0.026)
        pts_in = hull_profile_pts(ry, inset=0.026 + rib_thick)
        # Trim top rib tips slightly below gunwale
        pts_out[0].z -= 0.025
        pts_out[-1].z -= 0.025
        pts_in[0].z -= 0.025
        pts_in[-1].z -= 0.025

        rings_f = []
        rings_b = []
        for po, pi in zip(pts_out, pts_in):
            # 4 corners of rib cross-section at station j
            f_out = bm.verts.new(po + Vector((0, -rib_w * 0.5, 0)))
            f_in = bm.verts.new(pi + Vector((0, -rib_w * 0.5, 0)))
            b_in = bm.verts.new(pi + Vector((0, rib_w * 0.5, 0)))
            b_out = bm.verts.new(po + Vector((0, rib_w * 0.5, 0)))
            rings_f.append((f_out, f_in, b_in, b_out))
            rings_b.append((f_out, f_in, b_in, b_out))

        for j in range(len(rings_f) - 1):
            a = rings_f[j]
            b = rings_f[j + 1]
            for k in range(4):
                kn = (k + 1) % 4
                f = bm.faces.new((a[k], a[kn], b[kn], b[k]))
                for loop in f.loops:
                    loop[uv_layer].uv = (0.35 + j * 0.08, 0.75)
        # Cap rib ends
        for end_ring, rev in ((rings_f[0], True), (rings_f[-1], False)):
            verts = list(reversed(end_ring)) if rev else list(end_ring)
            f = bm.faces.new(verts)
            for loop in f.loops:
                loop[uv_layer].uv = (0.5, 0.76)


def add_floor_planks_and_thwarts(bm):
    """Add 5 slatted floorboard planks, bow/stern foredecks, mooring cleat, and 3 thwarts."""
    # Bottom floorboard planks (y in [-0.88, 0.88], resting above ribs)
    plank_offsets = [-0.14, -0.07, 0.0, 0.07, 0.14]
    for idx, px in enumerate(plank_offsets):
        # Outer planks shorter so they fit cleanly inside tapered hull
        len_y = 1.72 if abs(px) < 0.05 else (1.52 if abs(px) < 0.10 else 1.24)
        add_box_uv(
            bm,
            (px, 0.0, -0.025),
            (0.058, len_y, 0.018),
            uv_rect=(0.0, 0.30, 1.0, 0.64),
            bevel_width=0.002,
            uv_scale=(1.4, 1.0),
        )

    # 3 Cross Thwarts (benches) at y = -0.54, 0.0, +0.54
    for ty in (-0.54, 0.0, 0.54):
        tw, _, _, gz = boat_envelope(ty)
        # Thwart sits ~0.075m below gunwale inside hull
        tz = gz - 0.075
        span_x = (tw - 0.065) * 2.0
        add_box_uv(
            bm,
            (0.0, ty, tz),
            (span_x, 0.17, 0.028),
            uv_rect=(0.0, 0.86, 1.0, 0.98),
            bevel_width=0.003,
            uv_scale=(1.0, 1.0),
        )
        # Small knee support blocks under thwart ends
        for sx in (-1.0, 1.0):
            add_box_uv(
                bm,
                (sx * (span_x * 0.5 - 0.025), ty, tz - 0.024),
                (0.045, 0.08, 0.032),
                uv_rect=(0.0, 0.70, 1.0, 0.83),
                bevel_width=0.002,
            )

    # Small tapered bow & stern foredecks conforming smoothly to hull profile
    uv_layer = bm.loops.layers.uv.verify()
    for sign_y in (-1.0, 1.0):
        y_outer = sign_y * 1.245
        y_inner = sign_y * 0.945
        tw_out, _, _, gz_out = boat_envelope(y_outer)
        tw_in, _, _, gz_in = boat_envelope(y_inner)
        w_out = max(0.05, tw_out - 0.024)
        w_in = max(0.08, tw_in - 0.032)
        z_top_o, z_bot_o = gz_out - 0.028, gz_out - 0.052
        z_top_i, z_bot_i = gz_in - 0.036, gz_in - 0.060

        # Build trapezoidal slab with 8 verts
        pts = [
            Vector((-w_out, y_outer, z_bot_o)),
            Vector((w_out, y_outer, z_bot_o)),
            Vector((w_in, y_inner, z_bot_i)),
            Vector((-w_in, y_inner, z_bot_i)),
            Vector((-w_out, y_outer, z_top_o)),
            Vector((w_out, y_outer, z_top_o)),
            Vector((w_in, y_inner, z_top_i)),
            Vector((-w_in, y_inner, z_top_i)),
        ]
        vs = [bm.verts.new(p) for p in pts]
        deck_faces = [
            (vs[4], vs[5], vs[6], vs[7]),  # top
            (vs[3], vs[2], vs[1], vs[0]),  # bottom
            (vs[0], vs[1], vs[5], vs[4]),  # outer end
            (vs[2], vs[3], vs[7], vs[6]),  # inner lip
            (vs[3], vs[0], vs[4], vs[7]),  # port
            (vs[1], vs[2], vs[6], vs[5]),  # stbd
        ]
        for fverts in deck_faces:
            f = bm.faces.new(fverts)
            for loop in f.loops:
                co = loop.vert.co
                loop[uv_layer].uv = (co.x * 1.6 + 0.5, 0.70 + ((co.y + HALF_LEN) * 0.05) % 0.12)

    # Bow mooring post / cleat at y = -1.06
    _, _, _, bow_gz = boat_envelope(-1.06)
    add_cylinder_uv(
        bm,
        (0.0, -1.06, bow_gz + 0.01),
        0.024,
        0.020,
        0.11,
        segments=8,
        uv_rect=(0.0, 0.70, 1.0, 0.83),
    )


def add_wooden_oar(bm):
    """Add a sculpted wooden oar resting diagonally across the thwarts."""
    # Center of oar resting slanted across thwarts
    oar_center = Vector((0.12, 0.08, 0.245))
    # Rotate almost horizontal along Y with slight pitch and yaw
    rot = (math.radians(84.5), math.radians(4.0), math.radians(-8.5))

    # Build oar in local space along Z first, then transform cleanly
    bm_tmp = bmesh.new()
    # Shaft (length 1.48m, z in [-0.74, 0.74])
    add_cylinder_uv(bm_tmp, (0, 0, -0.10), 0.017, 0.019, 1.42, segments=8, uv_rect=(0.0, 0.86, 1.0, 0.98))
    # Handle grip swell at top (z = -0.82)
    add_cylinder_uv(bm_tmp, (0, 0, -0.84), 0.022, 0.017, 0.14, segments=8, uv_rect=(0.0, 0.70, 1.0, 0.83))
    # Collar band
    add_cylinder_uv(bm_tmp, (0, 0, 0.56), 0.023, 0.023, 0.045, segments=8, uv_rect=(0.0, 0.70, 1.0, 0.83))
    # Tapered paddle blade (z in [0.58, 1.06])
    add_box_uv(
        bm_tmp,
        (0, 0, 0.84),
        (0.115, 0.016, 0.48),
        uv_rect=(0.0, 0.86, 1.0, 0.98),
        bevel_width=0.004,
    )

    from mathutils import Euler
    xform = Matrix.Translation(oar_center) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(bm_tmp, matrix=xform, verts=bm_tmp.verts[:])

    # Merge into main boat bmesh preserving UVs
    uv_src = bm_tmp.loops.layers.uv.verify()
    uv_dst = bm.loops.layers.uv.verify()
    vmap = {v: bm.verts.new(v.co) for v in bm_tmp.verts}
    for f in bm_tmp.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        for l_src, l_dst in zip(f.loops, nf.loops):
            l_dst[uv_dst].uv = l_src[uv_src].uv
    bm_tmp.free()


def add_bow_coiled_rope(bm):
    """Add a neat helical coiled hemp rope on the bow foredeck (y = -1.04)."""
    uv_layer = bm.loops.layers.uv.verify()
    _, _, _, gz = boat_envelope(-1.04)
    cx, cy, cz = 0.0, -1.00, gz - 0.022
    turns = 3.2
    seg_u = 16
    seg_v = 6
    steps = int(turns * seg_u)
    tube_r = 0.010

    ring_verts = []
    for i in range(steps + 1):
        t = i / float(steps)
        ang = t * turns * 2.0 * math.pi
        # Flat spiral coil on foredeck (r expands outward)
        r = 0.032 + t * 0.052
        px = cx + math.cos(ang) * r
        py = cy + math.sin(ang) * r
        pz = cz + tube_r
        radial = Vector((math.cos(ang), math.sin(ang), 0.0))
        up = Vector((0.0, 0.0, 1.0))
        ring = []
        for j in range(seg_v):
            phi = (j / float(seg_v)) * 2.0 * math.pi
            pt = Vector((px, py, pz)) + (radial * math.cos(phi) + up * math.sin(phi)) * tube_r
            ring.append(bm.verts.new(pt))
        ring_verts.append((ring, t))

    for i in range(steps):
        r0, t0 = ring_verts[i]
        r1, t1 = ring_verts[i + 1]
        for j in range(seg_v):
            jn = (j + 1) % seg_v
            f = bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
            u0, u1 = t0 * 6.0, t1 * 6.0
            v0, v1 = j / float(seg_v), (j + 1) / float(seg_v)
            for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_layer].uv = uv


def build_wooden_boat():
    clear_scene()
    mat_boat = make_pbr_material(
        "mat_boat_wood",
        "boat_wood_albedo.png",
        "boat_wood_normal.png",
        "boat_wood_roughness.png",
    )
    mat_rope = make_pbr_material(
        "mat_rope_hemp",
        "rope_hemp_albedo.png",
        "rope_hemp_normal.png",
        "rope_hemp_roughness.png",
    )

    bm_boat = bmesh.new()
    build_boat_hull(bm_boat)
    add_gunwale_rails(bm_boat)
    add_interior_ribs(bm_boat)
    add_floor_planks_and_thwarts(bm_boat)
    add_wooden_oar(bm_boat)
    finalize_bmesh_object("WoodenBoat", bm_boat, [mat_boat], smooth_angle_deg=44)

    bm_rope = bmesh.new()
    add_bow_coiled_rope(bm_rope)
    finalize_bmesh_object("BoatCoiledRope", bm_rope, [mat_rope], smooth_angle_deg=55)

    out_path = os.path.join(EXPORTS_DIR, "wooden_boat.glb")
    export_glb(out_path)


if __name__ == "__main__":
    build_wooden_boat()
