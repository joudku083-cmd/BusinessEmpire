extends Node3D
## Low-cost ambient pedestrian population using shared meshes and materials.

var pedestrians: Array[Node3D] = []
var destinations: Array[Vector3] = []
var speeds: Array[float] = []
var walking_parts: Array[Dictionary] = []

func _ready() -> void:
	randomize()
	destinations = [
		Vector3(-13,0,7),Vector3(13,0,7),Vector3(13,0,-7),Vector3(-13,0,-7),
		Vector3(22,0,7),Vector3(46,0,7),Vector3(46,0,-7),Vector3(22,0,-7),
		Vector3(-46,0,7),Vector3(-22,0,7),Vector3(-22,0,-7),Vector3(-46,0,-7),
		Vector3(-86,0,7),Vector3(-70,0,7),Vector3(70,0,7),Vector3(86,0,7),
		Vector3(7,0,48),Vector3(-7,0,60),Vector3(7,0,-48),Vector3(-7,0,-60),
		Vector3(-84,0,70),Vector3(-70,0,84),Vector3(-84,0,98),
		Vector3(-84,0,-70),Vector3(-70,0,-84),Vector3(-84,0,-98),
		Vector3(84,0,-70),Vector3(70,0,-84),Vector3(84,0,-98),
		Vector3(-8,0,105),Vector3(8,0,105),Vector3(14,0,114),
		Vector3(95,0,82),Vector3(115,0,82),Vector3(105,0,96),Vector3(105,0,68)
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
	var hair_materials: Array[StandardMaterial3D] = []
	for hair_color in [Color("#302b29"),Color("#514039"),Color("#272b30")]:
		var hair_material := StandardMaterial3D.new()
		hair_material.albedo_color = hair_color
		hair_materials.append(hair_material)
	var trousers := StandardMaterial3D.new()
	trousers.albedo_color = Color("#394653")
	var limb_mesh := CapsuleMesh.new()
	limb_mesh.radius = 0.085
	limb_mesh.height = 0.72
	for index in range(18):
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
		hair_cap.material_override = hair_materials[index % hair_materials.size()]
		hair_cap.position.y = 1.73
		person.add_child(hair_cap)
		var left_arm := MeshInstance3D.new()
		left_arm.mesh = limb_mesh
		left_arm.material_override = body_materials[index % body_materials.size()]
		left_arm.position = Vector3(-0.27,1.02,0)
		person.add_child(left_arm)
		var right_arm := MeshInstance3D.new()
		right_arm.mesh = limb_mesh
		right_arm.material_override = body_materials[index % body_materials.size()]
		right_arm.position = Vector3(0.27,1.02,0)
		person.add_child(right_arm)
		var left_leg := MeshInstance3D.new()
		left_leg.mesh = limb_mesh
		left_leg.material_override = trousers
		left_leg.position = Vector3(-0.14,0.36,0)
		person.add_child(left_leg)
		var right_leg := MeshInstance3D.new()
		right_leg.mesh = limb_mesh
		right_leg.material_override = trousers
		right_leg.position = Vector3(0.14,0.36,0)
		person.add_child(right_leg)
		var shoes_material := StandardMaterial3D.new()
		shoes_material.albedo_color = Color("#292d31")
		for shoe_side in [-1.0,1.0]:
			var shoe := MeshInstance3D.new()
			var shoe_mesh := BoxMesh.new()
			shoe_mesh.size = Vector3(0.2,0.12,0.34)
			shoe.mesh = shoe_mesh
			shoe.material_override = shoes_material
			shoe.position = Vector3(shoe_side*0.14,0.08,-0.06)
			person.add_child(shoe)
		add_child(person)
		pedestrians.append(person)
		walking_parts.append({"left_arm":left_arm,"right_arm":right_arm,"left_leg":left_leg,"right_leg":right_leg})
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
			_set_gait(index,0.0)
			continue
		var direction := offset.normalized()
		person.position += direction * speeds[index] * delta
		if direction.length_squared() > 0.01:
			person.rotation.y = atan2(-direction.x, -direction.z)
		var gait := sin(float(Time.get_ticks_msec()) * 0.006 + float(index) * 1.7) * 0.48
		_set_gait(index,gait)

func _set_gait(index: int, amount: float) -> void:
	if index < 0 or index >= walking_parts.size():
		return
	var parts: Dictionary = walking_parts[index]
	(parts.left_leg as Node3D).rotation.z = amount
	(parts.right_leg as Node3D).rotation.z = -amount
	(parts.left_arm as Node3D).rotation.z = -amount * 0.72
	(parts.right_arm as Node3D).rotation.z = amount * 0.72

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
