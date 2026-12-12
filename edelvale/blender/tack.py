"""Riding tack shared by every mount: a woven wool blanket, a leather saddle with skirts,
a girth strap, stirrups, and the paint for all of it.

Each mount describes its back with a `Back` (where the barrel is and how big), and the tack
is laid out from that, then hugged onto the body.
"""

from __future__ import annotations

import math
from dataclasses import dataclass

from mathutils import Vector

from sculpt import V, Blob, grid, shrinkwrap, tube

BLANKET = (150, 48, 42)
BLANKET_TRIM = (238, 214, 158)
LEATHER = (118, 72, 44)
LEATHER_DARK = (74, 46, 32)
IRON = (160, 162, 166)


@dataclass
class Back:
    barrel_z: float  # height of the middle of the barrel, under the saddle
    rx: float  # half-width of the barrel (a little over)
    rz: float  # half-height of the barrel (a little over)
    seat_y: float  # front-to-back position of the seat's centre
    seat_z: float  # height of the seat pad's centre
    length: float  # blanket length, front to back
    stirrup_z: float  # how low the stirrups hang
    scale: float = 1.0  # saddle size

    @property
    def seat_top(self) -> Vector:
        """Where the rider sits."""
        return V(0, self.seat_y, self.seat_z + 0.3 * self.scale)


def _arc(back: Back, r_extra: float, a0: float, a1: float):
    def bend(s, _t):
        a = math.radians(a0 + (a1 - a0) * s)
        return V(math.cos(a) * (back.rx + r_extra), 0, back.barrel_z + math.sin(a) * (back.rz + r_extra))

    return bend


def saddle(coat, back: Back) -> list:
    k = back.scale
    parts = []
    # Blanket: an arc just outside the barrel (so it can't bunch up), hugged on, hanging to mid-side.
    blanket = grid("Blanket", V(0, back.seat_y - back.length / 2, 0), V(0, 0, 0), V(0, back.length, 0), 44, 22, "blanket",
                   bend=_arc(back, 0.0, -4, 184))
    parts.append(shrinkwrap(blanket, coat, offset=0.035 * k, thickness=0.07 * k))
    # Seat: a dished pad with a pommel in front, a cantle behind, and skirts down the sides.
    y, z = back.seat_y, back.seat_z
    seat = Blob("Saddle", resolution=0.03 * k)
    seat.ellipsoid(V(0, y, z), 0.82 * k, 0.95 * k, 0.24 * k)
    seat.ellipsoid(V(0, y + 0.77 * k, z + 0.16 * k), 0.42 * k, 0.2 * k, 0.26 * k)
    seat.ellipsoid(V(0, y - 0.77 * k, z + 0.2 * k), 0.58 * k, 0.18 * k, 0.28 * k)
    seat.ellipsoid(V(0, y, z + 0.27 * k), 0.52 * k, 0.58 * k, 0.12 * k, negative=True)
    for x in (1, -1):
        seat.ellipsoid(V(x * 0.78 * k, y, z - 0.28 * k), 0.16 * k, 0.72 * k, 0.34 * k, tilt=(0, x * math.radians(-32), 0))
    parts.append(seat.finish("saddle", faces=900))
    # Stirrup leathers and irons.
    for x in (1, -1):
        top = V(x * (back.rx * 0.72 + 0.0), y, z - 0.4 * k)
        foot = V(x * (back.rx * 0.9), y + 0.02, back.stirrup_z + 0.1 * k)
        parts.append(tube("Leather", [(top, 0.03 * k, 0.09 * k), (foot, 0.03 * k, 0.09 * k)], "leather_dark", sides=4, subdiv=0))
        parts.append(tube("Stirrup", [(foot + V(0, -0.18 * k, -0.1 * k), 0.05 * k, 0.05 * k), (foot + V(0, 0.18 * k, -0.1 * k), 0.05 * k, 0.05 * k)],
                          "iron", sides=6, subdiv=0))
    # Girth: a strap around the belly, just in front of the seat.
    girth = grid("Girth", V(0, y + 0.48 * k, 0), V(0, 0, 0), V(0, 0.24 * k, 0), 24, 1, "leather_dark", bend=_arc(back, 0.05, -8, -172))
    parts.append(shrinkwrap(girth, coat, offset=0.045 * k, thickness=0.04 * k))
    return parts


def paint(p, n, region, bounds, back: Back, mottle):
    """Colour for tack regions, or None if `region` isn't tack."""
    if region == "blanket":
        lo, hi = bounds["blanket"]
        edge = min(p.y - lo.y, hi.y - p.y) / back.scale
        hem = (math.atan2(p.z - back.barrel_z, abs(p.x)) - math.radians(-4)) * 1.4 * back.rx / 1.35
        if edge < 0.12 or hem < 0.12 or 0.22 < edge < 0.28 or 0.22 < hem < 0.27:
            return BLANKET_TRIM  # a pale hem and a thin inner stripe, like woven wool
        return tuple(x * mottle(p, 9, 0.06) for x in BLANKET)
    if region == "saddle":
        under = back.seat_z - 0.1 * back.scale
        if p.z < under:
            return tuple(a + (b - a) * min(1, (under - p.z) * 1.2) for a, b in zip(LEATHER, LEATHER_DARK))
        return tuple(x * mottle(p, 6, 0.05) for x in LEATHER)
    if region == "leather_dark":
        return LEATHER_DARK
    if region == "iron":
        return IRON
    return None
