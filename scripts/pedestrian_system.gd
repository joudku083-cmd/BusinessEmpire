extends Node3D
## Low-cost ambient pedestrian population using shared meshes and materials.

var pedestrians: Array[Node3D] = []
var destinations: Array[Vector3] = []
var speeds: Array[float] = []
var walking_parts: Array[Dictionary] = []
var pause_remaining: Array[float] = []
var active_population_count: int = 18

func _ready() -> void:
	randomize()
	destinations = [
		Vector3(-13,0,7),Vector3(13,0,7),Vector3(13,0,-7),Vector3(-13,0,-7),
		Vector3(22,0,7),Vector3(46,0,7),Vector3(46,0,-7),Vector3(22,0,-7),
		Vector3(-46,0,7),Vector3(-22,0,7),Vector3(-22,0,-7),Vector3(-46,0,-7),
		Vector3(-86,0,7),Vector3(-70,0,7),Vector3(70,0,7),Vector3(86,0,7),
		Vector3(7,0,48),Vector3(7,0,60),Vector3(-7,0,60),Vector3(-7,0,48),Vector3(7,0,-48),Vector3(7,0,-60),Vector3(-7,0,-60),Vector3(-7,0,-48),
		Vector3(-72,0,48),Vector3(-48,0,48),Vector3(-48,0,62),Vector3(-72,0,62),Vector3(-72,0,76),Vector3(-60,0,76),Vector3(-48,0,76),
		Vector3(-72,0,-50),Vector3(-48,0,-50),Vector3(-48,0,-70),Vector3(-72,0,-70),Vector3(-60,0,-52),Vector3(-60,0,-76),
		Vector3(48,0,-52),Vector3(72,0,-52),Vector3(72,0,-70),Vector3(48,0,-70),
		Vector3(18,0,98),Vector3(42,0,98),Vector3(42,0,112),Vector3(18,0,112),
		Vector3(90,0,92),Vector3(120,0,92),Vector3(120,0,112),Vector3(90,0,112)
	]
	# Pedestrians use visual-only movement, so clamp every route point inside the physical city perimeter.
	for waypoint_index in range(destinations.size()):
		var safe_waypoint: Vector3 = destinations[waypoint_index]
		safe_waypoint.x = clampf(safe_waypoint.x, -114.0, 114.0)
		safe_waypoint.z = clampf(safe_waypoint.z, -114.0, 114.0)
		destinations[waypoint_index] = safe_waypoint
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
	var skin_materials: Array[StandardMaterial3D] = []
	for skin_color in [Color("#c89570"), Color("#a97558"), Color("#e0b18a"), Color("#80563f")]:
		var skin := StandardMaterial3D.new()
		skin.albedo_color = skin_color
		skin_materials.append(skin)
	var hair_materials: Array[StandardMaterial3D] = []
	for hair_color in [Color("#302b29"),Color("#514039"),Color("#272b30")]:
		var hair_material := StandardMaterial3D.new()
		hair_material.albedo_color = hair_color
		hair_materials.append(hair_material)
	var trousers_materials: Array[StandardMaterial3D] = []
	for trouser_color in [Color("#394653"), Color("#55504a"), Color("#303b35"), Color("#75614b")]:
		var trousers := StandardMaterial3D.new()
		trousers.albedo_color = trouser_color
		trousers_materials.append(trousers)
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
		var clothing_index := randi_range(0, body_materials.size() - 1)
		body.material_override = body_materials[clothing_index]
		body.position.y = 0.88
		person.add_child(body)
		var head := MeshInstance3D.new()
		head.mesh = head_mesh
		head.material_override = skin_materials[randi_range(0, skin_materials.size() - 1)]
		head.position.y = 1.55
		person.add_child(head)
		var hair_cap := MeshInstance3D.new()
		var hair_mesh := SphereMesh.new()
		hair_mesh.radius = 0.225
		hair_mesh.height = 0.18
		hair_cap.mesh = hair_mesh
		hair_cap.material_override = hair_materials[randi_range(0, hair_materials.size() - 1)]
		hair_cap.position.y = 1.73
		person.add_child(hair_cap)
		var left_arm := MeshInstance3D.new()
		left_arm.mesh = limb_mesh
		left_arm.material_override = body_materials[clothing_index]
		left_arm.position = Vector3(-0.27,1.02,0)
		person.add_child(left_arm)
		var right_arm := MeshInstance3D.new()
		right_arm.mesh = limb_mesh
		right_arm.material_override = body_materials[clothing_index]
		right_arm.position = Vector3(0.27,1.02,0)
		person.add_child(right_arm)
		var left_leg := MeshInstance3D.new()
		left_leg.mesh = limb_mesh
		left_leg.material_override = trousers_materials[randi_range(0, trousers_materials.size() - 1)]
		left_leg.position = Vector3(-0.14,0.36,0)
		person.add_child(left_leg)
		var right_leg := MeshInstance3D.new()
		right_leg.mesh = limb_mesh
		right_leg.material_override = left_leg.material_override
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
		pause_remaining.append(randf_range(0.0, 1.8))
		_set_next_destination(index)

func _process(delta: float) -> void:
	for index in range(mini(pedestrians.size(),active_population_count)):
		var person := pedestrians[index]
		if pause_remaining[index] > 0.0:
			pause_remaining[index] = maxf(0.0, pause_remaining[index] - delta)
			_set_gait(index, 0.0)
			continue
		var destination: Vector3 = person.get_meta("destination", person.position)
		var flat_target := Vector3(destination.x, person.position.y, destination.z)
		var offset := flat_target - person.position
		if offset.length() < 0.55:
			_set_next_destination(index)
			# Residents occasionally pause at a sidewalk waypoint as if checking a shopfront or waiting.
			pause_remaining[index] = randf_range(0.65, 2.4) if randf() < 0.42 else randf_range(0.08, 0.35)
			_set_gait(index,0.0)
			continue
		var direction := offset.normalized()
		var separation := _separation_force(index)
		if separation.length_squared() > 0.001:
			direction = (direction + separation.normalized() * 0.85).normalized()
		person.position += direction * speeds[index] * delta
		person.position.x = clampf(person.position.x, -114.0, 114.0)
		person.position.z = clampf(person.position.z, -114.0, 114.0)
		if direction.length_squared() > 0.01:
			person.rotation.y = atan2(-direction.x, -direction.z)
		var gait := sin(float(Time.get_ticks_msec()) * 0.007 + float(index) * 1.7) * 0.48
		_set_gait(index,gait)
		person.position.y = 0.12 + absf(gait) * 0.025

func _separation_force(index: int) -> Vector3:
	if index < 0 or index >= pedestrians.size():
		return Vector3.ZERO
	var force := Vector3.ZERO
	var person := pedestrians[index]
	for other_index in range(pedestrians.size()):
		if other_index == index:
			continue
		var offset: Vector3 = person.position - pedestrians[other_index].position
		offset.y = 0.0
		var distance := offset.length()
		if distance > 0.001 and distance < 1.45:
			force += offset.normalized() * ((1.45 - distance) / 1.45)
	return force

func _set_gait(index: int, amount: float) -> void:
	if index < 0 or index >= walking_parts.size():
		return
	var parts: Dictionary = walking_parts[index]
	(parts.left_leg as Node3D).rotation.z = amount
	(parts.right_leg as Node3D).rotation.z = -amount
	(parts.left_arm as Node3D).rotation.z = -amount * 0.72
	(parts.right_arm as Node3D).rotation.z = amount * 0.72

func _set_next_destination(index: int) -> void:
	if index < 0 or index >= pedestrians.size() or destinations.is_empty():
		return
	var person := pedestrians[index]
	var current: Vector3 = person.position
	var nearest_index := 0
	var nearest_distance := INF
	for point_index in range(destinations.size()):
		var distance := Vector2(destinations[point_index].x, destinations[point_index].z).distance_to(Vector2(current.x, current.z))
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_index = point_index
	var previous_index := int(person.get_meta("previous_waypoint", -1))
	var candidates: Array[int] = []
	for point_index in range(destinations.size()):
		if point_index == nearest_index or point_index == previous_index:
			continue
		var point: Vector3 = destinations[point_index]
		var distance := destinations[nearest_index].distance_to(point)
		var same_sidewalk := absf(point.x - destinations[nearest_index].x) < 0.6 or absf(point.z - destinations[nearest_index].z) < 0.6
		if same_sidewalk and distance >= 4.0 and distance <= 32.0:
			candidates.append(point_index)
	if candidates.is_empty():
		for point_index in range(destinations.size()):
			if point_index == nearest_index:
				continue
			var point: Vector3 = destinations[point_index]
			var distance := destinations[nearest_index].distance_to(point)
			if distance >= 4.0 and distance <= 20.0:
				candidates.append(point_index)
	if candidates.is_empty():
		person.set_meta("destination", destinations[nearest_index])
		return
	var selected := candidates[randi_range(0, candidates.size() - 1)]
	person.set_meta("previous_waypoint", nearest_index)
	person.set_meta("destination", destinations[selected])
