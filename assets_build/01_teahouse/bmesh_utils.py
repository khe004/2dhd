"""Reusable bmesh geometry primitives and UV/normal helpers for 01_teahouse.

All public functions take Engine Local Y-up coordinates (ex, ey, ez) and automatically
convert to Blender Z-up via to_blender(). Every primitive produces closed, watertight,
outward-oriented geometry with clean world-scaled box/tube UVs (~32 px/m at 128px=4m or 2m).
"""

import math
import bmesh
import bpy
from mathutils import Vector, Matrix

from config import to_blender


def v_eng(ex: float, ey: float, ez: float) -> Vector:
    return Vector(to_blender(ex, ey, ez))


def ensure_uv_layer(bm: bmesh.types.BMesh):
    uv = bm.loops.layers.uv.get("UVMap")
    if uv is None:
        uv = bm.loops.layers.uv.new("UVMap")
    return uv


def apply_box_uvs(faces, uv_layer, uv_scale: float = 0.5):
    """Assign clean triplanar box-projected UVs in Blender space so pixel density is uniform."""
    for f in faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * uv_scale, co.y * uv_scale
            elif ax >= ay:
                u, v = co.y * uv_scale, co.z * uv_scale
            else:
                u, v = co.x * uv_scale, co.z * uv_scale
            loop[uv_layer].uv = (u, v)


def add_box_eng(
    bm: bmesh.types.BMesh,
    x0: float, x1: float,
    y0: float, y1: float,
    z0: float, z1: float,
    mat_idx: int,
    uv_scale: float = 0.5,
    bevel: float = 0.0,
    smooth: bool = False,
):
    """Add an axis-aligned closed box in Engine Local Y-up coordinates."""
    if x0 > x1:
        x0, x1 = x1, x0
    if y0 > y1:
        y0, y1 = y1, y0
    if z0 > z1:
        z0, z1 = z1, z0
    dx, dy, dz = x1 - x0, y1 - y0, z1 - z0
    if dx < 1e-6 or dy < 1e-6 or dz < 1e-6:
        return []

    cx, cy, cz = (x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5
    # In Blender: bx=ex, by=-ez, bz=ey
    mat = Matrix.Translation(v_eng(cx, cy, cz)) @ Matrix.Diagonal((dx, dz, dy, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = res["verts"]
    vset = set(verts)
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    edges = [e for e in bm.edges if e.verts[0] in vset and e.verts[1] in vset]

    if bevel > 0.0:
        max_b = min(dx, dy, dz) * 0.35
        b_amt = min(bevel, max_b)
        if b_amt > 1e-4:
            bev = bmesh.ops.bevel(
                bm,
                geom=edges,
                offset=b_amt,
                offset_type="OFFSET",
                segments=1,
                profile=0.5,
                affect="EDGES",
                clamp_overlap=True,
            )
            new_verts = set(bev["verts"]) | vset
            faces = list({f for f in bm.faces if any(v in new_verts for v in f.verts) and all(v in new_verts for v in f.verts)})

    uv = ensure_uv_layer(bm)
    for f in faces:
        f.material_index = mat_idx
        f.smooth = smooth
        f.normal_update()
    apply_box_uvs(faces, uv, uv_scale)
    return faces


def add_oriented_box_eng(
    bm: bmesh.types.BMesh,
    center_eng,
    size_eng,
    rot_y_deg: float,
    mat_idx: int,
    rot_x_deg: float = 0.0,
    rot_z_deg: float = 0.0,
    uv_scale: float = 0.5,
    bevel: float = 0.0,
    smooth: bool = False,
):
    """Add a closed box centered at center_eng with Euler rotations in Engine Y-up."""
    sx, sy, sz = size_eng
    # Rotation in Engine space: Y-up yaw -> Blender Z-up yaw (+rot_y_deg around Blender +Z)
    # Engine +X pitch -> Blender +X pitch
    # Engine +Z roll -> Blender -Y roll
    m_rot = (
        Matrix.Rotation(math.radians(rot_y_deg), 4, "Z")
        @ Matrix.Rotation(math.radians(rot_x_deg), 4, "X")
        @ Matrix.Rotation(math.radians(-rot_z_deg), 4, "Y")
    )
    m_trans = Matrix.Translation(v_eng(*center_eng))
    m_scale = Matrix.Diagonal((sx, sz, sy, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=m_trans @ m_rot @ m_scale)
    vset = set(res["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    edges = [e for e in bm.edges if e.verts[0] in vset and e.verts[1] in vset]

    if bevel > 0.0:
        b_amt = min(bevel, min(sx, sy, sz) * 0.32)
        if b_amt > 1e-4:
            bev = bmesh.ops.bevel(
                bm,
                geom=edges,
                offset=b_amt,
                segments=1,
                profile=0.5,
                affect="EDGES",
                clamp_overlap=True,
            )
            vset |= set(bev["verts"])
            faces = [f for f in bm.faces if all(v in vset for v in f.verts)]

    uv = ensure_uv_layer(bm)
    for f in faces:
        f.material_index = mat_idx
        f.smooth = smooth
        f.normal_update()
    apply_box_uvs(faces, uv, uv_scale)
    return faces


def add_beam_eng(
    bm: bmesh.types.BMesh,
    p0_eng,
    p1_eng,
    width: float,
    height: float,
    mat_idx: int,
    uv_scale: float = 0.5,
    bevel: float = 0.0,
):
    """Add a closed rectangular timber beam from p0_eng to p1_eng."""
    p0 = v_eng(*p0_eng)
    p1 = v_eng(*p1_eng)
    vec = p1 - p0
    length = vec.length
    if length < 1e-5:
        return []
    fwd = vec.normalized()
    up_ref = Vector((0.0, 0.0, 1.0))
    if abs(fwd.dot(up_ref)) > 0.96:
        up_ref = Vector((0.0, -1.0, 0.0))
    right = fwd.cross(up_ref).normalized()
    up = right.cross(fwd).normalized()

    mid = (p0 + p1) * 0.5
    rot = Matrix((
        (right.x, fwd.x, up.x, 0.0),
        (right.y, fwd.y, up.y, 0.0),
        (right.z, fwd.z, up.z, 0.0),
        (0.0, 0.0, 0.0, 1.0),
    ))
    mat = Matrix.Translation(mid) @ rot @ Matrix.Diagonal((width, length, height, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vset = set(res["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    edges = [e for e in bm.edges if e.verts[0] in vset and e.verts[1] in vset]

    if bevel > 0.0:
        b_amt = min(bevel, min(width, height, length) * 0.3)
        if b_amt > 1e-4:
            bev = bmesh.ops.bevel(
                bm,
                geom=edges,
                offset=b_amt,
                segments=1,
                profile=0.5,
                affect="EDGES",
                clamp_overlap=True,
            )
            vset |= set(bev["verts"])
            faces = [f for f in bm.faces if all(v in vset for v in f.verts)]

    uv = ensure_uv_layer(bm)
    for f in faces:
        f.material_index = mat_idx
        f.smooth = False
        f.normal_update()
    apply_box_uvs(faces, uv, uv_scale)
    return faces


def add_lathe_eng(
    bm: bmesh.types.BMesh,
    center_xz_eng,
    profile_yr,
    segs: int,
    mat_idx: int,
    uv_scale_u: float = 1.0,
    uv_scale_v: float = 1.0,
    smooth: bool = True,
    cap_bottom: bool = True,
    cap_top: bool = True,
    angle_offset: float = 0.0,
):
    """Add a closed vertical revolved surface around Engine Y axis at (ex, ez).
    profile_yr: list of (ey, radius) pairs from bottom to top (all radii > 0).
    """
    ex, ez = center_xz_eng
    cx, cy, _ = to_blender(ex, 0.0, ez)
    rings = []
    for ey, rad in profile_yr:
        ring = []
        for s in range(segs):
            ang = angle_offset + (2.0 * math.pi * s) / segs
            vx = cx + math.cos(ang) * rad
            vy = cy + math.sin(ang) * rad
            ring.append(bm.verts.new((vx, vy, ey)))
        rings.append(ring)

    uv = ensure_uv_layer(bm)
    faces = []
    n_rings = len(rings)
    for i in range(n_rings - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        v0 = (i / max(1, n_rings - 1)) * uv_scale_v
        v1 = ((i + 1) / max(1, n_rings - 1)) * uv_scale_v
        for s in range(segs):
            sn = (s + 1) % segs
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            except ValueError:
                continue
            f.material_index = mat_idx
            f.smooth = smooth
            u0 = (s / segs) * uv_scale_u
            u1 = ((s + 1) / segs) * uv_scale_u
            f.loops[0][uv].uv = (u0, v0)
            f.loops[1][uv].uv = (u1, v0)
            f.loops[2][uv].uv = (u1, v1)
            f.loops[3][uv].uv = (u0, v1)
            faces.append(f)

    if cap_bottom and len(rings[0]) >= 3:
        bot_center = bm.verts.new((cx, cy, profile_yr[0][0]))
        r0 = rings[0]
        for s in range(segs):
            sn = (s + 1) % segs
            try:
                f = bm.faces.new((bot_center, r0[sn], r0[s]))
            except ValueError:
                continue
            f.material_index = mat_idx
            f.smooth = False
            for lp in f.loops:
                lp[uv].uv = (0.5, 0.0)
            faces.append(f)

    if cap_top and len(rings[-1]) >= 3:
        top_center = bm.verts.new((cx, cy, profile_yr[-1][0]))
        rt = rings[-1]
        for s in range(segs):
            sn = (s + 1) % segs
            try:
                f = bm.faces.new((top_center, rt[s], rt[sn]))
            except ValueError:
                continue
            f.material_index = mat_idx
            f.smooth = False
            for lp in f.loops:
                lp[uv].uv = (0.5, 1.0)
            faces.append(f)

    return faces


def add_sweep_eng(
    bm: bmesh.types.BMesh,
    pts_eng,
    cross_section,
    mat_idx: int,
    uv_v_scale: float = 1.0,
    uv_u_scale: float = 1.0,
    smooth: bool = False,
    cap_start: bool = True,
    cap_end: bool = True,
    up_hint_blender=None,
):
    """Sweep a closed 2D cross-section [(local_x, local_y), ...] along a 3D Engine polyline.
    local_x is right of path, local_y is up from path (orthogonal to tangent).
    """
    if len(pts_eng) < 2 or len(cross_section) < 3:
        return []
    pts = [v_eng(*p) for p in pts_eng]
    n_pts = len(pts)
    n_cs = len(cross_section)
    up_ref = Vector((0.0, 0.0, 1.0)) if up_hint_blender is None else Vector(up_hint_blender).normalized()

    # Compute cumulative arc length for clean V UVs
    arc = [0.0]
    for i in range(1, n_pts):
        arc.append(arc[-1] + (pts[i] - pts[i - 1]).length)

    rings = []
    for i in range(n_pts):
        if i == 0:
            tan = pts[1] - pts[0]
        elif i == n_pts - 1:
            tan = pts[-1] - pts[-2]
        else:
            tan = (pts[i + 1] - pts[i - 1])
        if tan.length < 1e-6:
            tan = Vector((1.0, 0.0, 0.0))
        else:
            tan.normalize()

        ref = up_ref
        if abs(tan.dot(ref)) > 0.94:
            ref = Vector((0.0, -1.0, 0.0)) if abs(tan.y) < 0.9 else Vector((1.0, 0.0, 0.0))
        right = tan.cross(ref).normalized()
        up = right.cross(tan).normalized()

        ring = []
        p = pts[i]
        for lx, ly in cross_section:
            co = p + right * lx + up * ly
            ring.append(bm.verts.new(co))
        rings.append(ring)

    uv = ensure_uv_layer(bm)
    faces = []
    for i in range(n_pts - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        v0 = arc[i] * uv_v_scale
        v1 = arc[i + 1] * uv_v_scale
        for s in range(n_cs):
            sn = (s + 1) % n_cs
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            except ValueError:
                continue
            f.material_index = mat_idx
            f.smooth = smooth
            u0 = (s / n_cs) * uv_u_scale
            u1 = ((s + 1) / n_cs) * uv_u_scale
            f.loops[0][uv].uv = (u0, v0)
            f.loops[1][uv].uv = (u1, v0)
            f.loops[2][uv].uv = (u1, v1)
            f.loops[3][uv].uv = (u0, v1)
            faces.append(f)

    if cap_start:
        c0 = bm.verts.new(pts[0])
        r0 = rings[0]
        for s in range(n_cs):
            sn = (s + 1) % n_cs
            try:
                f = bm.faces.new((c0, r0[sn], r0[s]))
            except ValueError:
                continue
            f.material_index = mat_idx
            f.smooth = False
            for lp in f.loops:
                lp[uv].uv = (0.5, 0.0)
            faces.append(f)

    if cap_end:
        ce = bm.verts.new(pts[-1])
        re = rings[-1]
        for s in range(n_cs):
            sn = (s + 1) % n_cs
            try:
                f = bm.faces.new((ce, re[s], re[sn]))
            except ValueError:
                continue
            f.material_index = mat_idx
            f.smooth = False
            for lp in f.loops:
                lp[uv].uv = (0.5, 1.0)
            faces.append(f)

    return faces


def add_extruded_poly_eng(
    bm: bmesh.types.BMesh,
    poly_2d,
    axis: str,
    coord_min: float,
    coord_max: float,
    mat_idx: int,
    uv_scale: float = 0.5,
):
    """Extrude a convex/simple 2D polygon along Engine X, Y, or Z into a watertight closed prism.
    axis='X': poly_2d is list of (ey, ez), extruded from ex=coord_min..coord_max
    axis='Y': poly_2d is list of (ex, ez), extruded from ey=coord_min..coord_max
    axis='Z': poly_2d is list of (ex, ey), extruded from ez=coord_min..coord_max
    """
    n = len(poly_2d)
    if n < 3:
        return []
    if coord_min > coord_max:
        coord_min, coord_max = coord_max, coord_min

    def make_pt(a, b, c):
        if axis == "X":
            return v_eng(c, a, b)
        if axis == "Y":
            return v_eng(a, c, b)
        return v_eng(a, b, c)

    v_bot = [bm.verts.new(make_pt(a, b, coord_min)) for (a, b) in poly_2d]
    v_top = [bm.verts.new(make_pt(a, b, coord_max)) for (a, b) in poly_2d]

    uv = ensure_uv_layer(bm)
    faces = []
    # Side quads
    for i in range(n):
        inext = (i + 1) % n
        try:
            f = bm.faces.new((v_bot[i], v_bot[inext], v_top[inext], v_top[i]))
            f.material_index = mat_idx
            f.smooth = False
            faces.append(f)
        except ValueError:
            pass

    # Cap faces via fan (clean triangles, zero ngons!)
    c_bot = Vector((0.0, 0.0, 0.0))
    c_top = Vector((0.0, 0.0, 0.0))
    for vb, vt in zip(v_bot, v_top):
        c_bot += vb.co
        c_top += vt.co
    c_bot /= n
    c_top /= n
    vb_c = bm.verts.new(c_bot)
    vt_c = bm.verts.new(c_top)
    for i in range(n):
        inext = (i + 1) % n
        for tri in ((vb_c, v_bot[inext], v_bot[i]), (vt_c, v_top[i], v_top[inext])):
            try:
                f = bm.faces.new(tri)
                f.material_index = mat_idx
                f.smooth = False
                faces.append(f)
            except ValueError:
                pass

    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for f in faces:
        f.normal_update()
    apply_box_uvs(faces, uv, uv_scale)
    return faces


def finalize_bmesh_to_object(
    bm: bmesh.types.BMesh,
    name: str,
    materials_list,
    location_blender=(0.0, 0.0, 0.0),
):
    """Clean, fix normals, strip unused material slots, and create a Blender mesh object."""
    ensure_uv_layer(bm)
    # Remove degenerate/zero-area faces and loose verts
    degen = [f for f in bm.faces if f.calc_area() < 1e-9]
    if degen:
        bmesh.ops.delete(bm, geom=degen, context="FACES")
    loose = [v for v in bm.verts if len(v.link_faces) == 0]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])

    # Compact material indices to only used materials so zero unused slots exist!
    used_indices = sorted({f.material_index for f in bm.faces})
    remap = {old_i: new_i for new_i, old_i in enumerate(used_indices)}
    for f in bm.faces:
        f.material_index = remap[f.material_index]

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    for old_i in used_indices:
        mesh.materials.append(materials_list[old_i])

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location_blender
    bpy.context.collection.objects.link(obj)
    return obj
