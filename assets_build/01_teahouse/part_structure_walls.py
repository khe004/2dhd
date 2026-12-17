"""Build timber frame (雕石柱础 + 红木立柱 + 额枋雀替 + 前廊围栏), recessed plaster walls,
true 3D openwork lattice windows (镂空花格窗), open double lattice doors (敞开双扇格栅门),
and interior tea room (地板 + 木桌 + 茶壶茶杯 + 方木凳).
"""

import math
import bmesh
from config import (
    MAT_IDX,
    COL_XS,
    COL_ZS,
    COL_BASE_Y,
    COL_EAVE_BEAM_Y,
    WALL_FRONT_Z,
    WALL_BACK_Z,
    WALL_SIDE_X,
    DOOR_HALF_W,
    INTERIOR_FLOOR_Y,
)
from bmesh_utils import (
    add_box_eng,
    add_oriented_box_eng,
    add_lathe_eng,
    add_sweep_eng,
)


def _build_column_and_base(bm: bmesh.types.BMesh, ex: float, ez: float):
    """Carved 3-tier stone column base (雕石柱础) + subtly tapered redwood column (红木立柱)."""
    m_stone = MAT_IDX["mat_stone_block"]
    m_dark = MAT_IDX["mat_stone_dark"]
    m_wood = MAT_IDX["mat_redwood"]

    y0 = COL_BASE_Y
    # 1. Square beveled granite base plinth (0.28m x 0.28m)
    add_box_eng(bm, ex - 0.145, ex + 0.145, y0, y0 + 0.055, ez - 0.145, ez + 0.145, m_dark, uv_scale=0.65, bevel=0.012)
    # 2. Carved lotus-drum stone cushion (覆盆式柱础)
    drum_profile = [
        (y0 + 0.055, 0.132),
        (y0 + 0.075, 0.144),
        (y0 + 0.105, 0.136),
        (y0 + 0.128, 0.114),
        (y0 + 0.148, 0.104),
    ]
    add_lathe_eng(bm, (ex, ez), drum_profile, segs=12, mat_idx=m_stone, uv_scale_u=1.0, uv_scale_v=0.35, smooth=True)

    # 3. Redwood column with subtle classical entasis taper (r=0.098 -> 0.088)
    col_profile = [
        (y0 + 0.145, 0.098),
        (y0 + 0.85, 0.096),
        (y0 + 1.65, 0.092),
        (COL_EAVE_BEAM_Y + 0.02, 0.087),
    ]
    add_lathe_eng(bm, (ex, ez), col_profile, segs=12, mat_idx=m_wood, uv_scale_u=0.8, uv_scale_v=1.6, smooth=True)

    # 4. Subtle carved wooden necking collar near capital
    collar_profile = [
        (COL_EAVE_BEAM_Y - 0.15, 0.090),
        (COL_EAVE_BEAM_Y - 0.14, 0.102),
        (COL_EAVE_BEAM_Y - 0.11, 0.102),
        (COL_EAVE_BEAM_Y - 0.10, 0.090),
    ]
    add_lathe_eng(bm, (ex, ez), collar_profile, segs=12, mat_idx=m_wood, uv_scale_u=0.6, uv_scale_v=0.2, smooth=False)


def _build_veranda_railing(bm: bmesh.types.BMesh, p0_xz, p1_xz, base_y: float = COL_BASE_Y, height: float = 0.62):
    """Chinese timber veranda balustrade (寻杖栏杆) between two XZ points."""
    m_wood = MAT_IDX["mat_redwood"]
    x0, z0 = p0_xz
    x1, z1 = p1_xz
    dx, dz = x1 - x0, z1 - z0
    length = math.hypot(dx, dz)
    if length < 0.12:
        return
    yaw_deg = math.degrees(math.atan2(dx, dz))  # +Z is 0 deg -> swap so local X is length
    # Actually orient local X along segment:
    # In Engine Y-up, rotating around Y by rot_y turns local +X -> (cos(a), 0, -sin(a))
    ang_deg = math.degrees(math.atan2(-dz, dx))
    mx, mz = (x0 + x1) * 0.5, (z0 + z1) * 0.5

    def add_seg_bar(y_center, h_bar, thick, bevel=0.005):
        add_oriented_box_eng(
            bm, (mx, y_center, mz), (length, h_bar, thick),
            rot_y_deg=ang_deg, mat_idx=m_wood, uv_scale=0.65, bevel=bevel,
        )

    # Bottom curb sill, lower skirt rail, upper sub-rail, wide chamfered top handrail (寻杖)
    add_seg_bar(base_y + 0.045, 0.055, 0.072, bevel=0.006)
    add_seg_bar(base_y + 0.155, 0.044, 0.056, bevel=0.005)
    add_seg_bar(base_y + height - 0.125, 0.042, 0.056, bevel=0.005)
    add_seg_bar(base_y + height - 0.025, 0.052, 0.092, bevel=0.009)

    # Vertical square balusters between lower skirt rail and upper sub-rail
    n_bal = max(3, int(round(length / 0.14)))
    for i in range(1, n_bal):
        t = i / float(n_bal)
        bx = x0 + dx * t
        bz = z0 + dz * t
        add_oriented_box_eng(
            bm, (bx, base_y + (0.155 + height - 0.125) * 0.5, bz),
            (0.036, (height - 0.28), 0.036),
            rot_y_deg=ang_deg, mat_idx=m_wood, uv_scale=0.75, bevel=0.0,
        )
        # Upper frieze short decorative pins (冰盘格)
        if i % 2 == 1:
            add_oriented_box_eng(
                bm, (bx, base_y + height - 0.075, bz),
                (0.034, 0.078, 0.034),
                rot_y_deg=ang_deg, mat_idx=m_wood, uv_scale=0.75, bevel=0.0,
            )

    # Slightly thicker end stile posts hugging the adjacent columns
    for t_end in (0.04, 0.96):
        px = x0 + dx * t_end
        pz = z0 + dz * t_end
        add_oriented_box_eng(
            bm, (px, base_y + height * 0.52, pz),
            (0.068, height * 1.04, 0.068),
            rot_y_deg=ang_deg, mat_idx=m_wood, uv_scale=0.70, bevel=0.0,
        )


def _build_spandrel_bracket(bm: bmesh.types.BMesh, col_x: float, col_z: float, dir_x: float, dir_z: float, beam_bot_y: float):
    """Stepped carved wooden Chinese spandrel bracket (雀替) tucked beneath eave beam."""
    m_wood = MAT_IDX["mat_redwood"]
    # 3 stepped tiers stepping out along (dir_x, dir_z)
    tiers = [
        (0.05, 0.34, 0.075),
        (0.05, 0.24, 0.065),
        (0.05, 0.15, 0.055),
    ]
    cur_y = beam_bot_y
    thick = 0.064
    for d0, d1, h in tiers:
        y1 = cur_y
        y0 = cur_y - h
        cur_y = y0
        if abs(dir_x) > 0.5:
            x_a = col_x + dir_x * d0
            x_b = col_x + dir_x * d1
            add_box_eng(bm, min(x_a, x_b), max(x_a, x_b), y0, y1, col_z - thick * 0.5, col_z + thick * 0.5, m_wood, uv_scale=0.75, bevel=0.0)
        else:
            z_a = col_z + dir_z * d0
            z_b = col_z + dir_z * d1
            add_box_eng(bm, col_x - thick * 0.5, col_x + thick * 0.5, y0, y1, min(z_a, z_b), max(z_a, z_b), m_wood, uv_scale=0.75, bevel=0.0)


def _add_lattice_window(
    bm: bmesh.types.BMesh,
    center_eng,
    width: float,
    height: float,
    facing: str,
    cols: int = 4,
    rows: int = 4,
):
    """True 3D Chinese openwork wooden lattice window (外木框 + 立体窗棂 + 内发光窗纸).
    facing: '+Z' (front), '-Z' (back), '-X' (left), '+X' (right).
    """
    m_wood = MAT_IDX["mat_redwood"]
    m_paper = MAT_IDX["mat_lattice_emissive"]
    cx, cy, cz = center_eng

    frame_t = 0.062   # Outer frame bar width
    frame_d = 0.095   # Frame depth protruding proud of wall
    muntin_w = 0.024  # 3D lattice bar thickness
    muntin_d = 0.036  # Protruding cleanly on both sides of recessed rice paper
    paper_d = 0.014

    def place_local(lu0, lu1, ly0, ly1, ld0, ld1, mat_idx, bevel=0.004, map_paper=False):
        # Local u along window width, y vertical, d along outward normal
        if facing == "+Z":
            x0, x1 = cx + lu0, cx + lu1
            z0, z1 = cz + ld0, cz + ld1
        elif facing == "-Z":
            x0, x1 = cx - lu1, cx - lu0
            z0, z1 = cz - ld1, cz - ld0
        elif facing == "-X":
            x0, x1 = cx - ld1, cx - ld0
            z0, z1 = cz + lu0, cz + lu1
        else:  # "+X"
            x0, x1 = cx + ld0, cx + ld1
            z0, z1 = cz - lu1, cz - lu0

        faces = add_box_eng(bm, x0, x1, cy + ly0, cy + ly1, z0, z1, mat_idx, uv_scale=0.75, bevel=bevel)
        if map_paper:
            # Map glowing rice paper cleanly to [0..1, 0..1] for warm center glow vignette
            uv = bm.loops.layers.uv.get("UVMap")
            w_span = max(1e-4, lu1 - lu0)
            h_span = max(1e-4, ly1 - ly0)
            for f in faces:
                for lp in f.loops:
                    co = lp.vert.co  # Blender (bx=ex, by=-ez, bz=ey)
                    ex, ey, ez = co.x, co.z, -co.y
                    if facing in ("+Z", "-Z"):
                        u = (ex - (cx + lu0)) / w_span
                    else:
                        u = (ez - (cz + lu0)) / w_span
                    v = (ey - (cy + ly0)) / h_span
                    lp[uv].uv = (max(0.0, min(1.0, u)), max(0.0, min(1.0, v)))

    hw = width * 0.5
    hh = height * 0.5
    hd = frame_d * 0.5

    # 1. Outer thick molded redwood frame (top, bottom, left, right) + projecting sill lip
    place_local(-hw, hw, hh - frame_t, hh, -hd, hd, m_wood, bevel=0.006)
    place_local(-hw - 0.025, hw + 0.025, -hh, -hh + frame_t, -hd, hd + 0.022, m_wood, bevel=0.007)
    place_local(-hw, -hw + frame_t, -hh + frame_t, hh - frame_t, -hd, hd, m_wood, bevel=0.006)
    place_local(hw - frame_t, hw, -hh + frame_t, hh - frame_t, -hd, hd, m_wood, bevel=0.006)

    iw = hw - frame_t
    ih = hh - frame_t

    # 2. Inner recessed warm glowing Xuan rice paper pane
    place_local(-iw, iw, -ih, ih, -paper_d * 0.5, paper_d * 0.5, m_paper, bevel=0.0, map_paper=True)

    # 3. True 3D wooden lattice muntin grid (步步锦 / 井字格双边窗棂) proud of the paper
    md = muntin_d * 0.5
    mw = muntin_w * 0.5
    # Inner sub-border bars (creates authentic Chinese double-rim framing!)
    sub_inset = 0.078
    if iw > sub_inset + 0.06 and ih > sub_inset + 0.06:
        for sy in (-ih + sub_inset, ih - sub_inset):
            place_local(-iw, iw, sy - mw, sy + mw, -md, md, m_wood, bevel=0.0)
        for su in (-iw + sub_inset, iw - sub_inset):
            place_local(su - mw, su + mw, -ih, ih, -md, md, m_wood, bevel=0.0)

    # Vertical interior muntins
    for c in range(1, cols):
        u = -iw + (2.0 * iw) * (c / float(cols))
        place_local(u - mw, u + mw, -ih, ih, -md, md, m_wood, bevel=0.0)
    # Horizontal interior muntins
    for r in range(1, rows):
        y = -ih + (2.0 * ih) * (r / float(rows))
        place_local(-iw, iw, y - mw, y + mw, -md, md, m_wood, bevel=0.0)

    # Central heavier double-leaf meeting mullion (窗梃) for two-panel Chinese window realism
    place_local(-0.018, 0.018, -ih, ih, -md - 0.005, md + 0.005, m_wood, bevel=0.0)


def _add_open_lattice_door_leaf(bm: bmesh.types.BMesh, hinge_eng, leaf_w: float, leaf_h: float, swing_yaw_deg: float):
    """Sculpted 3D Chinese lattice door leaf (隔扇门: lower carved wood apron + upper 3D lattice over glowing paper).
    Built in local coordinates extending along +X from hinge (0..leaf_w), rotated around Engine Y by swing_yaw_deg.
    """
    m_wood = MAT_IDX["mat_redwood"]
    m_plank = MAT_IDX["mat_wood_plank"]
    m_paper = MAT_IDX["mat_lattice_emissive"]

    hx, hy, hz = hinge_eng
    rad = math.radians(swing_yaw_deg)
    ca, sa = math.cos(rad), math.sin(rad)

    def place_leaf_box(lu0, lu1, ly0, ly1, ld0, ld1, mat_idx, bevel=0.004):
        lcu = (lu0 + lu1) * 0.5
        lcy = (ly0 + ly1) * 0.5
        lcd = (ld0 + ld1) * 0.5
        # Rotate (lcu, lcd) around Engine Y: ex = hx + lcu*ca + lcd*sa, ez = hz - lcu*sa + lcd*ca
        ex = hx + lcu * ca + lcd * sa
        ez = hz - lcu * sa + lcd * ca
        ey = hy + lcy
        add_oriented_box_eng(
            bm, (ex, ey, ez), (lu1 - lu0, ly1 - ly0, ld1 - ld0),
            rot_y_deg=swing_yaw_deg, mat_idx=mat_idx, uv_scale=0.80, bevel=bevel,
        )

    thick = 0.044
    ht = thick * 0.5
    stile = 0.056
    skirt_h = 0.56  # Lower wooden dado panel height

    # Outer stiles & rails (bottom, dado mid-rail, top rail)
    place_leaf_box(0.0, stile, 0.0, leaf_h, -ht, ht, m_wood, bevel=0.0)
    place_leaf_box(leaf_w - stile, leaf_w, 0.0, leaf_h, -ht, ht, m_wood, bevel=0.0)
    place_leaf_box(stile, leaf_w - stile, 0.0, 0.065, -ht, ht, m_wood, bevel=0.0)
    place_leaf_box(stile, leaf_w - stile, skirt_h - 0.045, skirt_h + 0.015, -ht, ht, m_wood, bevel=0.0)
    place_leaf_box(stile, leaf_w - stile, leaf_h - 0.065, leaf_h, -ht, ht, m_wood, bevel=0.0)

    # Lower recessed carved wooden skirt panel (裙板) + inner relief molding
    place_leaf_box(stile, leaf_w - stile, 0.065, skirt_h - 0.045, -0.012, 0.012, m_plank, bevel=0.0)
    place_leaf_box(stile + 0.045, leaf_w - stile - 0.045, 0.115, skirt_h - 0.095, -0.019, 0.019, m_wood, bevel=0.0)

    # Upper glowing rice paper pane
    u0, u1 = stile, leaf_w - stile
    y0, y1 = skirt_h + 0.015, leaf_h - 0.065
    place_leaf_box(u0, u1, y0, y1, -0.007, 0.007, m_paper, bevel=0.0)

    # Upper 3D wooden lattice muntin grid (3 cols x 5 rows)
    mw = 0.011
    md = 0.017
    for c in range(1, 3):
        uc = u0 + (u1 - u0) * (c / 3.0)
        place_leaf_box(uc - mw, uc + mw, y0, y1, -md, md, m_wood, bevel=0.0)
    for r in range(1, 5):
        yr = y0 + (y1 - y0) * (r / 5.0)
        place_leaf_box(u0, u1, yr - mw, yr + mw, -md, md, m_wood, bevel=0.0)


def _build_wall_with_opening(
    bm: bmesh.types.BMesh,
    span_min: float, span_max: float,
    y_bot: float, y_top: float,
    plane_coord: float,
    wall_thick: float,
    axis: str,
    win_center_u: float, win_w: float,
    win_center_y: float, win_h: float,
    facing: str,
    win_cols: int = 4,
    win_rows: int = 4,
):
    """Build a solid plaster wall panel WITH a true recessed hole for a 3D lattice window (zero Z-fighting!).
    axis='Z': wall lies along X at ez=plane_coord (outer face at plane_coord, inward toward interior).
    axis='X': wall lies along Z at ex=plane_coord.
    """
    m_plaster = MAT_IDX["mat_plaster"]
    m_wood = MAT_IDX["mat_redwood"]
    m_dark = MAT_IDX["mat_stone_dark"]

    # Determine thickness range extending INWARD from outer face plane_coord
    inward = -wall_thick if facing in ("+Z", "+X") else wall_thick
    c0 = min(plane_coord, plane_coord + inward)
    c1 = max(plane_coord, plane_coord + inward)
    c_mid = (c0 + c1) * 0.5

    def add_seg(u0, u1, yy0, yy1, mat_idx, extra_out=0.0, bevel=0.0):
        if u1 - u0 < 1e-4 or yy1 - yy0 < 1e-4:
            return
        cc0, cc1 = c0, c1
        if extra_out > 0.0:
            if facing in ("+Z", "+X"):
                cc1 += extra_out
            else:
                cc0 -= extra_out
        if axis == "Z":
            add_box_eng(bm, u0, u1, yy0, yy1, cc0, cc1, mat_idx, uv_scale=0.55, bevel=bevel)
        else:
            add_box_eng(bm, cc0, cc1, yy0, yy1, u0, u1, mat_idx, uv_scale=0.55, bevel=bevel)

    wu0 = win_center_u - win_w * 0.5
    wu1 = win_center_u + win_w * 0.5
    wy0 = win_center_y - win_h * 0.5
    wy1 = win_center_y + win_h * 0.5

    # Lower stone baseboard plinth strip (y_bot .. y_bot+0.09)
    base_h = 0.09
    add_seg(span_min, span_max, y_bot, y_bot + base_h, m_dark, extra_out=0.012, bevel=0.004)
    # Dark wood dado rail trim right above baseboard & right under window sill
    add_seg(span_min, span_max, y_bot + base_h, y_bot + base_h + 0.045, m_wood, extra_out=0.016, bevel=0.004)
    # Plaster below window
    add_seg(span_min, span_max, y_bot + base_h + 0.045, wy0, m_plaster)
    # Plaster above window
    add_seg(span_min, span_max, wy1, y_top - 0.10, m_plaster)
    # Upper timber frieze header strip
    add_seg(span_min, span_max, y_top - 0.10, y_top, m_wood, extra_out=0.015, bevel=0.004)
    # Left & Right plaster piers beside window
    add_seg(span_min, wu0, wy0, wy1, m_plaster)
    add_seg(wu1, span_max, wy0, wy1, m_plaster)

    # Vertical corner/bay timber trim pilasters at ends
    pil_w = 0.075
    add_seg(span_min, span_min + pil_w, y_bot + base_h, y_top, m_wood, extra_out=0.018, bevel=0.005)
    add_seg(span_max - pil_w, span_max, y_bot + base_h, y_top, m_wood, extra_out=0.018, bevel=0.005)

    # Insert 3D openwork lattice window cleanly centered in opening depth
    if axis == "Z":
        win_center = (win_center_u, win_center_y, c_mid)
    else:
        win_center = (c_mid, win_center_y, win_center_u)
    _add_lattice_window(bm, win_center, win_w, win_h, facing=facing, cols=win_cols, rows=win_rows)


def _build_interior_furniture(bm: bmesh.types.BMesh):
    """Interior wooden plank floor, beamed ceiling, Chinese tea table, teapot & cups, and 2 stools."""
    m_wood = MAT_IDX["mat_redwood"]
    m_plank = MAT_IDX["mat_wood_plank"]
    m_ceramic = MAT_IDX["mat_plaster"]

    # 1. Interior planked floor (y=0.672..0.690)
    add_box_eng(
        bm,
        -WALL_SIDE_X + 0.10, WALL_SIDE_X - 0.10,
        COL_BASE_Y + 0.002, INTERIOR_FLOOR_Y,
        WALL_BACK_Z + 0.10, WALL_FRONT_Z - 0.08,
        m_plank, uv_scale=0.65,
    )

    # 2. Interior wooden ceiling soffit & dark exposed ceiling tie beams (so interior never looks hollow)
    add_box_eng(
        bm,
        -WALL_SIDE_X + 0.06, WALL_SIDE_X - 0.06,
        COL_EAVE_BEAM_Y - 0.04, COL_EAVE_BEAM_Y + 0.03,
        WALL_BACK_Z + 0.06, WALL_FRONT_Z - 0.04,
        m_plank, uv_scale=0.55,
    )
    for bx in (-1.35, -0.45, 0.45, 1.35):
        add_box_eng(bm, bx - 0.055, bx + 0.055, COL_EAVE_BEAM_Y - 0.12, COL_EAVE_BEAM_Y - 0.04, WALL_BACK_Z + 0.10, WALL_FRONT_Z - 0.08, m_wood, uv_scale=0.65, bevel=0.005)

    # 3. Chinese Tea Table (方茶桌) centered at (0.0, 0.69, 0.05) per parts.json
    tx, ty, tz = 0.0, INTERIOR_FLOOR_Y, 0.05
    tw, td, th = 0.96, 0.64, 0.56
    # Beveled tabletop slab
    add_box_eng(bm, tx - tw * 0.5, tx + tw * 0.5, ty + th - 0.048, ty + th, tz - td * 0.5, tz + td * 0.5, m_wood, uv_scale=0.80, bevel=0.009)
    # Recessed carved apron rails (牙条) beneath top
    ap_x, ap_z = tw * 0.5 - 0.045, td * 0.5 - 0.045
    add_box_eng(bm, tx - ap_x, tx + ap_x, ty + th - 0.125, ty + th - 0.048, tz + ap_z - 0.035, tz + ap_z, m_wood, uv_scale=0.80, bevel=0.004)
    add_box_eng(bm, tx - ap_x, tx + ap_x, ty + th - 0.125, ty + th - 0.048, tz - ap_z, tz - ap_z + 0.035, m_wood, uv_scale=0.80, bevel=0.004)
    add_box_eng(bm, tx - ap_x, tx - ap_x + 0.035, ty + th - 0.125, ty + th - 0.048, tz - ap_z, tz + ap_z, m_wood, uv_scale=0.80, bevel=0.004)
    add_box_eng(bm, tx + ap_x - 0.035, tx + ap_x, ty + th - 0.125, ty + th - 0.048, tz - ap_z, tz + ap_z, m_wood, uv_scale=0.80, bevel=0.004)

    # 4 legs with lower stretchers (罗锅枨) and subtle horse-hoof foot blocks
    leg_off_x, leg_off_z = ap_x - 0.030, ap_z - 0.030
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            lx = tx + sx * leg_off_x
            lz = tz + sz * leg_off_z
            add_box_eng(bm, lx - 0.030, lx + 0.030, ty, ty + th - 0.048, lz - 0.030, lz + 0.030, m_wood, uv_scale=0.85, bevel=0.005)
            # Subtle flared foot pad
            add_box_eng(bm, lx - 0.036, lx + 0.036, ty, ty + 0.035, lz - 0.036, lz + 0.036, m_wood, uv_scale=0.85, bevel=0.004)
    # Lower perimeter stretchers
    st_y0, st_y1 = ty + 0.13, ty + 0.165
    add_box_eng(bm, tx - leg_off_x, tx + leg_off_x, st_y0, st_y1, tz + leg_off_z - 0.016, tz + leg_off_z + 0.016, m_wood, uv_scale=0.85)
    add_box_eng(bm, tx - leg_off_x, tx + leg_off_x, st_y0, st_y1, tz - leg_off_z - 0.016, tz - leg_off_z + 0.016, m_wood, uv_scale=0.85)
    add_box_eng(bm, tx - leg_off_x - 0.016, tx - leg_off_x + 0.016, st_y0, st_y1, tz - leg_off_z, tz + leg_off_z, m_wood, uv_scale=0.85)
    add_box_eng(bm, tx + leg_off_x - 0.016, tx + leg_off_x + 0.016, st_y0, st_y1, tz - leg_off_z, tz + leg_off_z, m_wood, uv_scale=0.85)

    # 4. Wooden Tea Tray + Sculpted Porcelain Teapot & 2 Tea Cups on tabletop
    top_y = ty + th
    add_box_eng(bm, tx - 0.21, tx + 0.21, top_y, top_y + 0.020, tz - 0.14, tz + 0.14, m_plank, uv_scale=1.0, bevel=0.004)

    # Lathed ceramic teapot (clearly visible pale ceramic belly matching reference image!)
    pot_x, pot_z = tx - 0.03, tz + 0.01
    pot_y = top_y + 0.020
    pot_profile = [
        (pot_y, 0.055),
        (pot_y + 0.025, 0.088),
        (pot_y + 0.068, 0.098),
        (pot_y + 0.112, 0.078),
        (pot_y + 0.134, 0.052),
        (pot_y + 0.148, 0.056),  # Lid rim
        (pot_y + 0.165, 0.024),
        (pot_y + 0.180, 0.016),  # Lid finial knob
    ]
    add_lathe_eng(bm, (pot_x, pot_z), pot_profile, segs=12, mat_idx=m_ceramic, smooth=True)
    # Curved spout
    spout_pts = [
        (pot_x + 0.075, pot_y + 0.060, pot_z),
        (pot_x + 0.115, pot_y + 0.085, pot_z),
        (pot_x + 0.140, pot_y + 0.128, pot_z),
        (pot_x + 0.152, pot_y + 0.140, pot_z),
    ]
    cs_sp = [(0.015 * math.cos(a), 0.015 * math.sin(a)) for a in [i * math.pi / 3.0 for i in range(6)]]
    add_sweep_eng(bm, spout_pts, cs_sp, m_ceramic, smooth=True)
    # Curved C-handle
    handle_pts = [
        (pot_x - 0.072, pot_y + 0.115, pot_z),
        (pot_x - 0.130, pot_y + 0.112, pot_z),
        (pot_x - 0.140, pot_y + 0.075, pot_z),
        (pot_x - 0.122, pot_y + 0.042, pot_z),
        (pot_x - 0.075, pot_y + 0.040, pot_z),
    ]
    cs_hd = [(0.011 * math.cos(a), 0.011 * math.sin(a)) for a in [i * math.pi / 3.0 for i in range(6)]]
    add_sweep_eng(bm, handle_pts, cs_hd, m_ceramic, smooth=True)

    # Two porcelain teacups
    for cx, cz in ((tx + 0.11, tz + 0.06), (tx + 0.12, tz - 0.05)):
        cup_prof = [
            (pot_y, 0.022),
            (pot_y + 0.018, 0.032),
            (pot_y + 0.044, 0.034),
            (pot_y + 0.050, 0.028),
        ]
        add_lathe_eng(bm, (cx, cz), cup_prof, segs=10, mat_idx=m_ceramic, smooth=True)

    # 5. Two Chinese Square Wooden Stools (方木凳) flanking tea table
    for sx, yaw in ((-0.70, 8.0), (0.70, -11.0)):
        sw, sh = 0.32, 0.36
        scx, scz = sx, tz
        rad = math.radians(yaw)
        ca, sa = math.cos(rad), math.sin(rad)
        # Molded seat
        add_oriented_box_eng(bm, (scx, ty + sh - 0.020, scz), (sw, 0.040, sw), rot_y_deg=yaw, mat_idx=m_wood, uv_scale=0.90, bevel=0.007)
        # 4 stool legs + stretcher crossbars
        lo = sw * 0.5 - 0.042
        for lx_s in (-1.0, 1.0):
            for lz_s in (-1.0, 1.0):
                rx = scx + (lx_s * lo) * ca + (lz_s * lo) * sa
                rz = scz - (lx_s * lo) * sa + (lz_s * lo) * ca
                add_oriented_box_eng(bm, (rx, ty + (sh - 0.040) * 0.5, rz), (0.040, sh - 0.040, 0.040), rot_y_deg=yaw, mat_idx=m_wood, uv_scale=0.90, bevel=0.004)
        for off_s in (-lo, lo):
            # Front/back stretchers
            add_oriented_box_eng(bm, (scx + off_s * sa, ty + 0.10, scz + off_s * ca), (lo * 2.0, 0.028, 0.026), rot_y_deg=yaw, mat_idx=m_wood, uv_scale=0.90)
            # Left/right stretchers
            add_oriented_box_eng(bm, (scx + off_s * ca, ty + 0.10, scz - off_s * sa), (0.026, 0.028, lo * 2.0), rot_y_deg=yaw, mat_idx=m_wood, uv_scale=0.90)


def build_structure_and_walls(bm: bmesh.types.BMesh):
    m_wood = MAT_IDX["mat_redwood"]
    m_plaster = MAT_IDX["mat_plaster"]
    m_dark = MAT_IDX["mat_stone_dark"]
    m_paper = MAT_IDX["mat_lattice_emissive"]

    # 1. Columns & Carved Stone Bases (exact parts.json grid)
    for cx in COL_XS:
        for cz in COL_ZS:
            if abs(cz - 0.15) < 0.01 and abs(abs(cx) - 0.85) < 0.01:
                continue
            _build_column_and_base(bm, cx, cz)

    # 2. Perimeter Main Eave Beams (大额枋 + 平板枋)
    ey_beam0 = COL_EAVE_BEAM_Y - 0.11  # 2.86
    ey_beam1 = COL_EAVE_BEAM_Y + 0.02  # 2.99
    ey_plate1 = COL_EAVE_BEAM_Y + 0.08 # 3.05 (平板枋 supporting dougong)

    # Front & Back main beams
    for bz in (1.75, -1.70):
        add_box_eng(bm, -2.54, 2.54, ey_beam0, ey_beam1, bz - 0.075, bz + 0.075, m_wood, uv_scale=0.55, bevel=0.006)
        add_box_eng(bm, -2.58, 2.58, ey_beam1, ey_plate1, bz - 0.095, bz + 0.095, m_wood, uv_scale=0.55, bevel=0.006)
    # Left & Right main beams
    for bx in (-2.40, 2.40):
        add_box_eng(bm, bx - 0.075, bx + 0.075, ey_beam0, ey_beam1, -1.84, 1.89, m_wood, uv_scale=0.55, bevel=0.006)
        add_box_eng(bm, bx - 0.095, bx + 0.095, ey_beam1, ey_plate1, -1.88, 1.93, m_wood, uv_scale=0.55, bevel=0.006)

    # Front porch sub-beam (小额枋) & carved openwork frieze slats (花牙子/垫板) in left & right bays
    sub_y0, sub_y1 = ey_beam0 - 0.24, ey_beam0 - 0.165
    for x0, x1 in ((-2.32, -0.93), (0.93, 2.32)):
        add_box_eng(bm, x0, x1, sub_y0, sub_y1, 1.75 - 0.055, 1.75 + 0.055, m_wood, uv_scale=0.65, bevel=0.0)
        # Carved openwork frieze slats between sub-beam and main eave beam
        n_slats = 7
        for i in range(1, n_slats):
            sx = x0 + (x1 - x0) * (i / float(n_slats))
            add_box_eng(bm, sx - 0.022, sx + 0.022, sub_y1, ey_beam0, 1.75 - 0.032, 1.75 + 0.032, m_wood, uv_scale=0.75, bevel=0.0)

    # Side veranda sub-beams (front-left & front-right corner bays)
    for bx in (-2.40, 2.40):
        add_box_eng(bm, bx - 0.055, bx + 0.055, sub_y0, sub_y1, 0.23, 1.67, m_wood, uv_scale=0.65, bevel=0.0)
        for i in range(1, 7):
            sz = 0.23 + (1.67 - 0.23) * (i / 7.0)
            add_box_eng(bm, bx - 0.032, bx + 0.032, sub_y1, ey_beam0, sz - 0.022, sz + 0.022, m_wood, uv_scale=0.75, bevel=0.0)

    # Cross tie-beams (穿插枋) connecting outer columns back into recessed walls
    for cx in (-2.40, -0.85, 0.85, 2.40):
        add_box_eng(bm, cx - 0.055, cx + 0.055, ey_beam0 + 0.01, ey_beam1 - 0.01, WALL_FRONT_Z - 0.05, 1.75, m_wood, uv_scale=0.65, bevel=0.0)
    for cz in (1.75, 0.15, -1.70):
        add_box_eng(bm, -2.40, -WALL_SIDE_X + 0.04, ey_beam0 + 0.01, ey_beam1 - 0.01, cz - 0.055, cz + 0.055, m_wood, uv_scale=0.65, bevel=0.0)
        add_box_eng(bm, WALL_SIDE_X - 0.04, 2.40, ey_beam0 + 0.01, ey_beam1 - 0.01, cz - 0.055, cz + 0.055, m_wood, uv_scale=0.65, bevel=0.0)

    # Carved spandrel brackets (雀替) framing central doorway & corner porch bays
    _build_spandrel_bracket(bm, -0.85, 1.75, 1.0, 0.0, ey_beam0)
    _build_spandrel_bracket(bm, 0.85, 1.75, -1.0, 0.0, ey_beam0)
    _build_spandrel_bracket(bm, -0.85, 1.75, -1.0, 0.0, sub_y0)
    _build_spandrel_bracket(bm, 0.85, 1.75, 1.0, 0.0, sub_y0)
    _build_spandrel_bracket(bm, -2.40, 1.75, 1.0, 0.0, sub_y0)
    _build_spandrel_bracket(bm, 2.40, 1.75, -1.0, 0.0, sub_y0)
    _build_spandrel_bracket(bm, -2.40, 1.75, 0.0, -1.0, sub_y0)
    _build_spandrel_bracket(bm, -2.40, 0.15, 0.0, 1.0, sub_y0)

    # 3. Front Veranda Railings (前廊围栏) between outer columns, leaving center doorway clear
    _build_veranda_railing(bm, (-2.30, 1.75), (-0.95, 1.75))
    _build_veranda_railing(bm, (0.95, 1.75), (2.30, 1.75))
    # Short side porch corner return rails
    _build_veranda_railing(bm, (-2.40, 1.24), (-2.40, 1.66))
    _build_veranda_railing(bm, (2.40, 1.24), (2.40, 1.66))

    # 4. Recessed Exterior Walls with True Window Openings (zero Z-fighting!)
    w_thick = 0.14
    w_y0 = COL_BASE_Y
    w_y1 = COL_EAVE_BEAM_Y - 0.02

    # Front left bay (x in [-2.16, -0.70]) with glowing 3D lattice window
    _build_wall_with_opening(
        bm, -WALL_SIDE_X, -DOOR_HALF_W, w_y0, w_y1, WALL_FRONT_Z, w_thick, "Z",
        win_center_u=-1.43, win_w=1.02, win_center_y=1.96, win_h=1.06, facing="+Z", win_cols=4, win_rows=4,
    )
    # Front right bay (x in [0.70, 2.16]) with glowing 3D lattice window
    _build_wall_with_opening(
        bm, DOOR_HALF_W, WALL_SIDE_X, w_y0, w_y1, WALL_FRONT_Z, w_thick, "Z",
        win_center_u=1.43, win_w=1.02, win_center_y=1.96, win_h=1.06, facing="+Z", win_cols=4, win_rows=4,
    )

    # Left & Right side walls: split into 2 authentic bays at z=0.15 (aligned with mid side column!)
    for sign_x, facing in ((-1.0, "-X"), (1.0, "+X")):
        px = sign_x * WALL_SIDE_X
        # Front-side bay (z in [0.15, 1.22]): white plaster bay with dark redwood mid-rail & vertical timber trims (matches reference!)
        x_in = px - sign_x * w_thick
        x0, x1 = min(px, x_in), max(px, x_in)
        add_box_eng(bm, x0 - (0.012 if sign_x < 0 else 0.0), x1 + (0.012 if sign_x > 0 else 0.0), w_y0, w_y0 + 0.09, 0.15, WALL_FRONT_Z, m_dark, uv_scale=0.55)
        add_box_eng(bm, x0, x1, w_y0 + 0.09, w_y1 - 0.10, 0.15, WALL_FRONT_Z, m_plaster, uv_scale=0.55)
        # Decorative redwood horizontal waist rail & upper header on front-side plaster bay
        out_pad0 = 0.018 if sign_x < 0 else 0.0
        out_pad1 = 0.018 if sign_x > 0 else 0.0
        add_box_eng(bm, x0 - out_pad0, x1 + out_pad1, w_y0 + 0.09, w_y0 + 0.14, 0.15, WALL_FRONT_Z, m_wood, uv_scale=0.65)
        add_box_eng(bm, x0 - out_pad0, x1 + out_pad1, 1.38, 1.44, 0.15, WALL_FRONT_Z, m_wood, uv_scale=0.65, bevel=0.004)
        add_box_eng(bm, x0 - out_pad0, x1 + out_pad1, w_y1 - 0.10, w_y1, 0.15, WALL_FRONT_Z, m_wood, uv_scale=0.65)
        # Vertical corner/mid pilasters
        for pz in (0.19, 0.685, WALL_FRONT_Z - 0.04):
            add_box_eng(bm, x0 - out_pad0, x1 + out_pad1, w_y0 + 0.09, w_y1, pz - 0.038, pz + 0.038, m_wood, uv_scale=0.65, bevel=0.004)

        # Rear-side bay (z in [-1.62, 0.15]): plaster wall with glowing 3D lattice window
        _build_wall_with_opening(
            bm, WALL_BACK_Z, 0.15, w_y0, w_y1, px, w_thick, "X",
            win_center_u=-0.73, win_w=1.06, win_center_y=1.96, win_h=1.04, facing=facing, win_cols=4, win_rows=4,
        )

    # Back wall (z = -1.62): solid warm traditional interior wooden wainscot + plaster panels + carved tea-room backdrop
    # (Avoids blinding yellow backlight behind the tea table so the ceramic teapot & timber interior pop like the reference!)
    m_plank = MAT_IDX["mat_wood_plank"]
    bz0, bz1 = WALL_BACK_Z, WALL_BACK_Z + w_thick
    # Stone skirting & solid warm plaster core
    add_box_eng(bm, -WALL_SIDE_X, WALL_SIDE_X, w_y0, w_y0 + 0.09, bz0 - 0.012, bz1, m_dark, uv_scale=0.55)
    add_box_eng(bm, -WALL_SIDE_X, WALL_SIDE_X, w_y0 + 0.09, w_y1 - 0.10, bz0, bz1, m_plaster, uv_scale=0.55)
    # Interior warm dark timber wainscoting (裙板) & dado rail along back wall (visible through open front doorway!)
    add_box_eng(bm, -WALL_SIDE_X + 0.12, WALL_SIDE_X - 0.12, w_y0 + 0.04, 1.48, bz1 - 0.01, bz1 + 0.028, m_plank, uv_scale=0.65)
    add_box_eng(bm, -WALL_SIDE_X + 0.12, WALL_SIDE_X - 0.12, 1.48, 1.54, bz1 - 0.01, bz1 + 0.042, m_wood, uv_scale=0.65)
    add_box_eng(bm, -WALL_SIDE_X, WALL_SIDE_X, w_y1 - 0.10, w_y1, bz0 - 0.015, bz1 + 0.02, m_wood, uv_scale=0.65)
    # Interior decorative wooden shelving / scroll frame centered behind tea table (ex in [-0.72, 0.72])
    add_box_eng(bm, -0.68, 0.68, 1.72, 1.76, bz1, bz1 + 0.14, m_wood, uv_scale=0.75)
    add_box_eng(bm, -0.52, 0.52, 2.08, 2.12, bz1, bz1 + 0.12, m_wood, uv_scale=0.75)
    for px in (-2.08, -0.82, 0.82, 2.08):
        add_box_eng(bm, px - 0.042, px + 0.042, w_y0 + 0.09, w_y1, bz0 - 0.018, bz1 + 0.032, m_wood, uv_scale=0.65)
    # Two tasteful smaller glowing back-wing windows (hidden behind front wall bays from dead-front, lit from rear!)
    for sx in (-1.45, 1.45):
        _add_lattice_window(bm, (sx, 2.06, bz0 - 0.01), 0.72, 0.78, facing="-Z", cols=3, rows=3)

    # 5. Center Doorway Frame, Raised Threshold (门槛), Transom (门额亮格), & Open Double Lattice Doors
    dz_out = WALL_FRONT_Z
    dz_in = WALL_FRONT_Z - w_thick
    dz_mid = (dz_out + dz_in) * 0.5
    door_top_y = 2.48

    # Heavy outer door jambs
    for sx in (-1.0, 1.0):
        jx = sx * (DOOR_HALF_W - 0.025)
        add_box_eng(bm, jx - 0.045, jx + 0.045, w_y0, w_y1, dz_in - 0.01, dz_out + 0.025, m_wood, uv_scale=0.70, bevel=0.006)
    # Raised beveled wooden threshold sill (门槛)
    add_box_eng(bm, -DOOR_HALF_W, DOOR_HALF_W, w_y0, w_y0 + 0.075, dz_in - 0.01, dz_out + 0.025, m_wood, uv_scale=0.70, bevel=0.008)
    # Door lintel header beam
    add_box_eng(bm, -DOOR_HALF_W - 0.04, DOOR_HALF_W + 0.04, door_top_y, door_top_y + 0.085, dz_in - 0.015, dz_out + 0.030, m_wood, uv_scale=0.65, bevel=0.006)
    # Upper header timber beam above transom
    add_box_eng(bm, -DOOR_HALF_W - 0.04, DOOR_HALF_W + 0.04, w_y1 - 0.085, w_y1, dz_in - 0.015, dz_out + 0.030, m_wood, uv_scale=0.65, bevel=0.006)

    # Upper glowing openwork lattice transom (门额亮格, y=2.565..2.865)
    tr_y0, tr_y1 = door_top_y + 0.085, w_y1 - 0.085
    add_box_eng(bm, -DOOR_HALF_W + 0.05, DOOR_HALF_W - 0.05, tr_y0, tr_y1, dz_mid - 0.008, dz_mid + 0.008, m_paper, uv_scale=1.0)
    # Transom 3D vertical & horizontal lattice bars
    add_box_eng(bm, -DOOR_HALF_W + 0.05, DOOR_HALF_W - 0.05, (tr_y0 + tr_y1) * 0.5 - 0.012, (tr_y0 + tr_y1) * 0.5 + 0.012, dz_mid - 0.020, dz_mid + 0.020, m_wood, uv_scale=0.80)
    for k in range(1, 8):
        tx = (-DOOR_HALF_W + 0.05) + (2.0 * (DOOR_HALF_W - 0.05)) * (k / 8.0)
        add_box_eng(bm, tx - 0.012, tx + 0.012, tr_y0, tr_y1, dz_mid - 0.020, dz_mid + 0.020, m_wood, uv_scale=0.80)

    # Two Open Double Lattice Doors angled cleanly outward so both ornate lattice leaves show prominently!
    _add_open_lattice_door_leaf(bm, (-0.65, w_y0 + 0.075, dz_out + 0.015), leaf_w=0.56, leaf_h=1.72, swing_yaw_deg=-128.0)
    _add_open_lattice_door_leaf(bm, (0.65, w_y0 + 0.075, dz_out + 0.015), leaf_w=0.56, leaf_h=1.72, swing_yaw_deg=-52.0)

    # 6. Interior floor, beamed ceiling, tea table, teapot & cups, wooden stools
    _build_interior_furniture(bm)
