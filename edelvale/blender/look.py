"""Renders stills of a model for review in a soft snowy studio: front three-quarter, side and
back views, plus a top view with --top. --clay skips paint and rig to check the shape alone.

    python blender/look.py horse|dragon [--clay] [--top] [--out DIR]
"""

from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

ROOT = os.path.dirname(HERE)
FRAMING = 1.55  # camera distance, in model sizes


def studio(target: Vector, size: float):
    scene = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=size * 30)
    ground = bpy.context.active_object
    mat = bpy.data.materials.new("Snow")
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.82, 0.86, 0.92, 1)
    bsdf.inputs["Roughness"].default_value = 0.8
    ground.data.materials.append(mat)

    world = bpy.data.worlds.new("Sky")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.5, 0.58, 0.7, 1)
    bg.inputs["Strength"].default_value = 0.9
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.0
    sun.data.color = (1.0, 0.93, 0.84)
    sun.data.angle = math.radians(8)
    sun.rotation_euler = (math.radians(50), 0, math.radians(-40))
    scene.collection.objects.link(sun)

    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    cam.data.lens = 50
    scene.collection.objects.link(cam)
    scene.camera = cam

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    return cam


def shoot(cam, target: Vector, distance: float, yaw_deg: float, pitch_deg: float, path: str, res=(1200, 900)):
    yaw, pitch = math.radians(yaw_deg), math.radians(pitch_deg)
    offset = Vector((math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))) * distance
    cam.location = target + offset
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def pose(rig, moves):
    """Poses the rig by turning bones about world axes at their heads, parents first.
    Right-side moves written with {s} are mirrored onto the left."""
    from mathutils import Matrix

    expanded = []
    for bone, axis, deg in moves:
        if "{s}" in bone:
            expanded.append((bone.format(s="R"), axis, deg))
            expanded.append((bone.format(s="L"), axis, -deg if axis in "YZ" else deg))
        else:
            expanded.append((bone, axis, deg))
    for bone, axis, deg in expanded:
        pb = rig.pose.bones[bone]
        head = pb.head.copy()
        turn = Matrix.Translation(head) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-head)
        pb.matrix = turn @ pb.matrix
        bpy.context.view_layer.update()


def clay(obj):
    mat = bpy.data.materials.new("Clay")
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.7, 0.66, 0.6, 1)
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    which = args[0]
    out = args[args.index("--out") + 1] if "--out" in args else os.path.join(ROOT, "models", "renders")
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import importlib

    if "--clay" in args:
        obj = importlib.import_module(which).build()
        clay(obj)
    else:
        import build

        obj, rig = build.make(which)
        pose(rig, importlib.import_module(which).POSE)
    lo = Vector([min(v[i] for v in obj.bound_box) for i in range(3)])
    hi = Vector([max(v[i] for v in obj.bound_box) for i in range(3)])
    target = (lo + hi) / 2
    size = (hi - lo).length
    global FRAMING
    if which == "dragon":
        FRAMING = 1.05
    cam = studio(target, size)
    shoot(cam, target, size * FRAMING, 55, 14, os.path.join(out, f"{which}-front.png"))
    shoot(cam, target, size * FRAMING, -90, 6, os.path.join(out, f"{which}-side.png"))
    shoot(cam, target, size * FRAMING, -150, 22, os.path.join(out, f"{which}-back.png"))
    if "--top" in args:
        shoot(cam, target, size * 1.4, 0.1, 89, os.path.join(out, f"{which}-top.png"))


if __name__ == "__main__":
    main()
