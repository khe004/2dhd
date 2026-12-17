"""Build raised granite plinth (石台基), coping cornice, veranda flagstones, and 5 front steps (青石阶)."""

import bmesh
from config import (
    MAT_IDX,
    PLINTH_HALF_X,
    PLINTH_HALF_Z,
    PLINTH_BOTTOM_Y,
    PLINTH_TOP_Y,
    PLINTH_CAP_H,
    PLINTH_CAP_OVERHANG,
    STEPS_HALF_X,
    STEPS_Z_START,
    STEPS_Z_END,
    STEPS_TOP_Y,
    STEPS_BOTTOM_Y,
    STEPS_COUNT,
)
from bmesh_utils import add_box_eng, add_extruded_poly_eng, add_beam_eng


def build_plinth_and_steps(bm: bmesh.types.BMesh):
    m_stone = MAT_IDX["mat_stone_block"]
    m_dark = MAT_IDX["mat_stone_dark"]

    cap_bot = PLINTH_TOP_Y - PLINTH_CAP_H  # 0.605
    pave_bot = PLINTH_TOP_Y - 0.012        # 0.658 (sits cleanly above dark coping core without Z-fighting)

    # 1. Main ashlar granite plinth body (embedded down to y=-0.25)
    add_box_eng(
        bm,
        -PLINTH_HALF_X, PLINTH_HALF_X,
        PLINTH_BOTTOM_Y, cap_bot,
        -PLINTH_HALF_Z, PLINTH_HALF_Z,
        m_stone,
        uv_scale=0.50,
        bevel=0.012,
    )

    # 2. Ground-line stepped dark stone footing skirt (left/right/back + front flanking steps)
    skirt_over = 0.045
    skirt_y0, skirt_y1 = PLINTH_BOTTOM_Y, 0.09
    # Back skirt
    add_box_eng(
        bm,
        -PLINTH_HALF_X - skirt_over, PLINTH_HALF_X + skirt_over,
        skirt_y0, skirt_y1,
        -PLINTH_HALF_Z - skirt_over, -PLINTH_HALF_Z + 0.02,
        m_dark, uv_scale=0.55, bevel=0.010,
    )
    # Left & Right skirts
    for sx in (-1.0, 1.0):
        x0 = sx * PLINTH_HALF_X - (skirt_over if sx < 0 else 0.02)
        x1 = sx * PLINTH_HALF_X + (skirt_over if sx > 0 else 0.02)
        add_box_eng(
            bm,
            x0, x1,
            skirt_y0, skirt_y1,
            -PLINTH_HALF_Z, PLINTH_HALF_Z + skirt_over,
            m_dark, uv_scale=0.55, bevel=0.010,
        )
    # Front skirts left & right of steps (avoid overlapping steps x in [-1.10, 1.10])
    add_box_eng(
        bm,
        -PLINTH_HALF_X - skirt_over, -STEPS_HALF_X - 0.005,
        skirt_y0, skirt_y1,
        PLINTH_HALF_Z - 0.02, PLINTH_HALF_Z + skirt_over,
        m_dark, uv_scale=0.55, bevel=0.010,
    )
    add_box_eng(
        bm,
        STEPS_HALF_X + 0.005, PLINTH_HALF_X + skirt_over,
        skirt_y0, skirt_y1,
        PLINTH_HALF_Z - 0.02, PLINTH_HALF_Z + skirt_over,
        m_dark, uv_scale=0.55, bevel=0.010,
    )

    # 3. Molded overhanging stone coping cornice (阶沿石) around plinth top
    # Lower beveled drip sub-molding
    add_box_eng(
        bm,
        -PLINTH_HALF_X - 0.035, PLINTH_HALF_X + 0.035,
        cap_bot - 0.028, cap_bot,
        -PLINTH_HALF_Z - 0.035, PLINTH_HALF_Z + 0.035,
        m_dark, uv_scale=0.55, bevel=0.008,
    )
    # Main overhanging cornice cap up to pave_bot (and framing outer veranda rim up to PLINTH_TOP_Y)
    add_box_eng(
        bm,
        -PLINTH_HALF_X - PLINTH_CAP_OVERHANG, PLINTH_HALF_X + PLINTH_CAP_OVERHANG,
        cap_bot, pave_bot,
        -PLINTH_HALF_Z - PLINTH_CAP_OVERHANG, PLINTH_HALF_Z + PLINTH_CAP_OVERHANG,
        m_dark, uv_scale=0.55, bevel=0.012,
    )
    # Outer coping rim borders flush at PLINTH_TOP_Y (dark stone curb)
    rim_w = 0.16
    ox = PLINTH_HALF_X + PLINTH_CAP_OVERHANG
    oz = PLINTH_HALF_Z + PLINTH_CAP_OVERHANG
    # Front/back coping rims
    add_box_eng(bm, -ox, ox, pave_bot, PLINTH_TOP_Y, -oz, -oz + rim_w, m_dark, uv_scale=0.55, bevel=0.005)
    add_box_eng(bm, -ox, ox, pave_bot, PLINTH_TOP_Y, oz - rim_w, oz, m_dark, uv_scale=0.55, bevel=0.005)
    # Left/right coping rims
    add_box_eng(bm, -ox, -ox + rim_w, pave_bot, PLINTH_TOP_Y, -oz + rim_w, oz - rim_w, m_dark, uv_scale=0.55, bevel=0.005)
    add_box_eng(bm, ox - rim_w, ox, pave_bot, PLINTH_TOP_Y, -oz + rim_w, oz - rim_w, m_dark, uv_scale=0.55, bevel=0.005)

    # Central veranda dressed stone paving slab (flush at PLINTH_TOP_Y, strictly inside coping rim)
    add_box_eng(
        bm,
        -ox + rim_w + 0.004, ox - rim_w - 0.004,
        pave_bot, PLINTH_TOP_Y,
        -oz + rim_w + 0.004, oz - rim_w - 0.004,
        m_stone, uv_scale=0.60, bevel=0.004,
    )

    # Decorative corner stone quoins on plinth corners for subtle masonry detail (no extra bevels to save tris)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            for row in range(3):
                qy0 = 0.11 + row * 0.155
                qy1 = qy0 + 0.125
                qx = sx * PLINTH_HALF_X
                qz = sz * PLINTH_HALF_Z
                w_x = 0.20 if row % 2 == 0 else 0.13
                w_z = 0.13 if row % 2 == 0 else 0.20
                x0 = qx - w_x if sx > 0 else qx - 0.012
                x1 = qx + 0.012 if sx > 0 else qx + w_x
                z0 = qz - w_z if sz > 0 else qz - 0.012
                z1 = qz + 0.012 if sz > 0 else qz + w_z
                add_box_eng(bm, x0, x1, qy0, qy1, z0, z1, m_dark, uv_scale=0.60, bevel=0.0)

    # 4. Five Front Granite Steps (青石踏跺) descending from y=0.67 (plinth) to y=0.04 (deck)
    cheek_w = 0.145
    inner_half_x = STEPS_HALF_X - cheek_w  # 0.955
    total_depth = STEPS_Z_END - STEPS_Z_START  # 0.95
    tread_d = total_depth / STEPS_COUNT        # 0.19
    total_drop = STEPS_TOP_Y - STEPS_BOTTOM_Y  # 0.63
    riser_h = total_drop / (STEPS_COUNT + 1)   # 0.105 per riser (5 treads + final drop to 0.04)

    step_base_y = -0.18  # Solid foundation embedded below waterside deck y=0.04

    for i in range(STEPS_COUNT):
        # i=0 is topmost tread just below plinth top (0.67 -> 0.565)
        # i=4 is bottom tread (0.145), stepping down 0.105m onto deck y=0.04
        top_y = STEPS_TOP_Y - (i + 1) * riser_h
        z0 = STEPS_Z_START + i * tread_d
        z1 = z0 + tread_d
        # Solid riser body recessed slightly beneath nosing lip
        add_box_eng(
            bm,
            -inner_half_x, inner_half_x,
            step_base_y, top_y - 0.042,
            z0 - 0.01, z1 - 0.012,
            m_stone, uv_scale=0.55,
        )
        # Sculpted overhanging beveled tread cap stone (split into 3 subtle dressed slabs per step!)
        slab_splits = [-inner_half_x, -0.32, 0.32, inner_half_x]
        # Stagger vertical stone seams on alternating steps
        if i % 2 == 1:
            slab_splits = [-inner_half_x, -0.44, 0.14, inner_half_x]
        for j in range(len(slab_splits) - 1):
            sx0 = slab_splits[j] + (0.003 if j > 0 else 0.0)
            sx1 = slab_splits[j + 1] - (0.003 if j < len(slab_splits) - 2 else 0.0)
            add_box_eng(
                bm,
                sx0, sx1,
                top_y - 0.042, top_y,
                z0, z1 + 0.006,
                m_stone, uv_scale=0.60, bevel=0.008,
            )

    # Flush granite threshold landing bar bridging plinth cap lip to top riser
    add_box_eng(
        bm,
        -inner_half_x, inner_half_x,
        STEPS_TOP_Y - 0.055, STEPS_TOP_Y,
        STEPS_Z_START - 0.02, STEPS_Z_START + 0.045,
        m_dark, uv_scale=0.55, bevel=0.008,
    )

    # 5. Sloped Carved Side Cheek Walls (垂带石) flanking the 5 steps
    for sx in (-1.0, 1.0):
        cx0 = sx * inner_half_x if sx > 0 else -STEPS_HALF_X
        cx1 = STEPS_HALF_X if sx > 0 else -inner_half_x
        # Main sloped cheek body (extruded along X)
        # Poly in (ey, ez)
        cheek_poly = [
            (step_base_y, STEPS_Z_START - 0.02),
            (step_base_y, STEPS_Z_END + 0.01),
            (STEPS_BOTTOM_Y + 0.15, STEPS_Z_END + 0.01),
            (STEPS_BOTTOM_Y + 0.18, STEPS_Z_END - 0.06),
            (STEPS_TOP_Y + 0.01, STEPS_Z_START + 0.08),
            (STEPS_TOP_Y + 0.01, STEPS_Z_START - 0.02),
        ]
        add_extruded_poly_eng(bm, cheek_poly, "X", cx0, cx1, m_stone, uv_scale=0.55)

        # Overhanging dark granite sloped coping cap bar atop each cheek wall
        cx_mid = (cx0 + cx1) * 0.5
        add_beam_eng(
            bm,
            (cx_mid, STEPS_TOP_Y + 0.022, STEPS_Z_START + 0.04),
            (cx_mid, STEPS_BOTTOM_Y + 0.185, STEPS_Z_END - 0.04),
            width=cheek_w + 0.024,
            height=0.045,
            mat_idx=m_dark,
            uv_scale=0.55,
            bevel=0.008,
        )
        # Carved terminal stop block (象眼/抱鼓石简化底座) at bottom end of each cheek wall
        add_box_eng(
            bm,
            cx0 - 0.012, cx1 + 0.012,
            step_base_y, STEPS_BOTTOM_Y + 0.21,
            STEPS_Z_END - 0.08, STEPS_Z_END + 0.025,
            m_dark, uv_scale=0.55, bevel=0.012,
        )
