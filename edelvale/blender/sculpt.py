"""Sculpting helpers for Edelvale's creatures.

Creatures are authored in Blender space, in studs: +Z up, facing +Y, right side at +X.
(The FBX export turns that into Roblox's Y-up, -Z-forward, so a horse facing +Y here faces
forward in Studio.)

Bodies are grown with Blender's Skin modifier from a little graph of joints and radii, then
subdivided, which gives smooth, organic limbs that blend into the body without seams.
Details (ears, hooves, mane, horns, wings, tack) are separate shapes joined on afterwards.
Every vertex carries a `region` so the painter knows whether it's coat, hoof, mane and so on.
"""

from __future__ import annotations

import math

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

# Regions: what each part of the mesh is made of, for painting and weighting.
REGIONS: dict[str, int] = {}


def region(name: str) -> int:
    return REGIONS.setdefault(name, len(REGIONS) + 1)


def V(x: float, y: float, z: float) -> Vector:
    return Vector((x, y, z))


def _link(obj: bpy.types.Object) -> bpy.types.Object:
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _apply_modifiers(obj: bpy.types.Object):
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.view_layer.objects:
        o.select_set(o is obj)
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def _tag(obj: bpy.types.Object, region_name: str):
    attr = obj.data.attributes.get("region") or obj.data.attributes.new("region", "INT", "POINT")
    value = region(region_name)
    for d in attr.data:
        d.value = value


# Metaball elements are sized so the *visible* surface matches the numbers you give
# (a lone ball's surface sits at 0.574 x its radius at the default stiffness).
_BALL = 0.574


class Blob:
    """Overlapping ellipsoids and capsules that melt into one smooth surface (a metaball),
    then become a mesh. Muscles, joints and bellies blend into each other with no seams."""

    def __init__(self, name: str, resolution: float = 0.06):
        self.name = name
        self.mb = bpy.data.metaballs.new(name)
        self.mb.resolution = self.mb.render_resolution = resolution
        self.mb.threshold = 0.6
        self.obj = _link(bpy.data.objects.new(name, self.mb))

    def ellipsoid(self, centre: Vector, rx: float, ry: float, rz: float, tilt: tuple[float, float, float] = (0, 0, 0),
                  stiffness: float = 2.0, negative: bool = False):
        e = self.mb.elements.new(type="ELLIPSOID")
        e.co = centre
        e.radius = 1 / _BALL
        e.size_x, e.size_y, e.size_z = rx, ry, rz
        e.rotation = Euler(tilt).to_quaternion()
        e.stiffness = stiffness
        e.use_negative = negative
        return self

    def ball(self, centre: Vector, r: float, **kw):
        return self.ellipsoid(centre, r, r, r, **kw)

    def capsule(self, a: Vector, b: Vector, r: float, stiffness: float = 2.0):
        """A rounded rod from a to b, radius r (a limb segment, a neck, a tail)."""
        e = self.mb.elements.new(type="CAPSULE")
        e.co = (a + b) / 2
        e.radius = r / _BALL
        e.size_x = max((b - a).length / 2, 1e-3)
        e.rotation = Vector((1, 0, 0)).rotation_difference((b - a).normalized())
        e.stiffness = stiffness
        return self

    def chain(self, points: list[tuple[Vector, float]]):
        """Capsules joining a run of (point, radius); the radius tapers along each link."""
        for (a, ra), (b, rb) in zip(points, points[1:]):
            steps = max(1, int((b - a).length / max(min(ra, rb), 0.05) / 1.2))
            for k in range(steps):
                u0, u1 = k / steps, (k + 1) / steps
                self.capsule(a.lerp(b, u0), a.lerp(b, u1), ra + (rb - ra) * (u0 + u1) / 2)
        return self

    def finish(self, region_name: str, faces: int) -> bpy.types.Object:
        """Converts to a mesh and thins it to about `faces` triangles."""
        dg = bpy.context.evaluated_depsgraph_get()
        m = bpy.data.meshes.new_from_object(self.obj.evaluated_get(dg))
        bpy.data.objects.remove(self.obj)
        bpy.data.metaballs.remove(self.mb)
        obj = _link(bpy.data.objects.new(self.name, m))
        tris = sum(len(p.vertices) - 2 for p in m.polygons)
        if tris > faces:
            dec = obj.modifiers.new("Thin", "DECIMATE")
            dec.ratio = faces / tris
            dec.use_collapse_triangulate = True
            _apply_modifiers(obj)
        for p in obj.data.polygons:
            p.use_smooth = True
        _tag(obj, region_name)
        return obj


def shrinkwrap(obj: bpy.types.Object, target: bpy.types.Object, offset: float, thickness: float = 0.0):
    """Hugs `obj` onto the surface of `target` (blankets, straps), then gives it some thickness."""
    sw = obj.modifiers.new("Hug", "SHRINKWRAP")
    sw.target = target
    sw.wrap_method = "NEAREST_SURFACEPOINT"
    sw.wrap_mode = "ON_SURFACE"
    sw.offset = offset
    if thickness:
        so = obj.modifiers.new("Thick", "SOLIDIFY")
        so.thickness = thickness
        so.offset = 1
    _apply_modifiers(obj)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def grid(name: str, corner: Vector, u: Vector, v: Vector, nu: int, nv: int, region_name: str,
         bend=None) -> bpy.types.Object:
    """A sheet spanning corner + s*u + t*v; `bend(s, t) -> Vector` can push points about."""
    verts = []
    for j in range(nv + 1):
        for i in range(nu + 1):
            s_, t_ = i / nu, j / nv
            p = corner + u * s_ + v * t_
            verts.append(p + (bend(s_, t_) if bend else Vector()))
    faces = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i)
             for j in range(nv) for i in range(nu)]
    return mesh(name, verts, faces, region_name)


def mesh(name: str, verts: list[Vector], faces: list[tuple[int, ...]], region_name: str, subdiv: int = 0,
         smooth: bool = True) -> bpy.types.Object:
    m = bpy.data.meshes.new(name)
    m.from_pydata(verts, [], faces)
    m.update()
    m.validate()
    obj = _link(bpy.data.objects.new(name, m))
    _recalc_normals(obj)
    if subdiv:
        sub = obj.modifiers.new("Smooth", "SUBSURF")
        sub.levels = sub.render_levels = subdiv
        _apply_modifiers(obj)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    _tag(obj, region_name)
    return obj


def _recalc_normals(obj: bpy.types.Object):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def tube(name: str, path: list[tuple[Vector, float, float]], region_name: str, sides: int = 8, subdiv: int = 1,
         twist: float = 0.0) -> bpy.types.Object:
    """A tapering tube through (point, width, height) sections; zero radius makes a point.
    Good for horns, claws, ears, tail clumps and mane locks."""
    verts: list[Vector] = []
    rings: list[list[int]] = []
    n = len(path)
    for i, (c, w, h) in enumerate(path):
        prev, nxt = path[max(i - 1, 0)][0], path[min(i + 1, n - 1)][0]
        t = (nxt - prev).normalized()
        ref = V(0, 0, 1) if abs(t.z) < 0.9 else V(0, 1, 0)
        side = t.cross(ref).normalized()
        up = side.cross(t).normalized()
        if w < 1e-6 and h < 1e-6:
            rings.append([len(verts)])
            verts.append(c.copy())
            continue
        ring = []
        for s in range(sides):
            a = twist + s / sides * math.tau
            ring.append(len(verts))
            verts.append(c + side * (math.cos(a) * w) + up * (math.sin(a) * h))
        rings.append(ring)
    faces = []
    for a, b in zip(rings, rings[1:]):
        for s in range(sides):
            s1 = (s + 1) % sides
            if len(a) == 1:
                faces.append((a[0], b[s1], b[s]))
            elif len(b) == 1:
                faces.append((a[s], a[s1], b[0]))
            else:
                faces.append((a[s], a[s1], b[s1], b[s]))
    if len(rings[0]) > 1:
        faces.append(tuple(reversed(rings[0])))
    if len(rings[-1]) > 1:
        faces.append(tuple(rings[-1]))
    return mesh(name, verts, faces, region_name, subdiv)


def ellipsoid(name: str, centre: Vector, radii: Vector, region_name: str, rotation: Matrix | None = None,
              segments: int = 12, rings: int = 8) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=1.0)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    obj = _link(bpy.data.objects.new(name, m))
    rot = rotation or Matrix.Identity(3)
    for v in m.vertices:
        v.co = centre + rot @ Vector((v.co.x * radii.x, v.co.y * radii.y, v.co.z * radii.z))
    for p in m.polygons:
        p.use_smooth = True
    _tag(obj, region_name)
    return obj


def membrane(name: str, outline: list[Vector], thickness: float, region_name: str, inset_rows: int = 2) -> bpy.types.Object:
    """A thin, slightly cupped sheet (a wing membrane) filling `outline`, with enough
    vertices inside to bend smoothly when the wing bones move."""
    m = bpy.data.meshes.new(name)
    m.from_pydata(outline, [], [tuple(range(len(outline)))])
    obj = _link(bpy.data.objects.new(name, m))
    bm = bmesh.new()
    bm.from_mesh(m)
    # Ear clipping copes with the scalloped (concave) outline.
    bmesh.ops.triangulate(bm, faces=bm.faces[:], ngon_method="EAR_CLIP")
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=inset_rows, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(m)
    bm.free()
    solid = obj.modifiers.new("Thickness", "SOLIDIFY")
    solid.thickness = thickness
    solid.offset = 0
    _apply_modifiers(obj)
    for p in m.polygons:
        p.use_smooth = True
    _recalc_normals(obj)
    _tag(obj, region_name)
    return obj


def _sampler(points: list[Vector]):
    """Walk a polyline by arc length: f(0) is the first point, f(1) the last."""
    lengths = [0.0]
    for a, b in zip(points, points[1:]):
        lengths.append(lengths[-1] + (b - a).length)
    total = lengths[-1] or 1.0

    def at(t: float) -> Vector:
        d = min(max(t, 0.0), 1.0) * total
        for i in range(len(points) - 1):
            if d <= lengths[i + 1] or i == len(points) - 2:
                span = (lengths[i + 1] - lengths[i]) or 1.0
                return points[i].lerp(points[i + 1], (d - lengths[i]) / span)
        return points[-1]

    return at


def patch(name: str, bottom: list[Vector], top: list[Vector], left: list[Vector], right: list[Vector], region_name: str,
          nu: int = 16, nv: int = 10, cup: Vector | None = None, thickness: float = 0.08) -> bpy.types.Object:
    """A smooth four-sided sheet (a Coons patch) stretched between four edge curves.
    bottom/top run along u (left to right); left/right run along v (bottom to top); the curves
    must meet at the corners. `cup` pushes the middle out, like skin bellying in the wind.
    Even quads everywhere, so it shades cleanly and bends well when the bones move."""
    B, T, L, R = _sampler(bottom), _sampler(top), _sampler(left), _sampler(right)
    c00, c10, c01, c11 = bottom[0], bottom[-1], top[0], top[-1]
    verts: list[Vector] = []
    for j in range(nv + 1):
        v = j / nv
        for i in range(nu + 1):
            u = i / nu
            p = (B(u) * (1 - v) + T(u) * v + L(v) * (1 - u) + R(v) * u
                 - (c00 * ((1 - u) * (1 - v)) + c10 * (u * (1 - v)) + c01 * ((1 - u) * v) + c11 * (u * v)))
            if cup is not None:
                p = p + cup * (math.sin(math.pi * u) * math.sin(math.pi * v))
            verts.append(p)
    faces = []
    for j in range(nv):
        for i in range(nu):
            k = j * (nu + 1) + i
            faces.append((k, k + 1, k + nu + 2, k + nu + 1))
    m = bpy.data.meshes.new(name)
    m.from_pydata(verts, [], faces)
    obj = _link(bpy.data.objects.new(name, m))
    bm = bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bm.to_mesh(m)
    bm.free()
    solid = obj.modifiers.new("Thickness", "SOLIDIFY")
    solid.thickness = thickness
    solid.offset = 0
    _apply_modifiers(obj)
    for poly in m.polygons:
        poly.use_smooth = True
    _recalc_normals(obj)
    _tag(obj, region_name)
    return obj


def mirror_x(obj: bpy.types.Object, name: str) -> bpy.types.Object:
    copy = obj.copy()
    copy.data = obj.data.copy()
    copy.name = name
    _link(copy)
    for v in copy.data.vertices:
        v.co.x = -v.co.x
    copy.data.flip_normals()
    return copy


def join(name: str, objs: list[bpy.types.Object]) -> bpy.types.Object:
    for o in bpy.context.view_layer.objects:
        o.select_set(o in objs)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = obj.data.name = name
    return obj
