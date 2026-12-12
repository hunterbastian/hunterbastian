"""A sturdy northern dun horse, Fjord-style: compact and deep-bodied on short, strong legs,
with a cropped, upright two-tone mane, a dark dorsal stripe, light feathering at the
fetlocks, and a red wool blanket under a leather saddle.

Blender space, studs: +Z up, facing +Y, right side at +X. About 5 studs at the withers
and 7.6 long, so an R15 player sits on it at a natural height.
"""

from __future__ import annotations

import math

import bpy

import sculpt
import tack
from sculpt import V, Blob, ellipsoid, join, mesh, mirror_x, tube

# Where the rider sits (top of the seat) and where the reins meet the bit. The rig and the
# game read these. barrel_z sits a little below the widest part of the barrel so the blanket
# reaches down the flank instead of stopping at mid-side.
BACK = tack.Back(barrel_z=3.6, rx=1.45, rz=1.5, seat_y=0.15, seat_z=5.02, length=2.4, stirrup_z=2.75)
SADDLE = BACK.seat_top
BIT = V(0, 4.62, 5.22)


def body():
    b = Blob("HorseBody", resolution=0.045)
    # Trunk: a deep, round barrel, a broad chest, heavy hindquarters and a low wither bump.
    # The belly sits low (about 2.4) so the legs look short and strong next to the body.
    b.ellipsoid(V(0, 0.1, 3.7), 1.2, 2.1, 1.27)
    b.ellipsoid(V(0, 1.7, 3.72), 1.06, 1.0, 1.15)
    b.ellipsoid(V(0, 2.2, 3.4), 0.74, 0.5, 0.66)  # the breast, pushed out between the forelegs
    b.ellipsoid(V(0, -1.72, 3.9), 1.16, 1.25, 1.16)
    b.ellipsoid(V(0, 1.15, 4.55), 0.52, 0.9, 0.44)
    b.ellipsoid(V(0, -2.5, 4.35), 0.7, 0.55, 0.6)  # point of the croup
    # Neck: thick and arched, like a draught pony's, set high on the chest.
    b.capsule(V(0, 1.95, 4.0), V(0, 2.95, 5.5), 0.72)
    b.capsule(V(0, 1.7, 4.6), V(0, 2.9, 6.02), 0.5)  # the crest
    b.capsule(V(0, 2.95, 5.5), V(0, 3.3, 6.15), 0.48)
    # Head: a little large for the body (it reads as friendlier at game distance), with a
    # broad forehead, round cheeks and a short, soft muzzle.
    b.ellipsoid(V(0, 3.5, 6.3), 0.46, 0.5, 0.46)
    b.ball(V(0, 3.55, 5.86), 0.42)  # jowl
    b.capsule(V(0, 3.68, 6.2), V(0, 4.4, 5.55), 0.33)
    b.ellipsoid(V(0, 4.52, 5.4), 0.34, 0.32, 0.32)
    b.ellipsoid(V(0, 4.68, 5.22), 0.27, 0.2, 0.2)  # lips
    for x in (1, -1):  # nostrils, as soft dents
        b.ellipsoid(V(x * 0.17, 4.84, 5.43), 0.06, 0.06, 0.07, negative=True)
    # Tail head.
    b.capsule(V(0, -2.85, 4.3), V(0, -3.15, 4.08), 0.24)

    for x in (1, -1):
        # Foreleg: shoulder muscle, forearm, knee, cannon, fetlock, pastern. Thick bone
        # all the way down, as on a cold-blooded pony.
        b.ellipsoid(V(x * 0.66, 1.72, 3.4), 0.38, 0.58, 0.75, tilt=(math.radians(-15), 0, 0))
        b.chain([(V(x * 0.62, 1.75, 3.0), 0.4), (V(x * 0.6, 1.86, 1.78), 0.26)])
        b.ball(V(x * 0.6, 1.88, 1.62), 0.25)
        b.chain([(V(x * 0.6, 1.88, 1.55), 0.19), (V(x * 0.6, 1.9, 0.62), 0.18)])
        b.ball(V(x * 0.6, 1.92, 0.52), 0.23)
        b.chain([(V(x * 0.6, 1.94, 0.5), 0.2), (V(x * 0.6, 2.0, 0.3), 0.2)])
        # Feathering: a soft tuft of hair behind the fetlock, falling over the heel. Grown into
        # the leg rather than added as a separate skirt, which read as a boot.
        b.ellipsoid(V(x * 0.6, 1.76, 0.42), 0.17, 0.15, 0.2, tilt=(math.radians(-20), 0, 0))
        # Hind leg: thigh, gaskin, hock, cannon, fetlock, pastern.
        b.ellipsoid(V(x * 0.66, -1.9, 3.3), 0.5, 0.8, 0.92, tilt=(math.radians(12), 0, 0))
        b.chain([(V(x * 0.64, -1.75, 2.7), 0.38), (V(x * 0.6, -2.28, 1.78), 0.24)])
        b.ball(V(x * 0.6, -2.36, 1.66), 0.25)
        b.chain([(V(x * 0.6, -2.3, 1.6), 0.19), (V(x * 0.6, -2.2, 0.62), 0.18)])
        b.ball(V(x * 0.6, -2.2, 0.52), 0.23)
        b.chain([(V(x * 0.6, -2.18, 0.5), 0.2), (V(x * 0.6, -2.12, 0.3), 0.2)])
        b.ellipsoid(V(x * 0.6, -2.36, 0.42), 0.17, 0.15, 0.2, tilt=(math.radians(-20), 0, 0))
    # Spend the triangle budget where it shows: along the spine (so the dorsal stripe paints
    # cleanly), on the head, and down the legs. The broad flanks are smooth and need little.
    return _finish(b, "coat", 6200, lambda p, n: (abs(p.x) < 0.35 and n.z > 0.2) or p.y > 3.3 or p.z < 2.4)


def _finish(blob, region_name, faces, keep):
    """Like Blob.finish, but holds more detail wherever keep(position, normal) is true.
    (Symmetric decimation was tried; it folded the surface into creases.)"""
    dg = bpy.context.evaluated_depsgraph_get()
    m = bpy.data.meshes.new_from_object(blob.obj.evaluated_get(dg))
    bpy.data.objects.remove(blob.obj)
    bpy.data.metaballs.remove(blob.mb)
    obj = sculpt._link(bpy.data.objects.new(blob.name, m))
    tris = sum(len(p.vertices) - 2 for p in m.polygons)
    if tris > faces:
        group = obj.vertex_groups.new(name="Keep")
        for v in m.vertices:
            # Lower weights collapse later; even a small step makes a big difference.
            group.add([v.index], 0.8 if keep(v.co, v.normal) else 1.0, "REPLACE")
        dec = obj.modifiers.new("Thin", "DECIMATE")
        dec.ratio = faces / tris
        dec.use_collapse_triangulate = True
        dec.vertex_group = group.name
        dec.vertex_group_factor = 1.0
        sculpt._apply_modifiers(obj)
        obj.vertex_groups.clear()
    for p in obj.data.polygons:
        p.use_smooth = True
    sculpt._tag(obj, region_name)
    return obj


def mane():
    # The cropped mane stands up in a firm, even brush from poll to withers; it is thick
    # enough that the cream sides and the dark centre both read from the side.
    b = Blob("HorseMane", resolution=0.035)
    n = 11
    for i in range(n):
        u = i / (n - 1)
        base = V(0, 3.24 - 1.68 * u, 6.62 - 1.66 * u)
        b.ellipsoid(base + V(0, -0.04, 0.2), 0.17, 0.24, 0.4 - 0.06 * u, tilt=(math.radians(-34 + 8 * u), 0, 0))
    b.ellipsoid(V(0, 3.66, 6.56), 0.17, 0.14, 0.22, tilt=(math.radians(40), 0, 0))  # forelock
    return b.finish("mane", faces=1300)


def tail():
    # A full tail that falls to the hocks, built from locks that part slightly and end at
    # different lengths, so the silhouette reads as hair rather than one solid paddle.
    b = Blob("HorseTail", resolution=0.035)
    b.chain([(V(0, -3.1, 4.14), 0.25), (V(0, -3.42, 3.78), 0.3), (V(0, -3.58, 3.2), 0.32)])
    for x, dy, end, r in ((0.0, -0.06, 1.45, 0.24), (0.2, 0.04, 1.7, 0.19), (-0.2, 0.02, 1.6, 0.19),
                          (0.1, -0.2, 1.95, 0.16), (-0.1, -0.22, 1.85, 0.16)):
        b.chain([(V(x * 0.4, -3.58, 3.3), r), (V(x, -3.64 + dy, 2.6), r * 1.05), (V(x * 1.25, -3.6 + dy, 2.0), r * 0.7),
                 (V(x * 1.3, -3.52 + dy, end), 0.04)])
    return b.finish("tail", faces=1300)


def hooves():
    parts = []
    for x, y in ((0.6, 2.02), (0.6, -2.1)):
        h = tube("Hoof", [(V(x, y, 0.36), 0.19, 0.2), (V(x, y + 0.03, 0.18), 0.24, 0.25), (V(x, y + 0.06, 0.0), 0.27, 0.28)],
                 "hoof", sides=12, subdiv=0)
        parts += [h, mirror_x(h, "HoofL")]
    return parts


def face_details():
    parts = []
    # Ears: leaf-shaped, wide across and thin front to back, tipped slightly forward and out.
    ear = tube("Ear", [(V(0.25, 3.38, 6.64), 0.14, 0.085), (V(0.3, 3.44, 6.96), 0.155, 0.075), (V(0.36, 3.5, 7.3), 0.0, 0.0)],
               "coat", sides=8, subdiv=1)
    # A big, glossy eye reads as friendly from across the valley.
    eye = ellipsoid("Eye", V(0.39, 3.8, 6.25), V(0.08, 0.14, 0.125), "eye", segments=14, rings=9)
    # A separate catchlight, high and forward on the eye: the eye's own few vertices are too
    # coarse to paint one that reads.
    glint = ellipsoid("Glint", V(0.455, 3.87, 6.3), V(0.02, 0.035, 0.03), "glint", segments=8, rings=5)
    parts += [ear, mirror_x(ear, "EarL"), eye, mirror_x(eye, "EyeL"), glint, mirror_x(glint, "GlintL")]
    return parts


# ---------------------------------------------------------------------------
# Tack. The saddle, blanket and girth come from tack.py; the horse lays its bridle, reins and
# stirrups itself so they sit on this body exactly.
# ---------------------------------------------------------------------------


def _resample(points, step=0.05):
    out = [points[0]]
    for a, b in zip(points, points[1:]):
        n = max(1, int((b - a).length / step))
        out += [a.lerp(b, k / n) for k in range(1, n + 1)]
    return out


def _clear(points, surface, gap):
    """Pushes each point out to at least `gap` above the surface, so a strap can rest on
    the body without sinking into it."""
    out = []
    for p in points:
        ok, loc, nrm, _ = surface.closest_point_on_mesh(p)
        if ok and (p - loc).dot(nrm) < gap:
            p = loc + nrm * gap
        out.append(p)
    return out


def _hug(points, surface, gap):
    """Lays each point onto the surface at height `gap` (bridle straps lie flat on the head)."""
    out = []
    for p in points:
        ok, loc, nrm, _ = surface.closest_point_on_mesh(p)
        out.append(loc + nrm * gap if ok else p)
    return out


def _smooth(points, passes=2):
    for _ in range(passes):
        points = [points[0]] + [(a + b * 2 + c) / 4 for a, b, c in zip(points, points[1:], points[2:])] + [points[-1]]
    return points


def strap(name, points, surface, region_name, width=0.05, thick=0.025, closed=False):
    """A flat leather strap laid along `points` on the surface: wide across the skin and
    thin away from it, so it reads as leather rather than wire."""
    pts = _smooth(_hug(_resample(points, 0.1), surface, thick / 2 + 0.012))
    verts, faces = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        prev, nxt = pts[i - 1] if (closed or i) else p, pts[(i + 1) % n] if (closed or i < n - 1) else p
        t = (nxt - prev).normalized()
        _, loc, nrm, _ = surface.closest_point_on_mesh(p)
        side = t.cross(nrm).normalized()
        up = side.cross(t).normalized()
        for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            verts.append(p + side * (sx * width / 2) + up * (sz * thick / 2))
    rings = n if closed else n - 1
    for i in range(rings):
        a, b = i * 4, ((i + 1) % n) * 4
        for k in range(4):
            k1 = (k + 1) % 4
            faces.append((a + k, a + k1, b + k1, b + k))
    if not closed:
        faces += [(3, 2, 1, 0), tuple((n - 1) * 4 + k for k in range(4))]
    return mesh(name, verts, faces, region_name)


def _ring_points(centre, axis, radius, n=28):
    axis = axis.normalized()
    u = axis.cross(V(1, 0, 0)).normalized()
    w = axis.cross(u).normalized()
    return [centre + (u * math.cos(k / n * math.tau) + w * math.sin(k / n * math.tau)) * radius for k in range(n)]


def bridle(coat):
    parts = []
    face_axis = (V(0, 4.4, 5.55) - V(0, 3.68, 6.2)).normalized()
    # Noseband, a hand's width above the nostrils, and a browband in front of the ears.
    nose = _ring_points(V(0, 4.22, 5.72), face_axis, 0.7)
    parts.append(strap("Noseband", nose, coat, "bridle", width=0.07, closed=True))
    brow = [V(x, 3.56, 6.72 - 0.9 * x * x) for x in (0.46, 0.3, 0.15, 0.0, -0.15, -0.3, -0.46)]
    parts.append(strap("Browband", brow, coat, "bridle", width=0.055))
    # Crownpiece over the poll, down each cheek to the bit.
    crown = [V(0.3, 4.56, 5.26), V(0.42, 4.12, 5.62), V(0.46, 3.66, 6.05), V(0.4, 3.32, 6.5), V(0.2, 3.24, 6.8),
             V(0, 3.22, 6.88)]
    crown = crown + [V(-p.x, p.y, p.z) for p in reversed(crown[:-1])]
    parts.append(strap("Crownpiece", crown, coat, "bridle", width=0.06))
    # Throatlatch: from the poll, loosely under the jaw.
    throat = _ring_points(V(0, 3.28, 6.3), V(0, 1, 0.35), 0.75)
    parts.append(strap("Throatlatch", throat, coat, "bridle", width=0.045, closed=True))
    for x in (1, -1):
        ring = ellipsoid("BitRing", V(x * 0.33, 4.57, 5.24), V(0.035, 0.09, 0.09), "brass", segments=8, rings=6)
        parts.append(ring)
        # Reins: from the bit, resting along the side of the neck, back to the rider's hands
        # just in front of the pommel. Pushed clear of the neck so they never sink into it.
        path = [V(x * 0.36, 4.57, 5.24), V(x * 0.5, 4.05, 5.06), V(x * 0.62, 3.35, 5.26), V(x * 0.68, 2.6, 5.28),
                V(x * 0.6, 1.8, 5.32), V(x * 0.34, 1.12, 5.42)]
        pts = _smooth(_clear(_resample(path, 0.16), coat, 0.06), 3)
        parts.append(tube("Rein", [(p, 0.045, 0.02) for p in pts], "rein", sides=4, subdiv=0))
    return parts


def _drape(blanket, nu=44, nv=22):
    """Lets the blanket hang straight down below the widest part of the barrel, the way
    wool falls, instead of tucking in under the belly. Relies on tack.saddle's grid layout:
    (nu + 1) x (nv + 1) points per shell, running around the barrel then along it."""
    per = (nu + 1) * (nv + 1)
    vs = blanket.data.vertices
    if len(vs) % per:
        return
    for layer in range(len(vs) // per):
        for j in range(nv + 1):
            for side in (range(nu // 2, -1, -1), range(nu // 2, nu + 1)):
                widest, below = 0.0, 0
                for i in side:
                    v = vs[layer * per + j * (nu + 1) + i]
                    x = abs(v.co.x)
                    if x >= widest:
                        widest, below = x, 0
                    else:
                        below += 1
                        sign = 1 if v.co.x > 0 else -1
                        v.co.x = sign * (widest + 0.012 * below)  # a slight flare toward the hem
    # Trim: the outer two rows on every edge, and a thin stripe just inside them.
    trim = sculpt.region("blanket_trim")
    attr = blanket.data.attributes["region"].data
    for k, v in enumerate(vs):
        g = k % per
        i, j = g % (nu + 1), g // (nu + 1)
        e = min(i, nu - i, j, nv - j)
        if e <= 1 or e == 3:
            attr[k].value = trim


def stirrups(blanket):
    parts = []
    y, z = BACK.seat_y, BACK.seat_z
    near = [v.co for v in blanket.data.vertices if abs(v.co.y - y) < 0.2]
    for x in (1, -1):
        side = [p for p in near if p.x * x > 0]
        wide = max(side, key=lambda p: abs(p.x))
        hang_x = x * (abs(wide.x) + 0.05)
        foot = V(hang_x, y + 0.02, BACK.stirrup_z)
        leather = [V(x * 0.9, y, z - 0.3), V(hang_x, y, wide.z), foot + V(0, 0, 0.02)]
        parts.append(tube("StirrupLeather", [(p, 0.016, 0.06) for p in _resample(leather, 0.2)], "leather_dark", sides=4,
                          subdiv=0))
        # The iron: a rounded arch with a flat tread, hanging flat against the side the way an
        # unridden stirrup rests, so it reads as a stirrup from the side view.
        arch = [(foot + V(0, math.cos(math.pi * k / 12) * 0.16, 0.26 * math.sin(math.pi * k / 12) - 0.24), 0.03, 0.03)
                for k in range(13)]
        parts.append(tube("Stirrup", arch, "iron", sides=6, subdiv=0))
        parts.append(ellipsoid("Tread", foot + V(0, 0, -0.25), V(0.09, 0.19, 0.03), "iron", segments=10, rings=4))
    return parts


def gear(coat):
    """Saddle, blanket and girth (shared tack), plus this horse's bridle, reins and stirrups."""
    parts = []
    for obj in tack.saddle(coat, BACK):
        # The shared stirrups are laid out for a generic barrel; these are replaced below with
        # ones that hang clear of this horse's draped blanket.
        if obj.name.startswith(("Leather", "Stirrup")):
            bpy.data.objects.remove(obj)
            continue
        if obj.name.startswith("Blanket"):
            _drape(obj)
            blanket = obj
        parts.append(obj)
    parts += stirrups(blanket)
    parts += bridle(coat)
    return parts


def build():
    coat = body()
    parts = [coat, mane(), tail(), *hooves(), *face_details(), *gear(coat)]
    return join("Horse", parts)


# ---------------------------------------------------------------------------
# Paint (sRGB). Fjord colouring: a warm cream-dun coat, paler underneath, a dark stripe down
# the spine, darker lower legs, and a mane that's cream on the outside with a dark core.
# The tack is painted here too so the horse's palette sits together against the snow.
# ---------------------------------------------------------------------------

DUN = (226, 196, 148)
DUN_PALE = (246, 236, 214)
DARK = (84, 62, 46)
LEG = (110, 82, 60)
MUZZLE = (140, 112, 92)
NOSTRIL = (60, 44, 36)
CREAM = (244, 232, 204)
HOOF = (62, 54, 50)
EYE = (26, 20, 18)
BLANKET = (172, 50, 44)
BLANKET_TRIM = (244, 226, 184)
LEATHER = (164, 114, 78)
LEATHER_DARK = (106, 66, 42)
BRIDLE = (96, 58, 38)
BRASS = (214, 172, 92)


def _clamp(t):
    return max(0.0, min(1.0, t))


def paint(p, n, region, bounds):
    from build import mix, mottle

    if region == "coat":
        c = mix(DUN, DUN_PALE, (-n.z - 0.05) * 1.3)  # paler belly and underside
        c = mix(c, DUN_PALE, 0.45 * _clamp((0.5 - abs(p.y - 4.0)) * 2) if 5.0 < p.z < 5.9 and p.y > 3.5 else 0)  # pale cheeks
        c = mix(c, MUZZLE, (p.y - 4.38) * 2.6)  # a soft, darker muzzle
        for x in (0.17, -0.17):
            c = mix(c, NOSTRIL, (0.1 - (p - V(x, 4.84, 5.43)).length) / 0.05)
        c = mix(c, LEG, (1.95 - p.z) / 1.1)  # lower legs fade to dark brown
        c = mix(c, DARK, (p.z - 7.0) * 5 if p.y < 3.7 else 0)  # dark ear tips
        # Dorsal stripe from withers to tail, soft-edged so it reads cleanly on a low-poly mesh.
        stripe = _clamp((0.13 - abs(p.x)) / 0.08) * _clamp((n.z - 0.3) / 0.3)
        stripe *= _clamp((1.7 - p.y) / 0.5) * _clamp((p.y + 3.2) / 0.2)
        c = mix(c, DARK, stripe * 0.7)
        return tuple(x * mottle(p, 2.2, 0.04) for x in c)
    if region == "mane":
        return mix(CREAM, DARK, (0.11 - abs(p.x)) / 0.04)
    if region == "tail":
        # Cream hair with a dark root where it leaves the dock, like the mane's dark core.
        return tuple(x * mottle(p, 5, 0.04) for x in mix(CREAM, DARK, (p.z - 3.55) * 1.6))
    if region == "hoof":
        return mix(HOOF, DARK, p.z * 2)
    if region == "eye":
        return EYE
    if region == "glint":
        return (246, 248, 252)
    if region == "blanket":
        return tuple(x * mottle(p, 9, 0.05) for x in BLANKET)
    if region == "blanket_trim":
        return BLANKET_TRIM
    if region == "saddle":
        under = BACK.seat_z - 0.1
        return tuple(x * mottle(p, 6, 0.05) for x in mix(LEATHER, LEATHER_DARK, (under - p.z) * 1.4))
    if region in ("bridle", "rein"):
        return BRIDLE
    if region == "leather_dark":  # girth and stirrup leathers, warmed to match the bridle
        return LEATHER_DARK
    if region == "brass":
        return BRASS
    tack_colour = tack.paint(p, n, region, bounds, BACK, mottle)
    if tack_colour:
        return tack_colour
    return DUN


# ---------------------------------------------------------------------------
# Rig. Bones are named for the game's animation code; Saddle is a marker for the rider.
# ---------------------------------------------------------------------------

BONES = [
    {"name": "Root", "head": V(0, 0, 0), "tail": V(0, 0.8, 0), "deform": False},
    {"name": "Body", "head": V(0, -1.6, 3.9), "tail": V(0, 1.3, 3.9), "parent": "Root"},
    {"name": "Hips", "head": V(0, -1.6, 3.9), "tail": V(0, -2.9, 4.2), "parent": "Body"},
    {"name": "Neck", "head": V(0, 1.9, 4.3), "tail": V(0, 3.0, 5.75), "parent": "Body"},
    {"name": "Head", "head": V(0, 3.0, 5.75), "tail": V(0, 4.7, 5.25), "parent": "Neck"},
    {"name": "Tail", "head": V(0, -2.95, 4.2), "tail": V(0, -3.6, 2.9), "parent": "Hips"},
    {"name": "TailTip", "head": V(0, -3.6, 2.9), "tail": V(0, -3.52, 1.5), "parent": "Tail"},
    {"name": "Saddle", "head": SADDLE, "tail": SADDLE + V(0, 0.6, 0), "parent": "Body", "deform": False},
]
for side, x in (("R", 1), ("L", -1)):
    BONES += [
        {"name": f"ArmUpper{side}", "head": V(x * 0.62, 1.74, 3.5), "tail": V(x * 0.6, 1.88, 1.62), "parent": "Body"},
        {"name": f"ArmLower{side}", "head": V(x * 0.6, 1.88, 1.62), "tail": V(x * 0.6, 2.0, 0.05), "parent": f"ArmUpper{side}"},
        {"name": f"LegUpper{side}", "head": V(x * 0.64, -1.85, 3.5), "tail": V(x * 0.6, -2.36, 1.66), "parent": "Hips"},
        {"name": f"LegLower{side}", "head": V(x * 0.6, -2.36, 1.66), "tail": V(x * 0.6, -2.12, 0.05), "parent": f"LegUpper{side}"},
    ]


def weigh(p, region):
    """Which bones a vertex may follow."""
    if region in ("blanket", "blanket_trim", "saddle", "iron") or (region == "leather_dark" and p.y < 1.4 and p.z < 5.6):
        return ["Body"]
    if region == "mane":
        return ["Neck", "Head"]
    if region == "tail":
        return ["Tail", "TailTip"]
    if region in ("eye", "glint", "bridle", "brass"):
        return ["Head"]
    if region == "rein":
        return ["Body", "Neck", "Head"]
    side = "R" if p.x > 0 else "L"
    if region == "hoof":
        return [f"ArmLower{side}"] if p.y > 0 else [f"LegLower{side}"]
    bones = ["Body", "Hips", "Neck", "Head", "Tail"]
    if p.z < 3.3 and abs(p.x) > 0.12:  # legs only pull on their own side, below the barrel
        bones += [f"ArmUpper{side}", f"ArmLower{side}"] if p.y > 0 else [f"LegUpper{side}", f"LegLower{side}"]
    return bones


# A relaxed pose for the review renders: head turned and lowered a little, tail swishing.
POSE = [("Neck", "Z", -8), ("Head", "Z", -6), ("Head", "X", 4), ("Tail", "Z", 12), ("TailTip", "Z", 10)]
