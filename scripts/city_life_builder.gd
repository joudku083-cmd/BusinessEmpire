extends Node3D
## Lightweight procedural street dressing and traffic for mobile devices.

const ASPHALT := Color("#343d43")
const CONCRETE := Color("#c9c4b8")
const METAL := Color("#414b50")
const GLASS := Color("#9fcbd1")
const LEAF := Color("#527d5d")

var traffic_cars: Array[Node3D] = []
var traffic_speed: Array[float] = []
var traffic_axis: Array[int] = []
var traffic_velocity: Array[float] = []
var traffic_clock := 0.0
var signal_visuals: Array[Dictionary] = []

func _ready() -> void:
	_build_intersection()
	_build_street_furniture()
	_build_planters()
	_build_traffic()

func _process(delta: float) -> void:
	traffic_clock = fposmod(traffic_clock + delta, 20.0)
	var horizontal_green := traffic_clock < 8.0
	var vertical_green := traffic_clock >= 10.0 and traffic_clock < 18.0
	_update_signal_visuals()
	for i in range(traffic_cars.size()):
		var car := traffic_cars[i]
		var axis := traffic_axis[i]
		var coordinate := car.position.x if axis == 0 else car.position.z
		var axis_green := horizontal_green if axis == 0 else vertical_green
		var target_speed := traffic_speed[i]
		# Stop before the junction on red; vehicles already inside clear it.
		if not axis_green and coordinate <= -8.0 and coordinate > -15.0:
			target_speed = 0.0
		# Keep a safe following distance when several cars queue at a signal.
		var nearest_gap := INF
		for other_index in range(traffic_cars.size()):
			if other_index == i or traffic_axis[other_index] != axis:
				continue
			var other := traffic_cars[other_index]
			var other_coordinate := other.position.x if axis == 0 else other.position.z
			var gap := other_coordinate - coordinate
			if gap > 0.0 and gap < nearest_gap:
				nearest_gap = gap
		if nearest_gap < 7.0:
			target_speed = minf(target_speed, maxf(0.0, (nearest_gap - 3.8) * 1.1))
		traffic_velocity[i] = move_toward(traffic_velocity[i], target_speed, 8.0 * delta)
		if axis == 0:
			car.position.x += traffic_velocity[i] * delta
			if car.position.x > 112.0:
				car.position.x = -112.0
				traffic_velocity[i] = traffic_speed[i]
		else:
			car.position.z += traffic_velocity[i] * delta
			if car.position.z > 112.0:
				car.position.z = -112.0
				traffic_velocity[i] = traffic_speed[i]

var material_cache: Dictionary = {}

func _material(color: Color, roughness: float = 0.82, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.3f|%.3f" % [color.to_html(true), roughness, metallic]
	if material_cache.has(key):
		return material_cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material_cache[key] = material
	return material

func _box(parent: Node, name: String, size: Vector3, position: Vector3, color: Color, roughness: float = 0.82) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = _material(color, roughness)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = position
	parent.add_child(node)
	return node

func _cylinder(parent: Node, name: String, radius: float, height: float, position: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	node.mesh = mesh
	node.material_override = _material(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = position
	parent.add_child(node)
	return node

func _build_intersection() -> void:
	# Raised curb islands and zebra crossings make the main junction legible.
	for side in [-1.0, 1.0]:
		for row in range(6):
			var z: float = float(side) * (5.0 + float(row) * 0.72)
			_box(self, "CrosswalkH_%s_%d" % [str(side), row], Vector3(3.8, 0.035, 0.42), Vector3(-5.3, 0.045, z), Color("#e8e4d8"))
			_box(self, "CrosswalkH2_%s_%d" % [str(side), row], Vector3(3.8, 0.035, 0.42), Vector3(5.3, 0.045, z), Color("#e8e4d8"))
			_box(self, "CrosswalkV_%s_%d" % [str(side), row], Vector3(0.42, 0.035, 3.8), Vector3(side * (5.0 + float(row) * 0.72), 0.05, -5.3), Color("#e8e4d8"))
			_box(self, "CrosswalkV2_%s_%d" % [str(side), row], Vector3(0.42, 0.035, 3.8), Vector3(side * (5.0 + float(row) * 0.72), 0.05, 5.3), Color("#e8e4d8"))
	for x in [-4.7, 4.7]:
		for z in [-4.7, 4.7]:
			_box(self, "CurbCorner_%s_%s" % [str(x), str(z)], Vector3(1.3, 0.18, 1.3), Vector3(x, 0.12, z), CONCRETE)

func _build_street_furniture() -> void:
	var positions := [-88.0, -68.0, -28.0, 28.0, 68.0, 88.0]
	for i in range(positions.size()):
		var x: float = positions[i]
		_build_lamp(Vector3(x, 0.0, 8.0), i)
		_build_lamp(Vector3(x, 0.0, -8.0), i + 10)
	var signal_specs := [
		[Vector3(-8.6, 0.0, 8.6), 0],
		[Vector3(8.6, 0.0, 8.6), 0],
		[Vector3(-8.6, 0.0, -8.6), 1],
		[Vector3(8.6, 0.0, -8.6), 1]
	]
	for i in range(signal_specs.size()):
		var signal_position: Vector3 = signal_specs[i][0]
		var signal_axis := int(signal_specs[i][1])
		_build_signal(signal_position, i, signal_axis)

func _build_lamp(at: Vector3, index: int) -> void:
	_cylinder(self, "StreetLampPole_%d" % index, 0.075, 4.7, at + Vector3(0, 2.35, 0), METAL)
	_box(self, "StreetLampArm_%d" % index, Vector3(0.75, 0.08, 0.08), at + Vector3(0.28, 4.58, 0), METAL)
	var head := _box(self, "StreetLampHead_%d" % index, Vector3(0.48, 0.16, 0.32), at + Vector3(0.58, 4.48, 0), Color("#f3dba1"))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#f3dba1")
	glow.emission_enabled = true
	glow.emission = Color("#f3dba1")
	glow.emission_energy_multiplier = 0.45
	head.material_override = glow

func _build_bench(at: Vector3, index: int) -> void:
	_box(self, "BenchSeat_%d" % index, Vector3(1.8, 0.13, 0.55), at + Vector3(0, 0.62, 0), Color("#79563d"))
	_box(self, "BenchBack_%d" % index, Vector3(1.8, 0.62, 0.12), at + Vector3(0, 0.98, -0.2), Color("#8d6849"))
	for x in [-0.65, 0.65]:
		_box(self, "BenchLeg_%d_%s" % [index, str(x)], Vector3(0.1, 0.58, 0.1), at + Vector3(x, 0.3, 0), METAL)

func _build_bin(at: Vector3, index: int) -> void:
	_cylinder(self, "StreetBin_%d" % index, 0.32, 0.82, at + Vector3(0, 0.42, 0), Color("#596c69"))
	_cylinder(self, "StreetBinLid_%d" % index, 0.34, 0.09, at + Vector3(0, 0.87, 0), METAL)

func _build_signal(at: Vector3, index: int, axis: int) -> void:
	_cylinder(self, "SignalPole_%d" % index, 0.055, 3.0, at + Vector3(0, 1.5, 0), METAL)
	_box(self, "SignalHousing_%d" % index, Vector3(0.36, 0.88, 0.28), at + Vector3(0, 2.9, 0), Color("#30383b"))
	var lights: Array[MeshInstance3D] = []
	for j in range(3):
		var base_color: Color = [Color("#d65e52"), Color("#e2bd62"), Color("#65a879")][j]
		var light := _cylinder(self, "SignalLight_%d_%d" % [index, j], 0.095, 0.035, at + Vector3(0, 3.18 - float(j) * 0.27, 0.16), base_color)
		light.rotation_degrees.x = 90
		var material := (_material(base_color, 0.4)).duplicate() as StandardMaterial3D
		material.emission_enabled = true
		material.emission = base_color
		material.emission_energy_multiplier = 0.0
		light.material_override = material
		lights.append(light)
	signal_visuals.append({"axis": axis, "lights": lights})

func _update_signal_visuals() -> void:
	var horizontal_state := "green" if traffic_clock < 8.0 else ("amber" if traffic_clock < 10.0 else ("amber" if traffic_clock >= 18.0 else "red"))
	var vertical_state := "green" if traffic_clock >= 10.0 and traffic_clock < 18.0 else ("amber" if traffic_clock >= 8.0 and traffic_clock < 10.0 else ("amber" if traffic_clock >= 18.0 else "red"))
	for signal_data in signal_visuals:
		var state := horizontal_state if int(signal_data.axis) == 0 else vertical_state
		var lights: Array = signal_data.lights
		for light_index in range(lights.size()):
			var light := lights[light_index] as MeshInstance3D
			var material := light.material_override as StandardMaterial3D
			var active := (state == "red" and light_index == 0) or (state == "amber" and light_index == 1) or (state == "green" and light_index == 2)
			var colors := [Color("#d65e52"), Color("#e2bd62"), Color("#65a879")]
			material.albedo_color = colors[light_index] if active else colors[light_index].darkened(0.72)
			material.emission_energy_multiplier = 0.85 if active else 0.0

func _build_planters() -> void:
	var spots := [Vector3(-18, 0, 14), Vector3(18, 0, 14), Vector3(-18, 0, -14), Vector3(18, 0, -14), Vector3(-94, 0, 20), Vector3(94, 0, 20)]
	for i in range(spots.size()):
		var p: Vector3 = spots[i]
		_box(self, "PlanterStone_%d" % i, Vector3(3.2, 0.48, 2.0), p + Vector3(0, 0.24, 0), Color("#9d9b8d"))
		_box(self, "PlanterSoil_%d" % i, Vector3(2.85, 0.12, 1.65), p + Vector3(0, 0.52, 0), Color("#594b3d"))
		for j in range(3):
			_cylinder(self, "PlanterShrub_%d_%d" % [i, j], 0.42, 0.72, p + Vector3(-0.85 + float(j) * 0.85, 0.88, 0), LEAF.lightened(float((i + j) % 3) * 0.07))

func _build_traffic() -> void:
	var colors := [Color("#c65f50"), Color("#d6d1c4"), Color("#527f9b"), Color("#d0a34e"), Color("#526b61")]
	for i in range(colors.size()):
		var car := Node3D.new()
		car.name = "MovingTraffic_%d" % i
		var axis := 0 if i % 2 == 0 else 1
		var lane := 1.8 if i % 2 == 0 else -1.8
		if axis == 0:
			car.position = Vector3(-105.0 + float(i) * 39.0, 0.0, lane)
		else:
			car.position = Vector3(lane, 0.0, -105.0 + float(i) * 39.0)
			car.rotation_degrees.y = -90.0
		add_child(car)
		_build_car_model(car, colors[i], i)
		traffic_cars.append(car)
		traffic_axis.append(axis)
		traffic_speed.append(5.0 + float(i % 3) * 1.4)
		traffic_velocity.append(traffic_speed[i])

func _build_car_model(parent: Node3D, color: Color, index: int) -> void:
	_box(parent, "CarBody", Vector3(3.0, 0.78, 1.42), Vector3(0, 0.72, 0), color, 0.42)
	_box(parent, "CarCabin", Vector3(1.65, 0.68, 1.2), Vector3(-0.12, 1.38, 0), GLASS, 0.22)
	_box(parent, "FrontBumper", Vector3(0.16, 0.22, 1.48), Vector3(1.48, 0.56, 0), METAL)
	_box(parent, "RearBumper", Vector3(0.16, 0.22, 1.48), Vector3(-1.48, 0.56, 0), METAL)
	for side in [-1.0, 1.0]:
		_box(parent, "Headlamp_%s" % str(side), Vector3(0.08, 0.18, 0.28), Vector3(1.53, 0.83, side * 0.43), Color("#fff0c4"))
		_box(parent, "TailLamp_%s" % str(side), Vector3(0.08, 0.18, 0.28), Vector3(-1.53, 0.83, side * 0.43), Color("#c64f48"))
		for x in [-0.95, 0.95]:
			var wheel := _cylinder(parent, "Wheel_%s_%s" % [str(side), str(x)], 0.34, 0.16, Vector3(x, 0.4, side * 0.72), Color("#25292b"))
			wheel.rotation_degrees.x = 90
