extends SubViewportContainer
var contestant_count = 3
var palette = ["e9bc63", "67c7d0", "ee8c9e", "a3cd74", "bc9bea", "f29f68", "8bafe9", "e3d8b8"]
func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 145
	var viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.size = Vector2i(1200, 145)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var world = Node3D.new()
	viewport.add_child(world)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(13, contestant_count * 2.0)
	camera.position = Vector3(0, 5.7, 12)
	world.add_child(camera)
	camera.look_at(Vector3(0, 1.0, 0))
	camera.current = true
	for i in range(contestant_count):
		var x = (i - (contestant_count - 1) * 0.5) * 1.8
		var z = absf(x) * 0.10
		var podium = BoxMesh.new()
		podium.size = Vector3(1.45, 1.1, 0.8)
		mesh(world, podium, Vector3(x, 0.55, z), Color("571a32"))
		var trim = BoxMesh.new()
		trim.size = Vector3(1.5, 0.1, 0.86)
		mesh(world, trim, Vector3(x, 1.12, z), Color(palette[i]))
		var torso = CylinderMesh.new()
		torso.top_radius = 0.28 + (i % 3) * 0.04
		torso.bottom_radius = 0.38
		torso.height = 0.7
		torso.radial_segments = 5 + i
		mesh(world, torso, Vector3(x, 1.5, z + 0.18), Color(palette[i]).darkened(0.2))
		var head: PrimitiveMesh
		if i % 3 == 0:
			head = SphereMesh.new()
			head.radius = 0.25
			head.height = 0.5
			head.radial_segments = 8
			head.rings = 4
		elif i % 3 == 1:
			head = BoxMesh.new()
			head.size = Vector3(0.43, 0.48, 0.43)
		else:
			head = CylinderMesh.new()
			head.top_radius = 0.12
			head.bottom_radius = 0.27
			head.height = 0.5
			head.radial_segments = 5
		mesh(world, head, Vector3(x, 2.05, z + 0.18), Color(palette[i]))
func mesh(parent: Node, shape: Mesh, at: Vector3, color: Color) -> void:
	var node = MeshInstance3D.new()
	node.mesh = shape
	node.position = at
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = material
	parent.add_child(node)
