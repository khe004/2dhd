"""Build waterside_dock_pier.glb in headless Blender 5.3 strictly matching parts.json."""

import math
import os
import random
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

# Origin of waterside_dock_pier in engine world space: (4.20, 0.0, 1.40)
WORLD_ORIGIN = (4.20, 0.0, 1.40)


def w2b(wx, wy, wz):
    """Convert engine world coords -> Blender local coords for waterside_dock_pier."""
    return Vector((wx - WORLD_ORIGIN[0], WORLD_ORIGIN[2] - wz, wy - WORLD_ORIGIN[1]))


def plank_band_uv(band_idx):
    """Select one of the 8 horizontal plank strips in dock_plank_albedo.png."""
    v0 = band_idx / 8.0 + 0.008
    v1 = (band_idx + 1) / 8.0 - 0.008
    return (0.0, v0, 1.0, v1)


def add_deck_plank_strip(bm, wx0, wx1, wz0, wz1, top_wy, thickness=0.052, gap_z=0.014, rng=None):
    """Populate a rectangular deck region with individual beveled planks running along X."""
    if rng is None:
        rng = random.Random(42)
    z_span = wz1 - wz0
    # Target plank width ~0.165m including gap
    count = max(1, int(round(z_span / 0.168)))
    pitch = z_span / count
    plank_d = max(0.06, pitch - gap_z)
    length_x = wx1 - wx0
    cx = 0.5 * (wx0 + wx1)

    for i in range(count):
        cz = wz0 + (i + 0.5) * pitch
        jitter_y = rng.uniform(-0.0025, 0.0025)
        band = rng.randint(0, 7)
        center_b = w2b(cx, top_wy + jitter_y - thickness * 0.5, cz)
        # Bevel 0.004m keeps edges crisp while catching highlights
        add_box_uv(
            bm,
            center_b,
            (length_x - 0.006, plank_d, thickness),
            uv_rect=plank_band_uv(band),
            bevel_width=0.004,
            uv_scale=(max(1.0, length_x * 0.65), 1.0),
        )


def add_carved_post(bm_rail, bm_dark, pos_w, height=0.64, yaw=0.0):
    """Build a single mortise-tenon structural post with carved cap collar & stepped finial."""
    bp = w2b(pos_w[0], pos_w[1], pos_w[2])
    post_h = height + 0.065
    add_box_uv(
        bm_dark,
        bp + Vector((0, 0, post_h * 0.5)),
        (0.094, 0.094, post_h),
        uv_rect=(0.0, 0.72, 1.0, 0.98),
        bevel_width=0.005,
        rot_euler=(0.0, 0.0, yaw),
    )
    # Carved cap collar + stepped finial
    add_box_uv(
        bm_rail,
        bp + Vector((0, 0, post_h + 0.018)),
        (0.112, 0.112, 0.036),
        uv_rect=(0.0, 0.0, 1.0, 1.0),
        bevel_width=0.006,
        rot_euler=(0.0, 0.0, yaw),
    )
    add_box_uv(
        bm_dark,
        bp + Vector((0, 0, post_h + 0.046)),
        (0.072, 0.072, 0.024),
        uv_rect=(0.0, 0.74, 1.0, 0.96),
        bevel_width=0.006,
        rot_euler=(0.0, 0.0, yaw),
    )


def add_railing_run(bm_rail, bm_dark, p0_w, p1_w, bay_posts, height=0.64, skip_posts=()):
    """Build mortise-tenon Chinese timber balustrade from p0_w to p1_w in world coords."""
    p0 = Vector(p0_w)
    p1 = Vector(p1_w)
    delta = p1 - p0
    length = delta.length
    if length < 0.1:
        return
    # Yaw in Blender XY plane (world XZ -> Blender X, -Z)
    b0 = w2b(p0.x, p0.y, p0.z)
    b1 = w2b(p1.x, p1.y, p1.z)
    b_dir = b1 - b0
    yaw = math.atan2(b_dir.y, b_dir.x)  # angle from +X in Blender XY
    b_mid = 0.5 * (b0 + b1)

    # Top handrail (overhangs posts slightly with beveled profile)
    add_box_uv(
        bm_rail,
        b_mid + Vector((0, 0, height - 0.032)),
        (length + 0.08, 0.086, 0.062),
        uv_rect=(0.0, 0.0, 1.0, 1.0),
        bevel_width=0.006,
        rot_euler=(0.0, 0.0, yaw),
        uv_scale=(max(1.0, length * 1.2), 1.0),
    )
    # Bottom rail (elevated slightly above deck for drainage)
    add_box_uv(
        bm_rail,
        b_mid + Vector((0, 0, 0.115)),
        (length, 0.056, 0.048),
        uv_rect=(0.0, 0.0, 1.0, 1.0),
        bevel_width=0.004,
        rot_euler=(0.0, 0.0, yaw),
        uv_scale=(max(1.0, length * 1.2), 1.0),
    )

    # Intermediate balusters spaced ~0.22m
    baluster_count = max(2, int(round(length / 0.22)))
    for i in range(1, baluster_count):
        t = i / float(baluster_count)
        bp = b0.lerp(b1, t)
        # Skip if very close to a major post
        if any(abs(t - k / float(max(1, bay_posts - 1))) < 0.045 for k in range(bay_posts)):
            continue
        add_box_uv(
            bm_rail,
            bp + Vector((0, 0, 0.115 + (height - 0.06 - 0.115) * 0.5)),
            (0.036, 0.036, height - 0.17),
            uv_rect=(0.0, 0.0, 1.0, 1.0),
            bevel_width=0.0,
            rot_euler=(0.0, 0.0, yaw),
        )

    # Major structural posts with mortise collar & carved cap finial
    for k in range(bay_posts):
        if k in skip_posts:
            continue
        t = k / float(max(1, bay_posts - 1))
        pw = p0.lerp(p1, t)
        add_carved_post(bm_rail, bm_dark, pw, height=height, yaw=yaw)


def add_west_entry_threshold(bm_planks, bm_rail, bm_dark):
    """Add low wooden entry step & threshold sill at X in [1.14, 1.32], Z in [0.72, 1.72]."""
    # Outer low step tread bridging island cobble (Y=0.72) to deck edge (X=1.25, Y=0.75)
    for idx, (wx0, wx1, top_wy) in enumerate([
        (1.14, 1.195, 0.732),
        (1.197, 1.250, 0.742),
    ]):
        cx = 0.5 * (wx0 + wx1)
        w = wx1 - wx0
        thick = 0.034
        add_box_uv(
            bm_planks,
            w2b(cx, top_wy - thick * 0.5, 1.22),
            (w, 1.00, thick),
            uv_rect=plank_band_uv(idx * 2 + 1),
            bevel_width=0.004,
            uv_scale=(1.0, 1.4),
        )

    # Dark timber step stringers/bearers seated cleanly into cobble (Y=0.68..0.71)
    for sz in (0.78, 1.22, 1.66):
        add_box_uv(
            bm_dark,
            w2b(1.195, 0.695, sz),
            (0.11, 0.055, 0.034),
            uv_rect=(0.0, 0.72, 1.0, 0.98),
            bevel_width=0.003,
        )

    # Low beveled redwood threshold sill (门槛) cleanly atop deck edge X in [1.25, 1.32], Z in [0.72, 1.72]
    add_box_uv(
        bm_rail,
        w2b(1.285, 0.756, 1.22),
        (0.070, 1.00, 0.012),
        uv_rect=(0.0, 0.0, 1.0, 1.0),
        bevel_width=0.003,
        uv_scale=(1.0, 1.5),
    )


def add_rope_coil(bm, center, radius=0.075, tube_r=0.012, turns=3, seg_u=16, seg_v=6):
    """Add a helical coiled mooring rope around a bollard or deck."""
    uv_layer = bm.loops.layers.uv.verify()
    ring_verts = []
    steps = turns * seg_u
    for i in range(steps + 1):
        t = i / float(steps)
        ang = t * turns * 2.0 * math.pi
        z_off = t * (turns * tube_r * 1.85)
        cx = center[0] + math.cos(ang) * radius
        cy = center[1] + math.sin(ang) * radius
        cz = center[2] + z_off
        radial = Vector((math.cos(ang), math.sin(ang), 0.0))
        up = Vector((0.0, 0.0, 1.0))
        ring = []
        for j in range(seg_v):
            phi = (j / float(seg_v)) * 2.0 * math.pi
            pt = Vector((cx, cy, cz)) + (radial * math.cos(phi) + up * math.sin(phi)) * tube_r
            ring.append(bm.verts.new(pt))
        ring_verts.append((ring, t))

    for i in range(steps):
        r0, t0 = ring_verts[i]
        r1, t1 = ring_verts[i + 1]
        for j in range(seg_v):
            jn = (j + 1) % seg_v
            f = bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
            u0, u1 = t0 * turns * 2.0, t1 * turns * 2.0
            v0, v1 = j / float(seg_v), (j + 1) / float(seg_v)
            uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv


def build_pier_lantern(mat_redwood, mat_dark, mat_emissive):
    """Build ornate wooden-framed glowing floor lantern at world (5.96, 0.72, 5.14) -> local (1.76, -3.74, 0.72)."""
    bm = bmesh.new()
    # Slot 0: mat_redwood, Slot 1: mat_dark, Slot 2: mat_emissive
    # Plinth base (z = 0.0 .. 0.055)
    add_box_uv(bm, (0, 0, 0.022), (0.33, 0.33, 0.044), uv_rect=(0.0, 0.72, 1.0, 0.98), bevel_width=0.005, mat_index=1)
    add_box_uv(bm, (0, 0, 0.055), (0.27, 0.27, 0.022), uv_rect=(0.0, 0.0, 1.0, 1.0), bevel_width=0.003, mat_index=0)

    # 4 corner posts (z = 0.066 .. 0.346)
    corner_off = 0.112
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box_uv(
                bm,
                (sx * corner_off, sy * corner_off, 0.206),
                (0.032, 0.032, 0.28),
                uv_rect=(0.0, 0.0, 1.0, 1.0),
                bevel_width=0.003,
                mat_index=0,
            )

    # Carved fretwork lattice crossbars on all 4 sides
    for axis_rot in (0.0, math.pi * 0.5):
        for side in (-1, 1):
            # Horizontal top/mid/bottom lattice strips
            for lz in (0.082, 0.206, 0.330):
                px = 0.0 if axis_rot == 0.0 else side * corner_off
                py = side * corner_off if axis_rot == 0.0 else 0.0
                add_box_uv(
                    bm,
                    (px, py, lz),
                    (0.224, 0.022, 0.020),
                    uv_rect=(0.0, 0.0, 1.0, 1.0),
                    bevel_width=0.0,
                    rot_euler=(0.0, 0.0, axis_rot),
                    mat_index=0,
                )
            # 2 vertical slender mullions per face
            for moff in (-0.042, 0.042):
                px = moff if axis_rot == 0.0 else side * corner_off
                py = side * corner_off if axis_rot == 0.0 else moff
                add_box_uv(
                    bm,
                    (px, py, 0.206),
                    (0.015, 0.018, 0.24),
                    uv_rect=(0.0, 0.0, 1.0, 1.0),
                    bevel_width=0.0,
                    rot_euler=(0.0, 0.0, axis_rot),
                    mat_index=0,
                )

    # Emissive paper lantern core (inset cleanly behind lattice)
    add_box_uv(
        bm,
        (0, 0, 0.206),
        (0.195, 0.195, 0.235),
        uv_rect=(0.02, 0.02, 0.98, 0.98),
        bevel_width=0.0,
        mat_index=2,
    )

    # Tiered pagoda cap roof + finial
    add_box_uv(bm, (0, 0, 0.354), (0.37, 0.37, 0.030), uv_rect=(0.0, 0.72, 1.0, 0.98), bevel_width=0.006, mat_index=1)
    add_box_uv(bm, (0, 0, 0.384), (0.28, 0.28, 0.032), uv_rect=(0.0, 0.0, 1.0, 1.0), bevel_width=0.006, mat_index=0)
    add_box_uv(bm, (0, 0, 0.412), (0.16, 0.16, 0.026), uv_rect=(0.0, 0.72, 1.0, 0.98), bevel_width=0.006, mat_index=1)
    add_cylinder_uv(bm, (0, 0, 0.442), 0.032, 0.010, 0.038, segments=8, uv_rect=(0.0, 0.0, 1.0, 1.0), mat_index=0)

    loc = w2b(5.96, 0.72, 5.14)
    return finalize_bmesh_object("PierLantern", bm, [mat_redwood, mat_dark, mat_emissive], location=loc, smooth_angle_deg=45)


def build_waterside_dock_pier():
    clear_scene()
    rng = random.Random(20261216)

    mat_plank = make_pbr_material(
        "mat_dock_wood_plank",
        "dock_plank_albedo.png",
        "dock_plank_normal.png",
        "dock_plank_roughness.png",
    )
    mat_dark = make_pbr_material(
        "mat_dock_wood_dark",
        "dock_piling_dark_albedo.png",
        "dock_piling_dark_normal.png",
        "dock_piling_dark_roughness.png",
    )
    mat_redwood = make_pbr_material(
        "mat_redwood_rail",
        "redwood_rail_albedo.png",
        "redwood_rail_normal.png",
        "redwood_rail_roughness.png",
    )
    mat_rope = make_pbr_material(
        "mat_rope_hemp",
        "rope_hemp_albedo.png",
        "rope_hemp_normal.png",
        "rope_hemp_roughness.png",
    )
    mat_lantern_emissive = make_pbr_material(
        "mat_lantern_emissive",
        "lantern_core_albedo.png",
        emission_file="lantern_core_emission.png",
        emission_strength=2.6,
        roughness_default=0.42,
    )

    # 1. Deck & Pier Individual Beveled Planks
    bm_planks = bmesh.new()
    # Left wing: world X [1.25, 3.05], Z [0.55, 2.45], Y = 0.75
    add_deck_plank_strip(bm_planks, 1.25, 3.05, 0.55, 2.45, 0.75, rng=rng)
    # Center apron: world X [3.05, 5.35], Z [1.52, 2.45], Y = 0.75 (open recess Z [0.55, 1.52] for steps)
    add_deck_plank_strip(bm_planks, 3.05, 5.35, 1.52, 2.45, 0.75, rng=rng)
    # Right wing: world X [5.35, 7.65], Z [-0.90, 2.45], Y = 0.75
    add_deck_plank_strip(bm_planks, 5.35, 7.65, -0.90, 2.45, 0.75, rng=rng)
    # Wooden Pier: world X [4.70, 6.16], Z [2.45, 5.35], Y = 0.72
    add_deck_plank_strip(bm_planks, 4.70, 6.16, 2.45, 5.35, 0.72, thickness=0.048, gap_z=0.015, rng=rng)

    # 2. Substructure: Rim Beams, Joists, Timber Pilings (down to Y=-1.10), Braces
    bm_dark = bmesh.new()
    # Deck rim apron beams (y_top ~ 0.70, height 0.14 -> center y = 0.63)
    rim_beams = [
        # Front deck fascia (split slightly around pier entry or continuous behind pier)
        (w2b(2.15, 0.63, 2.42), (1.82, 0.09, 0.14)),
        (w2b(4.20, 0.63, 2.42), (2.30, 0.09, 0.14)),
        (w2b(6.50, 0.63, 2.42), (2.32, 0.09, 0.14)),
        # Side fascia
        (w2b(1.28, 0.63, 1.50), (0.09, 1.92, 0.14)),
        (w2b(7.62, 0.63, 0.775), (0.09, 3.36, 0.14)),
        # Back & inner recess fascia around steps
        (w2b(2.15, 0.63, 0.58), (1.80, 0.09, 0.14)),
        (w2b(4.20, 0.63, 1.55), (2.30, 0.09, 0.14)),
        (w2b(6.50, 0.63, -0.87), (2.30, 0.09, 0.14)),
        # Under-deck longitudinal stringers
        (w2b(1.70, 0.64, 1.50), (0.08, 1.80, 0.11)),
        (w2b(2.55, 0.64, 1.50), (0.08, 1.80, 0.11)),
        (w2b(3.60, 0.64, 1.98), (0.08, 0.85, 0.11)),
        (w2b(4.80, 0.64, 1.98), (0.08, 0.85, 0.11)),
        (w2b(5.95, 0.64, 0.78), (0.08, 3.25, 0.11)),
        (w2b(7.05, 0.64, 0.78), (0.08, 3.25, 0.11)),
        # Pier longitudinal beams (world X 4.76 and 6.10, Z 2.45..5.35, top 0.67)
        (w2b(4.76, 0.60, 3.90), (0.10, 2.90, 0.14)),
        (w2b(5.43, 0.61, 3.90), (0.08, 2.86, 0.11)),
        (w2b(6.10, 0.60, 3.90), (0.10, 2.90, 0.14)),
        # Pier front fascia & cross-bearers
        (w2b(5.43, 0.60, 5.31), (1.44, 0.09, 0.14)),
        (w2b(5.43, 0.59, 4.20), (1.36, 0.09, 0.12)),
        (w2b(5.43, 0.59, 3.20), (1.36, 0.09, 0.12)),
    ]
    for pos, size in rim_beams:
        add_box_uv(
            bm_dark,
            pos,
            size,
            uv_rect=(0.0, 0.72, 1.0, 0.98),
            bevel_width=0.0,
            uv_scale=(max(1.0, max(size[0], size[1]) * 0.8), 1.0),
        )

    # Pilings into water (bottom Y = -1.10, top Y = 0.70 for deck / 0.67 for pier)
    deck_pilings = [
        (1.33, 2.38), (2.18, 2.38), (3.05, 2.38), (4.20, 2.38),
        (6.48, 2.38), (7.57, 2.38),
        (1.33, 1.48), (1.33, 0.62),
        (7.57, 1.35), (7.57, 0.28), (7.57, -0.82),
    ]
    for px, pz in deck_pilings:
        h = 1.80  # -1.10 .. +0.70
        add_cylinder_uv(
            bm_dark,
            w2b(px, -0.20, pz),
            0.084,
            0.078,
            h,
            segments=10,
            uv_rect=(0.0, 0.0, 1.0, 1.0),
        )

    pier_pilings = [
        (4.78, 3.20), (6.08, 3.20),
        (4.78, 4.20), (6.08, 4.20),
        (4.78, 5.24), (6.08, 5.24),
    ]
    for px, pz in pier_pilings:
        h = 1.77  # -1.10 .. +0.67
        add_cylinder_uv(
            bm_dark,
            w2b(px, -0.215, pz),
            0.084,
            0.078,
            h,
            segments=10,
            uv_rect=(0.0, 0.0, 1.0, 1.0),
        )

    # Diagonal timber knee braces under pier & front deck pilings (above waterline)
    for px, pz in [(4.78, 3.20), (6.08, 3.20), (4.78, 4.20), (6.08, 4.20), (4.78, 5.24), (6.08, 5.24)]:
        sign_x = 1.0 if px < 5.4 else -1.0
        add_box_uv(
            bm_dark,
            w2b(px + sign_x * 0.16, 0.42, pz),
            (0.36, 0.06, 0.06),
            uv_rect=(0.0, 0.72, 1.0, 0.98),
            bevel_width=0.0,
            rot_euler=(0.0, -sign_x * math.radians(40.0), 0.0),
        )

    # Pier low mooring bollards rising above pier deck (top Y=0.72 -> bollard Y=0.72..0.95)
    # Omit bollard at front-right corner (6.08, 5.24) where PierLantern stands cleanly!
    for px, pz in pier_pilings:
        if abs(px - 6.08) < 0.05 and abs(pz - 5.24) < 0.05:
            continue
        add_box_uv(
            bm_dark,
            w2b(px, 0.835, pz),
            (0.115, 0.115, 0.23),
            uv_rect=(0.0, 0.72, 1.0, 0.98),
            bevel_width=0.008,
        )
        add_box_uv(
            bm_dark,
            w2b(px, 0.96, pz),
            (0.082, 0.082, 0.024),
            uv_rect=(0.0, 0.72, 1.0, 0.98),
            bevel_width=0.006,
        )

    # 3. Carved Timber Balustrades around deck (leaving pier entry X [4.68, 6.18] & west entry Z [0.68, 1.76] open)
    bm_rail = bmesh.new()
    add_railing_run(bm_rail, bm_dark, (1.32, 0.75, 2.40), (4.68, 0.75, 2.40), bay_posts=5)
    add_railing_run(bm_rail, bm_dark, (6.18, 0.75, 2.40), (7.58, 0.75, 2.40), bay_posts=3)
    # West side: short front-corner guardrail (Z 1.82..2.40) + carved terminal post at north Z=0.63 + entry threshold
    add_railing_run(bm_rail, bm_dark, (1.32, 0.75, 1.82), (1.32, 0.75, 2.40), bay_posts=2, skip_posts=(1,))
    add_carved_post(bm_rail, bm_dark, (1.32, 0.75, 0.63), height=0.64)
    add_west_entry_threshold(bm_planks, bm_rail, bm_dark)
    # East side opens onto the village road (Z 0.68..1.82), same width as the west entry
    add_railing_run(bm_rail, bm_dark, (7.58, 0.75, -0.80), (7.58, 0.75, 0.63), bay_posts=3)
    add_railing_run(bm_rail, bm_dark, (7.58, 0.75, 1.88), (7.58, 0.75, 2.40), bay_posts=2, skip_posts=(1,))

    finalize_bmesh_object("DockPierPlanks", bm_planks, [mat_plank])
    finalize_bmesh_object("DockSubstructure", bm_dark, [mat_dark], smooth_angle_deg=42)
    finalize_bmesh_object("DockRailings", bm_rail, [mat_redwood])

    # 4. Mooring rope coil on front-left pier bollard (4.78, 0.80, 5.24)
    bm_rope = bmesh.new()
    add_rope_coil(bm_rope, w2b(4.78, 0.77, 5.24), radius=0.072, tube_r=0.011, turns=3)
    finalize_bmesh_object("PierMooringRope", bm_rope, [mat_rope], smooth_angle_deg=50)

    # 5. Ornate Wooden Framed Glowing Floor Lantern (named PierLantern)
    build_pier_lantern(mat_redwood, mat_dark, mat_lantern_emissive)

    out_path = os.path.join(EXPORTS_DIR, "waterside_dock_pier.glb")
    export_glb(out_path)


if __name__ == "__main__":
    build_waterside_dock_pier()
