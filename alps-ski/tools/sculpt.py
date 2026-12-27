"""Sculpts the Alps around FIRN and bakes them into src/shared/Relief.

    lune run tools/pistes /tmp/pistes.json
    python3 tools/sculpt.py /tmp/pistes.json        (needs numpy, scipy, numba)

You draw the big shapes below: ridgelines, peaks and valley floors as splines of
(x, z, height). Rivers and rockfall then wear them down, which is what gives the
ridges their spurs, gullies and bowls. The pistes are blended in at the end.
"""
import heapq
import json
import sys
from pathlib import Path

import numpy as np
from numba import njit
from scipy.interpolate import CubicSpline
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom

N, STEP = 512, 30.0
X0, Z0 = -7680.0, -5504.0
MAX_HEIGHT = 3000.0
ROUNDS, STRENGTH = 160, 0.22
RISE = 24.0
CLOCK_TIME, LATITUDE = 8.6, 13.0  # keep in step with Lighting in default.project.json

# (x, z, height). +z is downhill from the summit station at (0, 0, 1400).
RIDGES = {
    "home": [(0, -330, 1600), (-150, -900, 1850), (-420, -1750, 2620), (-250, -2900, 1900), (250, -4100, 2000), (100, -5400, 1700)],
    "west wall": [(-420, -1750, 2620), (-1600, -2300, 1750), (-3000, -2100, 2050), (-4300, -2300, 2400), (-6000, -2900, 1800), (-7600, -2400, 1900)],
    "east wall": [(-420, -1750, 2620), (900, -2250, 1800), (2400, -2500, 2150), (4300, -2100, 2350), (6000, -2800, 1800), (7600, -2400, 1900)],
    "west range": [(-4300, -2300, 2400), (-4450, -700, 1750), (-4200, 700, 2150), (-4600, 2000, 1500), (-4300, 3400, 700)],
    "east range": [(4300, -2100, 2350), (4400, -500, 1700), (4250, 1000, 2200), (4700, 2300, 1450), (4500, 3500, 700)],
    # The skyline you face from every start gate.
    "south wall": [(-7600, 7700, 1900), (-5600, 7400, 2250), (-3700, 7900, 1750), (-1900, 7500, 2250), (-700, 7900, 1850), (800, 7700, 2750), (2200, 8000, 1800), (3700, 7500, 2350), (5600, 7900, 1800), (7600, 7500, 2200)],
}
VALLEYS = {
    "main": [(-7680, 5100, 0), (-5000, 4750, 4), (-2300, 5000, 7), (0, 4700, 8), (2300, 5000, 7), (5000, 4750, 4), (7680, 5100, 0)],
    "west": [(-2200, -1200, 900), (-2350, 500, 420), (-2300, 2200, 170), (-2250, 3800, 40), (-2300, 5000, 7)],
    "east": [(2200, -1300, 950), (2350, 500, 440), (2400, 2200, 180), (2300, 3800, 40), (2300, 5000, 7)],
    "outer west": [(-6500, -900, 800), (-6600, 1500, 350), (-6400, 3400, 60), (-6700, 4950, 4)],
    "outer east": [(6500, -900, 800), (6600, 1500, 350), (6500, 3400, 60), (6700, 4950, 4)],
}
VALLEY_FLOOR = {"main": 420, "west": 130, "east": 130, "outer west": 110, "outer east": 110}

rng = np.random.default_rng(20714)
xs = X0 + np.arange(N) * STEP
zs = Z0 + np.arange(N) * STEP
Z, X = np.meshgrid(zs, xs, indexing="ij")


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def fractal(cell, octaves, gain=0.5, ridged=False):
    total, amp, norm = np.zeros((N, N)), 1.0, 0.0
    for _ in range(octaves):
        size = int(np.ceil(N * STEP / cell)) + 4
        grid = rng.standard_normal((size, size))
        sample = map_coordinates(grid, [(Z - Z0) / cell + 1.5, (X - X0) / cell + 1.5], order=3)
        sample = np.clip(sample / 1.6, -1, 1)
        total += amp * (1 - 2 * np.abs(sample) if ridged else sample)
        norm += amp
        amp *= gain
        cell /= 2
    return total / norm


def rasterise(points):
    """Distance to a spline, and its height at the nearest point."""
    p = np.array(points, float)
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))])
    curve = CubicSpline(along, p[:, :2])
    t = np.linspace(0, along[-1], int(along[-1] / 12) + 2)
    xz, h = curve(t), np.interp(t, along, p[:, 2])
    i = np.clip(np.round((xz[:, 1] - Z0) / STEP).astype(int), 0, N - 1)
    j = np.clip(np.round((xz[:, 0] - X0) / STEP).astype(int), 0, N - 1)
    mask, value = np.ones((N, N), bool), np.zeros((N, N))
    mask[i, j], value[i, j] = False, h
    distance, (ni, nj) = distance_transform_edt(mask, sampling=STEP, return_indices=True)
    return distance, value[ni, nj]


@njit(cache=True)
def route(h, base):
    """Fills hollows and orders cells from the outlets up (priority flood)."""
    n = h.shape[0]
    receiver = np.full(n * n, -1, np.int64)
    order = np.empty(n * n, np.int64)
    done = np.zeros(n * n, np.bool_)
    heap = [(0.0, 0)]
    heap.pop()
    for i in range(n):
        for j in range(n):
            if base[i, j]:
                heapq.heappush(heap, (h[i, j], i * n + j))
                done[i * n + j] = True
                receiver[i * n + j] = i * n + j
    count = 0
    while heap:
        level, c = heapq.heappop(heap)
        order[count] = c
        count += 1
        i, j = c // n, c % n
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                a, b = i + di, j + dj
                if (di or dj) and 0 <= a < n and 0 <= b < n and not done[a * n + b]:
                    k = a * n + b
                    done[k] = True
                    receiver[k] = c
                    if h[a, b] < level + 0.01:
                        h[a, b] = level + 0.01
                    heapq.heappush(heap, (h[a, b], k))
    # Steepest way down, now that every cell has one.
    for c in range(n * n):
        i, j = c // n, c % n
        if base[i, j]:
            continue
        best = 0.0
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                a, b = i + di, j + dj
                if (di or dj) and 0 <= a < n and 0 <= b < n:
                    s = (h[i, j] - h[a, b]) / np.sqrt(di * di + dj * dj)
                    if s > best:
                        best = s
                        receiver[c] = a * n + b
    return receiver, order


@njit(cache=True)
def erode(h, base, uplift, k, dt, m, step, talus):
    n = h.shape[0]
    receiver, order = route(h, base)
    area = np.full(n * n, step * step)
    for q in range(n * n - 1, -1, -1):
        c = order[q]
        if receiver[c] != c:
            area[receiver[c]] += area[c]
    for q in range(n * n):
        c = order[q]
        i, j = c // n, c % n
        if base[i, j]:
            continue
        r = receiver[c]
        a, b = r // n, r % n
        length = step * np.sqrt(float((i - a) ** 2 + (j - b) ** 2))
        f = k[i, j] * dt * area[c] ** m / length
        raised = h[i, j] + uplift[i, j] * dt
        new = (raised + f * h[a, b]) / (1 + f)
        h[i, j] = new
    # Rock holds only so steep a face: what is above that slides onto its neighbours.
    for _ in range(6):
        move = np.zeros((n, n))
        for i in range(1, n - 1):
            for j in range(1, n - 1):
                total, worst = 0.0, 0.0
                for di in (-1, 0, 1):
                    for dj in (-1, 0, 1):
                        if di or dj:
                            over = h[i, j] - h[i + di, j + dj] - talus[i, j] * step * np.sqrt(di * di + dj * dj)
                            if over > 0:
                                total += over
                                worst = max(worst, over)
                if total > 0:
                    share = 0.4 * worst / total
                    for di in (-1, 0, 1):
                        for dj in (-1, 0, 1):
                            if di or dj:
                                over = h[i, j] - h[i + di, j + dj] - talus[i, j] * step * np.sqrt(di * di + dj * dj)
                                if over > 0 and not base[i + di, j + dj]:
                                    move[i + di, j + dj] += share * over
                    move[i, j] -= 0.4 * worst
        h += move
    return area.reshape(n, n)


def sculpt():
    ridge = np.full((N, N), -1e9)
    for points in RIDGES.values():
        d, top = rasterise(points)
        # A tent: steep under the crest, easing out below, like a hanging glacier.
        ridge = np.maximum(ridge, top - 0.95 * d * (1 - 0.18 * smooth(0, 1800, d)))
    floor, valley = np.full((N, N), 1e9), np.zeros((N, N))
    base = np.zeros((N, N), bool)
    for name, points in VALLEYS.items():
        d, bed = rasterise(points)
        wide = VALLEY_FLOOR[name]
        rise = bed + 0.22 * np.maximum(d - wide, 0) + 0.0011 * np.maximum(d - wide, 0) ** 2
        floor = np.minimum(floor, rise)
        if name == "main":
            base |= d < 60
            valley = d
    return ridge, floor, base, valley


def pistes(path):
    """Snow height the pistes ask for, and distance from the nearest of them."""
    lines = json.loads(Path(path).read_text())
    z = np.array([p[0] for p in lines["red"]], float)
    cx = np.stack([np.interp(zs, z, [p[1] for p in lines[k]]) for k in ("blue", "red", "black")])
    ch = np.stack([np.interp(zs, z, [p[2] for p in lines[k]]) for k in ("blue", "red", "black")])
    target, away = np.zeros((N, N)), np.zeros((N, N))
    for i in range(N):
        target[i] = np.interp(xs, cx[:, i], ch[:, i])
        away[i] = np.min(np.abs(xs[None, :] - cx[:, i, None]), axis=0)
    ends = np.maximum(np.maximum(60 - Z, Z - 4500), 0)
    return target, np.hypot(away, ends)


def glaciate(h, area, valley):
    """Ice widens the big valleys into troughs and leaves the crests alone."""
    big = np.clip(np.log10(area / 2e5) / 1.6, 0, 1)
    ice = gaussian_filter(big, 3)
    ice = np.clip(ice / 0.45, 0, 1) * smooth(200, 900, valley)
    bed = -gaussian_filter(-h, 1.0)
    for size in (3, 5, 8):
        bed = bed * (1 - 0.6 * ice) + gaussian_filter(np.minimum(bed, gaussian_filter(bed, size)), size / 2) * 0.6 * ice
    return h * (1 - ice) + bed * ice


def settle(h, drawn, ridge):
    """Stretches heights so the summits land where they were drawn."""
    crest = gaussian_filter(np.maximum(h, 1), 22)
    wanted = gaussian_filter(drawn, 22)
    return h * np.clip(wanted / crest, 0.4, 2.2)


def join(h, target, away):
    """Fits the range to the pistes: close by, keep only its ridges and gullies."""
    texture = h - gaussian_filter(h, 9)
    room = smooth(70, 330, away)
    near = 1 - smooth(230, 1100, away)
    return np.maximum((target + texture * 0.55 * room) * near + h * (1 - near), 0)


def main():
    target, away = pistes(sys.argv[1])
    ridge, floor, base, valley = sculpt()
    base[0], base[-1] = True, True  # the sides run on, so the skyline has no end

    # Where the land rises, and how fast. Rivers do the rest.
    drawn = np.maximum(np.minimum(np.maximum(ridge, 250), floor * 1.15 + 60), 0)
    lift = gaussian_filter(drawn, 5) / 2400
    lift = np.maximum(lift, 0.02) * (1 + 0.45 * fractal(1500, 3)) * smooth(150, 700, valley)
    lift = np.clip(lift, 0.0, 1.4)
    h = 0.55 * gaussian_filter(drawn, 6) + 120 * (1 + fractal(700, 6, 0.6)) * smooth(100, 900, valley)
    h[base] = 0
    soft = 0.75 + 0.6 * smooth(-0.6, 0.6, fractal(900, 3))  # some rock wears faster
    talus = 1.7 + 0.9 * fractal(500, 4)
    for turn in range(ROUNDS):
        area = erode(h, base, lift * RISE, STRENGTH * soft, 1.0, 0.45, STEP, talus)
        h += 0.06 * (gaussian_filter(h, 0.9) - h)
    h = glaciate(h, area, valley)
    h = settle(h, drawn, ridge)
    h = np.where(h > 500, 500 + (h - 500) * 0.62, h)
    h = join(h, target, away)
    h = gaussian_filter(h, 0.6)
    print("height %.0f to %.0f, half of it above %.0f" % (h.min(), h.max(), np.median(h)))
    bake(h, light(h))
    if len(sys.argv) > 2:
        np.save(sys.argv[2], h)


def sun_direction():
    """Roblox's own formula for Lighting:GetSunDirection()."""
    turn, tilt = 2 * np.pi * CLOCK_TIME / 24, np.radians(23.5 - LATITUDE)
    return np.array([np.sin(turn) * np.cos(tilt), -np.cos(turn) * np.cos(tilt), -np.sin(tilt)])


def light(h):
    """How much light reaches each point: cast shadows, then open sky."""
    def horizon(dx, dz, reach):
        steepest = np.full((N, N), -1e9)
        for step in range(1, reach):
            far = step * (1 + step / 40)
            sample = map_coordinates(h, [(Z - Z0) / STEP + dz * far, (X - X0) / STEP + dx * far], order=1, mode="nearest")
            steepest = np.maximum(steepest, (sample - h) / (far * STEP))
        return np.arctan(steepest)

    sun = sun_direction()
    flat = np.hypot(sun[0], sun[2])
    height = np.arctan2(sun[1], flat)
    sunlit = 1 - smooth(-0.03, 0.03, horizon(sun[0] / flat, sun[2] / flat, 90) - height)
    sky = np.mean([1 - np.sin(np.maximum(horizon(np.cos(a), np.sin(a), 24), 0)) for a in np.arange(12) * np.pi / 6], axis=0)
    return gaussian_filter(sunlit, 0.5), np.clip(sky, 0, 1)


def bake(h, lit):
    """Two characters a height, one for light, in pieces small enough for Studio to open."""
    letters = [c for c in map(chr, range(35, 127)) if c not in "\\]"]  # 90 of them
    code = np.array(letters)
    top = 90 * 90 - 1
    q = np.round(np.clip(h / MAX_HEIGHT, 0, 1) * top).astype(int).ravel()
    heights = np.stack([code[q // 90], code[q % 90]], 1).ravel()
    sunlit, sky = lit
    shade = code[np.round(sunlit * 8).astype(int).ravel() * 10 + np.round(sky * 9).astype(int).ravel()]
    folder = Path(__file__).parent.parent / "src/shared/Relief"
    folder.mkdir(exist_ok=True)
    for old in folder.glob("*.luau"):
        old.unlink()
    size, names = 131072, {"Height": heights, "Light": shade}
    for name, data in names.items():
        for part, at in enumerate(range(0, len(data), size), 1):
            text = "".join(data[at : at + size])
            (folder / f"{name}{part}.luau").write_text(f"-- Baked by tools/sculpt.py. Do not edit.\nreturn [==[{text}]==]\n")
    (folder / "init.luau").write_text(f"""--!strict
-- Baked by tools/sculpt.py. Do not edit: change the splines there and run it again.
return {{
\tsize = {N},
\tstep = {STEP:g},
\tminX = {X0:g},
\tminZ = {Z0:g},
\tmaxHeight = {MAX_HEIGHT:g},
\theightParts = {len(range(0, len(heights), size))},
\tlightParts = {len(range(0, len(shade), size))},
}}
""")


main()
