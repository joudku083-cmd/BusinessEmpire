extends Node3D
## Low-cost ambient pedestrian population using shared meshes and materials.

var pedestrians: Array[Node3D] = []
var destinations: Array[Vector3] = []
var speeds: Array[float] = []

func _ready() -> void:
	randomize()
	destinations = [
		Vector3(-13,0,7),Vector3(13,0,7),Vector3(13,0,-7),Vector3(-13,0,-7),
		Vector3(22,0,7),Vector3(46,0,7),Vector3(46,0,-7),Vector3(22,0,-7),
		Vector3(-46,0,7),Vector3(-22,0,7),Vector3(-22,0,-7),Vector3(-46,0,-7),
		Vector3(-86,0,7),Vector3(-70,0,7),Vector3(70,0,7),Vector3(86,0,7),
		Vector3(7,0,48),Vector3(-7,0,60),Vector3(7,0,-48),Vector3(-7,0,-60)
	]
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.22
	body_mesh.height = 1.12
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	var body_colors := [Color("#486b83"),Color("#80634f"),Color("#697a61"),Color("#8b5360"),Color("#b28d5a")]
	var body_materials: Array[StandardMaterial3D] = []
	for color in body_colors:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.92
		body_materials.append(material)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("#c89570")
	var hair := StandardMaterial3D.new()
	hair.albedo_color = Color("#302b29")
	for index in range(14):
		var person := Node3D.new()
		person.name = "CityResident_%02d" % index
		var start_index := randi_range(0, destinations.size() - 1)
		person.position = destinations[start_index] + Vector3(0,0,0.12)
		var body := MeshInstance3D.new()
		body.mesh = body_mesh
		body.material_override = body_materials[index % body_materials.size()]
		body.position.y = 0.88
		person.add_child(body)
		var head := MeshInstance3D.new()
		head.mesh = head_mesh
		head.material_override = skin
		head.position.y = 1.55
		person.add_child(head)
		var hair_cap := MeshInstance3D.new()
		var hair_mesh := SphereMesh.new()
		hair_mesh.radius = 0.225
		hair_mesh.height = 0.18
		hair_cap.mesh = hair_mesh
		hair_cap.material_override = hair
		hair_cap.position.y = 1.73
		person.add_child(hair_cap)
		add_child(person)
		pedestrians.append(person)
		speeds.append(randf_range(0.85, 1.35))
		_set_next_destination(index)

func _process(delta: float) -> void:
	for index in range(pedestrians.size()):
		var person := pedestrians[index]
		var destination: Vector3 = person.get_meta("destination", person.position)
		var flat_target := Vector3(destination.x, person.position.y, destination.z)
		var offset := flat_target - person.position
		if offset.length() < 0.55:
			_set_next_destination(index)
			continue
		var direction := offset.normalized()
		person.position += direction * speeds[index] * delta
		if direction.length_squared() > 0.01:
			person.rotation.y = atan2(-direction.x, -direction.z)

func _set_next_destination(index: int) -> void:
	if pedestrians.is_empty() or destinations.is_empty():
		return
	var current: Vector3 = pedestrians[index].position
	var options: Array[int] = []
	for point_index in range(destinations.size()):
		if destinations[point_index].distance_to(current) > 4.0:
			options.append(point_index)
	var selected := options[randi_range(0, options.size() - 1)] if not options.is_empty() else randi_range(0, destinations.size() - 1)
	pedestrians[index].set_meta("destination", destinations[selected])
