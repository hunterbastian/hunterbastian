"""A sturdy northern dun horse, Fjord-style: compact and deep-bodied, with a cropped,
upright two-tone mane, a dark dorsal stripe, and a red blanket under a leather saddle.

Blender space, studs: +Z up, facing +Y, right side at +X. About 4.8 studs at the withers
and 7.4 long, so an R15 player sits on it at a natural height.
"""

from __future__ import annotations

import math

import tack
from sculpt import V, Blob, ellipsoid, join, mirror_x, tube

# Where the rider sits (top of the seat) and where the reins meet the bit. The rig and the
# game read these.
BACK = tack.Back(barrel_z=3.8, rx=1.35, rz=1.42, seat_y=0.15, seat_z=5.0, length=2.2, stirrup_z=3.5)
SADDLE = BACK.seat_top
BIT = V(0, 4.62, 5.22)


def body():
    b = Blob("HorseBody", resolution=0.05)
    # Trunk: a deep barrel, a broad chest, round hindquarters and a low wither bump.
    b.ellipsoid(V(0, 0.15, 3.78), 1.12, 2.05, 1.16)
    b.ellipsoid(V(0, 1.72, 3.78), 0.98, 0.95, 1.08)
    b.ellipsoid(V(0, -1.72, 3.98), 1.08, 1.2, 1.1)
    b.ellipsoid(V(0, 1.15, 4.55), 0.5, 0.9, 0.42)
    b.ellipsoid(V(0, -2.55, 4.35), 0.62, 0.5, 0.55)  # point of the croup
    # Neck: thick and arched, like a draught pony's, set high on the chest.
    b.capsule(V(0, 1.95, 4.05), V(0, 2.95, 5.55), 0.66)
    b.capsule(V(0, 1.75, 4.55), V(0, 2.9, 6.0), 0.46)  # the crest
    b.capsule(V(0, 2.95, 5.55), V(0, 3.32, 6.18), 0.44)
    # Head: a broad forehead, round cheeks and a soft, tapering muzzle.
    b.ellipsoid(V(0, 3.48, 6.28), 0.42, 0.46, 0.42)
    b.ball(V(0, 3.52, 5.86), 0.38)  # jowl
    b.capsule(V(0, 3.62, 6.2), V(0, 4.42, 5.52), 0.3)
    b.ellipsoid(V(0, 4.55, 5.38), 0.3, 0.3, 0.29)
    b.ellipsoid(V(0, 4.7, 5.22), 0.24, 0.18, 0.2)  # lips
    # Tail head.
    b.capsule(V(0, -2.85, 4.3), V(0, -3.15, 4.08), 0.22)

    for x in (1, -1):
        # Foreleg: shoulder muscle, forearm, knee, cannon, fetlock, pastern.
        b.ellipsoid(V(x * 0.62, 1.68, 3.45), 0.34, 0.55, 0.7, tilt=(math.radians(-15), 0, 0))
        b.chain([(V(x * 0.6, 1.72, 3.05), 0.34), (V(x * 0.57, 1.86, 1.78), 0.22)])
        b.ball(V(x * 0.57, 1.88, 1.62), 0.21)
        b.chain([(V(x * 0.57, 1.88, 1.55), 0.15), (V(x * 0.57, 1.9, 0.58), 0.14)])
        b.ball(V(x * 0.57, 1.9, 0.5), 0.19)
        b.chain([(V(x * 0.57, 1.92, 0.5), 0.16), (V(x * 0.57, 2.0, 0.28), 0.16)])
        # Hind leg: thigh, gaskin, hock, cannon, fetlock, pastern.
        b.ellipsoid(V(x * 0.62, -1.92, 3.3), 0.44, 0.74, 0.86, tilt=(math.radians(12), 0, 0))
        b.chain([(V(x * 0.62, -1.72, 2.72), 0.32), (V(x * 0.58, -2.28, 1.78), 0.2)])
        b.ball(V(x * 0.58, -2.36, 1.66), 0.21)
        b.chain([(V(x * 0.58, -2.3, 1.6), 0.15), (V(x * 0.58, -2.2, 0.58), 0.14)])
        b.ball(V(x * 0.58, -2.2, 0.5), 0.19)
        b.chain([(V(x * 0.58, -2.18, 0.5), 0.16), (V(x * 0.58, -2.12, 0.28), 0.16)])
    return b.finish("coat", faces=4800)


def mane():
    # The cropped mane stands up in a smooth crest from poll to withers.
    b = Blob("HorseMane", resolution=0.04)
    for i in range(9):
        u = i / 8
        base = V(0, 3.28 - 1.6 * u, 6.52 - 1.65 * u)
        b.ellipsoid(base + V(0, -0.05, 0.22), 0.12, 0.26, 0.34 - 0.08 * u, tilt=(math.radians(-38 + 10 * u), 0, 0))
    b.ellipsoid(V(0, 3.62, 6.42), 0.16, 0.16, 0.2, tilt=(math.radians(35), 0, 0))  # forelock
    return b.finish("mane", faces=900)


def tail():
    b = Blob("HorseTail", resolution=0.04)
    b.chain([(V(0, -3.1, 4.12), 0.24), (V(0, -3.42, 3.72), 0.3), (V(0, -3.58, 2.9), 0.34), (V(0, -3.55, 2.05), 0.28),
             (V(0, -3.48, 1.5), 0.16)])
    for x in (0.14, -0.14):  # a couple of loose locks so it isn't a sausage
        b.chain([(V(x * 0.5, -3.45, 3.5), 0.18), (V(x, -3.62, 2.6), 0.2), (V(x * 1.4, -3.55, 1.65), 0.1)])
    return b.finish("tail", faces=900)


def hooves():
    parts = []
    for x, y in ((0.57, 2.02), (0.58, -2.1)):
        h = tube("Hoof", [(V(x, y, 0.36), 0.17, 0.18), (V(x, y + 0.03, 0.18), 0.22, 0.23), (V(x, y + 0.06, 0.0), 0.25, 0.26)],
                 "hoof", sides=12, subdiv=0)
        parts += [h, mirror_x(h, "HoofL")]
    return parts


def face_details():
    parts = []
    ear = tube("Ear", [(V(0.24, 3.36, 6.6), 0.12, 0.08), (V(0.29, 3.4, 6.92), 0.1, 0.065), (V(0.32, 3.44, 7.16), 0.0, 0.0)],
               "coat", sides=7, subdiv=1)
    eye = ellipsoid("Eye", V(0.355, 3.78, 6.24), V(0.06, 0.1, 0.085), "eye", segments=12, rings=8)
    parts += [ear, mirror_x(ear, "EarL"), eye, mirror_x(eye, "EyeL")]
    return parts


def gear(coat):
    """Saddle and blanket (shared tack), plus a simple bridle with reins."""
    parts = tack.saddle(coat, BACK)

    # Bridle: a noseband and a headpiece behind the ears, and reins back to the pommel.
    def loop(centre, rx, rz, tilt_y, name, n=20):
        pts = []
        for k in range(n + 1):
            a = k / n * math.tau
            p = V(math.cos(a) * rx, math.sin(a) * rz * math.sin(tilt_y), math.sin(a) * rz * math.cos(tilt_y))
            pts.append((centre + p, 0.035, 0.035))
        return tube(name, pts, "leather_dark", sides=5, subdiv=0)

    parts.append(loop(V(0, 4.25, 5.55), 0.36, 0.32, math.radians(52), "Noseband"))
    parts.append(loop(V(0, 3.38, 6.3), 0.47, 0.5, math.radians(-20), "Headpiece"))
    for x in (1, -1):
        parts.append(tube("Cheek", [(V(x * 0.36, 3.45, 6.55), 0.03, 0.03), (V(x * 0.33, 4.15, 5.55), 0.03, 0.03),
                                    (V(x * 0.28, 4.55, 5.25), 0.03, 0.03)], "leather_dark", sides=5, subdiv=0))
        parts.append(ellipsoid("Ring", V(x * 0.3, 4.58, 5.22), V(0.03, 0.07, 0.07), "iron", segments=8, rings=6))
        parts.append(tube("Rein", [(V(x * 0.3, 4.58, 5.22), 0.03, 0.03), (V(x * 0.6, 3.7, 4.85), 0.03, 0.03),
                                   (V(x * 0.64, 2.5, 4.72), 0.03, 0.03), (V(x * 0.3, 1.1, 5.3), 0.03, 0.03)],
                          "leather_dark", sides=5, subdiv=0))
    return parts


def build():
    coat = body()
    parts = [coat, mane(), tail(), *hooves(), *face_details(), *gear(coat)]
    return join("Horse", parts)


# ---------------------------------------------------------------------------
# Paint (sRGB). Fjord colouring: a warm dun coat, paler underneath, a dark stripe down the
# spine, darker lower legs, and a mane that's cream on the outside with a dark core.
# ---------------------------------------------------------------------------

DUN = (206, 174, 124)
DUN_PALE = (234, 218, 186)
DARK = (70, 52, 40)
MUZZLE = (104, 84, 68)
CREAM = (240, 228, 202)
HOOF = (58, 50, 46)
EYE = (22, 18, 16)


def paint(p, n, region, bounds):
    from build import mix, mottle

    if region == "coat":
        c = mix(DUN, DUN_PALE, (-n.z - 0.1) * 1.4)  # paler belly and underside
        c = mix(c, DUN_PALE, (0.75 - abs(p.y - 4.0)) * 0.5 if p.z < 5.6 and p.y > 3.6 else 0)  # pale cheeks
        c = mix(c, MUZZLE, (p.y - 4.25) * 3.0)  # dark, soft muzzle
        c = mix(c, DARK, (1.25 - p.z) * 1.6 if p.z < 1.6 else 0)  # dark lower legs
        c = mix(c, DARK, (p.z - 7.0) * 5 if p.z > 6.8 and p.y < 3.6 else 0)  # dark ear tips
        stripe = (0.11 - abs(p.x)) / 0.05
        if -3.0 < p.y < 1.7 and n.z > 0.4:
            c = mix(c, DARK, stripe)  # dorsal stripe
        return tuple(x * mottle(p, 2.2, 0.05) for x in c)
    if region == "mane":
        return mix(CREAM, DARK, (0.07 - abs(p.x)) / 0.035)
    if region == "tail":
        return mix(CREAM, DARK, (0.16 - abs(p.x)) / 0.09 + (p.z - 3.9) * 1.5)
    if region == "hoof":
        return mix(HOOF, DARK, p.z * 2)
    if region == "eye":
        return (226, 230, 236) if n.z > 0.45 and n.y > 0.35 else EYE  # a small catchlight
    tack_colour = tack.paint(p, n, region, bounds, BACK, mottle)
    if tack_colour:
        return tack_colour
    return DUN


# ---------------------------------------------------------------------------
# Rig. Bones are named for the game's animation code; Saddle is a marker for the rider.
# ---------------------------------------------------------------------------

BONES = [
    {"name": "Root", "head": V(0, 0, 0), "tail": V(0, 0.8, 0), "deform": False},
    {"name": "Body", "head": V(0, -1.6, 3.95), "tail": V(0, 1.3, 3.95), "parent": "Root"},
    {"name": "Hips", "head": V(0, -1.6, 3.95), "tail": V(0, -2.9, 4.2), "parent": "Body"},
    {"name": "Neck", "head": V(0, 1.9, 4.3), "tail": V(0, 3.0, 5.75), "parent": "Body"},
    {"name": "Head", "head": V(0, 3.0, 5.75), "tail": V(0, 4.7, 5.25), "parent": "Neck"},
    {"name": "Tail", "head": V(0, -2.95, 4.2), "tail": V(0, -3.55, 2.9), "parent": "Hips"},
    {"name": "TailTip", "head": V(0, -3.55, 2.9), "tail": V(0, -3.5, 1.5), "parent": "Tail"},
    {"name": "Saddle", "head": SADDLE, "tail": SADDLE + V(0, 0.6, 0), "parent": "Body", "deform": False},
]
for side, x in (("R", 1), ("L", -1)):
    BONES += [
        {"name": f"ArmUpper{side}", "head": V(x * 0.6, 1.72, 3.5), "tail": V(x * 0.57, 1.88, 1.62), "parent": "Body"},
        {"name": f"ArmLower{side}", "head": V(x * 0.57, 1.88, 1.62), "tail": V(x * 0.57, 2.0, 0.05), "parent": f"ArmUpper{side}"},
        {"name": f"LegUpper{side}", "head": V(x * 0.62, -1.85, 3.5), "tail": V(x * 0.58, -2.36, 1.66), "parent": "Hips"},
        {"name": f"LegLower{side}", "head": V(x * 0.58, -2.36, 1.66), "tail": V(x * 0.58, -2.12, 0.05), "parent": f"LegUpper{side}"},
    ]


def weigh(p, region):
    """Which bones a vertex may follow."""
    if region in ("blanket", "saddle", "iron") or (region == "leather_dark" and p.y < 1.4 and p.z < 5.6):
        return ["Body"]
    if region in ("mane",):
        return ["Neck", "Head"]
    if region == "tail":
        return ["Tail", "TailTip"]
    if region == "eye" or (region == "leather_dark" and p.y > 3.0):
        return ["Head"]
    if region == "leather_dark":  # reins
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
