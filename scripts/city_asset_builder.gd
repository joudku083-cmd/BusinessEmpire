extends RefCounted

const ROAD := Color("#343d43")
const GLASS := Color("#91c8d1")
const TRIM := Color("#f4e7ca")
const LEAF := Color("#5d936b")
const ASPHALT_SHADER := preload("res://materials/stylized_asphalt.gdshader")
const PROCEDURAL_SURFACE_SHADER := preload("res://materials/procedural_surface.gdshader")

# Reuse identical surface materials across generated city meshes.
var material_cache: Dictionary = {}
var surface_material_cache: Dictionary = {}
var glass_material_cache: StandardMaterial3D

func _mat(c: Color, rough: float = 0.82) -> StandardMaterial3D:
	var key := "%s|%.3f" % [c.to_html(true), rough]
	if material_cache.has(key):
		return material_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	material_cache[key] = m
	return m

func _surface_mat(c: Color, rough: float = 0.88, scale: float = 42.0) -> ShaderMaterial:
	var key := "%s|%.3f|%.1f" % [c.to_html(true), rough, scale]
	if surface_material_cache.has(key):
		return surface_material_cache[key] as ShaderMaterial
	var material := ShaderMaterial.new()
	material.shader = PROCEDURAL_SURFACE_SHADER
	material.set_shader_parameter("base_color", c)
	material.set_shader_parameter("roughness_value", rough)
	material.set_shader_parameter("detail_scale", scale)
	material.set_shader_parameter("grain_amount", 0.026 if rough >= 0.8 else 0.012)
	material.set_shader_parameter("variation_amount", 0.06)
	surface_material_cache[key] = material
	return material

func _glass_mat() -> StandardMaterial3D:
	if glass_material_cache != null:
		return glass_material_cache
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(GLASS.r, GLASS.g, GLASS.b, 0.48)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.16
	material.metallic = 0.12
	material.specular = 0.78
	glass_material_cache = material
	return glass_material_cache

func _box(p: Node, n: String, s: Vector3, at: Vector3, c: Color) -> MeshInstance3D:
	var v := MeshInstance3D.new()
	v.name = n
	var mesh := BoxMesh.new()
	mesh.size = s
	v.mesh = mesh
	v.material_override = _mat(c)
	v.position = at
	p.add_child(v)
	return v

func _cyl(p: Node, n: String, r: float, h: float, at: Vector3, c: Color) -> MeshInstance3D:
	var v := MeshInstance3D.new()
	v.name = n
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = 10
	v.mesh = mesh
	v.material_override = _mat(c)
	v.position = at
	p.add_child(v)
	return v

func build_infrastructure(root: Node3D, state: Node) -> void:
	_build_roads(root)
	_build_districts(root, state)
	_build_lamps(root)
	_build_trees(root)
	_build_cars(root)

func _build_roads(root: Node3D) -> void:
	var road_material := ShaderMaterial.new()
	road_material.shader = ASPHALT_SHADER
	road_material.set_shader_parameter("asphalt_color", Color("#343d43"))
	var road_h := _box(root,"MainRoadH",Vector3(224,0.12,8),Vector3(0,-0.04,0),ROAD)
	road_h.material_override = road_material
	var road_v := _box(root,"MainRoadV",Vector3(8,0.13,224),Vector3(0,-0.03,0),ROAD)
	road_v.material_override = road_material
	# Branch roads connect the new residential, campus, leisure and rural districts.
	var branch_roads: Array = [
		["RoadResidentialConnectorV",Vector3(6,0.12,84),Vector3(-84,-0.04,42)],
		["RoadResidentialConnectorH",Vector3(84,0.12,6),Vector3(-42,-0.04,84)],
		["RoadUniversityConnectorV",Vector3(6,0.12,84),Vector3(-84,-0.04,-42)],
		["RoadUniversityConnectorH",Vector3(84,0.12,6),Vector3(-42,-0.04,-84)],
		["RoadEntertainmentConnectorV",Vector3(6,0.12,84),Vector3(84,-0.04,-42)],
		["RoadEntertainmentConnectorH",Vector3(84,0.12,6),Vector3(42,-0.04,-84)],
		["RoadRuralConnectorV",Vector3(6,0.12,82),Vector3(105,-0.04,41)],
		["RoadRuralConnectorH",Vector3(105,0.12,6),Vector3(52.5,-0.04,82)]
	]
	for branch in branch_roads:
		var branch_mesh: MeshInstance3D = _box(root,str(branch[0]),branch[1],branch[2],ROAD)
		branch_mesh.material_override = road_material
	var horizontal_dashes: Array[Vector3] = []
	var vertical_dashes: Array[Vector3] = []
	for i in range(-10,11):
		var d := float(i)*10.0
		horizontal_dashes.append(Vector3(d,0.035,0))
		vertical_dashes.append(Vector3(0,0.04,d))
	_add_box_multimesh(root,"RoadDashH",Vector3(3,0.025,0.16),horizontal_dashes,Color("#f4df9a"))
	_add_box_multimesh(root,"RoadDashV",Vector3(0.16,0.025,3),vertical_dashes,Color("#f4df9a"))
	# Continuous pedestrian corridors replace the former disconnected pavement pads.
	var sidewalk_n := _box(root,"SidewalkNorth",Vector3(224,0.24,2.7),Vector3(0,0.08,7.55),Color("#c9c4b8"))
	sidewalk_n.material_override = _surface_mat(Color("#c9c4b8"), 0.94, 58.0)
	var sidewalk_s := _box(root,"SidewalkSouth",Vector3(224,0.24,2.7),Vector3(0,0.08,-7.55),Color("#c9c4b8"))
	sidewalk_s.material_override = _surface_mat(Color("#c9c4b8"), 0.94, 58.0)
	var sidewalk_e := _box(root,"SidewalkEast",Vector3(2.7,0.24,224),Vector3(7.55,0.08,0),Color("#c9c4b8"))
	sidewalk_e.material_override = _surface_mat(Color("#c9c4b8"), 0.94, 58.0)
	var sidewalk_w := _box(root,"SidewalkWest",Vector3(2.7,0.24,224),Vector3(-7.55,0.08,0),Color("#c9c4b8"))
	sidewalk_w.material_override = _surface_mat(Color("#c9c4b8"), 0.94, 58.0)
	# Raised curb lips provide a clear boundary between road and pedestrian areas.
	for side in [-1.0,1.0]:
		var curb_h := _box(root,"CurbHorizontal_%s"%str(side),Vector3(224,0.3,0.28),Vector3(0,0.17,side*4.18),Color("#e2ddcf"))
		curb_h.material_override = _surface_mat(Color("#e2ddcf"), 0.91, 48.0)
		var curb_v := _box(root,"CurbVertical_%s"%str(side),Vector3(0.28,0.3,224),Vector3(side*4.18,0.17,0),Color("#e2ddcf"))
		curb_v.material_override = _surface_mat(Color("#e2ddcf"), 0.91, 48.0)
	# Fine edge lines and parking bay separators improve road readability.
	_box(root,"RoadEdgeNorth",Vector3(224,0.025,0.1),Vector3(0,0.04,3.55),Color("#b9b8ad"))
	_box(root,"RoadEdgeSouth",Vector3(224,0.025,0.1),Vector3(0,0.04,-3.55),Color("#b9b8ad"))
	_box(root,"RoadEdgeEast",Vector3(0.1,0.025,224),Vector3(3.55,0.04,0),Color("#b9b8ad"))
	_box(root,"RoadEdgeWest",Vector3(0.1,0.025,224),Vector3(-3.55,0.04,0),Color("#b9b8ad"))
	var north_bays: Array[Vector3] = []
	var south_bays: Array[Vector3] = []
	for bay in range(10):
		var bx := -90.0+float(bay)*20.0
		north_bays.append(Vector3(bx,0.045,9.25))
		south_bays.append(Vector3(bx,0.045,-9.25))
	_add_box_multimesh(root,"ParkingBayMarksNorth",Vector3(0.12,0.025,2.0),north_bays,Color("#e9e5d8"))
	_add_box_multimesh(root,"ParkingBayMarksSouth",Vector3(0.12,0.025,2.0),south_bays,Color("#e9e5d8"))
	for x in [-82.0,-48.0,-18.0,18.0,48.0,82.0]:
		_box(root,"PavementH_%d"%int(x),Vector3(25,0.22,2.2),Vector3(x,0.02,6.2),Color("#d7d0bc"))
		_box(root,"PavementH2_%d"%int(x),Vector3(25,0.22,2.2),Vector3(x,0.02,-6.2),Color("#d7d0bc"))
		_box(root,"PavementV_%d"%int(x),Vector3(2.2,0.22,25),Vector3(6.2,0.02,x),Color("#d7d0bc"))
		_box(root,"PavementV2_%d"%int(x),Vector3(2.2,0.22,25),Vector3(-6.2,0.02,x),Color("#d7d0bc"))


func _add_box_multimesh(root: Node3D, node_name: String, box_size: Vector3, positions: Array[Vector3], color: Color) -> void:
	if positions.is_empty():
		return
	var box := BoxMesh.new()
	box.size = box_size
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = box
	instances.instance_count = positions.size()
	for index in range(positions.size()):
		instances.set_instance_transform(index, Transform3D(Basis.IDENTITY, positions[index]))
	var batch := MultiMeshInstance3D.new()
	batch.name = node_name
	batch.multimesh = instances
	batch.material_override = _mat(color)
	root.add_child(batch)

func _build_districts(root: Node3D, state: Node) -> void:
	var specs := [
		["commercial","الحي التجاري" if state.language == "ar" else "COMMERCIAL DISTRICT",Vector3(0,0,0),Color("#5d9bb2")],
		["restaurants","المطاعم والترفيه" if state.language == "ar" else "DINING & LEISURE",Vector3(34,0,0),Color("#d58b54")],
		["industrial","الحي الصناعي" if state.language == "ar" else "INDUSTRIAL DISTRICT",Vector3(-34,0,0),Color("#82966b")],
		["logistics","الخدمات اللوجستية" if state.language == "ar" else "LOGISTICS DISTRICT",Vector3(-78,0,0),Color("#5eaaa3")],
		["real_estate","العقارات" if state.language == "ar" else "REAL ESTATE",Vector3(78,0,0),Color("#c7a96d")],
		["technology","التقنية" if state.language == "ar" else "TECHNOLOGY",Vector3(0,0,54),Color("#779bc7")],
		["financial","الحي المالي" if state.language == "ar" else "FINANCIAL DISTRICT",Vector3(0,0,-54),Color("#b49a65")],
		["rural","الريف والمزارع" if state.language == "ar" else "RURAL & FARMS",Vector3(105,0,82),Color("#78965e")],
		["residential","الضواحي السكنية" if state.language == "ar" else "RESIDENTIAL SUBURBS",Vector3(-84,0,84),Color("#c1a58c")],
		["university","الحي الجامعي" if state.language == "ar" else "UNIVERSITY QUARTER",Vector3(-84,0,-84),Color("#8d9db4")],
		["entertainment","حي الترفيه" if state.language == "ar" else "ENTERTAINMENT QUARTER",Vector3(84,0,-84),Color("#b77c91")],
		["coastal","الواجهة البحرية" if state.language == "ar" else "COASTAL DISTRICT",Vector3(0,0,105),Color("#6e9fa8")]
	]
	for spec in specs:
		var id := str(spec[0])
		var origin: Vector3 = spec[2]
		var unlocked: bool = state.is_district_unlocked(id)
		var tint: Color = spec[3] if unlocked else Color("#596064")
		var district_pad := _box(root,"DistrictPad_"+id,Vector3(29,0.28,29),origin+Vector3(0,0.03,0),tint.darkened(0.22))
		district_pad.material_override = _surface_mat(tint.darkened(0.22), 0.93, 46.0)
		var district_inset_color := Color("#c8c3ad") if unlocked else Color("#777b78")
		var district_inset := _box(root,"DistrictInset_"+id,Vector3(26,0.08,26),origin+Vector3(0,0.2,0),district_inset_color)
		district_inset.material_override = _surface_mat(district_inset_color, 0.9, 54.0)
		var sign := Label3D.new()
		sign.name = "DistrictSign_"+id
		sign.text = str(spec[1]) if unlocked else ("مغلق • " if state.language == "ar" else "LOCKED • ") + str(spec[1])
		sign.font_size = 38
		sign.position = origin+Vector3(0,10.5,-15)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate = Color("#fff1d2")
		root.add_child(sign)
		for i in range(3):
			var h := 4.0+float((i*7+id.length()*3)%9)
			_box(root,"Backdrop_%s_%d"%[id,i],Vector3(5.5,h,5.5),origin+Vector3(float(i-1)*10,h*0.5,-9),tint.lightened(0.2) if unlocked else Color("#62676a"))
		if unlocked:
			_build_district_landmarks(root,id,origin,tint)
			
func _build_district_landmarks(root: Node3D, id: String, origin: Vector3, tint: Color) -> void:
	match id:
		"commercial":
			_box(root,"CommercialPlaza",Vector3(9,0.28,5),origin+Vector3(0,0.35,5),Color("#d8cdb5"))
			for i in range(3):
				_box(root,"CommercialCanopy_%d"%i,Vector3(2.5,0.22,1.1),origin+Vector3(-3.2+float(i)*3.2,2.4,5.2),tint.lightened(0.25))
		"restaurants":
			_box(root,"DiningTerrace",Vector3(12,0.25,5),origin+Vector3(0,0.38,5),Color("#b9a58b"))
			for i in range(4):
				var table_x := -4.5+float(i)*3.0
				_cyl(root,"DiningTable_%d"%i,0.72,0.14,origin+Vector3(table_x,1.05,5),Color("#eadcc1"))
				_cyl(root,"DiningUmbrellaPole_%d"%i,0.08,1.8,origin+Vector3(table_x,1.9,5),Color("#66574b"))
				_cyl(root,"DiningUmbrella_%d"%i,1.25,0.12,origin+Vector3(table_x,2.85,5),tint.lightened(0.2))
		"industrial":
			for i in range(3):
				_cyl(root,"IndustrialTank_%d"%i,1.7,4.8,origin+Vector3(-4.5+float(i)*4.5,2.6,4),Color("#9da8a2"))
				_cyl(root,"IndustrialTankTop_%d"%i,1.72,0.18,origin+Vector3(-4.5+float(i)*4.5,5.05,4),tint)
		"logistics":
			var warehouse := _box(root,"LogisticsWarehouse",Vector3(15,5.5,8),origin+Vector3(0,2.9,2),Color("#8d9996"))
			warehouse.material_override = _surface_mat(Color("#8d9996"), 0.88, 42.0)
			for i in range(3):
				_box(root,"WarehouseDoor_%d"%i,Vector3(3.2,3.2,0.18),origin+Vector3(-4.5+float(i)*4.5,1.8,6.1),Color("#52666a"))
		"real_estate":
			for i in range(3):
				var h := 7.0+float(i%2)*3.0
				_box(root,"ResidentialBlock_%d"%i,Vector3(5.2,h,5.2),origin+Vector3(-6.0+float(i)*6.0,h*0.5,2),Color("#d4c8b3"))
				for floor_index in range(3):
					_box(root,"ResidentialWindow_%d_%d"%[i,floor_index],Vector3(0.85,0.9,0.08),origin+Vector3(-6.0+float(i)*6.0,h*0.35+float(floor_index)*1.8,4.65),Color("#83b7c1"))
		"technology":
			var technology_tower := _box(root,"TechnologyTower",Vector3(7,15,7),origin+Vector3(0,7.6,1),Color("#607e9c"))
			technology_tower.material_override = _surface_mat(Color("#607e9c"), 0.72, 38.0)
			for floor_index in range(6):
				_box(root,"TechnologyLightBand_%d"%floor_index,Vector3(7.15,0.12,7.15),origin+Vector3(0,2.2+float(floor_index)*2.1,1),Color("#9bd5df"))
		"rural":
			var barn := _box(root,"FarmBarn",Vector3(12,5.2,8),origin+Vector3(0,2.7,1),Color("#9b7856"))
			barn.material_override = _surface_mat(Color("#9b7856"), 0.9, 32.0)
			var barn_roof := _box(root,"FarmBarnRoof",Vector3(13,0.65,9),origin+Vector3(0,5.55,1),Color("#654b3e"))
			barn_roof.material_override = _surface_mat(Color("#654b3e"), 0.94, 40.0)
			_box(root,"FarmBarnDoor",Vector3(3.2,3.2,0.18),origin+Vector3(0,1.8,5.1),Color("#493b32"))
			for row in range(4):
				_box(root,"FarmFurrow_%d"%row,Vector3(24,0.08,0.7),origin+Vector3(0,0.12,10.0+float(row)*2.1),Color("#786a4c"))
		"residential":
			for building_index in range(3):
				var tower_height := 8.0 + float(building_index % 2) * 4.0
				_box(root,"SuburbApartment_%d"%building_index,Vector3(5.5,tower_height,6),origin+Vector3(-7.0+float(building_index)*7.0,tower_height*0.5,2),Color("#d5c6b1"))
				for floor_index in range(3):
					_box(root,"SuburbWindow_%d_%d"%[building_index,floor_index],Vector3(0.9,0.9,0.08),origin+Vector3(-7.0+float(building_index)*7.0,1.8+float(floor_index)*2.1,5.08),Color("#86b9c5"))
		"university":
			var university_hall := _box(root,"UniversityHall",Vector3(16,6.5,10),origin+Vector3(0,3.35,1),Color("#c6b99e"))
			university_hall.material_override = _surface_mat(Color("#c6b99e"), 0.88, 36.0)
			_box(root,"UniversityEntrance",Vector3(5,3.4,0.3),origin+Vector3(0,1.8,6.2),Color("#526f80"))
			for column_index in range(4):
				_cyl(root,"UniversityColumn_%d"%column_index,0.28,4.2,origin+Vector3(-5.4+float(column_index)*3.6,2.2,6.45),Color("#e9dfc9"))
		"entertainment":
			var theatre := _box(root,"EntertainmentTheatre",Vector3(15,7,8),origin+Vector3(0,3.6,1),Color("#604d5b"))
			theatre.material_override = _surface_mat(Color("#604d5b"), 0.84, 34.0)
			_box(root,"TheatreMarquee",Vector3(12,1.1,0.7),origin+Vector3(0,6.5,5.2),Color("#d5a35f"))
			for bulb_index in range(7):
				_cyl(root,"TheatreBulb_%d"%bulb_index,0.12,0.16,origin+Vector3(-5.0+float(bulb_index)*1.65,6.5,5.65),Color("#ffe3a2"))
		"coastal":
			_box(root,"CoastalPromenade",Vector3(25,0.3,5),origin+Vector3(0,0.35,5),Color("#d4c8ae"))
			var pier := _box(root,"CoastalPier",Vector3(4,0.35,15),origin+Vector3(0,0.3,15),Color("#9a7958"))
			pier.material_override = _surface_mat(Color("#9a7958"), 0.86, 24.0)
			for post_index in range(5):
				_cyl(root,"CoastalPierPost_%d"%post_index,0.16,1.8,origin+Vector3(-1.6,0.9,9.0+float(post_index)*3.0),Color("#75583e"))
		"financial":
			var financial_tower := _box(root,"FinancialTower",Vector3(9,18,8),origin+Vector3(0,9.1,1),Color("#9b8968"))
			financial_tower.material_override = _surface_mat(Color("#9b8968"), 0.78, 36.0)
			_box(root,"FinancialCrown",Vector3(6,1.2,5),origin+Vector3(0,18.7,1),Color("#ead7aa"))
			for floor_index in range(7):
				_box(root,"FinancialFloorBand_%d"%floor_index,Vector3(9.2,0.1,8.2),origin+Vector3(0,2.0+float(floor_index)*2.3,1),Color("#d9c49b"))

func _build_lamps(root: Node3D) -> void:
	for i in range(8):
		var x := -70.0+float(i)*20.0
		var post := _cyl(root,"LampPost_%d"%i,0.11,5,Vector3(x,2.5,8),Color("#59636a"))
		post.material_override = _surface_mat(Color("#59636a"), 0.62, 52.0)
		var lamp_head := _box(root,"LampHead_%d"%i,Vector3(0.9,0.18,0.38),Vector3(x,5,8),Color("#f5d994"))
		var lamp_material := (lamp_head.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		lamp_head.material_override = lamp_material
		lamp_material.emission_enabled = true
		lamp_material.emission = Color("#ffd98a")
		lamp_material.emission_energy_multiplier = 1.15
		var bench := _box(root,"BenchSeat_%d"%i,Vector3(2,0.18,0.65),Vector3(x,0.75,11),Color("#8b6445"))
		bench.material_override = _surface_mat(Color("#8b6445"), 0.78, 28.0)

func _build_trees(root: Node3D) -> void:
	var positions := [Vector3(-92,0,15),Vector3(-62,0,15),Vector3(-28,0,15),Vector3(28,0,15),Vector3(62,0,15),Vector3(92,0,15),Vector3(-92,0,-15),Vector3(-62,0,-15),Vector3(28,0,-15),Vector3(62,0,-15),Vector3(92,0,-15)]
	var canopy_transforms: Array[Transform3D] = []
	for i in range(positions.size()):
		var p: Vector3 = positions[i]
		var trunk := _cyl(root,"TreeTrunk_%d"%i,0.38,2.1,p+Vector3(0,1.05,0),Color("#805b40"))
		trunk.material_override = _surface_mat(Color("#805b40"), 0.96, 22.0)
		# Three overlapping canopy clusters create a fuller silhouette with one draw batch.
		var cluster_scale := 0.72 + float(i % 3) * 0.07
		for cluster in range(3):
			var offset := Vector3(
				float(cluster - 1) * 0.78,
				0.05 + float((cluster + i) % 2) * 0.28,
				0.0 if cluster == 1 else (0.32 if cluster == 0 else -0.32)
			)
			var scale := cluster_scale if cluster == 1 else cluster_scale * 0.78
			var basis := Basis.from_scale(Vector3(scale, scale * 0.9, scale))
			canopy_transforms.append(Transform3D(basis, p + Vector3(0,3,0) + offset))
	var canopy_mesh := SphereMesh.new()
	canopy_mesh.radius = 1.45
	canopy_mesh.height = 2.7
	var canopy_batch := MultiMesh.new()
	canopy_batch.transform_format = MultiMesh.TRANSFORM_3D
	canopy_batch.mesh = canopy_mesh
	canopy_batch.instance_count = canopy_transforms.size()
	for index in range(canopy_transforms.size()):
		canopy_batch.set_instance_transform(index, canopy_transforms[index])
	var canopy_node := MultiMeshInstance3D.new()
	canopy_node.name = "TreeCanopyBatch"
	canopy_node.multimesh = canopy_batch
	canopy_node.material_override = _mat(LEAF.lightened(0.08), 0.96)
	root.add_child(canopy_node)

func _build_cars(root: Node3D) -> void:
	var specs := [[Vector3(-23,0.15,2.1),Color("#d96d59"),0.0],[Vector3(18,0.15,-2.1),Color("#e6e1d4"),180.0],[Vector3(57,0.15,2.1),Color("#5d87a8"),0.0],[Vector3(-58,0.15,-2.1),Color("#d5ad55"),180.0]]
	for i in range(specs.size()):
		var s: Array = specs[i]
		var car := Node3D.new()
		car.name = "ParkedCar_%d"%i
		car.position = s[0]
		car.rotation_degrees.y = float(s[2])
		root.add_child(car)
		_box(car,"Body",Vector3(3.2,0.85,1.55),Vector3(0,0.8,0),s[1])
		_box(car,"Cabin",Vector3(1.7,0.72,1.32),Vector3(-0.15,1.48,0),Color("#9fc6cb"))
		for wx in [-1.0,1.0]:
			for wz in [-0.88,0.88]:
				var wheel := _cyl(car,"Wheel",0.38,0.18,Vector3(wx,0.42,wz),Color("#303338"))
				wheel.rotation_degrees.x = 90

func build_businesses(root: Node3D, state: Node, data: Dictionary) -> void:
	for id in data:
		var spec: Dictionary = data[id]
		var owned: bool = bool(state.businesses[id].owned)
		var tint: Color = spec.color if owned else spec.color.darkened(0.25)
		var height := 7.0
		var width := 8.0
		if id in ["hotel","software_company","investment_firm"]:
			height = 12.0
		if id in ["factory","delivery_company"]:
			width = 10.0
		var building := StaticBody3D.new()
		building.name = "Business_"+id
		building.set_meta("business_id",id)
		building.input_ray_pickable = true
		building.position = spec.position
		root.add_child(building)
		var facade := _box(building,"Facade",Vector3(width,height,7.5),Vector3(0,height*0.5,0),tint)
		facade.material_override = _surface_mat(tint, 0.86, 34.0)
		var foundation := _box(building,"Foundation",Vector3(width+0.7,0.45,8),Vector3(0,0.22,0),Color("#777b78"))
		foundation.material_override = _surface_mat(Color("#777b78"), 0.96, 64.0)
		var roof_lip := _box(building,"RoofLip",Vector3(width+0.45,0.35,7.9),Vector3(0,height+0.12,0),Color("#f4e7ca"))
		roof_lip.material_override = _surface_mat(Color("#f4e7ca"), 0.9, 36.0)
		var floors := maxi(2,int(height/2.1))
		_add_facade_windows(building, width, height, floors)
		_build_ground_floor_frontage(building, id, width, tint)
		_build_architecture_details(building, id, width, height, tint)
		if id in ["coffee_house","restaurant"]:
			for t in range(3):
				_cyl(building,"CafeTable_%d"%t,0.62,0.12,Vector3(-3.2+t*3.2,0.9,5.6),Color("#eee0c2"))
				_cyl(building,"CafeBase_%d"%t,0.12,0.85,Vector3(-3.2+t*3.2,0.43,5.6),Color("#66574b"))
		if id == "factory":
			_cyl(building,"Chimney",0.58,5,Vector3(3.2,9,-1.8),Color("#b8b2a5"))
		if id in ["hotel","software_company","investment_firm"]:
			_box(building,"Crown",Vector3(width*0.55,1.3,4.5),Vector3(0,height+0.8,0),Color("#f4e7ca"))
		_add_roof_equipment(building, id, width, height)
		refresh_business_visuals(building, id, int(state.businesses[id].level), tint)
		var sign := Label3D.new()
		sign.name = "BusinessSign"
		var sign_title := str(spec.title)
		if state.language == "en":
			var english_titles := {
				"corner_store": "NEIGHBORHOOD STORE",
				"fashion_shop": "FASHION BOUTIQUE",
				"coffee_house": "CITY CAFE",
				"restaurant": "CITY RESTAURANT",
				"factory": "PRODUCTION FACTORY",
				"delivery_company": "DELIVERY COMPANY",
				"hotel": "GRAND HOTEL",
				"software_company": "SOFTWARE COMPANY",
				"investment_firm": "INVESTMENT FIRM"
			}
			sign_title = str(english_titles.get(id, sign_title))
		sign.text = sign_title.to_upper()
		sign.font_size = 24
		sign.outline_size = 6
		sign.outline_modulate = Color("#26333a")
		sign.position = Vector3(0,height+1.35,0)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate = Color("#fff3d6")
		building.add_child(sign)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(width+0.8,height+1,8.5)
		collision.shape = shape
		collision.position.y = height*0.5
		building.add_child(collision)

func _build_ground_floor_frontage(building: Node3D, id: String, width: float, tint: Color) -> void:
	# Ground-floor openings reflect the building's actual business use.
	var retail_ids := ["corner_store", "fashion_shop", "coffee_house", "restaurant"]
	var office_ids := ["hotel", "software_company", "investment_firm"]
	if id in retail_ids:
		var shop_glass := _box(building, "RetailDisplayGlass", Vector3(width * 0.62, 2.1, 0.12), Vector3(0, 1.55, 3.86), GLASS)
		shop_glass.material_override = _glass_mat()
		_box(building, "RetailEntryDoor", Vector3(1.05, 2.15, 0.18), Vector3(width * 0.29, 1.58, 3.94), Color("#526b70"))
	elif id in office_ids:
		var lobby_glass := _box(building, "LobbyCurtainGlass", Vector3(width * 0.58, 2.45, 0.12), Vector3(0, 1.72, 3.86), GLASS)
		lobby_glass.material_override = _glass_mat()
		_box(building, "LobbyEntryDoor", Vector3(1.2, 2.25, 0.18), Vector3(width * 0.27, 1.62, 3.94), Color("#465b63"))
		_box(building, "LobbyStoneThreshold", Vector3(width * 0.7, 0.16, 0.72), Vector3(0, 0.08, 4.42), Color("#b8b09f"))
	elif id in ["factory", "delivery_company"]:
		# Industrial facades use metal personnel access instead of a retail glass wall.
		var staff_door := _box(building, "IndustrialStaffDoor", Vector3(1.15, 2.2, 0.16), Vector3(width * 0.36, 1.55, 3.9), Color("#526268"))
		staff_door.material_override = _mat(Color("#526268"), 0.58)
		_box(building, "IndustrialDoorHeader", Vector3(1.42, 0.18, 0.24), Vector3(width * 0.36, 2.72, 3.92), Color("#d0b779"))
	else:
		_box(building, "BuildingEntryDoor", Vector3(1.05, 2.15, 0.18), Vector3(0, 1.58, 3.94), Color("#526b70"))


func refresh_business_visuals(building: Node3D, id: String, level: int, tint: Color) -> void:
	# Rebuild only the upgrade-specific meshes; base architecture and collision stay intact.
	for child in building.get_children():
		if str(child.name).begins_with("UpgradeVisual_"):
			building.remove_child(child)
			child.queue_free()
	var width := 10.0 if id in ["factory", "delivery_company"] else 8.0
	var height := 12.0 if id in ["hotel", "software_company", "investment_firm"] else 7.0
	if level >= 2:
		var trim := _box(building, "UpgradeVisual_Level2Cornice", Vector3(width + 0.9, 0.22, 8.0), Vector3(0, height + 0.42, 0), Color("#e8d7b4"))
		trim.material_override = _mat(Color("#e8d7b4"), 0.48)
	if level >= 3:
		_box(building, "UpgradeVisual_Level3UpperFacade", Vector3(width * 0.72, 1.65, 5.8), Vector3(0, height + 1.25, -0.15), tint.lightened(0.16))
		_box(building, "UpgradeVisual_Level3UpperGlass", Vector3(width * 0.56, 0.82, 0.12), Vector3(0, height + 1.35, 2.78), Color("#9fcbd1"))
	if level >= 5:
		for side in [-1.0, 1.0]:
			_box(building, "UpgradeVisual_Level5VerticalFin_%s" % str(side), Vector3(0.32, height + 2.0, 0.38), Vector3(side * (width * 0.5 + 0.18), (height + 1.0) * 0.5, 3.92), tint.lightened(0.34))
		_box(building, "UpgradeVisual_Level5Terrace", Vector3(width + 1.8, 0.2, 1.35), Vector3(0, height + 2.12, 3.25), Color("#d7c7a6"))
	if level >= 8:
		_box(building, "UpgradeVisual_Level8Penthouse", Vector3(width * 0.48, 1.8, 4.2), Vector3(0, height + 3.0, -0.4), tint.darkened(0.08))
		_box(building, "UpgradeVisual_Level8PenthouseGlass", Vector3(width * 0.4, 0.9, 0.12), Vector3(0, height + 3.0, 1.72), Color("#b5dce0"))
		_box(building, "UpgradeVisual_Level8RoofCrown", Vector3(width * 0.62, 0.22, 4.5), Vector3(0, height + 4.02, -0.4), Color("#e6d4ad"))

func _build_architecture_details(building: Node3D, id: String, width: float, height: float, tint: Color) -> void:
	# Vertical pilasters and corner trims give each facade a readable silhouette.
	for side in [-1.0, 1.0]:
		_box(building,"FacadePier_%s"%str(side),Vector3(0.24,height-0.65,0.22),Vector3(side*(width*0.5-0.22),height*0.5,3.88),tint.lightened(0.34))
		_box(building,"SideCornerTrim_%s"%str(side),Vector3(0.18,height-0.5,0.18),Vector3(side*(width*0.5-0.12),height*0.5,-3.82),tint.darkened(0.18))
	_box(building,"EntranceStep",Vector3(3.2,0.22,0.85),Vector3(0,0.11,4.48),Color("#bcb7aa"))
	# Layered storefront framing, warm exterior sconces and planted edges.
	_box(building,"DoorFrameLeft",Vector3(0.16,2.38,0.22),Vector3(width*0.29-0.62,1.58,4.02),Color("#d9c9a8"))
	_box(building,"DoorFrameRight",Vector3(0.16,2.38,0.22),Vector3(width*0.29+0.62,1.58,4.02),Color("#d9c9a8"))
	_box(building,"StorefrontHeader",Vector3(width*0.68,0.16,0.2),Vector3(0,2.72,4.02),Color("#e7d9bb"))
	for light_side in [-1.0,1.0]:
		var sconce := _box(building,"FacadeSconce_%s"%str(light_side),Vector3(0.24,0.48,0.16),Vector3(light_side*(width*0.5-0.65),3.05,4.02),Color("#f4d18a"))
		# Emissive sconces need their own copy so shared facade materials stay unchanged.
		var sconce_mat := (sconce.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		sconce.material_override = sconce_mat
		sconce_mat.emission_enabled = true
		sconce_mat.emission = Color("#e8b967")
		sconce_mat.emission_energy_multiplier = 0.65
	for planter_side in [-1.0,1.0]:
		var planter_x: float = float(planter_side)*(width*0.36)
		_box(building,"PlanterBase_%s"%str(planter_side),Vector3(1.35,0.42,0.72),Vector3(planter_x,0.42,5.25),Color("#8b7760"))
		var shrub := MeshInstance3D.new()
		shrub.name = "PlanterGreenery_%s"%str(planter_side)
		var shrub_mesh := SphereMesh.new()
		shrub_mesh.radius = 0.48
		shrub_mesh.height = 0.72
		shrub.mesh = shrub_mesh
		shrub.material_override = _mat(Color("#62866a"),0.96)
		shrub.position = Vector3(planter_x,0.92,5.25)
		building.add_child(shrub)
	_box(building,"SignBacking",Vector3(width*0.72,0.82,0.2),Vector3(0,3.65,4.12),tint.darkened(0.22))
	if id in ["corner_store","fashion_shop","coffee_house","restaurant"]:
		var awning_color := tint.lightened(0.28)
		_box(building,"RetailAwning",Vector3(width+0.9,0.24,1.65),Vector3(0,3.35,4.85),awning_color)
		for stripe in range(7):
			var sx := -width*0.43 + float(stripe)*width*0.143
			_box(building,"AwningStripe_%d"%stripe,Vector3(0.12,0.04,1.42),Vector3(sx,3.49,4.9),Color("#fff0d2"))
	if id == "hotel":
		for floor_index in range(2,5):
			var y := float(floor_index)*2.1
			_box(building,"BalconySlab_%d"%floor_index,Vector3(width+0.8,0.16,0.9),Vector3(0,y,4.25),Color("#e4d7c1"))
			for rail in range(5):
				var x := -width*0.42 + float(rail)*width*0.21
				_box(building,"BalconyRail_%d_%d"%[floor_index,rail],Vector3(0.07,0.58,0.07),Vector3(x,y+0.34,4.65),Color("#d7d2c7"))
	if id in ["software_company","investment_firm"]:
		for floor_index in range(1,5):
			var y := float(floor_index)*2.15
			_box(building,"TowerBelt_%d"%floor_index,Vector3(width+0.22,0.12,7.72),Vector3(0,y,0),Color("#e3d6b7"))
		_box(building,"GlassFeatureBand",Vector3(width*0.16,height*0.82,0.12),Vector3(-width*0.32,height*0.5,3.92),Color("#d3f0e9"))
	if id == "factory":
		for bay in range(3):
			var x := -3.2 + float(bay)*3.2
			_box(building,"LoadingDoor_%d"%bay,Vector3(2.35,2.7,0.16),Vector3(x,1.8,3.9),Color("#697a7b"))
			for line in range(5):
				_box(building,"LoadingDoorRib_%d_%d"%[bay,line],Vector3(2.12,0.055,0.035),Vector3(x,0.75+float(line)*0.45,4.0),Color("#b9c3bd"))
	if id == "delivery_company":
		for dock in range(2):
			var x := -2.4 + float(dock)*4.8
			_box(building,"DeliveryBay_%d"%dock,Vector3(3.4,2.8,0.2),Vector3(x,1.8,3.9),Color("#58696c"))
			_box(building,"DeliveryBayHeader_%d"%dock,Vector3(3.8,0.25,0.35),Vector3(x,3.35,4.0),Color("#f0d99c"))

func _add_roof_equipment(building: Node3D, id: String, width: float, height: float) -> void:
	if id in ["corner_store","fashion_shop","coffee_house","restaurant"]:
		_box(building,"RoofVent",Vector3(1.0,0.55,0.9),Vector3(width*0.28,height+0.42,-1.8),Color("#899397"))
	elif id in ["factory","delivery_company"]:
		for unit in range(2):
			_box(building,"RooftopHVAC_%d"%unit,Vector3(2.0,0.9,1.7),Vector3(-2.2+float(unit)*4.4,height+0.45,0),Color("#879397"))
	elif id == "hotel":
		_box(building,"RooftopPool",Vector3(3.8,0.18,2.5),Vector3(0,height+1.62,0),Color("#69b9c4"))
		_box(building,"PoolWater",Vector3(3.35,0.06,2.1),Vector3(0,height+1.74,0),Color("#9de1e4"))
	elif id in ["software_company","investment_firm"]:
		_box(building,"RoofHelipad",Vector3(3.2,0.08,3.2),Vector3(0,height+1.5,0),Color("#7e8581"))
		_box(building,"HelipadMark",Vector3(1.5,0.025,0.22),Vector3(0,height+1.56,0),Color("#f3e7c7"))

func _add_facade_windows(building: Node3D, width: float, height: float, floors: int) -> void:
	var glass_mesh := BoxMesh.new()
	glass_mesh.size = Vector3(1.55,0.95,0.09)
	var glass_instances := MultiMesh.new()
	glass_instances.transform_format = MultiMesh.TRANSFORM_3D
	glass_instances.mesh = glass_mesh
	glass_instances.instance_count = floors * 3
	var sill_mesh := BoxMesh.new()
	sill_mesh.size = Vector3(1.7,0.12,0.16)
	var sill_instances := MultiMesh.new()
	sill_instances.transform_format = MultiMesh.TRANSFORM_3D
	sill_instances.mesh = sill_mesh
	sill_instances.instance_count = floors * 3
	var vertical_frame_mesh := BoxMesh.new()
	vertical_frame_mesh.size = Vector3(0.09,1.08,0.13)
	var vertical_frame_instances := MultiMesh.new()
	vertical_frame_instances.transform_format = MultiMesh.TRANSFORM_3D
	vertical_frame_instances.mesh = vertical_frame_mesh
	vertical_frame_instances.instance_count = floors * 6
	var horizontal_frame_mesh := BoxMesh.new()
	horizontal_frame_mesh.size = Vector3(1.72,0.09,0.13)
	var horizontal_frame_instances := MultiMesh.new()
	horizontal_frame_instances.transform_format = MultiMesh.TRANSFORM_3D
	horizontal_frame_instances.mesh = horizontal_frame_mesh
	horizontal_frame_instances.instance_count = floors * 6
	var index := 0
	for floor_index in range(floors):
		var y := 1.25 + float(floor_index) * (height - 1.2) / float(floors)
		for column in range(3):
			var x := -width * 0.31 + float(column) * width * 0.31
			glass_instances.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(x,y,3.79)))
			sill_instances.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(x,y-0.56,3.82)))
			var frame_index := index * 2
			vertical_frame_instances.set_instance_transform(frame_index, Transform3D(Basis.IDENTITY, Vector3(x-0.82,y,3.86)))
			vertical_frame_instances.set_instance_transform(frame_index+1, Transform3D(Basis.IDENTITY, Vector3(x+0.82,y,3.86)))
			var horizontal_index := index * 2
			horizontal_frame_instances.set_instance_transform(horizontal_index, Transform3D(Basis.IDENTITY, Vector3(x,y-0.52,3.86)))
			horizontal_frame_instances.set_instance_transform(horizontal_index+1, Transform3D(Basis.IDENTITY, Vector3(x,y+0.52,3.86)))
			index += 1
	var glass_node := MultiMeshInstance3D.new()
	glass_node.name = "FacadeWindowBatch"
	glass_node.multimesh = glass_instances
	glass_node.material_override = _glass_mat()
	building.add_child(glass_node)
	var sill_node := MultiMeshInstance3D.new()
	sill_node.name = "WindowSillBatch"
	sill_node.multimesh = sill_instances
	sill_node.material_override = _mat(Color("#f4e7ca"))
	building.add_child(sill_node)
	var vertical_frame_node := MultiMeshInstance3D.new()
	vertical_frame_node.name = "WindowVerticalFrameBatch"
	vertical_frame_node.multimesh = vertical_frame_instances
	vertical_frame_node.material_override = _mat(Color("#53666a"),0.52)
	building.add_child(vertical_frame_node)
	var horizontal_frame_node := MultiMeshInstance3D.new()
	horizontal_frame_node.name = "WindowHorizontalFrameBatch"
	horizontal_frame_node.multimesh = horizontal_frame_instances
	horizontal_frame_node.material_override = _mat(Color("#53666a"),0.52)
	building.add_child(horizontal_frame_node)
