@tool
extends StaticBody3D
## Scatters faceted boulders along the clifftop and at the foot of the cliffs.

@export var material: Material
@export var count := 70
@export var seed := 1234


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var noise := FastNoiseLite.new()
	noise.frequency = 1.3
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 40:
		tries += 1
		var x := rng.randf_range(-150.0, 140.0)
		var z := rng.randf_range(-150.0, 150.0)
		var d := TerrainGen.inland(x, z)
		var on_clifftop := d > 3.0 and d < 45.0
		var in_surf := d > -14.0 and d < -2.0
		if not (on_clifftop or in_surf):
			continue
		var size := rng.randf_range(1.2, 3.2) if on_clifftop else rng.randf_range(1.5, 4.5)
		if rng.randf() < 0.15:
			size *= 2.2
		var y := TerrainGen.height(x, z)
		if in_surf and y > 2.0:
			continue
		noise.seed = rng.randi()
		var mesh := _boulder(noise, rng)
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		inst.material_override = material
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
		basis = basis.scaled(Vector3(rng.randf_range(1.0, 1.8), rng.randf_range(0.6, 1.1), rng.randf_range(0.9, 1.5)) * size)
		inst.transform = Transform3D(basis, Vector3(x, y - size * 0.25, z))
		add_child(inst)
		var col := CollisionShape3D.new()
		col.shape = mesh.create_convex_shape()
		col.transform = inst.transform
		add_child(col)
		placed += 1


## A low-poly rock: subdivided icosahedron, pushed around by noise and cut by a few flat planes.
func _boulder(noise: FastNoiseLite, rng: RandomNumberGenerator) -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	var f: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1),
	]
	for i in v.size():
		v[i] = v[i].normalized()
	# One subdivision step.
	var mid := {}
	var faces: Array[Vector3i] = []
	for tri in f:
		var ab := _midpoint(v, mid, tri.x, tri.y)
		var bc := _midpoint(v, mid, tri.y, tri.z)
		var ca := _midpoint(v, mid, tri.z, tri.x)
		faces.append_array([Vector3i(tri.x, ab, ca), Vector3i(tri.y, bc, ab), Vector3i(tri.z, ca, bc), Vector3i(ab, bc, ca)])

	var planes: Array[Plane] = []
	for i in 5:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1)).normalized()
		planes.append(Plane(n, rng.randf_range(0.55, 0.85)))
	for i in v.size():
		var p := v[i] * (1.0 + noise.get_noise_3dv(v[i]) * 0.35)
		for pl in planes:
			var dist := pl.distance_to(p)
			if dist > 0.0:
				p -= pl.normal * dist
		v[i] = p

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1) # flat shading: every face reads as a chiselled plane
	for tri in faces:
		st.add_vertex(v[tri.x])
		st.add_vertex(v[tri.z])
		st.add_vertex(v[tri.y])
	st.generate_normals()
	return st.commit()


func _midpoint(v: Array[Vector3], cache: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if cache.has(key):
		return cache[key]
	v.append(((v[a] + v[b]) * 0.5).normalized())
	cache[key] = v.size() - 1
	return v.size() - 1
