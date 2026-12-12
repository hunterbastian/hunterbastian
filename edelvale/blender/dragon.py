"""A frost dragon: slate-blue back fading to pale ice on the flanks, a ridged cream belly,
ivory horns swept back, a row of ice crystals down the spine, glowing pale eyes, and broad
dusk-blue wings. A saddle sits just behind the wing roots.

Blender space, studs: +Z up, facing +Y, right side at +X. About 7 studs at the back,
22 nose to tail and 27 wingtip to wingtip.
"""

from __future__ import annotations

import math

import tack
from sculpt import V, Blob, ellipsoid, join, mirror_x, patch, tube

BACK = tack.Back(barrel_z=5.0, rx=2.12, rz=2.03, seat_y=-0.55, seat_z=7.0, length=2.9, stirrup_z=4.4, scale=1.3)
SADDLE = BACK.seat_top
EYE_CENTRE = V(0.7, 6.98, 10.36)

# The wing's skeleton (right side): shoulder, elbow, wrist and the finger tips.
SHOULDER = V(1.35, 1.7, 6.35)
ELBOW = V(4.3, 0.7, 8.1)
WRIST = V(7.2, 1.5, 8.7)
TIPS = [V(13.4, 0.4, 9.5), V(12.4, -3.0, 7.9), V(9.8, -4.8, 6.9), V(6.6, -4.6, 6.4)]


def body():
    b = Blob("DragonBody", resolution=0.07)
    # Trunk: chest, barrel and hips.
    b.ellipsoid(V(0, 0, 5.0), 2.0, 3.1, 1.95)
    b.ellipsoid(V(0, 2.4, 5.3), 1.95, 1.65, 2.0)
    b.ellipsoid(V(0, -2.7, 5.05), 1.75, 1.7, 1.7)
    # Neck: a graceful S, thick at the chest.
    b.chain([(V(0, 3.4, 5.9), 1.35), (V(0, 4.7, 7.4), 1.02), (V(0, 5.5, 8.9), 0.86), (V(0, 6.0, 9.85), 0.76)])
    # Head: a rounded skull, brow ridges, a long snout and a strong jaw.
    b.ellipsoid(V(0, 6.35, 10.2), 1.0, 1.12, 0.84)
    for x in (1, -1):
        b.ellipsoid(V(x * 0.46, 6.75, 10.62), 0.3, 0.6, 0.2, tilt=(math.radians(8), 0, 0))
        b.ellipsoid(V(x * 0.66, 6.3, 9.95), 0.4, 0.6, 0.42)  # cheeks
    b.chain([(V(0, 6.9, 10.12), 0.7), (V(0, 8.1, 9.8), 0.55), (V(0, 8.85, 9.6), 0.42)])
    b.ellipsoid(V(0, 7.45, 9.42), 0.66, 1.3, 0.36, tilt=(math.radians(-8), 0, 0))  # jaw
    b.ellipsoid(V(0, 9.0, 9.66), 0.34, 0.26, 0.22)  # nose tip
    # Tail: long and tapering, lifting a little at the end.
    b.chain([(V(0, -3.9, 5.0), 1.2), (V(0, -6.2, 4.35), 0.86), (V(0, -8.6, 3.65), 0.6), (V(0, -10.8, 3.2), 0.4),
             (V(0, -12.7, 3.15), 0.24)])
    for x in (1, -1):
        # Forelegs: shoulder, upper arm, forearm, and a broad foot.
        b.ellipsoid(V(x * 1.5, 2.5, 4.6), 0.72, 1.0, 1.2)
        b.chain([(V(x * 1.65, 2.55, 4.1), 0.72), (V(x * 1.8, 2.15, 2.6), 0.54), (V(x * 1.8, 2.55, 0.85), 0.44)])
        b.ellipsoid(V(x * 1.8, 2.98, 0.38), 0.6, 0.9, 0.38)
        # Hind legs: a big thigh, a back-bent hock, and a foot.
        b.ellipsoid(V(x * 1.42, -2.6, 4.25), 0.95, 1.45, 1.55)
        b.chain([(V(x * 1.58, -2.2, 3.2), 0.78), (V(x * 1.75, -3.25, 1.95), 0.55), (V(x * 1.75, -2.75, 0.8), 0.45)])
        b.ellipsoid(V(x * 1.75, -2.35, 0.38), 0.62, 0.92, 0.38)
    return b.finish("scales", faces=7000)


def horns_and_claws():
    parts = []
    horn = tube("Horn", [(V(0.42, 6.05, 10.65), 0.22, 0.24), (V(0.62, 5.3, 11.2), 0.17, 0.18), (V(0.8, 4.35, 11.55), 0.1, 0.1),
                         (V(0.88, 3.7, 11.6), 0.0, 0.0)], "horn", sides=8, subdiv=1)
    small = tube("HornSmall", [(V(0.8, 6.05, 10.1), 0.11, 0.11), (V(1.25, 5.45, 10.35), 0.06, 0.06), (V(1.42, 5.05, 10.42), 0.0, 0.0)],
                 "horn", sides=6, subdiv=1)
    parts += [horn, mirror_x(horn, "HornL"), small, mirror_x(small, "HornSmallL")]
    for x, y in ((1.8, 3.75), (1.75, -1.45)):
        for k in (-1, 0, 1):
            claw = tube("Claw", [(V(x + k * 0.28, y, 0.3), 0.1, 0.11), (V(x + k * 0.34, y + 0.32, 0.16), 0.06, 0.06),
                                 (V(x + k * 0.36, y + 0.48, 0.02), 0.0, 0.0)], "claw", sides=6, subdiv=1)
            parts += [claw, mirror_x(claw, "ClawL")]
    eye = ellipsoid("Eye", EYE_CENTRE, V(0.16, 0.28, 0.17), "eye", segments=16, rings=10)
    parts += [eye, mirror_x(eye, "EyeL")]
    return parts


def spines():
    """Ice crystals down the neck, back and tail: tallest over the shoulders, shrinking to the tip."""
    parts = []
    path = [
        (V(0, 6.0, 10.85), 0.38), (V(0, 5.55, 10.0), 0.5), (V(0, 5.0, 8.9), 0.62), (V(0, 4.35, 7.95), 0.72),
        (V(0, 3.6, 7.15), 0.8), (V(0, 2.7, 7.0), 0.78),  # the saddle sits from about y = 0.9 to -2.0
        (V(0, -2.55, 6.6), 0.74), (V(0, -3.65, 6.0), 0.66), (V(0, -5.0, 5.15), 0.6), (V(0, -6.4, 4.95), 0.52),
        (V(0, -7.8, 4.25), 0.44), (V(0, -9.2, 3.85), 0.36), (V(0, -10.5, 3.5), 0.28),
    ]
    for base, h in path:
        h *= 1.75
        base = base + V(0, 0, 0.1)
        lean = V(0, -0.5 * h, h)
        parts.append(tube("Spine", [(base - V(0, 0, 0.35), h * 0.3, h * 0.16), (base + lean * 0.5, h * 0.24, h * 0.12), (base + lean, 0.0, 0.0)],
                          "crystal", sides=4, subdiv=0, twist=math.pi / 4))
    # The tail ends in a crystal blade.
    parts.append(tube("TailBlade", [(V(0, -12.3, 3.15), 0.14, 0.25), (V(0, -13.5, 3.3), 0.14, 0.95), (V(0, -15.4, 3.35), 0.0, 0.0)],
                      "crystal", sides=4, subdiv=0))
    return parts


def wings():
    parts = []
    arm = [(SHOULDER, 0.36), (ELBOW, 0.27), (WRIST, 0.24)]
    parts.append(tube("WingArm", [(p, r, r) for p, r in arm], "wingbone", sides=7, subdiv=1))
    for tip in TIPS:
        parts.append(tube("Finger", [(WRIST, 0.17, 0.17), (WRIST.lerp(tip, 0.5), 0.1, 0.1), (tip, 0.0, 0.0)], "wingbone", sides=6, subdiv=0))
    parts.append(tube("Thumb", [(WRIST, 0.12, 0.12), (WRIST + V(0.5, 0.75, 0.35), 0.0, 0.0)], "claw", sides=5, subdiv=0))

    # The membrane, as smooth panels: one between each pair of fingers, and a big inner panel
    # from the arm back to the flank. Trailing edges scallop inward between the tips, as skin does.
    def scallop(a, b, inward, n=6):
        mid_pull = (WRIST - a.lerp(b, 0.5)).normalized()
        return [a.lerp(b, k / n) + mid_pull * (inward * math.sin(math.pi * k / n)) + V(0, 0, -0.3 * math.sin(math.pi * k / n))
                for k in range(n + 1)]

    lift = V(0, 0, -0.28)  # panels belly down a little under the bones
    for a, b in zip(TIPS, TIPS[1:]):
        # u runs out along the fingers, v across from finger a to finger b. The panel starts just
        # past the wrist (hidden in the bone) so no face collapses to a point.
        a0, b0 = WRIST.lerp(a, 0.06), WRIST.lerp(b, 0.06)
        parts.append(patch("Panel", [a0, a], [b0, b], [a0, b0], scallop(a, b, 1.1), "membrane",
                           nu=12, nv=6, cup=lift))
    root_front, root_back = SHOULDER + V(0.1, 0.15, -0.1), V(1.55, -2.2, 5.95)
    arm_edge = [root_front, ELBOW + V(0, 0.12, 0), WRIST]
    trailing = scallop(root_back, TIPS[-1], 0.9, n=8)
    flank = [root_front, V(1.5, -0.3, 6.15), root_back]
    finger = [WRIST, TIPS[-1]]
    parts.append(patch("Inner", arm_edge, trailing, flank, finger, "membrane", nu=14, nv=10, cup=lift * 1.6))
    right = join("WingR", parts)
    return [right, mirror_x(right, "WingL")]


def build():
    scales = body()
    parts = [scales, *horns_and_claws(), *spines(), *wings(), *tack.saddle(scales, BACK)]
    return join("Dragon", parts)


# ---------------------------------------------------------------------------
# Paint (sRGB)
# ---------------------------------------------------------------------------

SLATE = (58, 86, 120)
FROST = (176, 204, 224)
BELLY = (232, 234, 230)
BELLY_LINE = (196, 204, 206)
HORN_TIP = (238, 230, 208)
HORN_BASE = (150, 138, 116)
CRYSTAL = (128, 222, 250)
CRYSTAL_TIP = (232, 252, 255)
MEMBRANE = (142, 160, 196)
MEMBRANE_EDGE = (206, 216, 236)
MEMBRANE_VEIN = (84, 100, 138)
EYE = (150, 240, 255)


# The body's centreline from tail tip to nose: (y, height, radius). Painting by how far a point
# sits above or below this line gives clean bands (dark back, frosty flanks, pale belly)
# that don't pick up the small bumps of the surface.
CENTRELINE = [(-15.0, 3.3, 0.2), (-12.7, 3.15, 0.26), (-10.8, 3.2, 0.42), (-8.6, 3.65, 0.62), (-6.2, 4.35, 0.88),
              (-3.9, 5.0, 1.4), (0.0, 5.0, 1.95), (2.4, 5.3, 2.0), (3.4, 5.9, 1.45), (4.7, 7.4, 1.05), (5.5, 8.9, 0.9),
              (6.35, 10.2, 0.86), (8.1, 9.8, 0.6), (9.4, 9.66, 0.32)]


def centreline(y: float) -> tuple[float, float]:
    pts = CENTRELINE
    if y <= pts[0][0]:
        return pts[0][1], pts[0][2]
    for (y0, z0, r0), (y1, z1, r1) in zip(pts, pts[1:]):
        if y <= y1:
            t = (y - y0) / (y1 - y0)
            return z0 + (z1 - z0) * t, r0 + (r1 - r0) * t
    return pts[-1][1], pts[-1][2]


def paint(p, n, region, bounds):
    from build import mix, mottle

    if region == "scales":
        z0, r = centreline(p.y)
        up = (p.z - z0) / max(r, 0.2)  # -1 under the belly .. +1 along the spine
        c = mix(FROST, SLATE, (up - 0.05) * 1.25)
        if up < -0.45 and abs(p.x) < r * 0.75 and p.y < 9:
            plate = 0.5 + 0.5 * math.cos(p.y * 5.0 if p.y < 3.2 else (p.y + p.z) * 3.6)  # belly plates
            c = mix(BELLY, BELLY_LINE, plate ** 8)
        elif up < -0.15:
            c = mix(c, BELLY, (-up - 0.15) * 3.3)
        # Legs: frosty at the top, darkening to slate at the feet, blended into the body.
        if abs(p.x) > 0.95 and (-4.8 < p.y < -0.4 or 1.0 < p.y < 4.6):
            leg = mix(FROST, SLATE, (2.6 - p.z) * 0.24 + 0.1)
            leg = mix(leg, (112, 142, 170), (0.7 - p.z) * 1.6 if p.z < 0.7 else 0)
            c = mix(c, leg, (4.3 - p.z) / 1.3)
        c = mix(c, (230, 238, 244), (p.y - 8.3) * 1.4)  # a pale snout
        return tuple(x * mottle(p, 3.0, 0.035) for x in c)
    if region == "horn":
        return mix(HORN_BASE, HORN_TIP, (p.z - 10.6) * 1.1 if p.z > 10.6 else (p.z - 10.0) * 2.4)
    if region == "claw":
        return mix((120, 112, 100), HORN_TIP, p.z * 3 if p.z < 1 else 0.6)
    if region == "crystal":
        return mix(CRYSTAL, CRYSTAL_TIP, 0.15 + 0.6 * max(0.0, n.z) + 0.25 * max(0.0, -n.y))  # facets catch the light
    if region == "eye":
        local = p - V(math.copysign(EYE_CENTRE.x, p.x), EYE_CENTRE.y, EYE_CENTRE.z)
        if abs(local.y) < 0.045 and abs(local.z) < 0.16 and abs(p.x) > EYE_CENTRE.x:
            return (20, 36, 50)  # a slit pupil
        return mix(EYE, (240, 255, 255), max(0.0, n.z) * 0.5)
    if region == "wingbone":
        return mix(SLATE, (96, 132, 168), 0.35)
    if region == "membrane":
        # Lighter towards the trailing edge, with darker veins fanning out from the wrist.
        reach = (abs(p.x) - 1.5) / 11.5
        c = mix(MEMBRANE, MEMBRANE_EDGE, reach * 0.8 + (1.0 - p.z / 9.0) * 0.4)
        q = V(abs(p.x), p.y, p.z)
        vein = min(_segment_distance(q, WRIST, tip) for tip in TIPS)
        c = mix(c, MEMBRANE_VEIN, (0.35 - vein) * 3.0)
        return tuple(x * mottle(p, 1.2, 0.05) for x in c)
    tack_colour = tack.paint(p, n, region, bounds, BACK, mottle)
    if tack_colour:
        return tack_colour
    return FROST


def _segment_distance(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


# ---------------------------------------------------------------------------
# Rig
# ---------------------------------------------------------------------------

BONES = [
    {"name": "Root", "head": V(0, 0, 0), "tail": V(0, 1.2, 0), "deform": False},
    {"name": "Body", "head": V(0, -2.0, 5.0), "tail": V(0, 2.6, 5.25), "parent": "Root"},
    {"name": "Hips", "head": V(0, -2.0, 5.0), "tail": V(0, -3.9, 5.0), "parent": "Body"},
    {"name": "Neck", "head": V(0, 3.3, 5.9), "tail": V(0, 4.8, 7.6), "parent": "Body"},
    {"name": "NeckUpper", "head": V(0, 4.8, 7.6), "tail": V(0, 5.95, 9.75), "parent": "Neck"},
    {"name": "Head", "head": V(0, 5.95, 9.9), "tail": V(0, 9.0, 9.6), "parent": "NeckUpper"},
    {"name": "Tail1", "head": V(0, -3.9, 5.0), "tail": V(0, -6.2, 4.35), "parent": "Hips"},
    {"name": "Tail2", "head": V(0, -6.2, 4.35), "tail": V(0, -8.6, 3.65), "parent": "Tail1"},
    {"name": "Tail3", "head": V(0, -8.6, 3.65), "tail": V(0, -10.8, 3.2), "parent": "Tail2"},
    {"name": "Tail4", "head": V(0, -10.8, 3.2), "tail": V(0, -14.9, 3.3), "parent": "Tail3"},
    {"name": "Saddle", "head": SADDLE, "tail": SADDLE + V(0, 0.8, 0), "parent": "Body", "deform": False},
]
for side, x in (("R", 1), ("L", -1)):
    BONES += [
        {"name": f"ArmUpper{side}", "head": V(x * 1.6, 2.55, 4.3), "tail": V(x * 1.78, 2.15, 2.6), "parent": "Body"},
        {"name": f"ArmLower{side}", "head": V(x * 1.78, 2.15, 2.6), "tail": V(x * 1.78, 3.2, 0.2), "parent": f"ArmUpper{side}"},
        {"name": f"LegUpper{side}", "head": V(x * 1.45, -2.4, 4.3), "tail": V(x * 1.72, -3.25, 1.95), "parent": "Hips"},
        {"name": f"LegLower{side}", "head": V(x * 1.72, -3.25, 1.95), "tail": V(x * 1.72, -2.2, 0.2), "parent": f"LegUpper{side}"},
        {"name": f"Wing{side}", "head": V(x * SHOULDER.x, SHOULDER.y, SHOULDER.z), "tail": V(x * ELBOW.x, ELBOW.y, ELBOW.z), "parent": "Body"},
        {"name": f"WingForearm{side}", "head": V(x * ELBOW.x, ELBOW.y, ELBOW.z), "tail": V(x * WRIST.x, WRIST.y, WRIST.z),
         "parent": f"Wing{side}"},
        {"name": f"WingHand{side}", "head": V(x * WRIST.x, WRIST.y, WRIST.z), "tail": V(x * 11.6, -1.6, 8.3), "parent": f"WingForearm{side}"},
    ]


def weigh(p, region):
    side = "R" if p.x > 0 else "L"
    if region in ("membrane", "wingbone") or (region == "claw" and p.z > 5):
        bones = [f"Wing{side}", f"WingForearm{side}", f"WingHand{side}"]
        return bones + ["Body"] if abs(p.x) < 2.2 else bones
    if region in ("blanket", "saddle", "iron", "leather_dark"):
        return ["Body"]
    if region in ("horn", "eye"):
        return ["Head"]
    if region == "claw":
        return [f"ArmLower{side}"] if p.y > 0 else [f"LegLower{side}"]
    spine = ["Body", "Hips", "Neck", "NeckUpper", "Head", "Tail1", "Tail2", "Tail3", "Tail4"]
    if region == "crystal":
        return spine
    if p.z < 4.4 and abs(p.x) > 0.9 and -4.4 < p.y < 4.2:  # legs pull only on their own side, below the body
        return ["Body", "Hips"] + ([f"ArmUpper{side}", f"ArmLower{side}"] if p.y > 0 else [f"LegUpper{side}", f"LegLower{side}"])
    return spine


# Fine detail baked into the texture: a scale pattern over the scaled hide.
DETAIL = {"regions": ["scales"], "pattern": "scales", "size": 7.5, "depth": 0.1}

# A pose for the review renders (and a starting point for the game's idle): wings raised
# high, head turned a touch, tail swept in an S. (bone, world axis, degrees); left side mirrors.
POSE = [
    ("Wing{s}", "Y", -38), ("Wing{s}", "Z", -14), ("WingForearm{s}", "Z", -22), ("WingForearm{s}", "Y", 12),
    ("WingHand{s}", "Z", -10),
    ("Neck", "Z", 6), ("NeckUpper", "Z", 8), ("Head", "X", -6),
    ("Tail1", "Z", 10), ("Tail2", "Z", 12), ("Tail3", "Z", -14), ("Tail4", "Z", -18),
]
