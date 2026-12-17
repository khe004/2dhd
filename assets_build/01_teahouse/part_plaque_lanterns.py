"""Build sculpted 3D '翠湖小筑' signboard plaque and 4 named ornate palace lanterns (Lantern_0..3)."""

import math
import bmesh
from mathutils import Matrix, Vector

from config import (
    MAT_IDX,
    PLAQUE_CENTER,
    PLAQUE_W,
    PLAQUE_H,
    LANTERN_ANCHORS,
    COL_EAVE_BEAM_Y,
    to_blender,
    roof_height_at_xz,
)
from bmesh_utils import (
    v_eng,
    ensure_uv_layer,
    add_box_eng,
    add_oriented_box_eng,
    add_beam_eng,
    add_lathe_eng,
    add_sweep_eng,
    finalize_bmesh_to_object,
)


def build_plaque_object(materials_list):
    """Build separate named Teahouse_Plaque object with 3D sculpted frame, mounting brackets,
    and razor-sharp UV-mapped '翠湖小筑' calligraphy board tilted subtly downward for visibility.
    """
    bm = bmesh.new()
    m_wood = MAT_IDX["mat_redwood"]
    m_plaque = MAT_IDX["mat_plaque_cuihu"]

    px, py, pz = PLAQUE_CENTER  # (0.0, 2.76, 1.88)
    tilt_deg = 6.0  # Tilts top edge slightly forward toward camera -> classic 悬匾!
    rad = math.radians(tilt_deg)
    ca, sa = math.cos(rad), math.sin(rad)

    def local_to_eng(lx, ly, lz):
        # Rotate (ly, lz) around Engine +X by +tilt_deg:
        # Top (+ly) shifts forward (+lz), front (+lz) shifts slightly down (-ly)
        ey = py + ly * ca - lz * sa
        ez = pz + ly * sa + lz * ca
        return (px + lx, ey, ez)

    def add_plaque_piece(lx0, lx1, ly0, ly1, lz0, lz1, mat_idx, bevel=0.005):
        cx, cy, cz = (lx0 + lx1) * 0.5, (ly0 + ly1) * 0.5, (lz0 + lz1) * 0.5
        center_eng = local_to_eng(cx, cy, cz)
        return add_oriented_box_eng(
            bm,
            center_eng,
            (lx1 - lx0, ly1 - ly0, lz1 - lz0),
            rot_y_deg=0.0,
            rot_x_deg=tilt_deg,
            mat_idx=mat_idx,
            uv_scale=0.85,
            bevel=bevel,
        )

    hw = PLAQUE_W * 0.5  # 0.79
    hh = PLAQUE_H * 0.5  # 0.25
    frame_w = 0.056

    # 1. Solid dark redwood backing board behind calligraphy
    add_plaque_piece(-hw, hw, -hh, hh, -0.042, 0.004, m_wood, bevel=0.006)

    # 2. Sculpted proud 3D outer mitered wooden molding frame (top, bottom, left, right)
    # Overhanging slightly wider and protruding proud in front (+0.036) to cast real shadow onto board
    add_plaque_piece(-hw - 0.025, hw + 0.025, hh - frame_w, hh + 0.015, -0.042, 0.038, m_wood, bevel=0.009)
    add_plaque_piece(-hw - 0.025, hw + 0.025, -hh - 0.015, -hh + frame_w, -0.042, 0.038, m_wood, bevel=0.009)
    add_plaque_piece(-hw - 0.015, -hw + frame_w, -hh + frame_w, hh - frame_w, -0.042, 0.036, m_wood, bevel=0.008)
    add_plaque_piece(hw - frame_w, hw + 0.015, -hh + frame_w, hh - frame_w, -0.042, 0.036, m_wood, bevel=0.008)

    # Decorative carved wooden corner bosses & cloud-scroll side ears (匾耳)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_plaque_piece(
                sx * hw - 0.042, sx * hw + 0.042,
                sy * hh - 0.042, sy * hh + 0.042,
                -0.025, 0.046, m_wood, bevel=0.008,
            )
        # Side scroll ear brackets
        add_plaque_piece(sx * (hw + 0.015), sx * (hw + 0.058), -0.11, 0.11, -0.030, 0.018, m_wood, bevel=0.006)

    # 3. Exact UV-mapped front calligraphy board ('翠湖小筑') recessed cleanly inside 3D frame!
    bw = hw - frame_w + 0.006  # 0.740
    bh = hh - frame_w + 0.006  # 0.200
    bz_back = 0.003
    bz_front = 0.014

    # Create explicit closed thin slab with exact [0..1, 0..1] upright left-to-right front UVs!
    corners_local = [
        (-bw, -bh, bz_front),  # 0: front bottom-left  (U=0, V=0)
        (bw, -bh, bz_front),   # 1: front bottom-right (U=1, V=0)
        (bw, bh, bz_front),    # 2: front top-right    (U=1, V=1)
        (-bw, bh, bz_front),   # 3: front top-left     (U=0, V=1)
        (-bw, -bh, bz_back),   # 4: back bottom-left
        (bw, -bh, bz_back),    # 5: back bottom-right
        (bw, bh, bz_back),     # 6: back top-right
        (-bw, bh, bz_back),    # 7: back top-left
    ]
    verts = [bm.verts.new(v_eng(*local_to_eng(*c))) for c in corners_local]
    uv = ensure_uv_layer(bm)

    # Front face (+Z Engine / -Y Blender): looking from front, 0(BL) -> 1(BR) -> 2(TR) -> 3(TL) is CCW -> outward normal!
    f_front = bm.faces.new((verts[0], verts[1], verts[2], verts[3]))
    f_front.material_index = m_plaque
    f_front.smooth = False
    f_front.loops[0][uv].uv = (0.0, 0.0)
    f_front.loops[1][uv].uv = (1.0, 0.0)
    f_front.loops[2][uv].uv = (1.0, 1.0)
    f_front.loops[3][uv].uv = (0.0, 1.0)

    # Back & 4 side faces of the recessed board (wood material so edges stay clean dark wood)
    other_faces = [
        bm.faces.new((verts[4], verts[7], verts[6], verts[5])),
        bm.faces.new((verts[0], verts[4], verts[5], verts[1])),
        bm.faces.new((verts[1], verts[5], verts[6], verts[2])),
        bm.faces.new((verts[2], verts[6], verts[7], verts[3])),
        bm.faces.new((verts[3], verts[7], verts[4], verts[0])),
    ]
    for f in other_faces:
        f.material_index = m_wood
        f.smooth = False
        for lp in f.loops:
            lp[uv].uv = (0.5, 0.5)

    # 4. Two solid timber mounting brackets connecting back of plaque cleanly into front eave beam (z=1.75)
    for sx in (-0.48, 0.48):
        p_plaque_top = local_to_eng(sx, hh - 0.04, -0.04)
        p_beam_top = (sx, COL_EAVE_BEAM_Y - 0.01, 1.75)
        add_beam_eng(bm, p_plaque_top, p_beam_top, width=0.055, height=0.055, mat_idx=m_wood, uv_scale=0.90, bevel=0.005)
        p_plaque_bot = local_to_eng(sx, -hh + 0.05, -0.04)
        p_beam_bot = (sx, py - 0.14, 1.75)
        add_beam_eng(bm, p_plaque_bot, p_beam_bot, width=0.045, height=0.045, mat_idx=m_wood, uv_scale=0.90, bevel=0.004)

    return finalize_bmesh_to_object(bm, "Teahouse_Plaque", materials_list)


def _build_single_lantern_object(name: str, anchor_eng, materials_list):
    """Build an individually named palace lantern object with local origin at exact anchor_eng.
    Includes: exact-length cord into roof soffit, carved octagonal wooden pagoda cap, glowing ribbed
    ovoid silk globe, 8 3D curved exterior wooden ribs, bottom wooden collar/finial, and hanging tassel!
    """
    bm = bmesh.new()
    m_wood = MAT_IDX["mat_redwood"]
    m_glow = MAT_IDX["mat_lantern_emissive"]

    ax, ay, az = anchor_eng
    # Compute exact cord top height to embed cleanly into eave soffit above this lantern
    roof_y = roof_height_at_xz(ax, az)
    cord_top_local = max(0.32, (roof_y - 0.06) - ay)

    # 1. Hanging rod & ceiling mount rosette (local coords around 0,0,0)
    cord_prof = [
        (0.22, 0.011),
        (cord_top_local - 0.03, 0.011),
        (cord_top_local - 0.02, 0.042),
        (cord_top_local + 0.02, 0.042),
    ]
    add_lathe_eng(bm, (0.0, 0.0), cord_prof, segs=8, mat_idx=m_wood, smooth=False)

    # 2. Carved Octagonal Wooden Pagoda Top Cap (木帽)
    cap_top_prof = [
        (0.155, 0.095),
        (0.168, 0.128),  # Wide flared pagoda brim
        (0.188, 0.122),
        (0.205, 0.088),
        (0.228, 0.052),
        (0.242, 0.026),
    ]
    add_lathe_eng(bm, (0.0, 0.0), cap_top_prof, segs=8, mat_idx=m_wood, uv_scale_u=1.0, uv_scale_v=0.4, smooth=False)

    # 3. Glowing Palace Silk Lantern Core (ovoid profile, y in [-0.165, +0.165], max r = 0.152)
    n_rings = 7
    body_prof = []
    for i in range(n_rings):
        t = i / float(n_rings - 1)  # 0 bottom .. 1 top
        ly = -0.162 + 0.324 * t
        # Plump classic Chinese palace lantern silhouette
        phi = (t - 0.5) * math.pi  # -pi/2 .. +pi/2
        r = 0.072 + 0.084 * math.pow(max(0.0, math.cos(phi)), 0.72)
        body_prof.append((ly, r))
    add_lathe_eng(bm, (0.0, 0.0), body_prof, segs=12, mat_idx=m_glow, uv_scale_u=1.0, uv_scale_v=1.0, smooth=True)

    # 4. Eight Sculpted 3D Curved Exterior Wooden Ribs (灯笼肋骨) hugging the glowing globe!
    rib_cs = [(-0.009, -0.007), (0.009, -0.007), (0.007, 0.010), (-0.007, 0.010)]
    for k in range(8):
        ang = (2.0 * math.pi * k) / 8.0
        ca, sa = math.cos(ang), math.sin(ang)
        pts_rib = []
        for ly, r in body_prof:
            rr = r + 0.007
            pts_rib.append((ca * rr, ly, sa * rr))
        # Up hint points radially outward in Blender space so flat rib lies flush against globe!
        up_hint = (ca, -sa, 0.0)
        add_sweep_eng(bm, pts_rib, rib_cs, m_wood, uv_v_scale=1.0, smooth=False, up_hint_blender=up_hint)

    # Upper & lower decorative dark wooden equatorial collar hoops
    for hy, hr in ((0.125, 0.126), (-0.125, 0.126)):
        hoop_prof = [
            (hy - 0.009, hr),
            (hy - 0.009, hr + 0.011),
            (hy + 0.009, hr + 0.011),
            (hy + 0.009, hr),
        ]
        add_lathe_eng(bm, (0.0, 0.0), hoop_prof, segs=12, mat_idx=m_wood, smooth=False, cap_bottom=False, cap_top=False)

    # 5. Carved Lower Wooden Base Cap & Collar (木底托)
    cap_bot_prof = [
        (-0.215, 0.036),
        (-0.198, 0.072),
        (-0.175, 0.106),
        (-0.158, 0.095),
    ]
    add_lathe_eng(bm, (0.0, 0.0), cap_bot_prof, segs=8, mat_idx=m_wood, uv_scale_u=1.0, uv_scale_v=0.35, smooth=False)

    # 6. Sculpted Hanging Tassel (垂穗: cord + decorative wood knot bead + flared silk tassel fringe!)
    knot_prof = [
        (-0.278, 0.012),
        (-0.264, 0.025),
        (-0.246, 0.025),
        (-0.232, 0.012),
        (-0.212, 0.012),
    ]
    add_lathe_eng(bm, (0.0, 0.0), knot_prof, segs=8, mat_idx=m_wood, smooth=True)

    tassel_prof = [
        (-0.425, 0.034),  # Softly flared silk fringe bottom
        (-0.365, 0.026),
        (-0.305, 0.019),
        (-0.276, 0.014),
    ]
    add_lathe_eng(bm, (0.0, 0.0), tassel_prof, segs=10, mat_idx=m_glow, uv_scale_u=1.0, uv_scale_v=0.45, smooth=True)

    return finalize_bmesh_to_object(bm, name, materials_list, location_blender=to_blender(*anchor_eng))


def build_lantern_objects(materials_list):
    """Build all 4 required named palace lanterns (Lantern_0..3) at exact parts.json anchors."""
    objs = []
    for name, anchor in LANTERN_ANCHORS:
        objs.append(_build_single_lantern_object(name, anchor, materials_list))
    return objs
