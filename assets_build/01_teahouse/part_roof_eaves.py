"""Build hero Chinese Xieshan Roof (歇山顶) for 01_teahouse:
- Unified parametric concave roof curve (举折) with 4 upturned flying corners (飞檐翘角)
- Thick watertight roof deck with dark wooden underside soffit (木望板)
- Individual 3D arched tube-tile ribs (三维立体筒瓦瓦垄) + circular eave end tiles (瓦当) + drip tiles (滴水)
- Main ridge (正脊) with sculpted dragon-tail finials (吻兽/鸱吻), 4 gable ridges (垂脊), 4 sweeping corner hip ridges (戗脊)
- Two triangular plaster gable walls (山花) with curved bargeboards (博风板), apex pendants (悬鱼), and round carved lattice windows (圆形花窗)
- 16 simplified dougong bracket clusters (简化斗拱) + projecting eave purlins + exposed timber rafters (排椽 & 翼角扇椽)
"""

import math
import bmesh
from mathutils import Vector

from config import (
    MAT_IDX,
    COL_EAVE_BEAM_Y,
    WALL_FRONT_Z,
    WALL_BACK_Z,
    WALL_SIDE_X,
    ROOF_RIDGE_HALF_X,
    ROOF_RIDGE_Y,
    ROOF_GABLE_HALF_Z,
    ROOF_SPLIT_Y,
    ROOF_EAVE_HALF_X,
    ROOF_EAVE_HALF_Z,
    lerp,
    roof_upper_y,
    roof_eval_upper_fb,
    roof_eval_lower_fb,
    roof_eval_lower_side,
    roof_eval_hip_seam,
)
from bmesh_utils import (
    v_eng,
    ensure_uv_layer,
    add_box_eng,
    add_beam_eng,
    add_sweep_eng,
    add_extruded_poly_eng,
    apply_box_uvs,
)


def _add_thick_grid_surface(bm, grid_top_eng, thickness_y, mat_top, mat_bot, uv_u_scale=1.0, uv_v_scale=1.0):
    """Build a watertight thick curved slab from a 2D grid of Engine Y-up points [nv][nu].
    Top faces get mat_top; bottom soffit and outer perimeter fascia get mat_bot.
    """
    nv = len(grid_top_eng)
    nu = len(grid_top_eng[0])
    uv = ensure_uv_layer(bm)

    vt = [[bm.verts.new(v_eng(p[0], p[1], p[2])) for p in row] for row in grid_top_eng]
    vb = [[bm.verts.new(v_eng(p[0], p[1] - thickness_y, p[2])) for p in row] for row in grid_top_eng]

    faces = []
    # Top & bottom interior quads
    for j in range(nv - 1):
        v0 = (j / max(1, nv - 1)) * uv_v_scale
        v1 = ((j + 1) / max(1, nv - 1)) * uv_v_scale
        for i in range(nu - 1):
            u0 = (i / max(1, nu - 1)) * uv_u_scale
            u1 = ((i + 1) / max(1, nu - 1)) * uv_u_scale
            # Top face
            try:
                ft = bm.faces.new((vt[j][i], vt[j][i + 1], vt[j + 1][i + 1], vt[j + 1][i]))
                ft.material_index = mat_top
                ft.smooth = False
                ft.loops[0][uv].uv = (u0, v0)
                ft.loops[1][uv].uv = (u1, v0)
                ft.loops[2][uv].uv = (u1, v1)
                ft.loops[3][uv].uv = (u0, v1)
                faces.append(ft)
            except ValueError:
                pass
            # Bottom soffit face (reversed winding)
            try:
                fb = bm.faces.new((vb[j][i], vb[j + 1][i], vb[j + 1][i + 1], vb[j][i + 1]))
                fb.material_index = mat_bot
                fb.smooth = False
                fb.loops[0][uv].uv = (u0, v0)
                fb.loops[1][uv].uv = (u0, v1)
                fb.loops[2][uv].uv = (u1, v1)
                fb.loops[3][uv].uv = (u1, v0)
                faces.append(fb)
            except ValueError:
                pass

    # Stitch all 4 perimeter edges to make slab 100% closed & watertight
    def stitch_edge(ring_t, ring_b):
        for k in range(len(ring_t) - 1):
            try:
                fs = bm.faces.new((ring_t[k], ring_b[k], ring_b[k + 1], ring_t[k + 1]))
                fs.material_index = mat_bot
                fs.smooth = False
                for lp in fs.loops:
                    lp[uv].uv = (k * 0.15, 0.5)
                faces.append(fs)
            except ValueError:
                pass

    stitch_edge(vt[0], vb[0])
    stitch_edge(list(reversed(vt[-1])), list(reversed(vb[-1])))
    stitch_edge([vt[j][-1] for j in range(nv)], [vb[j][-1] for j in range(nv)])
    stitch_edge([vt[j][0] for j in range(nv - 1, -1, -1)], [vb[j][0] for j in range(nv - 1, -1, -1)])

    bmesh.ops.recalc_face_normals(bm, faces=faces)
    return faces


def _build_roof_decks(bm: bmesh.types.BMesh):
    """Build watertight concave roof base decks (top glazed under-pan + bottom timber soffit)."""
    m_tile = MAT_IDX["mat_roof_tile"]
    m_wood = MAT_IDX["mat_redwood"]
    thick = 0.090

    # Front & Back continuous upper + lower roof slopes
    nu_fb = 24
    nv_u = 4
    nv_l = 6
    for sign_z in (1.0, -1.0):
        # Upper gable deck
        g_up = []
        for j in range(nv_u + 1):
            vu = j / float(nv_u)
            row = []
            for i in range(nu_fb + 1):
                u = -1.0 + 2.0 * (i / float(nu_fb))
                row.append(roof_eval_upper_fb(u, vu, sign_z))
            g_up.append(row)
        _add_thick_grid_surface(bm, g_up, thick, m_tile, m_wood, uv_u_scale=4.0, uv_v_scale=1.6)

        # Lower hipped front/back skirt deck
        g_lo = []
        for j in range(nv_l + 1):
            vl = j / float(nv_l)
            row = []
            for i in range(nu_fb + 1):
                u = -1.0 + 2.0 * (i / float(nu_fb))
                row.append(roof_eval_lower_fb(u, vl, sign_z))
            g_lo.append(row)
        _add_thick_grid_surface(bm, g_lo, thick, m_tile, m_wood, uv_u_scale=6.0, uv_v_scale=2.2)

    # Left & Right lower side hip skirts
    nu_s = 16
    for sign_x in (-1.0, 1.0):
        g_side = []
        for j in range(nv_l + 1):
            vl = j / float(nv_l)
            row = []
            for i in range(nu_s + 1):
                u = -1.0 + 2.0 * (i / float(nu_s))
                row.append(roof_eval_lower_side(u, vl, sign_x))
            g_side.append(row)
        _add_thick_grid_surface(bm, g_side, thick, m_tile, m_wood, uv_u_scale=4.5, uv_v_scale=2.2)


def _add_wadang_endcap(bm, tip_eng, prev_eng, mat_tile):
    """Add circular carved eave end tile (瓦当) terminating a 3D tube tile rib."""
    p_tip = v_eng(*tip_eng)
    p_prev = v_eng(*prev_eng)
    tan = (p_tip - p_prev)
    if tan.length < 1e-5:
        return
    tan.normalize()
    # Slight vertical upright bias so eave end-caps catch front camera light handsomely
    up_ref = Vector((0.0, 0.0, 1.0))
    right = tan.cross(up_ref)
    if right.length < 1e-4:
        right = Vector((1.0, 0.0, 0.0))
    else:
        right.normalize()
    up = right.cross(tan).normalized()

    # Build a crisp 6-sided faceted cylinder facing outward along tan (chunky HD-2D 瓦当)
    r = 0.052
    segs = 6
    d_back = -0.025
    d_front = 0.032
    center_offset = up * 0.026
    ring_b = []
    ring_f = []
    for s in range(segs):
        ang = (2.0 * math.pi * s) / segs + math.pi / segs
        off = right * (math.cos(ang) * r) + up * (math.sin(ang) * r) + center_offset
        ring_b.append(bm.verts.new(p_tip + tan * d_back + off))
        ring_f.append(bm.verts.new(p_tip + tan * d_front + off))

    c_b = bm.verts.new(p_tip + tan * d_back + center_offset)
    c_f = bm.verts.new(p_tip + tan * (d_front + 0.008) + center_offset)  # Subtle domed boss!
    uv = ensure_uv_layer(bm)
    faces = []
    for s in range(segs):
        sn = (s + 1) % segs
        try:
            fs = bm.faces.new((ring_b[s], ring_b[sn], ring_f[sn], ring_f[s]))
            fs.material_index = mat_tile
            fs.smooth = True
            faces.append(fs)
            fb = bm.faces.new((c_b, ring_b[sn], ring_b[s]))
            fb.material_index = mat_tile
            fb.smooth = False
            faces.append(fb)
            ff = bm.faces.new((c_f, ring_f[s], ring_f[sn]))
            ff.material_index = mat_tile
            ff.smooth = False
            faces.append(ff)
        except ValueError:
            pass
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for f in faces:
        f.normal_update()
    apply_box_uvs(faces, uv, 2.5)


def _add_drip_tile(bm, p_mid_eng, out_dir_eng, mat_tile):
    """Pointed Chinese eave drip tile (滴水瓦) hanging slightly in the gutter between 瓦当."""
    p = v_eng(*p_mid_eng)
    od = Vector(v_eng(*out_dir_eng)).normalized()
    up = Vector((0.0, 0.0, 1.0))
    right = od.cross(up)
    if right.length < 1e-4:
        right = Vector((1.0, 0.0, 0.0))
    else:
        right.normalize()

    w = 0.042
    h = 0.052
    t = 0.018
    # Closed triangular prism lip hanging beneath gutter
    p_tl = p - right * w + up * 0.004
    p_tr = p + right * w + up * 0.004
    p_bt = p - up * h + od * 0.012
    v0 = [bm.verts.new(pt - od * t) for pt in (p_tl, p_tr, p_bt)]
    v1 = [bm.verts.new(pt + od * t) for pt in (p_tl, p_tr, p_bt)]
    uv = ensure_uv_layer(bm)
    faces = []
    try:
        faces.append(bm.faces.new((v0[0], v0[2], v0[1])))
        faces.append(bm.faces.new((v1[0], v1[1], v1[2])))
        for k in range(3):
            kn = (k + 1) % 3
            faces.append(bm.faces.new((v0[k], v0[kn], v1[kn], v1[k])))
    except ValueError:
        pass
    for f in faces:
        f.material_index = mat_tile
        f.smooth = False
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for f in faces:
        f.normal_update()
    apply_box_uvs(faces, uv, 2.5)


def _build_3d_tube_tiles(bm: bmesh.types.BMesh):
    """Build individual 3D arched clay tube-tile ribs (筒瓦瓦垄), 瓦当 end-caps, and 滴水 drip tiles."""
    m_tile = MAT_IDX["mat_roof_tile"]

    # 5-point closed arched cross-section for chunky, bold HD-2D 筒瓦 tube-tile ribs
    rib_cs = [
        (-0.052, -0.014),
        (-0.044, 0.038),
        (0.0, 0.066),
        (0.044, 0.038),
        (0.052, -0.014),
    ]

    # 1. Front & Back Slopes: 25 bold parallel tube-tile rows spanning X in [-3.16, +3.16]
    n_ribs_fb = 25
    rib_xs = [lerp(-3.16, 3.16, i / float(n_ribs_fb - 1)) for i in range(n_ribs_fb)]

    for sign_z in (1.0, -1.0):
        eave_tips = []
        for rx in rib_xs:
            pts = []
            ax = abs(rx)
            if ax <= ROOF_RIDGE_HALF_X - 0.03:
                # Runs continuously from main ridge down upper gable & lower skirt to front/back eave!
                u_up = rx / ROOF_RIDGE_HALF_X
                for k in range(4):
                    vu = k / 4.0
                    pts.append(roof_eval_upper_fb(u_up, vu, sign_z))
                for k in range(5):
                    vl = k / 4.0
                    hx = lerp(ROOF_RIDGE_HALF_X, ROOF_EAVE_HALF_X, vl)
                    u_lo = max(-1.0, min(1.0, rx / hx))
                    pts.append(roof_eval_lower_fb(u_lo, vl, sign_z))
            else:
                # Wing rib starts cleanly on diagonal hip ridge (戗脊) and runs down to eave!
                vl_start = (ax - ROOF_RIDGE_HALF_X) / max(1e-5, ROOF_EAVE_HALF_X - ROOF_RIDGE_HALF_X)
                vl_start = max(0.02, min(0.92, vl_start))
                segs = max(2, int(round((1.0 - vl_start) * 4.0)))
                for k in range(segs + 1):
                    vl = lerp(vl_start, 1.0, k / float(segs))
                    hx = lerp(ROOF_RIDGE_HALF_X, ROOF_EAVE_HALF_X, vl)
                    u_lo = max(-1.0, min(1.0, rx / hx))
                    pts.append(roof_eval_lower_fb(u_lo, vl, sign_z))

            add_sweep_eng(bm, pts, rib_cs, m_tile, uv_v_scale=1.25, uv_u_scale=0.5, smooth=True)
            _add_wadang_endcap(bm, pts[-1], pts[-2], m_tile)
            eave_tips.append(pts[-1])

        # Drip tiles in gutter valleys between adjacent 瓦当
        for k in range(len(eave_tips) - 1):
            p0, p1 = eave_tips[k], eave_tips[k + 1]
            mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5)
            _add_drip_tile(bm, mid, (0.0, -0.25, sign_z), m_tile)

    # 2. Left & Right Side Hipped Skirts: 17 bold parallel tube-tile rows spanning Z in [-2.22, +2.22]
    n_ribs_s = 17
    rib_zs = [lerp(-2.22, 2.22, i / float(n_ribs_s - 1)) for i in range(n_ribs_s)]
    for sign_x in (-1.0, 1.0):
        eave_tips = []
        for rz in rib_zs:
            pts = []
            az = abs(rz)
            if az <= ROOF_GABLE_HALF_Z - 0.03:
                vl_start = 0.0
            else:
                vl_start = (az - ROOF_GABLE_HALF_Z) / max(1e-5, ROOF_EAVE_HALF_Z - ROOF_GABLE_HALF_Z)
                vl_start = max(0.02, min(0.92, vl_start))
            segs = max(2, int(round((1.0 - vl_start) * 4.0)))
            for k in range(segs + 1):
                vl = lerp(vl_start, 1.0, k / float(segs))
                hz = lerp(ROOF_GABLE_HALF_Z, ROOF_EAVE_HALF_Z, vl)
                u_s = max(-1.0, min(1.0, rz / hz))
                pts.append(roof_eval_lower_side(u_s, vl, sign_x))

            add_sweep_eng(bm, pts, rib_cs, m_tile, uv_v_scale=1.25, uv_u_scale=0.5, smooth=True)
            _add_wadang_endcap(bm, pts[-1], pts[-2], m_tile)
            eave_tips.append(pts[-1])

        for k in range(len(eave_tips) - 1):
            p0, p1 = eave_tips[k], eave_tips[k + 1]
            mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5)
            _add_drip_tile(bm, mid, (sign_x, -0.25, 0.0), m_tile)


def _build_ridges_and_finials(bm: bmesh.types.BMesh):
    """Build main ridge (正脊), dragon-tail finials (吻兽), gable ridges (垂脊), and corner hip ridges (戗脊)."""
    m_tile = MAT_IDX["mat_roof_tile"]
    m_dark = MAT_IDX["mat_stone_dark"]

    # 1. Main Ridge (正脊) spanning x in [-1.92, 1.92] at y=5.18..5.35 (3-tier sculpted Chinese profile)
    add_box_eng(bm, -1.94, 1.94, ROOF_RIDGE_Y - 0.04, ROOF_RIDGE_Y + 0.06, -0.105, 0.105, m_tile, uv_scale=0.80, bevel=0.010)
    add_box_eng(bm, -1.90, 1.90, ROOF_RIDGE_Y + 0.06, ROOF_RIDGE_Y + 0.125, -0.078, 0.078, m_dark, uv_scale=0.90, bevel=0.008)
    add_box_eng(bm, -1.96, 1.96, ROOF_RIDGE_Y + 0.125, ROOF_RIDGE_Y + 0.178, -0.105, 0.105, m_tile, uv_scale=0.80, bevel=0.014)

    # 2. Two Sculpted Dragon-Tail Finials (吻兽 / 鸱吻) at x = +-1.90, rising up to y=5.50 (strictly <= 5.55!)
    for sx in (-1.0, 1.0):
        bx = sx * 1.90
        # Stepped finial plinth biting the main ridge
        add_box_eng(bm, bx - 0.115, bx + 0.115, ROOF_RIDGE_Y + 0.04, ROOF_RIDGE_Y + 0.195, -0.105, 0.105, m_dark, uv_scale=1.0, bevel=0.010)
        # Swept arched Chiwen dragon body curving upward and curling inward toward center of ridge
        pts_dragon = [
            (bx - sx * 0.02, ROOF_RIDGE_Y + 0.18, 0.0),
            (bx + sx * 0.04, ROOF_RIDGE_Y + 0.24, 0.0),
            (bx + sx * 0.055, ROOF_RIDGE_Y + 0.285, 0.0),
            (bx + sx * 0.01, ROOF_RIDGE_Y + 0.305, 0.0),
            (bx - sx * 0.055, ROOF_RIDGE_Y + 0.280, 0.0),
        ]
        cs_d = [(-0.068, -0.045), (0.068, -0.045), (0.050, 0.038), (-0.050, 0.038)]
        add_sweep_eng(bm, pts_dragon, cs_d, m_tile, uv_v_scale=1.5, smooth=False)
        # Sculpted back dorsal crest knob (strictly <= 5.51)
        add_box_eng(bm, bx + sx * 0.015 - 0.048, bx + sx * 0.015 + 0.048, ROOF_RIDGE_Y + 0.23, ROOF_RIDGE_Y + 0.315, -0.042, 0.042, m_dark, uv_scale=1.2, bevel=0.008)

    # 3. Four Upper Gable Barge Ridges (垂脊) running down both gable slopes at x = +-1.91
    cs_ridge = [
        (-0.080, -0.02),
        (-0.070, 0.070),
        (-0.046, 0.098),
        (0.046, 0.098),
        (0.070, 0.070),
        (0.080, -0.02),
    ]
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            pts_v = []
            for k in range(7):
                vu = k / 6.0
                px, py, pz = roof_eval_upper_fb(sx, vu, sz)
                pts_v.append((px + sx * 0.015, py + 0.015, pz))
            add_sweep_eng(bm, pts_v, cs_ridge, m_tile, uv_v_scale=1.2, smooth=False)

    # 4. Four Dramatic Sweeping Upturned Corner Hip Ridges (戗脊) + Sculpted Curled Corner Finials (翘角脊兽)
    cs_hip = [
        (-0.088, -0.025),
        (-0.078, 0.074),
        (-0.048, 0.112),
        (0.048, 0.112),
        (0.078, 0.074),
        (0.088, -0.025),
    ]
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            pts_h = []
            for k in range(10):
                vl = k / 9.0
                px, py, pz = roof_eval_hip_seam(vl, sx, sz)
                pts_h.append((px, py + 0.012, pz))
            # Smooth continuous sweep to corner tip (staying strictly inside envelope |X|<=3.65, |Z|<=2.75!)
            tip = pts_h[-1]
            pts_h.append((tip[0] + sx * 0.045, tip[1] + 0.055, tip[2] + sz * 0.038))
            add_sweep_eng(bm, pts_h, cs_hip, m_tile, uv_v_scale=1.2, smooth=False)

            # Sculpted closed upturned finial scroll crest (戗脊翘尖) capping the flying corner cleanly!
            ftip = pts_h[-1]
            add_box_eng(
                bm,
                ftip[0] - 0.068, ftip[0] + 0.068,
                ftip[1] + 0.015, ftip[1] + 0.145,
                ftip[2] - 0.068, ftip[2] + 0.068,
                m_tile, uv_scale=1.2, bevel=0.014,
            )
            add_box_eng(
                bm,
                ftip[0] + sx * 0.015 - 0.044, ftip[0] + sx * 0.015 + 0.044,
                ftip[1] + 0.135, ftip[1] + 0.225,
                ftip[2] + sz * 0.015 - 0.044, ftip[2] + sz * 0.015 + 0.044,
                m_dark, uv_scale=1.4, bevel=0.012,
            )

            # Ornamental miniature ridge beasts (仙人走兽 silhouette) stepping up the flying corner ridge
            for bk, vl_b in enumerate((0.68, 0.78, 0.88)):
                bx, by, bz = roof_eval_hip_seam(vl_b, sx, sz)
                bh = 0.060 + bk * 0.014
                add_box_eng(bm, bx - 0.034, bx + 0.034, by + 0.105, by + 0.105 + bh, bz - 0.034, bz + 0.034, m_dark, uv_scale=1.5, bevel=0.0)


def _build_gables_and_round_windows(bm: bmesh.types.BMesh):
    """Build left & right Xieshan triangular gable walls (山花) with bargeboards (博风板),
    apex pendant (悬鱼), and round carved wooden lattice windows (圆形花窗).
    """
    m_plaster = MAT_IDX["mat_plaster"]
    m_wood = MAT_IDX["mat_redwood"]
    m_paper = MAT_IDX["mat_lattice_emissive"]

    for sx in (-1.0, 1.0):
        # 1. Triangular recessed plaster gable wall at x = sx * 1.85 (extruded inward 0.10m)
        x_out = sx * 1.86
        x_in = sx * 1.74
        # Build concave-topped gable polygon in (ey, ez)
        poly_yz = [(ROOF_SPLIT_Y - 0.06, -ROOF_GABLE_HALF_Z), (ROOF_SPLIT_Y - 0.06, ROOF_GABLE_HALF_Z)]
        # Walk up front slope from z=+GABLE to z=0, then down back slope to z=-GABLE
        n_steps = 8
        for k in range(n_steps + 1):
            vu = 1.0 - (k / float(n_steps))
            ez = vu * ROOF_GABLE_HALF_Z
            ey = roof_upper_y(vu) - 0.03
            poly_yz.append((ey, ez))
        for k in range(1, n_steps + 1):
            vu = k / float(n_steps)
            ez = -vu * ROOF_GABLE_HALF_Z
            ey = roof_upper_y(vu) - 0.03
            poly_yz.append((ey, ez))

        add_extruded_poly_eng(bm, poly_yz, "X", min(x_in, x_out), max(x_in, x_out), m_plaster, uv_scale=0.55)

        # Horizontal dark redwood gable tie-beam at base of gable triangle
        add_box_eng(
            bm,
            min(x_in, x_out + sx * 0.035), max(x_in, x_out + sx * 0.035),
            ROOF_SPLIT_Y - 0.06, ROOF_SPLIT_Y + 0.045,
            -ROOF_GABLE_HALF_Z - 0.04, ROOF_GABLE_HALF_Z + 0.04,
            m_wood, uv_scale=0.65, bevel=0.006,
        )

        # Curved dark redwood bargeboards (博风板) framing both sloping edges of the gable
        cs_bf = [(-0.045, -0.06), (0.045, -0.06), (0.045, 0.025), (-0.045, 0.025)]
        for sz in (-1.0, 1.0):
            pts_bf = []
            for k in range(7):
                vu = k / 6.0
                _, py, pz = roof_eval_upper_fb(sx, vu, sz)
                pts_bf.append((sx * 1.91, py - 0.065, pz))
            add_sweep_eng(bm, pts_bf, cs_bf, m_wood, uv_v_scale=0.8, smooth=False)

        # Carved wooden apex hanging pendant (悬鱼) beneath gable peak
        add_box_eng(bm, sx * 1.88 - 0.032, sx * 1.88 + 0.032, ROOF_RIDGE_Y - 0.34, ROOF_RIDGE_Y - 0.08, -0.055, 0.055, m_wood, uv_scale=1.0, bevel=0.010)
        add_box_eng(bm, sx * 1.88 - 0.025, sx * 1.88 + 0.025, ROOF_RIDGE_Y - 0.41, ROOF_RIDGE_Y - 0.34, -0.030, 0.030, m_wood, uv_scale=1.0, bevel=0.008)

        # 2. Round Carved Wooden Lattice Window (山花圆形花窗) centered on gable triangle!
        wc_y = ROOF_SPLIT_Y + 0.39  # ~4.59
        wc_z = 0.0
        r_out = 0.245
        r_in = 0.195
        segs = 16
        wx_in = sx * 1.84
        wx_out = sx * 1.915

        # Glowing circular rice paper backing disc (extruded along X)
        poly_paper = [(wc_y + math.sin(2.0 * math.pi * i / segs) * (r_in + 0.01), wc_z + math.cos(2.0 * math.pi * i / segs) * (r_in + 0.01)) for i in range(segs)]
        add_extruded_poly_eng(bm, poly_paper, "X", min(wx_in, sx * 1.882), max(wx_in, sx * 1.882), m_paper, uv_scale=1.8)

        # Outer circular wooden ring frame (12 crisp arc segments, no heavy bevels)
        segs_ring = 12
        for i in range(segs_ring):
            a0 = 2.0 * math.pi * i / segs_ring
            a1 = 2.0 * math.pi * (i + 1) / segs_ring
            r_mid = (r_out + r_in) * 0.5
            p0 = (sx * 1.885, wc_y + math.sin(a0) * r_mid, wc_z + math.cos(a0) * r_mid)
            p1 = (sx * 1.885, wc_y + math.sin(a1) * r_mid, wc_z + math.cos(a1) * r_mid)
            add_beam_eng(bm, p0, p1, width=0.055, height=r_out - r_in, mat_idx=m_wood, uv_scale=1.0, bevel=0.0)

        # Crossed & diagonal 3D wooden lattice bars inside round window
        bar_x0, bar_x1 = min(sx * 1.868, sx * 1.908), max(sx * 1.868, sx * 1.908)
        # Vertical & horizontal bars
        add_box_eng(bm, bar_x0, bar_x1, wc_y - r_in, wc_y + r_in, wc_z - 0.014, wc_z + 0.014, m_wood, uv_scale=1.0, bevel=0.0)
        add_box_eng(bm, bar_x0, bar_x1, wc_y - 0.014, wc_y + 0.014, wc_z - r_in, wc_z + r_in, m_wood, uv_scale=1.0, bevel=0.0)
        # Inner square diamond fret bars
        d_r = r_in * 0.64
        for a_deg in (0, 90, 180, 270):
            a0 = math.radians(a_deg)
            a1 = math.radians(a_deg + 90)
            p0 = (sx * 1.892, wc_y + math.sin(a0) * d_r, wc_z + math.cos(a0) * d_r)
            p1 = (sx * 1.892, wc_y + math.sin(a1) * d_r, wc_z + math.cos(a1) * d_r)
            add_beam_eng(bm, p0, p1, width=0.028, height=0.022, mat_idx=m_wood, uv_scale=1.0)


def _add_dougong_cluster(bm, cx: float, cz: float, out_x: float, out_z: float):
    """Simplified Chinese 3-tier Dougong bracket set (一斗二升简化斗拱) resting at y=3.05."""
    m_wood = MAT_IDX["mat_redwood"]
    y0 = COL_EAVE_BEAM_Y + 0.08  # 3.05 (top of 平板枋)

    # 1. Bearing block capital (坐斗)
    add_box_eng(bm, cx - 0.085, cx + 0.085, y0, y0 + 0.062, cz - 0.085, cz + 0.085, m_wood, uv_scale=0.90, bevel=0.007)

    # 2. Longitudinal bracket arm (泥道拱) parallel to beam & Transverse cantilever arm (华拱) projecting outward
    arm_y0, arm_y1 = y0 + 0.062, y0 + 0.122
    if abs(out_z) > 0.5 and abs(out_x) < 0.5:
        add_box_eng(bm, cx - 0.21, cx + 0.21, arm_y0, arm_y1, cz - 0.048, cz + 0.048, m_wood, uv_scale=0.90, bevel=0.0)
        z_tip = cz + out_z * 0.26
        z_back = cz - out_z * 0.14
        add_box_eng(bm, cx - 0.048, cx + 0.048, arm_y0, arm_y1, min(z_back, z_tip), max(z_back, z_tip), m_wood, uv_scale=0.90, bevel=0.0)
        for dx in (-0.17, 0.0, 0.17):
            add_box_eng(bm, cx + dx - 0.042, cx + dx + 0.042, arm_y1, arm_y1 + 0.048, cz - 0.046, cz + 0.046, m_wood, uv_scale=1.0, bevel=0.0)
        add_box_eng(bm, cx - 0.048, cx + 0.048, arm_y1, arm_y1 + 0.052, z_tip - out_z * 0.075, z_tip + out_z * 0.015, m_wood, uv_scale=1.0, bevel=0.0)
    elif abs(out_x) > 0.5 and abs(out_z) < 0.5:
        add_box_eng(bm, cx - 0.048, cx + 0.048, arm_y0, arm_y1, cz - 0.21, cz + 0.21, m_wood, uv_scale=0.90, bevel=0.0)
        x_tip = cx + out_x * 0.26
        x_back = cx - out_x * 0.14
        add_box_eng(bm, min(x_back, x_tip), max(x_back, x_tip), arm_y0, arm_y1, cz - 0.048, cz + 0.048, m_wood, uv_scale=0.90, bevel=0.0)
        for dz in (-0.17, 0.0, 0.17):
            add_box_eng(bm, cx - 0.046, cx + 0.046, arm_y1, arm_y1 + 0.048, cz + dz - 0.042, cz + dz + 0.042, m_wood, uv_scale=1.0, bevel=0.0)
        add_box_eng(bm, x_tip - out_x * 0.075, x_tip + out_x * 0.015, arm_y1, arm_y1 + 0.052, cz - 0.048, cz + 0.048, m_wood, uv_scale=1.0, bevel=0.0)
    else:
        x_tip, x_back = cx + out_x * 0.27, cx - out_x * 0.14
        z_tip, z_back = cz + out_z * 0.27, cz - out_z * 0.14
        add_box_eng(bm, min(x_back, x_tip), max(x_back, x_tip), arm_y0, arm_y1, cz - 0.050, cz + 0.050, m_wood, uv_scale=0.90, bevel=0.0)
        add_box_eng(bm, cx - 0.050, cx + 0.050, arm_y0, arm_y1, min(z_back, z_tip), max(z_back, z_tip), m_wood, uv_scale=0.90, bevel=0.0)
        add_beam_eng(bm, (cx, arm_y0 + 0.03, cz), (cx + out_x * 0.36, arm_y0 + 0.08, cz + out_z * 0.36), width=0.078, height=0.068, mat_idx=m_wood, uv_scale=0.90, bevel=0.0)
        add_box_eng(bm, x_tip - out_x * 0.07, x_tip + out_x * 0.02, arm_y1, arm_y1 + 0.052, cz - 0.05, cz + 0.05, m_wood, uv_scale=1.0, bevel=0.0)
        add_box_eng(bm, cx - 0.05, cx + 0.05, arm_y1, arm_y1 + 0.052, z_tip - out_z * 0.07, z_tip + out_z * 0.02, m_wood, uv_scale=1.0, bevel=0.0)


def _build_dougong_and_rafters(bm: bmesh.types.BMesh):
    """Build 16 simplified dougong clusters, projecting eave purlins, attic closure box, and exposed rafters (排椽)."""
    m_wood = MAT_IDX["mat_redwood"]

    # 1. Attic timber frieze box closing the space between top beams (y=2.97) and roof deck underside (y=3.45)
    # Recessed safely behind the columns/eave overhang so exterior looks like deep shadowed timber framing
    add_box_eng(
        bm,
        -WALL_SIDE_X - 0.12, WALL_SIDE_X + 0.12,
        COL_EAVE_BEAM_Y - 0.02, 3.48,
        WALL_BACK_Z - 0.02, WALL_FRONT_Z + 0.42,
        m_wood, uv_scale=0.55,
    )

    # 2. 16 Dougong Bracket Clusters (10 column-top + 6 inter-column 补间铺作)
    # Front face (z = 1.75)
    _add_dougong_cluster(bm, -2.40, 1.75, -1.0, 1.0)
    _add_dougong_cluster(bm, -1.62, 1.75, 0.0, 1.0)
    _add_dougong_cluster(bm, -0.85, 1.75, 0.0, 1.0)
    _add_dougong_cluster(bm, 0.00, 1.75, 0.0, 1.0)
    _add_dougong_cluster(bm, 0.85, 1.75, 0.0, 1.0)
    _add_dougong_cluster(bm, 1.62, 1.75, 0.0, 1.0)
    _add_dougong_cluster(bm, 2.40, 1.75, 1.0, 1.0)
    # Back face (z = -1.70)
    _add_dougong_cluster(bm, -2.40, -1.70, -1.0, -1.0)
    _add_dougong_cluster(bm, -0.85, -1.70, 0.0, -1.0)
    _add_dougong_cluster(bm, 0.85, -1.70, 0.0, -1.0)
    _add_dougong_cluster(bm, 2.40, -1.70, 1.0, -1.0)
    # Left & Right side faces (x = +-2.40)
    for sx in (-1.0, 1.0):
        _add_dougong_cluster(bm, sx * 2.40, 0.95, sx, 0.0)
        _add_dougong_cluster(bm, sx * 2.40, 0.15, sx, 0.0)
        _add_dougong_cluster(bm, sx * 2.40, -0.78, sx, 0.0)

    # 3. Continuous Projecting Eave Purlin Beam (挑檐桁) resting atop dougong arms
    py0, py1 = COL_EAVE_BEAM_Y + 0.24, COL_EAVE_BEAM_Y + 0.33  # 3.21..3.30
    add_box_eng(bm, -2.74, 2.74, py0, py1, 1.94, 2.04, m_wood, uv_scale=0.60, bevel=0.006)
    add_box_eng(bm, -2.74, 2.74, py0, py1, -2.00, -1.90, m_wood, uv_scale=0.60, bevel=0.006)
    add_box_eng(bm, -2.72, -2.62, py0, py1, -2.00, 2.04, m_wood, uv_scale=0.60, bevel=0.006)
    add_box_eng(bm, 2.62, 2.72, py0, py1, -2.00, 2.04, m_wood, uv_scale=0.60, bevel=0.006)

    # 4. Exposed Projecting Timber Rafters (檐下排椽) following concave curve strictly BENEATH roof soffit (-0.145m)!
    # Split into 2 segments along vl (0.45->0.73->0.98) so straight chords NEVER poke up through the concave corner roof!
    n_raf_fb = 23
    for sign_z in (1.0, -1.0):
        for i in range(n_raf_fb):
            u = lerp(-0.90, 0.90, i / float(n_raf_fb - 1))
            p0 = roof_eval_lower_fb(u * 0.86, 0.48, sign_z)
            p1 = roof_eval_lower_fb(u * 0.93, 0.74, sign_z)
            p2 = roof_eval_lower_fb(u, 0.98, sign_z)
            add_beam_eng(bm, (p0[0], p0[1] - 0.145, p0[2]), (p1[0], p1[1] - 0.145, p1[2]), width=0.046, height=0.056, mat_idx=m_wood, uv_scale=0.80, bevel=0.0)
            add_beam_eng(bm, (p1[0], p1[1] - 0.145, p1[2]), (p2[0], p2[1] - 0.135, p2[2]), width=0.046, height=0.056, mat_idx=m_wood, uv_scale=0.80, bevel=0.0)

    # Left & Right side rafters
    n_raf_s = 15
    for sign_x in (-1.0, 1.0):
        for i in range(n_raf_s):
            u = lerp(-0.88, 0.88, i / float(n_raf_s - 1))
            p0 = roof_eval_lower_side(u * 0.86, 0.48, sign_x)
            p1 = roof_eval_lower_side(u * 0.93, 0.74, sign_x)
            p2 = roof_eval_lower_side(u, 0.98, sign_x)
            add_beam_eng(bm, (p0[0], p0[1] - 0.145, p0[2]), (p1[0], p1[1] - 0.145, p1[2]), width=0.046, height=0.056, mat_idx=m_wood, uv_scale=0.80, bevel=0.0)
            add_beam_eng(bm, (p1[0], p1[1] - 0.145, p1[2]), (p2[0], p2[1] - 0.135, p2[2]), width=0.046, height=0.056, mat_idx=m_wood, uv_scale=0.80, bevel=0.0)

    # Four Heavy Diagonal Corner Flying Beams (老角梁 + 仔角梁) safely beneath corner roof soffit (-0.155m)!
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            p_in = roof_eval_hip_seam(0.35, sx, sz)
            p_mid = roof_eval_hip_seam(0.70, sx, sz)
            p_tip = roof_eval_hip_seam(0.98, sx, sz)
            add_beam_eng(bm, (p_in[0], p_in[1] - 0.155, p_in[2]), (p_mid[0], p_mid[1] - 0.155, p_mid[2]), width=0.082, height=0.085, mat_idx=m_wood, uv_scale=0.75, bevel=0.0)
            add_beam_eng(bm, (p_mid[0], p_mid[1] - 0.155, p_mid[2]), (p_tip[0], p_tip[1] - 0.140, p_tip[2]), width=0.072, height=0.075, mat_idx=m_wood, uv_scale=0.75, bevel=0.0)


def build_roof_and_eaves(bm: bmesh.types.BMesh):
    _build_roof_decks(bm)
    _build_3d_tube_tiles(bm)
    _build_ridges_and_finials(bm)
    _build_gables_and_round_windows(bm)
    _build_dougong_and_rafters(bm)
