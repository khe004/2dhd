"""Shared Blender 5.3 material, bmesh, UV, and GLB export helpers for 03_dock_boat."""

import math
import os
import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(HERE, "textures")
EXPORTS_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "exports")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _load_packed_image(filename, colorspace):
    path = os.path.join(TEX_DIR, filename)
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    if img.packed_file is None:
        img.pack()
    return img


def make_pbr_material(
    name,
    albedo_file,
    normal_file=None,
    roughness_file=None,
    emission_file=None,
    emission_strength=0.0,
    metallic=0.0,
    roughness_default=0.75,
    normal_strength=1.0,
):
    """Create a Blender 5.3 Principled BSDF material with Closest pixel filtering."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness_default
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Albedo (sRGB)
    tex_alb = nt.nodes.new("ShaderNodeTexImage")
    tex_alb.location = (-320, 260)
    tex_alb.interpolation = "Closest"
    tex_alb.image = _load_packed_image(albedo_file, "sRGB")
    nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness (Non-Color)
    if roughness_file:
        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.location = (-320, -20)
        tex_r.interpolation = "Closest"
        tex_r.image = _load_packed_image(roughness_file, "Non-Color")
        nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    # Normal (Non-Color + NormalMap)
    if normal_file:
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.location = (-460, -300)
        tex_n.interpolation = "Closest"
        tex_n.image = _load_packed_image(normal_file, "Non-Color")

        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (-160, -300)
        nmap.space = "TANGENT"
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    # Emission (sRGB)
    if emission_file and emission_strength > 0.0:
        tex_e = nt.nodes.new("ShaderNodeTexImage")
        tex_e.location = (-320, -560)
        tex_e.interpolation = "Closest"
        tex_e.image = _load_packed_image(emission_file, "sRGB")
        nt.links.new(tex_e.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


def engine_to_blender(lx, ly, lz):
    """Convert glTF Y-up local coords (+X right, +Y up, +Z front) -> Blender Z-up (+X right, -Y front, +Z up)."""
    return Vector((lx, -lz, ly))


def add_box_uv(
    bm,
    center,
    size,
    uv_rect=(0.0, 0.0, 1.0, 1.0),
    bevel_width=0.0,
    rot_euler=None,
    uv_scale=(1.0, 1.0),
    mat_index=0,
):
    """Add an optionally beveled & rotated box to bmesh with clean box-projected UVs mapped into uv_rect."""
    cx, cy, cz = center
    sx, sy, sz = size
    # Build box in local space centered at origin
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    scale_mat = Matrix.Diagonal((sx, sy, sz, 1.0))
    bmesh.ops.transform(bm, matrix=scale_mat, verts=verts)

    orig_faces = list({f for v in verts for f in v.link_faces})
    edges = list({e for v in verts for e in v.link_edges})

    if bevel_width > 0.0:
        bev = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel_width,
            offset_type="OFFSET",
            segments=1,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        faces = list(
            {f for f in orig_faces if f.is_valid}
            | {f for f in bev.get("faces", []) if f.is_valid}
        )
        verts = list({v for f in faces for v in f.verts})
    else:
        faces = orig_faces

    uv_layer = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = uv_rect
    du = u1 - u0
    dv = v1 - v0

    # Compute local UVs before rotating/translating so grain aligns cleanly with box axes
    for f in faces:
        f.material_index = mat_index
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                lu = (co.x / max(1e-5, sx) + 0.5) * uv_scale[0]
                lv = (co.y / max(1e-5, sy) + 0.5) * uv_scale[1]
            elif ay >= ax and ay >= az:
                lu = (co.x / max(1e-5, sx) + 0.5) * uv_scale[0]
                lv = (co.z / max(1e-5, sz) + 0.5) * uv_scale[1]
            else:
                lu = (co.y / max(1e-5, sy) + 0.5) * uv_scale[0]
                lv = (co.z / max(1e-5, sz) + 0.5) * uv_scale[1]
            if u0 == 0.0 and u1 == 1.0:
                u_mapped = lu
            else:
                u_mapped = u0 + min(0.99, max(0.01, lu)) * du
            v_mapped = v0 + min(0.98, max(0.02, lv)) * dv
            loop[uv_layer].uv = (u_mapped, v_mapped)

    xform = Matrix.Translation((cx, cy, cz))
    if rot_euler is not None:
        from mathutils import Euler
        xform = xform @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=xform, verts=verts)


def add_cylinder_uv(
    bm,
    center,
    radius_bottom,
    radius_top,
    height,
    segments=10,
    uv_rect=(0.0, 0.0, 1.0, 1.0),
    rot_euler=None,
    cap_ends=True,
    mat_index=0,
):
    """Add a vertical cylinder/tapered post with clean cylindrical UVs mapped into uv_rect."""
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=radius_bottom,
        radius2=radius_top,
        depth=height,
    )
    verts = ret["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    uv_layer = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = uv_rect
    du = u1 - u0
    dv = v1 - v0

    for f in faces:
        f.material_index = mat_index
        n = f.normal
        is_cap = abs(n.z) > 0.85
        for loop in f.loops:
            co = loop.vert.co
            if is_cap:
                r = max(radius_bottom, radius_top, 1e-4)
                lu = co.x / (2.0 * r) + 0.5
                lv = 0.92 if co.z >= 0 else 0.08
                loop[uv_layer].uv = (u0 + lu * du, v0 + lv * dv)
            else:
                ang = math.atan2(co.y, co.x)
                lu = (ang + math.pi) / (2.0 * math.pi)
                lv = (co.z / max(1e-5, height)) + 0.5
                loop[uv_layer].uv = (u0 + lu * du, v0 + min(0.99, max(0.01, lv)) * dv)

    xform = Matrix.Translation(center)
    if rot_euler is not None:
        from mathutils import Euler
        xform = xform @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=xform, verts=verts)


def finalize_bmesh_object(name, bm, materials, location=(0.0, 0.0, 0.0), smooth_angle_deg=None):
    """Clean normals, loose verts, create Mesh Object, assign materials & optional smooth shading."""
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    loose = [v for v in bm.verts if len(v.link_edges) == 0]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    for mat in materials:
        obj.data.materials.append(mat)

    if smooth_angle_deg is not None:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle_deg))
        obj.select_set(False)

    return obj


def export_glb(filepath, objects=None):
    """Export selected or all scene objects to uncompressed Y-up GLB per RULES.md."""
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    targets = objects if objects is not None else [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in targets:
        o.select_set(True)
    if targets:
        bpy.context.view_layer.objects.active = targets[0]

    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_draco_mesh_compression_enable=False,
    )
    print(f"[EXPORT] Wrote {filepath} ({os.path.getsize(filepath)/1024.0:.1f} KB)")
