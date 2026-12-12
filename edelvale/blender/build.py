"""Builds Edelvale's creatures and exports them for Roblox Studio.

    python blender/build.py [horse] [dragon]          (bpy from PyPI, Python 3.11)
    blender --background --python blender/build.py -- [horse] [dragon]

For each creature this sculpts the mesh (horse.py / dragon.py), paints it, unwraps it, bakes
the paint plus soft ambient occlusion into a texture, rigs it with bones, and writes:

    models/<Name>.fbx           skinned mesh + bones + texture, for Studio's 3D Importer
    models/<Name>.png           the baked texture on its own
    models/<Name>.blend         the rigged model, to open, pose and tweak in Blender
"""

from __future__ import annotations

import importlib
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector, noise  # noqa: E402

import sculpt  # noqa: E402

ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "models")
TEXTURE_SIZE = 1024
AO_STRENGTH = 0.55  # how much the baked shadowing darkens creases (0 = none)


def linear(rgb: tuple[float, float, float]) -> tuple[float, float, float]:
    """sRGB 0-255 -> linear 0-1, which is what vertex colours store."""

    def f(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return tuple(f(c) for c in rgb)


def mix(a, b, t: float):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def mottle(p: Vector, scale: float, amount: float) -> float:
    """A soft, natural unevenness so large areas don't look flat."""
    return 1 + amount * noise.noise(p * scale)


# ---------------------------------------------------------------------------
# Painting
# ---------------------------------------------------------------------------


def paint(obj, rule, detail_spec: dict | None = None):
    """Fills a `Col` vertex colour from rule(position, normal, region_name, bounds) -> sRGB."""
    me = obj.data
    names = {v: k for k, v in sculpt.REGIONS.items()}
    regions = [d.value for d in me.attributes["region"].data]
    bounds: dict[str, tuple[Vector, Vector]] = {}
    for v, r in zip(me.vertices, regions):
        name = names.get(r, "coat")
        lo, hi = bounds.get(name, (v.co.copy(), v.co.copy()))
        bounds[name] = (Vector(map(min, lo, v.co)), Vector(map(max, hi, v.co)))
    # Adding an attribute invalidates Python references to the others, so add both first,
    # then look each one up again by name before writing.
    me.attributes.new("detail", "FLOAT", "POINT")
    me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    detail_regions = set((detail_spec or {}).get("regions", []))
    for d, r in zip(me.attributes["detail"].data, regions):
        d.value = 1.0 if names.get(r, "coat") in detail_regions else 0.0
    col = me.color_attributes["Col"]
    for v, r, c in zip(me.vertices, regions, col.data):
        rgb = rule(v.co, v.normal, names.get(r, "coat"), bounds)
        c.color = (*linear(rgb), 1.0)
    me.color_attributes.active_color = col


# ---------------------------------------------------------------------------
# Unwrap and bake
# ---------------------------------------------------------------------------


def select_only(obj):
    for o in bpy.context.view_layer.objects:
        o.select_set(o is obj)
    bpy.context.view_layer.objects.active = obj


def unwrap(obj):
    select_only(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=0.6, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def _bake_material(obj, image, detail: dict | None):
    mat = bpy.data.materials.new(obj.name + "Bake")
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    attr = nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "Col"
    colour = attr.outputs["Color"]
    if detail:
        # Scales: dark seams between Voronoi cells, faded in only where the `detail` mask is set.
        coords = nodes.new("ShaderNodeTexCoord")
        vor = nodes.new("ShaderNodeTexVoronoi")
        vor.feature = "DISTANCE_TO_EDGE"
        vor.inputs["Scale"].default_value = detail["size"]
        links.new(coords.outputs["Object"], vor.inputs["Vector"])
        seam = nodes.new("ShaderNodeMapRange")
        seam.inputs["From Min"].default_value = 0.0
        seam.inputs["From Max"].default_value = 0.09
        seam.inputs["To Min"].default_value = 1 - detail["depth"]
        seam.inputs["To Max"].default_value = 1.0
        links.new(vor.outputs["Distance"], seam.inputs["Value"])
        mask = nodes.new("ShaderNodeAttribute")
        mask.attribute_name = "detail"
        blend = nodes.new("ShaderNodeMix")
        blend.data_type = "FLOAT"
        links.new(mask.outputs["Fac"], blend.inputs["Factor"])
        blend.inputs["A"].default_value = 1.0
        links.new(seam.outputs["Result"], blend.inputs["B"])
        shade = nodes.new("ShaderNodeMix")
        shade.data_type = "RGBA"
        shade.blend_type = "MULTIPLY"
        shade.inputs["Factor"].default_value = 1.0
        links.new(colour, shade.inputs["A"])
        links.new(blend.outputs["Result"], shade.inputs["B"])
        colour = shade.outputs["Result"]
    links.new(colour, bsdf.inputs["Base Color"])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = image
    nodes.active = tex
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return tex


def _pixels(image) -> np.ndarray:
    a = np.empty(len(image.pixels), dtype=np.float32)
    image.pixels.foreach_get(a)
    return a.reshape(image.size[1], image.size[0], 4)


def bake(obj, name: str, detail: dict | None = None) -> bpy.types.Image:
    """Bakes the painted colours, then soft ambient occlusion, into one texture."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 64
    if scene.world is None:
        scene.world = bpy.data.worlds.new("Bake")
    scene.world.light_settings.distance = 1.2

    albedo = bpy.data.images.new(name + "Albedo", TEXTURE_SIZE, TEXTURE_SIZE, float_buffer=True)
    ao = bpy.data.images.new(name + "AO", TEXTURE_SIZE, TEXTURE_SIZE, float_buffer=True)
    tex = _bake_material(obj, albedo, detail)
    select_only(obj)
    scene.render.bake.margin = 6
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, margin=6)
    tex.image = ao
    bpy.ops.object.bake(type="AO", margin=6)

    a, o = _pixels(albedo), _pixels(ao)
    shade = 1 - AO_STRENGTH * (1 - np.clip(o[..., :1], 0, 1)) ** 1.3
    out = a.copy()
    out[..., :3] = a[..., :3] * shade
    out[..., 3] = 1

    final = bpy.data.images.new(name, TEXTURE_SIZE, TEXTURE_SIZE)
    final.pixels.foreach_set(out.ravel())
    final.filepath_raw = os.path.join(OUT, f"{name}.png")
    final.file_format = "PNG"
    final.save()
    bpy.data.images.remove(albedo)
    bpy.data.images.remove(ao)
    return final


def textured_material(obj, image, name: str):
    mat = bpy.data.materials.new(name)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = image
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    obj.data.materials.clear()
    obj.data.materials.append(mat)


# ---------------------------------------------------------------------------
# Rigging
# ---------------------------------------------------------------------------


def rig(obj, bones: list[dict], weigh) -> bpy.types.Object:
    """Adds an armature from `bones` (name, head, tail, parent, deform) and skins the mesh.

    weigh(position, region_name) -> list of bone names this vertex may follow. Within
    that list each vertex follows its nearest bones, blended by distance (at most 3).
    """
    arm = bpy.data.armatures.new(obj.name + "Rig")
    rig_obj = bpy.data.objects.new(obj.name + "Rig", arm)
    bpy.context.scene.collection.objects.link(rig_obj)
    select_only(rig_obj)
    bpy.ops.object.mode_set(mode="EDIT")
    for b in bones:
        eb = arm.edit_bones.new(b["name"])
        eb.head, eb.tail = b["head"], b["tail"]
        eb.use_deform = b.get("deform", True)
        if b.get("parent"):
            eb.parent = arm.edit_bones[b["parent"]]
    bpy.ops.object.mode_set(mode="OBJECT")

    segments = {b["name"]: (b["head"], b["tail"]) for b in bones if b.get("deform", True)}
    groups = {name: obj.vertex_groups.new(name=name) for name in segments}
    names = {v: k for k, v in sculpt.REGIONS.items()}
    regions = [d.value for d in obj.data.attributes["region"].data]

    def dist(p, a, b):
        ab = b - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
        return (p - (a + ab * t)).length

    for v, r in zip(obj.data.vertices, regions):
        allowed = weigh(v.co, names.get(r, "coat"))
        scored = sorted((dist(v.co, *segments[n]), n) for n in allowed)[:3]
        raw = [(1 / (d + 0.05) ** 4, n) for d, n in scored]
        total = sum(w for w, _ in raw)
        for w, n in raw:
            if w / total > 0.02:
                groups[n].add([v.index], w / total, "REPLACE")

    obj.parent = rig_obj
    mod = obj.modifiers.new("Skin", "ARMATURE")
    mod.object = rig_obj
    return rig_obj


# ---------------------------------------------------------------------------
# Export
# ---------------------------------------------------------------------------


def export(rig_obj, mesh_obj, name: str):
    for o in bpy.context.view_layer.objects:
        o.select_set(o in (rig_obj, mesh_obj))
    bpy.context.view_layer.objects.active = rig_obj
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(OUT, f"{name}.fbx"),
        use_selection=True,
        object_types={"ARMATURE", "MESH"},
        axis_forward="-Z",  # Roblox: Y up, facing -Z. Our creatures face +Y, which maps to -Z.
        axis_up="Y",
        apply_unit_scale=True,
        mesh_smooth_type="FACE",
        use_triangles=True,
        add_leaf_bones=False,
        primary_bone_axis="Y",
        secondary_bone_axis="X",
        armature_nodetype="NULL",
        bake_anim=False,
        path_mode="COPY",
        embed_textures=True,
    )


def make(which: str):
    """Builds one creature, fully painted and rigged. Returns the mesh object."""
    module = importlib.import_module(which)
    obj = module.build()
    detail = getattr(module, "DETAIL", None)
    paint(obj, module.paint, detail)
    unwrap(obj)
    name = obj.name
    image = bake(obj, name, detail)
    textured_material(obj, image, name)
    rig_obj = rig(obj, module.BONES, module.weigh)
    return obj, rig_obj


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    which = args or ["horse", "dragon"]
    os.makedirs(OUT, exist_ok=True)
    for w in which:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sculpt.REGIONS.clear()
        obj, rig_obj = make(w)
        export(rig_obj, obj, obj.name)
        for img in bpy.data.images:
            if img.name == obj.name:
                img.pack()
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, f"{obj.name}.blend"), compress=True)
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        print(f"[build] {obj.name}: {tris} triangles, {len(rig_obj.data.bones)} bones -> models/{obj.name}.fbx")


if __name__ == "__main__":
    main()
