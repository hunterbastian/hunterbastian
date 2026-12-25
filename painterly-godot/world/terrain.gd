@tool
extends StaticBody3D
## Builds the cliff terrain mesh and its collision at load time (in the editor too).
## Generated children have no owner, so they are never saved into the scene file.

@export var material: Material


func _ready() -> void:
	var heights := TerrainGen.build_heights()
	var n := TerrainGen.SIZE + 1
	var half := TerrainGen.SIZE * 0.5

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.resize(n * n)
	normals.resize(n * n)
	for j in n:
		for i in n:
			var hl := heights[j * n + maxi(i - 1, 0)]
			var hr := heights[j * n + mini(i + 1, n - 1)]
			var hd := heights[maxi(j - 1, 0) * n + i]
			var hu := heights[mini(j + 1, n - 1) * n + i]
			verts[j * n + i] = Vector3(i - half, heights[j * n + i], j - half)
			normals[j * n + i] = Vector3(hl - hr, 2.0, hd - hu).normalized()
	indices.resize(TerrainGen.SIZE * TerrainGen.SIZE * 6)
	var k := 0
	for j in TerrainGen.SIZE:
		for i in TerrainGen.SIZE:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			indices[k] = a; indices[k + 1] = b; indices[k + 2] = c
			indices[k + 3] = b; indices[k + 4] = d; indices[k + 5] = c
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	add_child(mesh_instance)

	var shape := HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	shape.map_data = heights
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)
