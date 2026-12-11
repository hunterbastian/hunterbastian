class_name TerrainGen
extends RefCounted
## Height function for the sea-cliff island. Shared by the terrain mesh, its collision and rock placement.
## Land is on -X, open sea on +X. Sea level is y = 0.

const SIZE := 320 ## Grid cells per side; one cell is one metre.
const SEA_FLOOR := -14.0

## Sea stacks: x, z, radius, top height.
const STACKS: Array[Vector4] = [
	Vector4(62.0, -38.0, 6.5, 30.0),
	Vector4(84.0, 20.0, 4.5, 22.0),
	Vector4(54.0, 58.0, 8.0, 18.0),
	Vector4(118.0, -6.0, 3.5, 14.0),
]

static var _coast: FastNoiseLite
static var _hills: FastNoiseLite
static var _rock: FastNoiseLite


static func _setup() -> void:
	if _coast:
		return
	_coast = FastNoiseLite.new()
	_coast.seed = 7
	_coast.frequency = 0.012
	_coast.fractal_octaves = 3
	_hills = FastNoiseLite.new()
	_hills.seed = 11
	_hills.frequency = 0.008
	_hills.fractal_octaves = 4
	_rock = FastNoiseLite.new()
	_rock.seed = 3
	_rock.frequency = 0.09
	_rock.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_rock.fractal_octaves = 3


## Distance inland from the cliff edge (negative = out at sea).
static func inland(x: float, z: float) -> float:
	_setup()
	var coast_x := 24.0 + _coast.get_noise_1d(z) * 38.0
	# A grassy headland pushing out to sea, like the one in the reference.
	coast_x += 26.0 * exp(-pow((z + 6.0) / 16.0, 2.0))
	return coast_x - x


static func height(x: float, z: float) -> float:
	_setup()
	var d := inland(x, z)
	var rock := _rock.get_noise_2d(x, z)
	var plateau := 17.0 + _hills.get_noise_2d(x, z) * 7.0 + clampf((d - 50.0) * 0.08, 0.0, 14.0)
	# Narrow transition = sheer cliff with a crisp top edge.
	var t := smoothstep(0.0, 1.0, clampf((d + 2.0 + rock * 3.0) / 6.0, 0.0, 1.0))
	var sea := SEA_FLOOR + _hills.get_noise_2d(x * 3.0, z * 3.0) * 3.0
	var h := lerpf(sea, plateau, t)
	h += rock * 2.2 * (4.0 * t * (1.0 - t)) # jagged faces only on the cliff itself

	for s in STACKS:
		var dist := Vector2(x - s.x, z - s.y).length() + rock * 1.6
		var k := 1.0 - smoothstep(s.z, s.z + 2.5, dist)
		var top := s.w + _hills.get_noise_2d(x * 4.0, z * 4.0) * 2.5
		h = maxf(h, lerpf(sea, top, k))
	return h


## Heights for the whole grid, row-major (z rows, x columns), centred on the origin.
static func build_heights() -> PackedFloat32Array:
	var n := SIZE + 1
	var half := SIZE * 0.5
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for j in n:
		for i in n:
			heights[j * n + i] = height(i - half, j - half)
	return heights
