extends Node3D

const CAMERA_SCRIPT = preload("res://scripts/first_person_controller.gd")
const CITY_LIFE_SCRIPT = preload("res://scripts/city_life_builder.gd")
const PEDESTRIAN_SCRIPT = preload("res://scripts/pedestrian_system.gd")
const CONCRETE_SHADER = preload("res://materials/stylized_concrete.gdshader")
const BUSINESS_DATA := {
	"corner_store": {"title":"متجر الحي","district":"commercial","position":Vector3(-26,0,20),"color":Color(0.30,0.57,0.78)},
	"fashion_shop": {"title":"متجر الأزياء","district":"commercial","position":Vector3(-14,0,20),"color":Color(0.58,0.34,0.68)},
	"coffee_house": {"title":"مقهى المدينة","district":"restaurants","position":Vector3(24,0,20),"color":Color(0.82,0.48,0.24)},
	"restaurant": {"title":"مطعم المدينة","district":"restaurants","position":Vector3(44,0,20),"color":Color(0.72,0.28,0.22)},
	"factory": {"title":"مصنع الإنتاج","district":"industrial","position":Vector3(-70,0,20),"color":Color(0.48,0.62,0.43)},
	"delivery_company": {"title":"شركة التوصيل","district":"logistics","position":Vector3(-70,0,-24),"color":Color(0.34,0.60,0.60)},
	"hotel": {"title":"الفندق الكبير","district":"real_estate","position":Vector3(70,0,24),"color":Color(0.70,0.62,0.40)},
	"software_company": {"title":"شركة البرمجيات","district":"technology","position":Vector3(20,0,60),"color":Color(0.30,0.52,0.78)},
	"investment_firm": {"title":"شركة الاستثمار","district":"financial","position":Vector3(20,0,-54),"color":Color(0.68,0.56,0.30)}
}

var camera_rig: Node3D
var job_waypoints: Dictionary = {}
var hud_layer: CanvasLayer
var status_label: Label
var stats_label: Label
var business_panel: VBoxContainer
var management_panel: PanelContainer
var selected_business_id := "corner_store"
var active_tab := "jobs"
var notice_label: Label
var notice_panel: PanelContainer
var language_button: Button
var tab_buttons: Dictionary = {}
var hud_root: Control
var city_root: Node3D

func _ready() -> void:
	_create_lighting()
	_create_city_ground()
	_create_camera()
	_create_districts()
	_create_business_buildings()
	_create_property_market_assets()
	_create_job_sites()
	_create_city_life()
	_create_hud()
	_apply_graphics_quality()
	GameState.state_changed.connect(_refresh_ui)
	GameState.notification_requested.connect(_show_notice)
	GameState._check_missions()
	_refresh_ui()
	if GameState.offline_earnings_last_load > 0:
		status_label.text = _t("مرحباً بعودتك • أرباح أثناء الغياب: ", "Welcome back • Offline earnings: ") + GameState.format_money(GameState.offline_earnings_last_load)

func _create_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_color = Color("#fff0d6")
	sun.light_energy = 1.02
	sun.shadow_enabled = true
	# Two cascades keep nearby buildings crisp without an excessive mobile GPU cost.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 105.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.0
	sun.shadow_opacity = 0.78
	sun.shadow_blur = 1.15
	add_child(sun)
	var world_environment := WorldEnvironment.new()
	world_environment.name = "CityEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#477da5")
	sky_material.sky_horizon_color = Color("#c5d5d8")
	sky_material.ground_bottom_color = Color("#66756b")
	sky_material.ground_horizon_color = Color("#c0c5b2")
	sky_material.sun_angle_max = 18.0
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#aabecb")
	environment.ambient_light_energy = 0.64
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("#b7c9ce")
	environment.fog_density = 0.0009
	environment.fog_sky_affect = 0.28
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.12
	environment.adjustment_saturation = 1.03
	world_environment.environment = environment
	add_child(world_environment)

func _create_city_ground() -> void:
	city_root = Node3D.new()
	city_root.name = "City"
	add_child(city_root)
	var ground := MeshInstance3D.new()
	ground.name = "CityGround"
	var plane := PlaneMesh.new()
	plane.size = Vector2(240, 240)
	ground.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = CONCRETE_SHADER
	material.set_shader_parameter("concrete_color", Color("#a9b49b"))
	ground.material_override = material
	ground.position.y = -0.2
	city_root.add_child(ground)
	var ground_body := StaticBody3D.new()
	ground_body.name = "WalkableCityGround"
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(240, 0.4, 240)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.2
	ground_body.add_child(ground_collision)
	city_root.add_child(ground_body)
	_create_world_bounds()

func _create_world_bounds() -> void:
	# Four invisible physics walls keep the player inside the 240x240 city ground.
	var bounds_root := Node3D.new()
	bounds_root.name = "WorldBounds"
	city_root.add_child(bounds_root)
	var wall_specs := [
		{"name":"NorthBoundary","position":Vector3(0, 4.0, -119.0),"size":Vector3(240, 8, 2)},
		{"name":"SouthBoundary","position":Vector3(0, 4.0, 119.0),"size":Vector3(240, 8, 2)},
		{"name":"WestBoundary","position":Vector3(-119.0, 4.0, 0),"size":Vector3(2, 8, 240)},
		{"name":"EastBoundary","position":Vector3(119.0, 4.0, 0),"size":Vector3(2, 8, 240)}
	]
	for spec in wall_specs:
		var wall := StaticBody3D.new()
		wall.name = str(spec.name)
		wall.position = spec.position
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = spec.size
		collision.shape = shape
		wall.add_child(collision)
		bounds_root.add_child(wall)

func _create_camera() -> void:
	camera_rig = CAMERA_SCRIPT.new() as CharacterBody3D
	camera_rig.name = "CameraRig"
	camera_rig.position = Vector3(0, 0.1, 10)
	add_child(camera_rig)
	if camera_rig.has_signal("interact_requested"):
		camera_rig.connect("interact_requested", _interact_with_target)

func _create_road(at: Vector3, dimensions: Vector3) -> void:
	var road := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	road.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.12, 0.14, 0.16)
	road.material_override = material
	road.position = at
	city_root.add_child(road)

func _create_districts() -> void:
	var builder_script = preload("res://scripts/city_asset_builder.gd")
	var builder = builder_script.new()
	builder.build_infrastructure(city_root, GameState)

func _create_district(id: String, title: String, origin: Vector3, tint: Color) -> void:
	var unlocked: bool = GameState.is_district_unlocked(id)
	var title_label := Label3D.new()
	title_label.text = title if unlocked else "LOCKED • " + title
	title_label.font_size = 44
	title_label.position = origin + Vector3(0, 10, -15)
	title_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title_label.modulate = Color(0.95, 0.94, 0.84)
	city_root.add_child(title_label)
	var pad := MeshInstance3D.new()
	pad.name = "DistrictPad_" + id
	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(30, 0.2, 30)
	pad.mesh = pad_mesh
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = tint.darkened(0.45) if unlocked else Color(0.12,0.13,0.15)
	pad.material_override = pad_mat
	pad.position = origin + Vector3(0,0.02,0)
	city_root.add_child(pad)
	for i in range(3):
		var height := 5.0 + float((i * 5 + id.length()) % 12)
		var block := MeshInstance3D.new()
		var block_mesh := BoxMesh.new()
		block_mesh.size = Vector3(5.5,height,5.5)
		block.mesh = block_mesh
		var block_mat := StandardMaterial3D.new()
		block_mat.albedo_color = tint.lightened(float(i) * 0.08) if unlocked else Color(0.18,0.19,0.20)
		block.material_override = block_mat
		block.position = origin + Vector3(float(i - 1) * 10.0,height * 0.5,-8)
		city_root.add_child(block)

func _create_property_market_assets() -> void:
	var positions := {
		"small_plot":Vector3(-10,0,38),
		"corner_shop_unit":Vector3(-26,0,38),
		"starter_home":Vector3(70,0,40),
		"orchard_farm":Vector3(105,0,95),
		"residential_apartment":Vector3(-50,0,62),
		"university_shop":Vector3(-48,0,-62),
		"entertainment_venue":Vector3(72,0,-48),
		"coastal_plot":Vector3(42,0,94),
		"residential_villa":Vector3(-70,0,72),"industrial_warehouse":Vector3(-70,0,36),
		"campus_cafe":Vector3(-70,0,-52),"coastal_guesthouse":Vector3(18,0,94),
		"livestock_farm":Vector3(115,0,94)
	}
	for property_id in positions:
		var property_body := StaticBody3D.new()
		property_body.name = "Property_" + str(property_id)
		property_body.set_meta("property_id",str(property_id))
		property_body.input_ray_pickable = true
		property_body.position = positions[property_id]
		city_root.add_child(property_body)
		var item: Dictionary = GameState.property_market[property_id]
		var color := Color("#829b70") if item.kind == "land" or item.kind == "farm" else Color("#b29b7a")
		var dimensions := Vector3(8,0.22,8) if item.kind == "land" or item.kind == "farm" else Vector3(7,4.2,6)
		var visual := MeshInstance3D.new()
		visual.name = "PropertyVisual"
		var mesh := BoxMesh.new()
		mesh.size = dimensions
		visual.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.9
		visual.material_override = material
		visual.position.y = dimensions.y * 0.5
		property_body.add_child(visual)
		if item.kind in ["shop","home"]:
			var storefront := MeshInstance3D.new()
			storefront.name = "PropertyFrontGlass"
			var glass_mesh := BoxMesh.new()
			glass_mesh.size = Vector3(4.6,1.55,0.12)
			storefront.mesh = glass_mesh
			var glass_material := StandardMaterial3D.new()
			glass_material.albedo_color = Color("#83b8c5")
			glass_material.metallic = 0.18
			glass_material.roughness = 0.22
			storefront.material_override = glass_material
			storefront.position = Vector3(0,2.1,3.06)
			property_body.add_child(storefront)
			var entrance := MeshInstance3D.new()
			entrance.name = "PropertyEntrance"
			var entrance_mesh := BoxMesh.new()
			entrance_mesh.size = Vector3(1.0,2.15,0.16)
			entrance.mesh = entrance_mesh
			var entrance_material := StandardMaterial3D.new()
			entrance_material.albedo_color = Color("#4b4038")
			entrance.material_override = entrance_material
			entrance.position = Vector3(-2.55,1.35,3.08)
			property_body.add_child(entrance)
			var roof := MeshInstance3D.new()
			roof.name = "PropertyRoof"
			var roof_mesh := BoxMesh.new()
			roof_mesh.size = Vector3(7.5,0.35,6.5)
			roof.mesh = roof_mesh
			roof.position.y = 4.45
			var roof_material := StandardMaterial3D.new()
			roof_material.albedo_color = Color("#594b42")
			roof.material_override = roof_material
			property_body.add_child(roof)
		var sign := Label3D.new()
		sign.name = "PropertySign"
		sign.text = _property_name(str(property_id)) + "\n" + _t("للبيع","FOR SALE")
		sign.font_size = 24
		sign.outline_size = 5
		sign.outline_modulate = Color("#243039")
		sign.position = Vector3(0,5.2,0)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate = Color("#fff0cc")
		property_body.add_child(sign)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(8,5.5,8)
		collision.shape = shape
		collision.position.y = 2.7
		property_body.add_child(collision)
		_refresh_property_asset(str(property_id))
	for property_id in GameState.property_market:
		if str(GameState.property_market[property_id].kind) == "farm":
			_refresh_farm_visuals(str(property_id))

func _refresh_property_asset(property_id: String) -> void:
	var body := city_root.get_node_or_null("Property_" + property_id) as StaticBody3D
	if body == null or not GameState.property_market.has(property_id):
		return
	var item: Dictionary = GameState.property_market[property_id]
	var sign := body.get_node_or_null("PropertySign") as Label3D
	if sign != null:
		var company_id := str(item.get("company_id",""))
		if not company_id.is_empty() and GameState.companies.has(company_id):
			sign.text = str(GameState.companies[company_id].brand).to_upper()
		else:
			var status := _t("للإيجار","FOR RENT") if bool(item.owned) and int(item.get("rent",0)) > 0 else (_t("مملوك","OWNED") if bool(item.owned) else _t("للبيع","FOR SALE"))
			sign.text = _property_name(property_id) + "\n" + status
	var build_visuals := body.get_node_or_null("ConstructionVisuals")
	if build_visuals != null:
		build_visuals.queue_free()
	if str(item.kind) == "land" and int(item.stage) > 0:
		var construction := Node3D.new()
		construction.name = "ConstructionVisuals"
		body.add_child(construction)
		var foundation := MeshInstance3D.new()
		var foundation_mesh := BoxMesh.new()
		foundation_mesh.size = Vector3(7.2,0.35,7.2)
		foundation.mesh = foundation_mesh
		foundation.position.y = 0.3
		var concrete := StandardMaterial3D.new()
		concrete.albedo_color = Color("#a7a397")
		foundation.material_override = concrete
		construction.add_child(foundation)
		if int(item.stage) >= 2:
			var walls := MeshInstance3D.new()
			var walls_mesh := BoxMesh.new()
			walls_mesh.size = Vector3(6.4,3.0,6.4)
			walls.mesh = walls_mesh
			walls.position.y = 1.95
			var wall_material := StandardMaterial3D.new()
			wall_material.albedo_color = Color("#c4b8a2")
			walls.material_override = wall_material
			construction.add_child(walls)
		if int(item.stage) >= 3:
			var roof := MeshInstance3D.new()
			var roof_mesh := BoxMesh.new()
			roof_mesh.size = Vector3(7.0,0.35,7.0)
			roof.mesh = roof_mesh
			roof.position.y = 3.65
			var roof_material := StandardMaterial3D.new()
			roof_material.albedo_color = Color("#66594c")
			roof.material_override = roof_material
			construction.add_child(roof)
	var visual := body.get_node_or_null("PropertyVisual") as MeshInstance3D
	if visual != null:
		var source := visual.material_override as StandardMaterial3D
		if source != null:
			var instance := source.duplicate() as StandardMaterial3D
			visual.material_override = instance
			instance.albedo_color = Color("#777d79") if bool(item.owned) else (Color("#829b70") if item.kind in ["land","farm"] else Color("#b29b7a"))
	_refresh_construction_visuals(body, item)
	_refresh_renovation_visuals(body, item)
	if str(item.get("kind","")) == "farm":
		_refresh_farm_visuals(property_id)


func _refresh_renovation_visuals(body: Node3D, item: Dictionary) -> void:
	var old_visuals := body.get_node_or_null("RenovationVisuals")
	if old_visuals != null:
		old_visuals.queue_free()
	var stage := int(item.get("stage",0))
	if stage <= 0 or str(item.get("kind","")) in ["land","farm"]:
		return
	var visuals := Node3D.new()
	visuals.name = "RenovationVisuals"
	body.add_child(visuals)
	if stage >= 1:
		_add_construction_box(visuals,"NewEntranceCanopy",Vector3(4.0,0.22,1.1),Vector3(0,3.55,3.55),Color("#8e704d"))
		_add_construction_box(visuals,"EntranceStep",Vector3(2.1,0.18,0.8),Vector3(0,0.16,3.75),Color("#c1b6a2"))
	if stage >= 2:
		_add_construction_box(visuals,"UpperFacadeBand",Vector3(7.1,0.24,6.1),Vector3(0,3.85,0),Color("#d2c4ac"))
		_add_construction_box(visuals,"SideWindowLeft",Vector3(0.12,1.25,1.35),Vector3(-3.56,2.7,0),Color("#82b9c8"))
		_add_construction_box(visuals,"SideWindowRight",Vector3(0.12,1.25,1.35),Vector3(3.56,2.7,0),Color("#82b9c8"))
	if stage >= 3:
		_add_construction_box(visuals,"PremiumRoofTrim",Vector3(7.7,0.28,6.7),Vector3(0,4.7,0),Color("#465661"))
		_add_construction_box(visuals,"BrandAccentPanel",Vector3(3.4,0.7,0.16),Vector3(0,4.35,3.15),Color("#d1ad70"))

func _add_construction_box(parent: Node3D, node_name: String, dimensions: Vector3, at: Vector3, color: Color) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	mesh_instance.material_override = material
	mesh_instance.position = at
	parent.add_child(mesh_instance)

func _refresh_construction_visuals(body: Node3D, item: Dictionary) -> void:
	var old_visuals := body.get_node_or_null("ConstructionStageVisuals")
	if old_visuals != null:
		old_visuals.queue_free()
	if str(item.get("kind","")) != "land" or int(item.get("stage",0)) <= 0:
		return
	var stage := int(item.stage)
	var construction := Node3D.new()
	construction.name = "ConstructionStageVisuals"
	body.add_child(construction)
	_add_construction_box(construction,"ConcreteFoundation",Vector3(7.5,0.42,7.5),Vector3(0,0.42,0),Color("#aaa99f"))
	for corner_x in [-3.1,3.1]:
		for corner_z in [-3.1,3.1]:
			_add_construction_box(construction,"FoundationColumn_%s_%s"%[str(corner_x),str(corner_z)],Vector3(0.32,2.7,0.32),Vector3(corner_x,1.75,corner_z),Color("#b7b8b2"))
	if stage >= 2:
		_add_construction_box(construction,"GroundFloorWalls",Vector3(7.0,2.9,6.8),Vector3(0,3.35,0),Color("#c5bca9"))
		_add_construction_box(construction,"GroundFloorFrontGlass",Vector3(4.2,1.6,0.1),Vector3(0,3.1,3.46),Color("#83b8c5"))
		_add_construction_box(construction,"FirstFloorSlab",Vector3(7.6,0.3,7.4),Vector3(0,4.95,0),Color("#a5a69e"))
	if stage >= 3:
		_add_construction_box(construction,"UpperFloorWalls",Vector3(6.8,2.8,6.6),Vector3(0,6.5,0),Color("#d4c7b1"))
		_add_construction_box(construction,"UpperFloorWindows",Vector3(4.4,1.15,0.1),Vector3(0,6.55,3.36),Color("#8fc2ce"))
		_add_construction_box(construction,"CompletedRoof",Vector3(7.6,0.45,7.4),Vector3(0,8.0,0),Color("#5a6670"))

func _refresh_farm_visuals(property_id: String) -> void:
	var existing := city_root.get_node_or_null("FarmOwnedVisuals_" + property_id)
	if existing != null:
		existing.queue_free()
	if not GameState.property_market.has(property_id) or not bool(GameState.property_market[property_id].owned):
		return
	var farm_root := Node3D.new()
	farm_root.name = "FarmOwnedVisuals_" + property_id
	var farm_positions := {"orchard_farm":Vector3(105,0,82),"livestock_farm":Vector3(115,0,94)}
	farm_root.position = farm_positions.get(property_id,Vector3(105,0,82))
	city_root.add_child(farm_root)
	var assets: Dictionary = GameState.farm_assets.get(property_id,{})
	var tree_total := mini(24,int(assets.get("olive_tree",0))+int(assets.get("fruit_tree",0)))
	for index in range(tree_total):
		var tree := Node3D.new()
		var tree_x := -10.0 + float(index % 6) * 4.0
		var tree_z := 9.0 + float(index / 6) * 4.2
		if property_id == "livestock_farm":
			tree_x = -18.0 + float(index % 6) * 2.5
			tree_z = 8.0 + float(index / 6) * 2.0
		tree.position = Vector3(tree_x,0,tree_z)
		farm_root.add_child(tree)
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.13
		trunk_mesh.bottom_radius = 0.2
		trunk_mesh.height = 1.65
		trunk.mesh = trunk_mesh
		var trunk_material := StandardMaterial3D.new()
		trunk_material.albedo_color = Color("#805b40")
		trunk.material_override = trunk_material
		trunk.position.y = 0.82
		tree.add_child(trunk)
		var crown := MeshInstance3D.new()
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 1.0
		crown_mesh.height = 1.8
		crown.mesh = crown_mesh
		var crown_material := StandardMaterial3D.new()
		crown_material.albedo_color = Color("#66834f") if index < int(assets.get("olive_tree",0)) else Color("#7d9958")
		crown.material_override = crown_material
		crown.position.y = 2.0
		tree.add_child(crown)
	if property_id == "livestock_farm":
		var barn := MeshInstance3D.new()
		var barn_mesh := BoxMesh.new()
		barn_mesh.size = Vector3(8,4.2,6)
		barn.mesh = barn_mesh
		var barn_material := StandardMaterial3D.new()
		barn_material.albedo_color = Color("#9b6747")
		barn.material_override = barn_material
		barn.position = Vector3(-6,2.1,8)
		farm_root.add_child(barn)
		var barn_roof := MeshInstance3D.new()
		var barn_roof_mesh := BoxMesh.new()
		barn_roof_mesh.size = Vector3(8.7,0.35,6.7)
		barn_roof.mesh = barn_roof_mesh
		var barn_roof_material := StandardMaterial3D.new()
		barn_roof_material.albedo_color = Color("#554a42")
		barn_roof.material_override = barn_roof_material
		barn_roof.position = Vector3(-6,4.35,8)
		farm_root.add_child(barn_roof)
		for fence_z in [8.0,20.0]:
			var fence := MeshInstance3D.new()
			var fence_mesh := BoxMesh.new()
			fence_mesh.size = Vector3(14,0.18,0.18)
			fence.mesh = fence_mesh
			var fence_material := StandardMaterial3D.new()
			fence_material.albedo_color = Color("#876548")
			fence.material_override = fence_material
			fence.position = Vector3(-5,0.85,fence_z)
			farm_root.add_child(fence)
	var animal_specs := [
		["chicken",mini(12,int(assets.get("chicken",0))),Color("#e5d7bd")],
		["goat",mini(8,int(assets.get("goat",0))),Color("#b7aa91")],
		["cow",mini(6,int(assets.get("cow",0))),Color("#e3e0d5")],
		["sheep",mini(8,int(assets.get("sheep",0))),Color("#e8e4d8")]
	]
	var animal_index := 0
	for spec in animal_specs:
		for animal_count in range(int(spec[1])):
			var animal := Node3D.new()
			animal.position = Vector3(-18.0+float(animal_index%6)*2.5,0,8.0+float(animal_index/6)*2.0)
			farm_root.add_child(animal)
			var body := MeshInstance3D.new()
			var body_mesh := CapsuleMesh.new()
			body_mesh.radius = 0.38 if str(spec[0]) != "chicken" else 0.2
			body_mesh.height = 0.95 if str(spec[0]) != "chicken" else 0.48
			body.mesh = body_mesh
			var animal_material := StandardMaterial3D.new()
			animal_material.albedo_color = spec[2]
			body.material_override = animal_material
			body.position.y = 0.48
			animal.add_child(body)
			animal_index += 1

func _create_job_sites() -> void:
	job_waypoints.clear()
	for job_id in GameState.daily_jobs:
		var job: Dictionary = GameState.daily_jobs[job_id]
		var site := Node3D.new()
		site.name = "JobSite_" + str(job_id)
		site.position = job.location
		city_root.add_child(site)
		var post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.12
		post_mesh.bottom_radius = 0.16
		post_mesh.height = 2.2
		post.mesh = post_mesh
		var post_material := StandardMaterial3D.new()
		post_material.albedo_color = Color("#6f7776")
		post.material_override = post_material
		post.position.y = 1.1
		site.add_child(post)
		var board := MeshInstance3D.new()
		var board_mesh := BoxMesh.new()
		board_mesh.size = Vector3(1.5,0.9,0.14)
		board.mesh = board_mesh
		var board_material := StandardMaterial3D.new()
		board_material.albedo_color = Color("#b99861")
		board.material_override = board_material
		board.position = Vector3(0,2.1,0)
		site.add_child(board)
		var sign := Label3D.new()
		sign.text = _t("فرصة عمل","JOB") + "\n" + _job_employer(str(job_id))
		sign.font_size = 22
		sign.outline_size = 5
		sign.outline_modulate = Color("#26333a")
		sign.position = Vector3(0,2.8,0)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate = Color("#fff0cc")
		site.add_child(sign)
		_create_job_site_work_prop(site,str(job_id))
		var waypoint := Node3D.new()
		waypoint.name = "ActiveJobWaypoint"
		waypoint.position.y = 0.2
		waypoint.visible = str(job_id) == GameState.accepted_job_id
		site.add_child(waypoint)
		var ring := MeshInstance3D.new()
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.72
		ring_mesh.outer_radius = 0.9
		ring.mesh = ring_mesh
		var ring_material := StandardMaterial3D.new()
		ring_material.albedo_color = Color("#e6bd69")
		ring_material.emission_enabled = true
		ring_material.emission = Color("#e6bd69")
		ring_material.emission_energy_multiplier = 1.4
		ring.material_override = ring_material
		waypoint.add_child(ring)
		var arrow := MeshInstance3D.new()
		var arrow_mesh := CylinderMesh.new()
		arrow_mesh.top_radius = 0.0
		arrow_mesh.bottom_radius = 0.32
		arrow_mesh.height = 0.8
		arrow.mesh = arrow_mesh
		arrow.position.y = 1.35
		arrow.material_override = ring_material
		waypoint.add_child(arrow)
		job_waypoints[str(job_id)] = waypoint

func _create_job_site_work_prop(site: Node3D, job_id: String) -> void:
	var prop := Node3D.new()
	prop.name = "WorkProp"
	prop.position = Vector3(1.45,0,1.0)
	site.add_child(prop)
	match job_id:
		"shop_assistant":
			_job_prop_box(prop,"StockCrate",Vector3(0.9,0.65,0.7),Vector3.ZERO,Color("#9a704a"))
			_job_prop_box(prop,"StockBox",Vector3(0.65,0.48,0.55),Vector3(0.12,0.55,-0.05),Color("#c59b65"))
		"construction":
			for i in range(3):
				_job_prop_box(prop,"ConcreteBlock_%d" % i,Vector3(0.85,0.55,0.55),Vector3(float(i)*0.58,0.28,0),Color("#929a9a"))
		"courier":
			_job_prop_box(prop,"ParcelLarge",Vector3(0.85,0.7,0.75),Vector3.ZERO,Color("#b68b58"))
			_job_prop_box(prop,"ParcelSmall",Vector3(0.52,0.42,0.5),Vector3(0.18,0.55,-0.08),Color("#d0ae7c"))
		"farmhand":
			for i in range(3):
				_job_prop_cylinder(prop,"Crop_%d" % i,0.16,0.85,Vector3(float(i)*0.48,0.42,0),Color("#658d4e"))
		"waiter":
			_job_prop_box(prop,"ServiceTable",Vector3(1.1,0.12,0.8),Vector3(0,0.82,0),Color("#76543d"))
			_job_prop_cylinder(prop,"ServingPlate",0.24,0.045,Vector3(0,0.92,0),Color("#e6e1d3"))
		"warehouse":
			_job_prop_box(prop,"WarehouseCrateA",Vector3(0.9,0.75,0.8),Vector3.ZERO,Color("#9b744c"))
			_job_prop_box(prop,"WarehouseCrateB",Vector3(0.72,0.62,0.7),Vector3(0.16,0.68,-0.12),Color("#b48b5d"))
		"campus_assistant":
			_job_prop_box(prop,"CampusDesk",Vector3(1.2,0.12,0.65),Vector3(0,0.78,0),Color("#795d46"))
			_job_prop_box(prop,"CampusBook",Vector3(0.42,0.12,0.3),Vector3(-0.2,0.9,0),Color("#567b9b"))
		"event_staff":
			_job_prop_box(prop,"EventSpeaker",Vector3(0.58,1.05,0.45),Vector3.ZERO,Color("#343b42"))
			_job_prop_cylinder(prop,"SpeakerCone",0.18,0.08,Vector3(0,0.12,0.24),Color("#d3b16d"))
		"coastal_vendor":
			_job_prop_box(prop,"MarketCounter",Vector3(1.25,0.72,0.7),Vector3(0,0.36,0),Color("#8b6446"))
			_job_prop_box(prop,"MarketCanopy",Vector3(1.45,0.12,0.9),Vector3(0,1.15,0),Color("#d4a35f"))

func _job_prop_box(parent: Node3D, node_name: String, dimensions: Vector3, at: Vector3, tint: Color) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_instance.mesh = mesh
	mesh_instance.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.82
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh_instance)

func _job_prop_cylinder(parent: Node3D, node_name: String, radius: float, height: float, at: Vector3, tint: Color) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.12
	mesh.height = height
	mesh_instance.mesh = mesh
	mesh_instance.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.78
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh_instance)

func _refresh_job_waypoints() -> void:
	for job_id in job_waypoints:
		var waypoint := job_waypoints[job_id] as Node3D
		if waypoint != null:
			waypoint.visible = str(job_id) == GameState.accepted_job_id

func _create_city_life() -> void:
	var city_life := Node3D.new()
	city_life.name = "CityLifeAndTraffic"
	city_life.set_script(CITY_LIFE_SCRIPT)
	city_root.add_child(city_life)
	var pedestrians := Node3D.new()
	pedestrians.name = "PedestrianPopulation"
	pedestrians.set_script(PEDESTRIAN_SCRIPT)
	city_root.add_child(pedestrians)

func _create_business_buildings() -> void:
	var builder_script = preload("res://scripts/city_asset_builder.gd")
	var builder = builder_script.new()
	var localized_data: Dictionary = BUSINESS_DATA.duplicate(true)
	for business_id in localized_data:
		localized_data[business_id].title = _business_name(str(business_id))
	builder.build_businesses(city_root, GameState, localized_data)

func _create_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "HUD"
	add_child(hud_layer)
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	root.theme = _create_ui_theme()
	hud_root = root
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if GameState.language == "ar" else Control.LAYOUT_DIRECTION_LTR
	hud_layer.add_child(root)

	# A single dashboard header keeps the financial overview visually grouped.
	var top := PanelContainer.new()
	top.name = "ExecutiveHeader"
	top.anchor_left = 0.0
	top.anchor_right = 1.0
	top.offset_left = 14
	top.offset_right = -14
	top.offset_top = 12
	top.offset_bottom = 112 if get_viewport().get_visible_rect().size.x >= 720.0 else 150
	root.add_child(top)
	var header_layout := BoxContainer.new()
	header_layout.add_theme_constant_override("separation", 18)
	if get_viewport().get_visible_rect().size.x < 720.0:
		header_layout.alignment = BoxContainer.ALIGNMENT_CENTER
		header_layout.add_theme_constant_override("separation", 5)
		header_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		header_layout.vertical = true
	top.add_child(header_layout)

	var brand_column := VBoxContainer.new()
	brand_column.custom_minimum_size = Vector2(190, 0)
	if get_viewport().get_visible_rect().size.x < 720.0:
		brand_column.custom_minimum_size = Vector2.ZERO
	brand_column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header_layout.add_child(brand_column)
	var title := Label.new()
	title.text = "ROSY EMPIRE"
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color("#f1d7a4"))
	brand_column.add_child(title)
	status_label = Label.new()
	status_label.name = "StatusLabel"
	status_label.text = _t("إدارة إمبراطوريتك تبدأ من هنا", "Build your business empire")
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 12)
	brand_column.add_child(status_label)

	var metrics_column := VBoxContainer.new()
	metrics_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics_column.alignment = BoxContainer.ALIGNMENT_CENTER
	header_layout.add_child(metrics_column)
	stats_label = Label.new()
	stats_label.name = "StatsLabel"
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_label.add_theme_font_size_override("font_size", 15 if get_viewport().get_visible_rect().size.x >= 720.0 else 12)
	metrics_column.add_child(stats_label)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END if get_viewport().get_visible_rect().size.x >= 720.0 else BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 6)
	header_layout.add_child(actions)
	var currency_button := Button.new()
	currency_button.name = "CurrencyButton"
	currency_button.text = _t("USD / EUR", "USD / EUR")
	currency_button.custom_minimum_size = Vector2(92, 42)
	currency_button.pressed.connect(_toggle_currency)
	actions.add_child(currency_button)
	language_button = Button.new()
	language_button.name = "LanguageButton"
	language_button.custom_minimum_size = Vector2(82, 42)
	language_button.pressed.connect(_toggle_language)
	actions.add_child(language_button)
	_update_language_button()

	# Scrollable navigation prevents the five sections from colliding on phones.
	var tab_scroll := ScrollContainer.new()
	tab_scroll.name = "SectionNavigation"
	tab_scroll.anchor_left = 0.0
	tab_scroll.anchor_right = 1.0
	tab_scroll.offset_left = 14
	tab_scroll.offset_right = -14
	tab_scroll.offset_top = 122 if get_viewport().get_visible_rect().size.x >= 720.0 else 158
	tab_scroll.offset_bottom = 178 if get_viewport().get_visible_rect().size.x >= 720.0 else 212
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(tab_scroll)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 7)
	tab_scroll.add_child(tabs)
	tab_buttons.clear()
	var tab_ids := ["jobs", "properties", "businesses", "districts", "staff", "companies", "farms", "investments", "missions", "finance", "settings"]
	var tab_labels := [_t("العمل اليومي", "Daily Work"), _t("العقارات", "Properties"), _t("الأعمال", "Businesses"), _t("الأحياء", "Districts"), _t("الموظفون", "Staff"), _t("الشركات", "Companies"), _t("المزارع", "Farms"), _t("الاستثمارات", "Investments"), _t("المهام", "Missions"), _t("المالية", "Finance"), _t("الإعدادات", "Settings")]
	for i in range(tab_ids.size()):
		var button := Button.new()
		button.name = "Tab_" + tab_ids[i]
		button.text = tab_labels[i]
		button.custom_minimum_size = Vector2(112, 46)
		button.toggle_mode = true
		button.button_pressed = tab_ids[i] == active_tab
		button.pressed.connect(_open_tab.bind(tab_ids[i]))
		tabs.add_child(button)
		tab_buttons[tab_ids[i]] = button

	var panel := PanelContainer.new()
	panel.name = "ManagementPanel"
	management_panel = panel
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.x < 900.0:
		panel.anchor_left = 0.02
		panel.anchor_right = 0.98
		panel.anchor_top = 0.64 if viewport_size.x >= 720.0 else 0.57
		panel.anchor_bottom = 0.98
	else:
		panel.anchor_left = 1.0
		panel.anchor_right = 1.0
		panel.anchor_top = 0.0
		panel.anchor_bottom = 1.0
		panel.offset_left = -360
		panel.offset_right = -14
		panel.offset_top = 190
		panel.offset_bottom = -14
	root.add_child(panel)
	# On phones, show the active Daily Work section immediately.
	panel.visible = viewport_size.x < 900.0
	var management_toggle := Button.new()
	management_toggle.name = "ManagementToggle"
	management_toggle.text = _t("القائمة","MENU")
	management_toggle.anchor_left = 1.0
	management_toggle.anchor_right = 1.0
	management_toggle.offset_left = -112
	management_toggle.offset_right = -14
	management_toggle.offset_top = 220
	management_toggle.offset_bottom = 266
	management_toggle.pressed.connect(func() -> void:
		panel.visible = not panel.visible
		management_toggle.text = _t("إخفاء القائمة", "HIDE MENU") if panel.visible else _t("القائمة", "MENU")
	)
	root.add_child(management_toggle)
	var scroll := ScrollContainer.new()
	scroll.name = "ManagementScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	business_panel = VBoxContainer.new()
	business_panel.name = "ManagementContent"
	business_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL if GameState.language == "ar" else Control.LAYOUT_DIRECTION_LTR
	business_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	business_panel.add_theme_constant_override("separation", 10)
	scroll.add_child(business_panel)

	var notice_panel_local := PanelContainer.new()
	notice_panel_local.name = "SystemNotice"
	notice_panel_local.anchor_left = 0.5
	notice_panel_local.anchor_right = 0.5
	notice_panel_local.offset_left = -175
	notice_panel_local.offset_right = 175
	notice_panel_local.offset_top = 184
	notice_panel_local.offset_bottom = 232
	root.add_child(notice_panel_local)
	notice_label = Label.new()
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_panel_local.add_child(notice_label)
	notice_panel = notice_panel_local
	notice_panel.visible = false
	_apply_hud_layout()

func _apply_hud_layout() -> void:
	if hud_root == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var width := viewport_size.x
	var height := viewport_size.y
	var compact := width < 720.0
	var use_bottom_panel := width < 900.0
	var top := hud_root.get_node_or_null("ExecutiveHeader") as Control
	var tabs := hud_root.get_node_or_null("SectionNavigation") as Control
	var panel := hud_root.get_node_or_null("ManagementPanel") as Control
	var toggle := hud_root.get_node_or_null("ManagementToggle") as Control
	var notice := hud_root.get_node_or_null("SystemNotice") as Control
	if top != null:
		top.offset_left = 12.0
		top.offset_right = -12.0
		top.offset_top = 8.0
		top.offset_bottom = 150.0 if compact else 112.0
		var header_layout := top.get_child(0) as BoxContainer
		if header_layout != null:
			header_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			header_layout.vertical = compact
			header_layout.add_theme_constant_override("separation", 5 if compact else 12)
			var brand := header_layout.get_child(0) as Control
			if brand != null:
				brand.custom_minimum_size = Vector2.ZERO if compact else Vector2(170, 0)
			var metrics := header_layout.get_child(1) as Control
			if metrics != null:
				metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var actions := header_layout.get_child(2) as BoxContainer
			if actions != null:
				actions.alignment = BoxContainer.ALIGNMENT_CENTER if compact else BoxContainer.ALIGNMENT_END
		if stats_label != null:
			stats_label.add_theme_font_size_override("font_size", 11 if compact else 14)
	if tabs != null:
		tabs.offset_left = 12.0
		tabs.offset_right = -12.0
		tabs.offset_top = 158.0 if compact else 122.0
		tabs.offset_bottom = 210.0 if compact else 176.0
	if panel != null:
		if use_bottom_panel:
			panel.anchor_left = 0.02
			panel.anchor_right = 0.98
			panel.anchor_top = 0.56 if compact else 0.62
			panel.anchor_bottom = 0.985
			panel.offset_left = 0.0
			panel.offset_right = 0.0
			panel.offset_top = 0.0
			panel.offset_bottom = 0.0
		else:
			panel.anchor_left = 1.0
			panel.anchor_right = 1.0
			panel.anchor_top = 0.0
			panel.anchor_bottom = 1.0
			panel.offset_left = -360.0
			panel.offset_right = -12.0
			panel.offset_top = 188.0
			panel.offset_bottom = -12.0
	if toggle != null:
		toggle.anchor_left = 1.0
		toggle.anchor_right = 1.0
		toggle.offset_left = -112.0
		toggle.offset_right = -12.0
		toggle.offset_top = 218.0 if not compact else 220.0
		toggle.offset_bottom = toggle.offset_top + 46.0
	if notice != null:
		notice.anchor_left = 0.5
		notice.anchor_right = 0.5
		notice.offset_left = -minf(175.0, width * 0.42)
		notice.offset_right = minf(175.0, width * 0.42)
		notice.offset_top = 184.0 if not compact else 216.0
		notice.offset_bottom = notice.offset_top + 52.0

func _create_ui_theme() -> Theme:
	var theme := Theme.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#101a24", 0.94)
	panel_style.border_color = Color("#b99861", 0.82)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(13)
	panel_style.set_content_margin_all(13)
	panel_style.shadow_color = Color(0, 0, 0, 0.34)
	panel_style.shadow_size = 9
	theme.set_stylebox("panel", "PanelContainer", panel_style)

	var button_normal := StyleBoxFlat.new()
	button_normal.bg_color = Color("#263846", 0.98)
	button_normal.border_color = Color("#657b83", 0.72)
	button_normal.set_border_width_all(1)
	button_normal.set_corner_radius_all(9)
	button_normal.set_content_margin_all(10)
	var button_hover := StyleBoxFlat.new()
	button_hover.bg_color = Color("#385263", 1.0)
	button_hover.border_color = Color("#d9b879", 0.95)
	button_hover.set_border_width_all(1)
	button_hover.set_corner_radius_all(9)
	button_hover.set_content_margin_all(10)
	var button_pressed := StyleBoxFlat.new()
	button_pressed.bg_color = Color("#87683f", 1.0)
	button_pressed.border_color = Color("#e5c88f", 1.0)
	button_pressed.set_border_width_all(1)
	button_pressed.set_corner_radius_all(9)
	button_pressed.set_content_margin_all(10)
	var button_disabled := StyleBoxFlat.new()
	button_disabled.bg_color = Color("#202a31", 0.9)
	button_disabled.border_color = Color("#3d4a50", 0.7)
	button_disabled.set_border_width_all(1)
	button_disabled.set_corner_radius_all(9)
	button_disabled.set_content_margin_all(10)
	theme.set_stylebox("normal", "Button", button_normal)
	theme.set_stylebox("hover", "Button", button_hover)
	theme.set_stylebox("pressed", "Button", button_pressed)
	theme.set_stylebox("focus", "Button", button_hover)
	theme.set_stylebox("disabled", "Button", button_disabled)
	theme.set_color("font_color", "Button", Color("#f4f0e7"))
	theme.set_color("font_hover_color", "Button", Color("#fff4d8"))
	theme.set_color("font_pressed_color", "Button", Color("#ffffff"))
	theme.set_color("font_disabled_color", "Button", Color("#899398"))
	theme.set_color("font_color", "Label", Color("#f2eee4"))
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.45))
	theme.set_constant("separation", "VBoxContainer", 9)
	theme.set_constant("separation", "HBoxContainer", 8)
	return theme

func _toggle_currency() -> void:
	GameState.set_currency("EUR" if GameState.selected_currency == "USD" else "USD")

func _toggle_language() -> void:
	GameState.set_language("en" if GameState.language == "ar" else "ar")
	get_tree().reload_current_scene()

func _update_language_button() -> void:
	if language_button != null:
		language_button.text = "English" if GameState.language == "ar" else "العربية"

func _t(arabic: String, english: String) -> String:
	return arabic if GameState.language == "ar" else english

func _open_tab(tab_name: String) -> void:
	active_tab = tab_name
	# Reveal the content panel whenever a navigation tab is selected.
	if management_panel != null:
		management_panel.visible = true
	for tab_id in tab_buttons:
		var tab_button: Button = tab_buttons[tab_id]
		tab_button.button_pressed = str(tab_id) == active_tab
	_refresh_ui()

func _refresh_ui() -> void:
	_refresh_job_waypoints()
	if stats_label == null:
		return
	var compact_stats := get_viewport().get_visible_rect().size.x < 720.0
	var stats_format := _t("السيولة: %s\nالربح الصافي/د: %s • المستوى: %d", "Cash: %s\nNet profit/min: %s • Level: %d") if compact_stats else _t("السيولة: %s   |   صافي الربح/د: %s   |   المستوى: %d", "Cash: %s   |   Net profit/min: %s   |   Level: %d")
	stats_label.text = stats_format % [
		GameState.format_money(GameState.cash_cents),
		GameState.format_money(GameState.get_total_profit_per_minute()),
		GameState.player_level
	]
	if status_label != null and GameState.job_work_active:
		status_label.text = _t("المهمة الحالية: %s • %d/%d","Current task: %s • %d/%d") % [_job_task_name(GameState.accepted_job_id,GameState.job_work_actions_completed),GameState.job_work_actions_completed + 1,GameState.job_work_actions_required]
	if business_panel == null:
		return
	for child in business_panel.get_children():
		business_panel.remove_child(child)
		child.queue_free()
	match active_tab:
		"jobs": _build_job_tab()
		"properties": _build_property_tab()
		"businesses": _build_business_tab()
		"districts": _build_district_tab()
		"staff": _build_staff_tab()
		"companies": _build_company_tab()
		"farms": _build_farm_tab()
		"investments": _build_investment_tab()
		"missions": _build_mission_tab()
		"finance": _build_finance_tab()
		"settings": _build_settings_tab()


func _build_job_tab() -> void:
	_add_panel_title(_t("بداية الحياة المهنية","Your Working Life"))
	var summary := Label.new()
	summary.text = _t("اليوم %d • صافي الثروة %s • الدين %s\nالمعيشة اليومية: سكن %s + طعام %s + مواصلات %s • الطاقة %d%%","Day %d • Net worth %s • Debt %s\nDaily living: housing %s + food %s + transport %s • Energy %d%%") % [
		GameState.day_number, GameState.format_money(GameState.get_net_worth_cents()),GameState.format_money(GameState.debt_cents),
		GameState.format_money(GameState.get_daily_housing_cost_cents()),GameState.format_money(GameState.DAILY_FOOD_CENTS),
		GameState.format_money(GameState.DAILY_TRANSPORT_CENTS),GameState.player_energy
	]
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	business_panel.add_child(summary)
	var ledger := Label.new()
	ledger.text = _t("تسوية آخر يوم • الإيرادات: %s • المصروفات: %s • الصافي: %s","Last day settlement • Income: %s • Expenses: %s • Net: %s") % [
		GameState.format_money(GameState.last_day_income_cents),GameState.format_money(GameState.last_day_expenses_cents),GameState.format_money(GameState.last_day_net_cents)
	]
	ledger.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	business_panel.add_child(ledger)
	if GameState.debt_cents > 0 and GameState.cash_cents > 0:
		var debt_amount := SpinBox.new()
		debt_amount.min_value = 1
		debt_amount.max_value = mini(GameState.debt_cents,GameState.cash_cents)
		debt_amount.step = 100
		debt_amount.value = mini(GameState.debt_cents,GameState.cash_cents)
		debt_amount.prefix = _t("سداد الدين: ","Repay debt: ")
		business_panel.add_child(debt_amount)
		var repay := Button.new()
		repay.text = _t("تسديد المبلغ المحدد","Pay selected amount")
		repay.pressed.connect(_repay_debt.bind(debt_amount))
		business_panel.add_child(repay)
	if GameState.accepted_job_id.is_empty():
		var intro := Label.new()
		intro.text = _t("ابدأ دون رأس مال. اختر عملاً متاحاً، اذهب إلى موقع صاحب العمل، ثم اضغط زر USE عند الوصول لاستلام أجرك.","Start with no capital. Accept a listed job, walk to the employer, then press USE nearby to collect your wage.")
		intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		business_panel.add_child(intro)
	else:
		var active_job: Dictionary = GameState.daily_jobs.get(GameState.accepted_job_id, {})
		var active_label := Label.new()
		active_label.text = _t("العمل الحالي: %s — %s. الخطوة المطلوبة: %s (%d/%d)","Active job: %s — %s. Next task: %s (%d/%d)") % [_job_title(GameState.accepted_job_id),_job_employer(GameState.accepted_job_id),_job_task_name(GameState.accepted_job_id,GameState.job_work_actions_completed),GameState.job_work_actions_completed + 1,GameState.job_work_actions_required]
		active_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		active_label.add_theme_color_override("font_color", Color("#e3c58f"))
		business_panel.add_child(active_label)
	for job_id in GameState.daily_jobs:
		var job: Dictionary = GameState.daily_jobs[job_id]
		var card := VBoxContainer.new()
		var title := Label.new()
		title.text = _job_title(str(job_id)) + " • " + _job_employer(str(job_id))
		title.add_theme_font_size_override("font_size", 17)
		card.add_child(title)
		var detail := Label.new()
		detail.text = _t("الأجر اليومي: %s","Daily wage: %s") % GameState.format_money(int(job.wage))
		card.add_child(detail)
		var action := Button.new()
		if bool(job.get("completed", false)):
			action.text = _t("تم إنجاز العمل اليوم","Completed today")
			action.disabled = true
		elif str(job_id) == GameState.accepted_job_id:
			action.text = _t("تنفيذ خطوة العمل • %d/%d","Perform work task • %d/%d") % [GameState.job_work_actions_completed,GameState.job_work_actions_required] if GameState.job_work_active else _t("اذهب إلى موقع العمل وابدأ الوردية","Go to workplace and start shift")
			action.pressed.connect(_interact_with_target)
		elif not GameState.is_district_unlocked(str(job.get("district","commercial"))):
			action.text = _t("يتطلب فتح حي: ","Requires district: ") + _district_name(str(job.get("district","")))
			action.disabled = true
		elif not GameState.accepted_job_id.is_empty() or GameState.daily_job_completed:
			action.text = _t("غير متاح اليوم","Unavailable today")
			action.disabled = true
		else:
			action.text = _t("قبول العمل","Accept job")
			action.pressed.connect(_accept_daily_job.bind(str(job_id)))
		card.add_child(action)
		_add_management_card(card)
	var end_day := Button.new()
	end_day.text = _t("إنهاء اليوم واحتساب المصاريف","End day and settle living costs")
	end_day.pressed.connect(_end_day)
	business_panel.add_child(end_day)

func _build_property_tab() -> void:
	_add_panel_title(_t("سوق الأراضي والعقارات","Land & Property Market"))
	for property_id in GameState.property_market:
		var item: Dictionary = GameState.property_market[property_id]
		var card := VBoxContainer.new()
		var heading := Label.new()
		heading.text = _property_name(str(property_id)) + " • " + _t("السعر ","Price ") + GameState.format_money(int(item.price))
		heading.add_theme_font_size_override("font_size", 17)
		card.add_child(heading)
		var detail := Label.new()
		var kind_name := _t("أرض","Land") if item.kind == "land" else (_t("متجر","Shop") if item.kind == "shop" else (_t("منزل","Home") if item.kind == "home" else _t("مزرعة","Farm")))
		detail.text = kind_name + " • " + (_t("مملوك","Owned") if item.owned else _t("معروض للبيع","For sale"))
		if item.kind == "land":
			detail.text += _t(" • مرحلة البناء %d/3"," • Construction stage %d/3") % int(item.stage)
		if int(item.rent) > 0:
			detail.text += _t(" • الإيجار اليومي الصافي "," • Effective daily rent ") + GameState.format_money(GameState.get_property_daily_rental_income_cents(str(property_id)))
		if bool(item.owned):
			detail.text += _t(" • صيانة يومية "," • Daily maintenance ") + GameState.format_money(GameState.get_property_daily_maintenance_cents(str(property_id)))
			if item.kind != "land" and item.kind != "farm":
				detail.text += _t(" • مستوى التجديد %d/3"," • Renovation level %d/3") % int(item.stage)
		card.add_child(detail)
		if not bool(item.owned):
			var buy := Button.new()
			buy.text = _t("شراء العقار","Purchase property")
			buy.disabled = not GameState.is_district_unlocked(str(item.district)) or GameState.cash_cents < int(item.price) or not _is_near_property(str(property_id))
			buy.pressed.connect(_purchase_property.bind(str(property_id)))
			card.add_child(buy)
		else:
			if item.kind == "land" and int(item.stage) < 3:
				var build := Button.new()
				build.text = _t("تنفيذ مرحلة البناء التالية","Build next construction stage")
				build.disabled = not _is_near_property(str(property_id))
				build.pressed.connect(_develop_property.bind(str(property_id)))
				card.add_child(build)
			if item.kind not in ["land","farm"] and str(item.get("company_id","")).is_empty():
				if int(item.stage) < 3:
					var renovate := Button.new()
					var renovation_cost := int(round(float(item.price) * (0.10 + float(int(item.stage)) * 0.07)))
					renovate.text = _t("تجديد العقار • ","Renovate property • ") + GameState.format_money(renovation_cost)
					renovate.disabled = not _is_near_property(str(property_id)) or GameState.cash_cents < renovation_cost
					renovate.pressed.connect(_renovate_property.bind(str(property_id)))
					card.add_child(renovate)
				var rent_amount := SpinBox.new()
				rent_amount.min_value = 0
				rent_amount.max_value = 50000
				rent_amount.step = 100
				rent_amount.value = int(item.rent) if int(item.rent) > 0 else 1500
				rent_amount.prefix = _t("الإيجار اليومي: ","Daily rent: ")
				card.add_child(rent_amount)
				var rent := Button.new()
				rent.text = _t("تحديث الإيجار","Update rent") if int(item.rent) > 0 else _t("عرض العقار للإيجار","List property for rent")
				rent.pressed.connect(_set_property_rent.bind(str(property_id),rent_amount))
				card.add_child(rent)
				if int(item.rent) > 0:
					var withdraw := Button.new()
					withdraw.text = _t("إيقاف التأجير","Withdraw rental listing")
					withdraw.pressed.connect(_set_property_rent.bind(str(property_id),null))
					card.add_child(withdraw)
			if str(item.company_id).is_empty() and item.kind in ["land","shop"]:
				var company_name := LineEdit.new()
				company_name.placeholder_text = _t("اسم الشركة","Company name")
				card.add_child(company_name)
				var brand_name := LineEdit.new()
				brand_name.placeholder_text = _t("اسم العلامة التجارية","Brand name")
				card.add_child(brand_name)
				var activity_option := OptionButton.new()
				var activity_ids := ["retail","cafe","restaurant","services","logistics","workshop"]
				var activity_labels := [_t("تجارة التجزئة","Retail"),_t("مقهى","Cafe"),_t("مطعم","Restaurant"),_t("خدمات","Services"),_t("خدمات لوجستية","Logistics"),_t("ورشة إنتاج","Workshop")]
				for activity_index in range(activity_ids.size()):
					activity_option.add_item(activity_labels[activity_index])
					activity_option.set_item_metadata(activity_index,activity_ids[activity_index])
				card.add_child(activity_option)
				var create := Button.new()
				create.text = _t("تأسيس شركة في هذا العقار","Establish company here")
				create.pressed.connect(_establish_company.bind(str(property_id),company_name,brand_name,activity_option))
				card.add_child(create)
			if str(item.company_id).is_empty():
				var sell := Button.new()
				sell.text = _t("عرض العقار للبيع","Sell property")
				sell.disabled = GameState.farm_assets.has(property_id) and not GameState.farm_assets[property_id].is_empty()
				sell.pressed.connect(_sell_property.bind(str(property_id)))
				card.add_child(sell)
		_add_management_card(card)

func _build_company_tab() -> void:
	_add_panel_title(_t("الشركات والعلامات التجارية","Companies & Brands"))
	if GameState.companies.is_empty():
		var empty := Label.new()
		empty.text = _t("لا تملك شركات بعد. اشترِ متجراً أو أرضاً وابدأ بتأسيس شركتك.","No companies yet. Buy a shop or plot and establish your first company.")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		business_panel.add_child(empty)
	for company_id in GameState.companies:
		var company: Dictionary = GameState.companies[company_id]
		var card := VBoxContainer.new()
		var heading := Label.new()
		heading.text = str(company.name) + "  •  " + str(company.brand) + "  •  " + _t("المستوى ","Level ") + str(company.get("level",1))
		heading.add_theme_font_size_override("font_size", 18)
		card.add_child(heading)
		var detail := Label.new()
		var operations: Dictionary = GameState.get_company_operations(str(company_id))
		detail.text = _t("النشاط: %s • الموظفون: %d\nمخزون متاح: %d وحدة • طلب متوقع: %d وحدة/يوم\nالمبيعات السابقة: %d وحدة • حالات نفاد المخزون: %d\nالإيراد اليومي المتوقع: %s • المصاريف مع تكلفة البضاعة: %s • صافي الربح: %s","Activity: %s • Employees: %d\nAvailable stock: %d units • Forecast demand: %d units/day\nPrevious sales: %d units • Stockout days: %d\nForecast daily revenue: %s • Expenses including goods cost: %s • Net profit: %s") % [
			str(company.activity),int(company.employees),int(operations.get("inventory",0)),GameState.get_company_daily_demand(str(company_id)),int(operations.get("last_units_sold",0)),int(operations.get("stockouts",0)),
			GameState.format_money(GameState.get_company_revenue_per_day(str(company_id))),GameState.format_money(GameState.get_company_expenses_per_day(str(company_id))),GameState.format_money(GameState.get_company_profit_per_day(str(company_id)))
		]
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(detail)
		var roster: Array = GameState.company_staff.get(company_id,[])
		var profiles: Array = GameState.company_employee_profiles.get(company_id,[])
		for employee_index in range(roster.size()):
			var role_id := str(roster[employee_index])
			var role: Dictionary = GameState.company_roles.get(role_id,{})
			var profile: Dictionary = profiles[employee_index] if employee_index < profiles.size() else {}
			var row := HBoxContainer.new()
			var label := Label.new()
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.text = str(profile.get("name",_company_role_name(role_id))) + " • " + _company_role_name(role_id) + " • " + _t("خبرة ","Exp. ") + str(profile.get("experience",0)) + _t(" • إنتاجية "," • Productivity ") + str(roundf(float(profile.get("productivity",1.0))*100.0)) + "% • " + GameState.format_money(int(profile.get("daily_salary",role.get("daily_salary",0)))) + _t(" / يوم"," / day")
			row.add_child(label)
			var dismiss := Button.new()
			dismiss.text = _t("إنهاء الخدمة","Dismiss")
			dismiss.pressed.connect(_fire_company_employee.bind(str(company_id),employee_index))
			row.add_child(dismiss)
			card.add_child(row)
		var hiring_title := Label.new()
		hiring_title.text = _t("سوق توظيف المدينة • المرشحون المتاحون","City employment market • Available applicants")
		card.add_child(hiring_title)
		for applicant in GameState.employment_market:
			var applicant_role := str(applicant.get("role_id","worker"))
			var hire := Button.new()
			hire.text = str(applicant.get("name","Applicant")) + " • " + _company_role_name(applicant_role) + _t(" • خبرة "," • Exp. ") + str(applicant.get("experience",0)) + _t(" • إنتاجية "," • Productivity ") + str(roundf(float(applicant.get("productivity",1.0))*100.0)) + "% • " + _t("رسم توظيف ","Recruitment ") + GameState.format_money(int(applicant.get("hire_cost",0))) + _t(" • راتب يومي "," • Daily salary ") + GameState.format_money(int(applicant.get("daily_salary",0)))
			hire.disabled = (applicant_role == "manager" and roster.has("manager")) or GameState.cash_cents < int(applicant.get("hire_cost",0))
			hire.pressed.connect(_hire_company_applicant.bind(str(company_id),str(applicant.get("applicant_id",""))))
			card.add_child(hire)
		var restock := Button.new()
		restock.text = _t("توريد 20 وحدة • التكلفة ","Restock 20 units • Cost ") + GameState.format_money(int(operations.get("unit_cost",0)) * 20)
		restock.disabled = GameState.cash_cents < int(operations.get("unit_cost",0)) * 20 or int(operations.get("inventory",0)) + 20 > 100 + int(company.get("level",1)) * 50
		restock.pressed.connect(_restock_company.bind(str(company_id),20))
		card.add_child(restock)
		var supplier_title := Label.new()
		supplier_title.text = _t("عروض الموردين • سعر أقل مقابل انتظار أطول","Supplier offers • lower price for longer lead time")
		card.add_child(supplier_title)
		for offer in GameState.get_supplier_offers(str(company_id)):
			var supplier_order := Button.new()
			var minimum_units := int(offer.get("minimum",10))
			supplier_order.text = str(offer.get("name","Supplier")) + " • " + _t("الحد الأدنى ","Min. ") + str(minimum_units) + _t(" وحدة • "," units • ") + GameState.format_money(minimum_units * int(offer.get("unit_price",0))) + " • " + str(offer.get("lead_days",1)) + _t(" يوم توصيل"," day(s) delivery")
			supplier_order.disabled = GameState.cash_cents < minimum_units * int(offer.get("unit_price",0)) or int(operations.get("inventory",0)) + GameState.get_company_pending_supply_units(str(company_id)) + minimum_units > 100 + int(company.get("level",1)) * 50
			supplier_order.pressed.connect(_order_company_supply.bind(str(company_id),str(offer.get("id","")),minimum_units))
			card.add_child(supplier_order)
		var branch_title := Label.new()
		branch_title.text = _t("الفروع والمستودعات • مخزون منفصل لكل موقع","Branches & warehouses • independent stock by location")
		card.add_child(branch_title)
		for branch in GameState.get_company_branches(str(company_id)):
			var branch_label := Label.new()
			branch_label.text = str(branch.get("name","Branch")) + " • " + str(branch.get("district","")) + " • " + _t("المخزون ","Stock ") + str(branch.get("inventory",0)) + "/" + str(branch.get("capacity",0)) + " • " + _t("المبيعات السابقة ","Last sales ") + str(branch.get("last_units_sold",0)) + " • " + _t("السمعة ","Reputation ") + str(branch.get("reputation",50))
			branch_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(branch_label)
		var branch_actions := HBoxContainer.new()
		var district_picker := OptionButton.new()
		for district_id in GameState.districts:
			if GameState.is_district_unlocked(str(district_id)):
				district_picker.add_item(_district_name(str(district_id)))
				district_picker.set_item_metadata(district_picker.item_count-1,str(district_id))
		branch_actions.add_child(district_picker)
		var create_branch := Button.new()
		create_branch.text = _t("افتتاح فرع • 45,000","Open branch • 45,000")
		create_branch.disabled = GameState.cash_cents < 45000 or GameState.get_company_branches(str(company_id)).size() >= 8
		create_branch.pressed.connect(_create_company_branch.bind(str(company_id),district_picker))
		branch_actions.add_child(create_branch)
		card.add_child(branch_actions)
		var warehouse_actions := HBoxContainer.new()
		var warehouse_button := Button.new()
		warehouse_button.text = _t("شراء مستودع • 80,000","Buy warehouse • 80,000")
		warehouse_button.disabled = GameState.cash_cents < 80000 or GameState.get_company_warehouses(str(company_id)).size() >= 5
		warehouse_button.pressed.connect(_purchase_company_warehouse.bind(str(company_id)))
		warehouse_actions.add_child(warehouse_button)
		var warehouses := GameState.get_company_warehouses(str(company_id))
		if not warehouses.is_empty():
			var warehouse: Dictionary = warehouses[0]
			var warehouse_label := Label.new()
			warehouse_label.text = str(warehouse.get("name","Warehouse")) + " • " + _t("مخزون ","Stock ") + str(warehouse.get("inventory",0)) + "/" + str(warehouse.get("capacity",0)) + " • " + _t("صيانة يومية ","Daily upkeep ") + GameState.format_money(int(warehouse.get("daily_maintenance",0)))
			warehouse_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(warehouse_label)
			var main_branches := GameState.get_company_branches(str(company_id))
			if not main_branches.is_empty():
				var main_id := str(main_branches[0].get("branch_id","branch_1"))
				var warehouse_id := str(warehouse.get("warehouse_id","warehouse_1"))
				var to_warehouse := Button.new()
				to_warehouse.text = _t("نقل 10 وحدات من الفرع إلى المستودع","Transfer 10 units: branch → warehouse")
				to_warehouse.disabled = int(main_branches[0].get("inventory",0)) < 10 or int(warehouse.get("capacity",0))-int(warehouse.get("inventory",0))-GameState.get_pending_transfer_units(str(company_id),warehouse_id) < 10
				to_warehouse.pressed.connect(_transfer_company_inventory.bind(str(company_id),main_id,warehouse_id,10))
				card.add_child(to_warehouse)
				var from_warehouse := Button.new()
				from_warehouse.text = _t("نقل 10 وحدات من المستودع إلى الفرع","Transfer 10 units: warehouse → branch")
				from_warehouse.disabled = int(warehouse.get("inventory",0)) < 10
				from_warehouse.pressed.connect(_transfer_company_inventory.bind(str(company_id),warehouse_id,main_id,10))
				card.add_child(from_warehouse)
		card.add_child(warehouse_actions)
		var upgrade_cost := int(round(15000.0 * pow(float(int(company.get("level",1))),1.55)))
		var upgrade := Button.new()
		upgrade.text = _t("تطوير الشركة • ","Upgrade company • ") + GameState.format_money(upgrade_cost)
		upgrade.disabled = GameState.cash_cents < upgrade_cost
		upgrade.pressed.connect(_upgrade_company.bind(str(company_id)))
		card.add_child(upgrade)
		_add_management_card(card)

func _build_farm_tab() -> void:
	_add_panel_title(_t("إدارة المزارع","Farm Management"))
	var found_farm := false
	for property_id in GameState.property_market:
		var property: Dictionary = GameState.property_market[property_id]
		if property.kind != "farm" or not property.owned:
			continue
		found_farm = true
		var assets: Dictionary = GameState.farm_assets.get(property_id,{})
		var card := VBoxContainer.new()
		var heading := Label.new()
		heading.text = _property_name(str(property_id))
		heading.add_theme_font_size_override("font_size", 17)
		card.add_child(heading)
		var inventory := Label.new()
		inventory.text = _t("أشجار الزيتون: %d • الدجاج: %d • الماعز: %d • الأغنام: %d • الأبقار: %d","Olive trees: %d • Chickens: %d • Goats: %d • Sheep: %d • Cows: %d") % [
			int(assets.get("olive_tree",0)),int(assets.get("chicken",0)),int(assets.get("goat",0)),int(assets.get("sheep",0)),int(assets.get("cow",0))
		]
		card.add_child(inventory)
		var trees := Button.new()
		trees.text = _t("شراء شجرة زيتون","Buy olive tree")
		trees.pressed.connect(_buy_farm_asset.bind(str(property_id),"olive_tree"))
		card.add_child(trees)
		var chickens := Button.new()
		chickens.text = _t("شراء 3 دجاجات","Buy 3 chickens")
		chickens.pressed.connect(_buy_farm_asset.bind(str(property_id),"chicken",3))
		card.add_child(chickens)
		var goat := Button.new()
		goat.text = _t("شراء ماعز","Buy goat")
		goat.pressed.connect(_buy_farm_asset.bind(str(property_id),"goat"))
		card.add_child(goat)
		var sheep := Button.new()
		sheep.text = _t("شراء خروف","Buy sheep")
		sheep.pressed.connect(_buy_farm_asset.bind(str(property_id),"sheep"))
		card.add_child(sheep)
		var cow := Button.new()
		cow.text = _t("شراء بقرة","Buy cow")
		cow.pressed.connect(_buy_farm_asset.bind(str(property_id),"cow"))
		card.add_child(cow)
		_add_management_card(card)
	if not found_farm:
		var empty := Label.new()
		empty.text = _t("لا تملك مزرعة بعد. افتح حي الريف واشترِ مزرعة من سوق العقارات.","No farm owned. Unlock the rural district and purchase a farm from the property market.")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		business_panel.add_child(empty)

func _job_task_name(job_id: String, task_index: int) -> String:
	var task_lists := {
		"shop_assistant":[_t("ترتيب البضائع على الرفوف","Stock the shelves"),_t("تسجيل المبيعات وتجهيز المحل","Record sales and prepare the shop")],
		"construction":[_t("نقل مواد البناء","Move construction materials"),_t("تجهيز موقع العمل","Prepare the work site"),_t("تنظيف منطقة البناء","Clear the construction area")],
		"courier":[_t("استلام الطرود","Collect parcels"),_t("تسليم الشحنة للعميل","Deliver the shipment")],
		"farmhand":[_t("سقاية الأشجار والمحاصيل","Water trees and crops"),_t("جمع المحصول وتجهيزه","Harvest and pack produce")],
		"waiter":[_t("تجهيز طلبات الزبائن","Prepare customer orders"),_t("تقديم الطلبات وتنظيم الطاولات","Serve orders and reset tables")],
		"warehouse":[_t("تحميل الصناديق","Load the boxes"),_t("فرز وتجهيز الشحنة","Sort and prepare the shipment"),_t("تأكيد المخزون","Confirm inventory")],
		"campus_assistant":[_t("تنظيم الملفات الجامعية","Organize university files"),_t("مساعدة الطلاب","Assist students")],
		"event_staff":[_t("تجهيز القاعة","Prepare the venue"),_t("تنظيم دخول الزوار","Organize visitor entry"),_t("فحص التجهيزات","Check the equipment")],
		"coastal_vendor":[_t("ترتيب بضائع السوق","Arrange market goods"),_t("خدمة الزبائن","Serve customers")]
	}
	var tasks: Array = task_lists.get(job_id,[_t("تنفيذ مهمة العمل","Complete the work task")])
	return str(tasks[clampi(task_index,0,tasks.size()-1)])

func _accept_daily_job(job_id: String) -> void:
	_show_notice(_t("تم قبول العمل. اذهب إلى موقعه واضغط USE.","Job accepted. Go to the workplace and press USE.") if GameState.accept_daily_job(job_id) else _t("لا يمكن قبول هذا العمل الآن","Cannot accept this job now"))

func _end_day() -> void:
	_show_notice(_t("بدأ يوم جديد وتم احتساب المصاريف","New day started and living costs settled") if GameState.advance_day() else _t("أنهِ العمل الحالي أولاً","Complete or leave your current job first"))

func _purchase_property(property_id: String) -> void:
	if not _is_near_property(property_id):
		_show_notice(_t("اقترب من العقار لإتمام الشراء","Move closer to the property to purchase it"))
		return
	var success := GameState.purchase_property(property_id)
	if success:
		_refresh_property_asset(property_id)
		if str(GameState.property_market[property_id].kind) == "farm":
			_refresh_farm_visuals(property_id)
	_show_notice(_t("تم شراء العقار","Property purchased") if success else _t("تعذر شراء العقار","Could not purchase property"))

func _sell_property(property_id: String) -> void:
	if not _is_near_property(property_id):
		_show_notice(_t("اقترب من العقار لعرضه للبيع","Move closer to the property to sell it"))
		return
	var success := GameState.sell_property(property_id)
	if success:
		_refresh_property_asset(property_id)
		if str(GameState.property_market[property_id].kind) == "farm":
			_refresh_farm_visuals(property_id)
	_show_notice(_t("تم بيع العقار","Property sold") if success else _t("تعذر بيع العقار","Could not sell property"))

func _develop_property(property_id: String) -> void:
	if not _is_near_property(property_id):
		_show_notice(_t("اقترب من الأرض لمتابعة البناء","Move closer to the plot to continue construction"))
		return
	var success := GameState.develop_land(property_id)
	if success:
		_refresh_property_asset(property_id)
	_show_notice(_t("تم إنجاز مرحلة البناء","Construction stage completed") if success else _t("الرصيد غير كافٍ أو لا توجد مرحلة تالية","Insufficient funds or no further stage"))

func _set_property_rent(property_id: String, amount_control: SpinBox = null) -> void:
	if not _is_near_property(property_id):
		_show_notice(_t("اقترب من العقار لإدارته","Move closer to the property to manage it"))
		return
	var rent_amount := 0 if amount_control == null else int(amount_control.value)
	var success := GameState.set_property_rent(property_id,rent_amount)
	var message := _t("تم إيقاف التأجير","Rental listing withdrawn") if rent_amount == 0 else _t("تم تحديث سعر الإيجار اليومي","Daily rent updated")
	_show_notice(message if success else _t("تعذر تحديث الإيجار","Could not update rental price"))

func _establish_company(property_id: String, company_name: LineEdit, brand_name: LineEdit, activity_option: OptionButton) -> void:
	if not _is_near_property(property_id):
		_show_notice(_t("اقترب من العقار لتأسيس الشركة","Move closer to the property to establish the company"))
		return
	var activity := str(activity_option.get_item_metadata(activity_option.selected))
	var success := GameState.establish_company(property_id,company_name.text,brand_name.text,activity)
	if success:
		_refresh_property_asset(property_id)
	_show_notice(_t("تم تأسيس الشركة","Company established") if success else _t("أدخل اسم الشركة والعلامة وتأكد من ملكية العقار","Enter a company and brand name and verify property ownership"))

func _hire_company_employee(company_id: String, role_id: String = "worker") -> void:
	_show_notice(_t("تم توظيف الموظف","Employee hired") if GameState.hire_company_employee(company_id,role_id) else _t("تعذر التوظيف: تحقق من الرصيد أو عدد المديرين","Hiring failed: check funds or manager limit"))

func _hire_company_applicant(company_id: String, applicant_id: String) -> void:
	_show_notice(_t("تم توظيف المرشح وتسجيل عقده الوظيفي","Applicant hired and employment contract recorded") if GameState.hire_company_applicant(company_id,applicant_id) else _t("تعذر التوظيف: ربما تم تعيين المرشح أو لا يكفي الرصيد","Hiring failed: applicant may be taken or funds are insufficient"))

func _fire_company_employee(company_id: String, employee_index: int) -> void:
	_show_notice(_t("تم إنهاء خدمة الموظف","Employee dismissed") if GameState.fire_company_employee(company_id,employee_index) else _t("تعذر إنهاء الخدمة","Could not dismiss employee"))

func _restock_company(company_id: String, units: int = 20) -> void:
	_show_notice(_t("تم توريد المخزون إلى الشركة","Company inventory replenished") if GameState.restock_company(company_id,units) else _t("تعذر التوريد: تحقق من الرصيد أو سعة المخزون","Restock failed: check funds or inventory capacity"))

func _create_company_branch(company_id: String, district_picker: OptionButton) -> void:
	var district := str(district_picker.get_item_metadata(district_picker.selected)) if district_picker.item_count > 0 else "commercial"
	var branch_name := "Branch %d" % (GameState.get_company_branches(company_id).size()+1)
	_show_notice(_t("تم افتتاح الفرع الجديد","New branch opened") if GameState.create_company_branch(company_id,branch_name,district) else _t("تعذر افتتاح الفرع: تحقق من الرصيد والحي","Branch opening failed: check funds and district"))

func _purchase_company_warehouse(company_id: String) -> void:
	var warehouse_name := "Warehouse %d" % (GameState.get_company_warehouses(company_id).size()+1)
	_show_notice(_t("تم شراء المستودع","Warehouse purchased") if GameState.purchase_company_warehouse(company_id,warehouse_name) else _t("تعذر شراء المستودع","Warehouse purchase failed"))

func _transfer_company_inventory(company_id: String, from_node_id: String, to_node_id: String, units: int) -> void:
	_show_notice(_t("تم إرسال شحنة المخزون وتخصيص كلفة النقل","Inventory shipment dispatched and transport fee charged") if GameState.place_inventory_transfer(company_id,from_node_id,to_node_id,units) else _t("تعذر نقل المخزون: تحقق من الكمية والسعة والرصيد","Transfer failed: check stock, capacity and cash"))

func _order_company_supply(company_id: String, supplier_id: String, units: int) -> void:
	var success := GameState.place_supplier_order(company_id,supplier_id,units)
	_show_notice(_t("تم تأكيد طلب التوريد. سيصل وفق مهلة المورد.","Supply order confirmed. Delivery is scheduled according to supplier lead time.") if success else _t("تعذر تأكيد الطلب: تحقق من الرصيد أو سعة المخزون أو الحد الأدنى.","Order failed: check funds, stock capacity and supplier minimum."))

func _upgrade_company(company_id: String) -> void:
	_show_notice(_t("تم تطوير الشركة وزادت قدرتها التشغيلية","Company upgraded; operating capacity increased") if GameState.upgrade_company(company_id) else _t("الرصيد غير كافٍ للتطوير","Insufficient funds for upgrade"))

func _renovate_property(property_id: String) -> void:
	if not _is_near_property(property_id):
		_show_notice(_t("اقترب من العقار لإجراء التجديد","Move closer to renovate the property"))
		return
	var success := GameState.renovate_property(property_id)
	if success:
		_refresh_property_asset(property_id)
	_show_notice(_t("تم تجديد العقار ورفع قيمته الإيجارية","Property renovated and rental value increased") if success else _t("تعذر التجديد: تحقق من الرصيد أو مستوى العقار","Renovation failed: check funds or property level"))

func _repay_debt(amount_control: SpinBox) -> void:
	var success := GameState.repay_debt(int(amount_control.value))
	_show_notice(_t("تم سداد جزء من الدين","Debt partially repaid") if success else _t("تعذر سداد الدين","Debt repayment failed"))

func _buy_farm_asset(property_id: String, asset_type: String, quantity: int = 1) -> void:
	if not _is_near_property(property_id):
		_show_notice(_t("اذهب إلى المزرعة لإدارة الحيوانات والأشجار","Visit the farm to manage animals and trees"))
		return
	var success := GameState.buy_farm_asset(property_id,asset_type,quantity)
	if success:
		_refresh_farm_visuals(property_id)
	_show_notice(_t("تم شراء مستلزمات المزرعة","Farm asset purchased") if success else _t("الرصيد غير كافٍ أو المزرعة غير مملوكة","Insufficient funds or farm not owned"))

func _is_near_property(property_id: String) -> bool:
	if camera_rig == null or city_root == null:
		return false
	var site := city_root.get_node_or_null("Property_" + property_id) as Node3D
	return site != null and camera_rig.global_position.distance_to(site.global_position) <= 22.0

func _property_name(property_id: String) -> String:
	return {
		"small_plot":_t("قطعة أرض صغيرة","Small Building Plot"),
		"corner_shop_unit":_t("متجر شاغر","Vacant Shop Unit"),
		"starter_home":_t("شقة سكنية صغيرة","Small Apartment"),
		"orchard_farm":_t("مزرعة بستان","Small Orchard Farm"),
		"residential_apartment":_t("شقة في الضواحي","Suburban Apartment"),
		"university_shop":_t("متجر قرب الجامعة","Campus Retail Unit"),
		"entertainment_venue":_t("مرفق ترفيهي","Entertainment Venue"),
		"coastal_plot":_t("أرض على الواجهة البحرية","Coastal Development Plot"),
		"residential_villa":_t("فيلا عائلية في الضواحي","Suburban Family Villa"),
		"industrial_warehouse":_t("مستودع صناعي","Industrial Warehouse"),
		"campus_cafe":_t("وحدة مقهى جامعي","University Cafe Unit"),
		"coastal_guesthouse":_t("دار ضيافة ساحلية","Coastal Guesthouse"),
		"livestock_farm":_t("مزرعة مواشٍ","Livestock Farm")
	}.get(property_id,property_id)

func _build_business_tab() -> void:
	_add_panel_title(_t("محفظة الأعمال", "Business Portfolio"))
	for business_id in GameState.businesses:
		var b: Dictionary = GameState.businesses[business_id]
		if not GameState.is_district_unlocked(str(b.district)):
			continue
		var row := VBoxContainer.new()
		var title := Label.new()
		title.text = _business_name(str(business_id)) + (_t("  •  المستوى ", "  •  Level ") + str(b.level) if b.owned else "")
		row.add_child(title)
		var detail := Label.new()
		if b.owned:
			detail.text = _t("صافي الربح: %s / دقيقة\nالإيراد: %s • المصروفات: %s\nالموظفون: %d • المدير: %s", "Net profit: %s / min\nRevenue: %s • Expenses: %s\nEmployees: %d • Manager: %s") % [
				GameState.format_money(GameState.get_business_profit_per_minute(business_id)),
				GameState.format_money(GameState.get_business_revenue_per_minute(business_id)),
				GameState.format_money(GameState.get_business_expenses_per_minute(business_id)),
				int(b.employees),
				_t("مُعيّن", "Assigned") if b.manager else _t("غير مُعيّن", "Not assigned")
			]
		else:
			detail.text = _t("تكلفة الاستحواذ: ", "Acquisition cost: ") + GameState.format_money(int(b.cost))
		row.add_child(detail)
		var action := Button.new()
		if b.owned:
			action.text = _t("ترقية • ", "Upgrade • ") + GameState.format_money(GameState.get_upgrade_cost(business_id))
			action.pressed.connect(_upgrade_business.bind(business_id))
		else:
			action.text = _t("شراء النشاط", "Acquire business")
			action.pressed.connect(_purchase_business.bind(business_id))
		row.add_child(action)
		_add_management_card(row)
		_add_separator()

func _build_district_tab() -> void:
	_add_panel_title(_t("أحياء المدينة", "City Districts"))
	for district_id in GameState.districts:
		var d: Dictionary = GameState.districts[district_id]
		var row := VBoxContainer.new()
		var label := Label.new()
		label.text = _district_name(str(district_id)) + (_t("  •  مفتوح", "  •  Open") if d.unlocked else _t("  •  مغلق", "  •  Locked"))
		row.add_child(label)
		if not d.unlocked:
			var button := Button.new()
			button.text = _t("فتح الحي • ", "Unlock district • ") + GameState.format_money(int(d.cost))
			button.pressed.connect(_unlock_district.bind(district_id))
			row.add_child(button)
		else:
			var travel := Button.new()
			travel.text = _t("الانتقال إلى الحي", "Travel to district")
			travel.pressed.connect(_travel_to_district.bind(district_id))
			row.add_child(travel)
		_add_management_card(row)
		_add_separator()

func _build_staff_tab() -> void:
	_add_panel_title(_t("إدارة الموظفين", "Staff Management"))
	for business_id in GameState.businesses:
		var b: Dictionary = GameState.businesses[business_id]
		if not b.owned:
			continue
		var card_content := VBoxContainer.new()
		var title := Label.new()
		title.text = _business_name(str(business_id)) + " • " + str(b.employees) + _t(" موظف", " employees")
		title.add_theme_font_size_override("font_size", 17)
		card_content.add_child(title)
		var roster: Array = GameState.employees_by_business.get(business_id, [])
		if roster.is_empty():
			var empty_label := Label.new()
			empty_label.text = _t("لا يوجد موظفون معينون حالياً", "No employees assigned yet")
			empty_label.add_theme_color_override("font_color", Color("#aab7bb"))
			card_content.add_child(empty_label)
		for employee_index in range(roster.size()):
			var current_role_id := str(roster[employee_index])
			var current_role: Dictionary = GameState.employee_roles.get(current_role_id, {})
			var employee_row := HBoxContainer.new()
			var employee_label := Label.new()
			employee_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			employee_label.text = _role_name(current_role_id) + " • " + GameState.format_money(int(current_role.get("salary", 0))) + _t(" / دقيقة", " / min")
			employee_row.add_child(employee_label)
			var dismiss := Button.new()
			dismiss.text = _t("إنهاء الخدمة", "Dismiss")
			dismiss.pressed.connect(_fire_employee.bind(business_id, employee_index))
			employee_row.add_child(dismiss)
			card_content.add_child(employee_row)
		var hiring_title := Label.new()
		hiring_title.text = _t("إضافة إلى الفريق", "Expand the team")
		hiring_title.add_theme_color_override("font_color", Color("#d9bd88"))
		card_content.add_child(hiring_title)
		for role_id in GameState.employee_roles:
			var role: Dictionary = GameState.employee_roles[role_id]
			var hire := Button.new()
			hire.text = _t("تعيين ", "Hire ") + _role_name(str(role_id)) + " • " + GameState.format_money(int(role.hire_cost))
			hire.pressed.connect(_hire_employee.bind(business_id, role_id))
			card_content.add_child(hire)
		if not b.manager:
			var manager := Button.new()
			manager.text = _t("تعيين مدير • ", "Hire manager • ") + GameState.format_money(180000)
			manager.pressed.connect(_hire_manager.bind(business_id))
			card_content.add_child(manager)
		else:
			var manager_row := HBoxContainer.new()
			var manager_label := Label.new()
			manager_label.text = _t("المدير • راتب ", "Manager • Salary ") + GameState.format_money(12000) + _t(" / دقيقة", " / min")
			manager_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			manager_row.add_child(manager_label)
			var dismiss_manager := Button.new()
			dismiss_manager.text = _t("إنهاء التعاقد", "Terminate contract")
			dismiss_manager.pressed.connect(_fire_manager.bind(business_id))
			manager_row.add_child(dismiss_manager)
			card_content.add_child(manager_row)
		_add_management_card(card_content)

func _build_investment_tab() -> void:
	_add_panel_title(_t("محفظة الاستثمارات", "Investment Portfolio"))
	for investment_id in GameState.investments:
		var item: Dictionary = GameState.investments[investment_id]
		var card_content := VBoxContainer.new()
		var heading := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = _investment_name(str(investment_id))
		label.add_theme_font_size_override("font_size", 17)
		heading.add_child(label)
		var shares := Label.new()
		shares.text = str(item.shares) + _t(" حصة", " shares")
		shares.add_theme_color_override("font_color", Color("#d9bd88"))
		heading.add_child(shares)
		card_content.add_child(heading)
		var price := Label.new()
		price.text = _t("سعر الحصة الحالية: ", "Current share price: ") + GameState.format_money(int(item.price))
		price.add_theme_color_override("font_color", Color("#aab7bb"))
		card_content.add_child(price)
		var buy := Button.new()
		buy.text = _t("شراء حصة • ", "Buy share • ") + GameState.format_money(int(item.price))
		buy.pressed.connect(_buy_share.bind(investment_id))
		card_content.add_child(buy)
		_add_management_card(card_content)

func _build_mission_tab() -> void:
	_add_panel_title(_t("المهام والمكافآت", "Missions & Rewards"))
	for mission_id in GameState.missions:
		var mission: Dictionary = GameState.missions[mission_id]
		var ready_to_claim := GameState._mission_condition(str(mission_id)) and not bool(mission.completed)
		var card_content := VBoxContainer.new()
		var heading := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = _mission_title(str(mission_id))
		label.add_theme_font_size_override("font_size", 17)
		heading.add_child(label)
		var progress := Label.new()
		progress.text = _t("جاهزة", "Ready") if ready_to_claim else (_t("مكتملة", "Completed") if mission.completed else _t("قيد التقدم", "In progress"))
		progress.add_theme_color_override("font_color", Color("#d9bd88") if ready_to_claim else (Color("#8fc49b") if mission.completed else Color("#aab7bb")))
		heading.add_child(progress)
		card_content.add_child(heading)
		var description := Label.new()
		description.text = _mission_description(str(mission_id))
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card_content.add_child(description)
		var reward := Label.new()
		reward.text = _t("المكافأة: ", "Reward: ") + GameState.format_money(int(mission.reward))
		reward.add_theme_color_override("font_color", Color("#d9bd88"))
		card_content.add_child(reward)
		var claim := Button.new()
		claim.text = _t("استلام المكافأة", "Claim reward") if ready_to_claim else (_t("تم استلامها", "Claimed") if mission.completed else _t("لم تكتمل المتطلبات", "Requirements not met"))
		claim.disabled = not ready_to_claim
		claim.pressed.connect(_claim_mission.bind(mission_id))
		card_content.add_child(claim)
		_add_management_card(card_content)



func _build_finance_tab() -> void:
	_add_panel_title(_t("المركز المالي","Financial Dashboard"))
	var overview := Label.new()
	overview.text = _t("السيولة الحالية: %s\nإجمالي الدين: %s\nصافي الثروة التقديري: %s\nصافي الربح التشغيلي/دقيقة: %s","Available cash: %s\nTotal debt: %s\nEstimated net worth: %s\nOperating net profit/minute: %s") % [GameState.format_money(GameState.cash_cents),GameState.format_money(GameState.debt_cents),GameState.format_money(GameState.get_net_worth_cents()),GameState.format_money(GameState.get_total_profit_per_minute())]
	overview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	business_panel.add_child(overview)
	var divider := HSeparator.new()
	business_panel.add_child(divider)
	var statement_title := Label.new()
	statement_title.text = _t("آخر تسوية يومية","Last daily settlement")
	statement_title.add_theme_font_size_override("font_size",19)
	business_panel.add_child(statement_title)
	var breakdown: Dictionary = GameState.last_day_breakdown
	if breakdown.is_empty():
		var empty := Label.new()
		empty.text = _t("لا توجد تسوية يومية مسجلة بعد. أكمل يوم عمل أو تقدّم إلى اليوم التالي لعرض كشف الحساب.","No daily settlement recorded yet. Complete a workday or advance to the next day to generate a statement.")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		business_panel.add_child(empty)
	else:
		var income_title := Label.new()
		income_title.text = _t("الإيرادات","Income")
		business_panel.add_child(income_title)
		_add_finance_line(_t("إيجارات العقارات","Property rent"),int(breakdown.get("rental_income",0)))
		_add_finance_line(_t("مبيعات الشركات والفروع","Company and branch sales"),int(breakdown.get("company_revenue",0)))
		_add_finance_line(_t("إيرادات المزارع","Farm revenue"),int(breakdown.get("farm_revenue",0)))
		_add_finance_line(_t("إجمالي الإيرادات","Total income"),int(breakdown.get("daily_income",0)),true)
		var expenses_title := Label.new()
		expenses_title.text = _t("المصروفات","Expenses")
		business_panel.add_child(expenses_title)
		_add_finance_line(_t("صيانة العقارات","Property maintenance"),int(breakdown.get("property_maintenance",0)))
		_add_finance_line(_t("تشغيل الشركات والرواتب والتوريد","Company operations, payroll and supplies"),int(breakdown.get("company_expenses",0)))
		_add_finance_line(_t("تكاليف المزارع","Farm operating costs"),int(breakdown.get("farm_expenses",0)))
		_add_finance_line(_t("المعيشة اليومية","Daily living costs"),int(breakdown.get("living_cost",0)))
		_add_finance_line(_t("فوائد الدين","Debt interest"),int(breakdown.get("debt_interest",0)))
		_add_finance_line(_t("إجمالي المصروفات","Total expenses"),int(breakdown.get("daily_expenses",0)),true)
		var net := Label.new()
		net.text = _t("صافي نتيجة اليوم: %s","Daily net result: %s") % GameState.format_money(int(breakdown.get("net",0)))
		net.add_theme_font_size_override("font_size",20)
		net.add_theme_color_override("font_color",Color(0.35,0.85,0.55) if int(breakdown.get("net",0)) >= 0 else Color(1.0,0.38,0.32))
		business_panel.add_child(net)
	var debt_note := Label.new()
	debt_note.text = _t("تُحتسب الفائدة اليومية على الدين، وتُسوى تكاليف المعيشة والتشغيل عند الانتقال إلى يوم جديد. راقب السيولة قبل التوسع أو تعيين موظفين جدد.","Daily interest accrues on debt. Living and operating costs settle when advancing to a new day. Monitor liquidity before expansion or hiring.")
	debt_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	business_panel.add_child(debt_note)


func _add_finance_line(caption: String, amount: int, emphasize: bool = false) -> void:
	var line := HBoxContainer.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := Label.new()
	name_label.text = caption
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if emphasize:
		name_label.add_theme_font_size_override("font_size",17)
	line.add_child(name_label)
	var value_label := Label.new()
	value_label.text = GameState.format_money(amount)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if emphasize:
		value_label.add_theme_font_size_override("font_size",17)
	line.add_child(value_label)
	business_panel.add_child(line)


func _build_settings_tab() -> void:
	_add_panel_title(_t("الأداء والتحكم","Performance & Controls"))
	var intro := Label.new()
	intro.text = _t("اضبط جودة العرض وسرعة الحركة وحساسية الكاميرا لتناسب أداء هاتفك وطريقة اللعب. الإعدادات تُحفظ تلقائياً.","Tune rendering quality, movement speed and camera sensitivity for your phone and play style. Settings are saved automatically.")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	business_panel.add_child(intro)
	var quality_title := Label.new()
	quality_title.text = _t("جودة الرسوميات","Graphics quality")
	business_panel.add_child(quality_title)
	var quality_picker := OptionButton.new()
	quality_picker.add_item(_t("منخفضة • أفضل أداء","Low • Best performance"))
	quality_picker.add_item(_t("متوازنة • موصى بها","Balanced • Recommended"))
	quality_picker.add_item(_t("مرتفعة • تفاصيل أكثر","High • More detail"))
	quality_picker.select(0 if GameState.graphics_quality == "low" else (2 if GameState.graphics_quality == "high" else 1))
	quality_picker.item_selected.connect(_set_graphics_quality)
	business_panel.add_child(quality_picker)
	var quality_note := Label.new()
	quality_note.text = _t("المنخفضة تخفّض دقة العرض ثلاثي الأبعاد وتوقف الظلال والضباب. المتوازنة توازن الأداء والجودة. المرتفعة تستخدم دقة العرض الكاملة والظلال والضباب.","Low reduces 3D render scale and disables shadows and fog. Balanced trades quality for speed. High uses full render scale, shadows and fog.")
	quality_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	business_panel.add_child(quality_note)
	var sensitivity_title := Label.new()
	sensitivity_title.text = _t("حساسية الكاميرا","Camera sensitivity")
	business_panel.add_child(sensitivity_title)
	var sensitivity := HSlider.new()
	sensitivity.min_value = 0.0015
	sensitivity.max_value = 0.007
	sensitivity.step = 0.0001
	sensitivity.value = GameState.control_sensitivity
	sensitivity.value_changed.connect(_set_control_sensitivity)
	business_panel.add_child(sensitivity)
	var movement_title := Label.new()
	movement_title.text = _t("سرعة المشي","Walking speed")
	business_panel.add_child(movement_title)
	var movement := HSlider.new()
	movement.min_value = 3.0
	movement.max_value = 8.0
	movement.step = 0.1
	movement.value = GameState.walk_speed_setting
	movement.value_changed.connect(_set_walk_speed)
	business_panel.add_child(movement)
	var touch_toggle := CheckBox.new()
	touch_toggle.text = _t("إظهار أزرار التحكم باللمس","Show on-screen touch controls")
	touch_toggle.button_pressed = GameState.touch_controls_enabled
	touch_toggle.toggled.connect(_toggle_touch_controls)
	business_panel.add_child(touch_toggle)
	var current := Label.new()
	current.text = _t("المشي: %.1f • الركض: %.1f • حساسية الكاميرا: %.4f","Walk: %.1f • Sprint: %.1f • Camera sensitivity: %.4f") % [GameState.walk_speed_setting,GameState.sprint_speed_setting,GameState.control_sensitivity]
	current.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	business_panel.add_child(current)


func _apply_graphics_quality() -> void:
	var quality := GameState.graphics_quality
	var render_scale := 0.72 if quality == "low" else (1.0 if quality == "high" else 0.85)
	get_viewport().scaling_3d_scale = render_scale
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.shadow_enabled = quality != "low"
		sun.directional_shadow_max_distance = 72.0 if quality == "low" else 105.0
	var environment_node := get_node_or_null("CityEnvironment") as WorldEnvironment
	if environment_node != null and environment_node.environment != null:
		environment_node.environment.fog_enabled = quality == "high"
	var pedestrian_layer := city_root.get_node_or_null("PedestrianPopulation") as Node3D if city_root != null else null
	var pedestrian_limit := 8 if quality == "low" else (18 if quality == "high" else 14)
	if pedestrian_layer != null:
		pedestrian_layer.set("active_population_count",pedestrian_limit)
		for index in range(pedestrian_layer.get_child_count()):
			var resident := pedestrian_layer.get_child(index) as Node3D
			resident.visible = index < pedestrian_limit
	var traffic_layer := city_root.get_node_or_null("CityLifeAndTraffic") if city_root != null else null
	if traffic_layer != null:
		traffic_layer.set("active_traffic_count",3 if quality == "low" else (5 if quality == "high" else 4))


func _set_graphics_quality(index: int) -> void:
	var values := ["low","balanced","high"]
	if index < 0 or index >= values.size():
		return
	GameState.set_graphics_quality(values[index])
	_apply_graphics_quality()


func _set_control_sensitivity(value: float) -> void:
	GameState.set_control_sensitivity(value)
	if camera_rig != null:
		camera_rig.apply_control_settings(GameState.control_sensitivity,GameState.walk_speed_setting,GameState.sprint_speed_setting,GameState.touch_controls_enabled)


func _set_walk_speed(value: float) -> void:
	GameState.set_walk_speed(value)
	if camera_rig != null:
		camera_rig.apply_control_settings(GameState.control_sensitivity,GameState.walk_speed_setting,GameState.sprint_speed_setting,GameState.touch_controls_enabled)


func _toggle_touch_controls(enabled: bool) -> void:
	GameState.set_touch_controls_enabled(enabled)
	if camera_rig != null:
		camera_rig.apply_control_settings(GameState.control_sensitivity,GameState.walk_speed_setting,GameState.sprint_speed_setting,enabled)

func _add_panel_title(value: String) -> void:
	var title := Label.new()
	title.text = value
	title.add_theme_font_size_override("font_size",20)
	business_panel.add_child(title)

func _add_management_card(content: Control) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("#17232d", 0.96)
	card_style.border_color = Color("#52636a", 0.82)
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(11)
	card_style.set_content_margin_all(11)
	card.add_theme_stylebox_override("panel", card_style)
	card.add_child(content)
	business_panel.add_child(card)

func _add_separator() -> void:
	business_panel.add_child(HSeparator.new())

func _purchase_business(id: String) -> void:
	if GameState.purchase_business(id):
		_show_notice(_t("تم شراء النشاط","Business acquired"))
		_refresh_building_appearance(id)
	else:
		_show_notice(_t("الرصيد غير كافٍ أو الحي مغلق","Insufficient funds or district locked"))

func _upgrade_business(id: String) -> void:
	if GameState.upgrade_business(id):
		_refresh_building_appearance(id)
		_show_notice(_t("تمت الترقية","Upgrade complete"))
	else:
		_show_notice(_t("الرصيد غير كافٍ","Insufficient funds"))

func _unlock_district(id: String) -> void:
	if GameState.unlock_district(id):
		_show_notice(_t("تم فتح الحي","District unlocked"))
		_refresh_district_visual(id)
	else:
		_show_notice(_t("الرصيد غير كافٍ","Insufficient funds"))

func _hire_employee(business_id: String, role_id: String) -> void:
	_show_notice(_t("تم تعيين الموظف","Employee hired") if GameState.hire_employee(business_id, role_id) else _t("تعذر التعيين: تحقق من الرصيد وملكية النشاط","Hiring failed: check funds and business ownership"))

func _hire_manager(business_id: String) -> void:
	_show_notice(_t("تم تعيين المدير","Manager hired") if GameState.hire_manager(business_id) else _t("تعذر تعيين المدير","Could not hire manager"))

func _fire_employee(business_id: String, employee_index: int) -> void:
	_show_notice(_t("تم إنهاء خدمة الموظف","Employee dismissed") if GameState.fire_employee(business_id, employee_index) else _t("تعذر إنهاء الخدمة","Could not dismiss employee"))

func _fire_manager(business_id: String) -> void:
	_show_notice(_t("تم إنهاء عقد المدير","Manager contract terminated") if GameState.fire_manager(business_id) else _t("تعذر إنهاء عقد المدير","Could not terminate manager contract"))

func _buy_share(id: String) -> void:
	_show_notice(_t("تم شراء الحصة","Share purchased") if GameState.buy_investment(id) else _t("الرصيد غير كافٍ","Insufficient funds"))

func _claim_mission(id: String) -> void:
	_show_notice(_t("تم استلام المكافأة","Reward claimed") if GameState.claim_mission(id) else _t("لم تتحقق شروط المهمة بعد","Mission requirements not met"))

func _travel_to_district(id: String) -> void:
	var positions := {
		"commercial":Vector3(-20,0,28),"restaurants":Vector3(34,0,28),"industrial":Vector3(-70,0,28),
		"logistics":Vector3(-70,0,-24),"real_estate":Vector3(70,0,24),"technology":Vector3(20,0,60),"financial":Vector3(20,0,-54),"rural":Vector3(105,0,100),
		"residential":Vector3(-60,0,62),"university":Vector3(-60,0,-62),
		"entertainment":Vector3(60,0,-62),"coastal":Vector3(30,0,98)
	}
	camera_rig.travel_to(positions.get(id,Vector3.ZERO) + Vector3(0,0,15))
	status_label.text = _t("تستكشف الآن: ", "Exploring: ") + _district_name(id)

func _refresh_building_appearance(id: String) -> void:
	var building := city_root.get_node_or_null("Business_" + id) as StaticBody3D
	if building == null or not BUSINESS_DATA.has(id):
		return
	var mesh := building.get_node_or_null("Facade") as MeshInstance3D
	if mesh != null:
		var shared_mat := mesh.material_override as StandardMaterial3D
		if shared_mat != null:
			var instance_mat := shared_mat.duplicate() as StandardMaterial3D
			mesh.material_override = instance_mat
			instance_mat.albedo_color = BUSINESS_DATA[id].color
	var builder_script = preload("res://scripts/city_asset_builder.gd")
	var builder = builder_script.new()
	builder.refresh_business_visuals(building, id, int(GameState.businesses[id].level), BUSINESS_DATA[id].color)

func _refresh_district_visual(id: String) -> void:
	var pad := city_root.get_node_or_null("DistrictPad_" + id) as MeshInstance3D
	if pad != null:
		var shared_pad_mat := pad.material_override as StandardMaterial3D
		if shared_pad_mat != null:
			var pad_mat := shared_pad_mat.duplicate() as StandardMaterial3D
			pad.material_override = pad_mat
			pad_mat.albedo_color = Color(0.24,0.32,0.34)
	var inset := city_root.get_node_or_null("DistrictInset_" + id) as MeshInstance3D
	if inset != null:
		var shared_inset_mat := inset.material_override as StandardMaterial3D
		if shared_inset_mat != null:
			var inset_mat := shared_inset_mat.duplicate() as StandardMaterial3D
			inset.material_override = inset_mat
			inset_mat.albedo_color = Color("#c8c3ad")
	var sign := city_root.get_node_or_null("DistrictSign_" + id) as Label3D
	if sign != null:
		sign.text = _district_name(id)
	for i in range(3):
		var backdrop := city_root.get_node_or_null("Backdrop_%s_%d" % [id, i]) as MeshInstance3D
		if backdrop != null:
			var shared_backdrop_mat := backdrop.material_override as StandardMaterial3D
			if shared_backdrop_mat != null:
				var backdrop_mat := shared_backdrop_mat.duplicate() as StandardMaterial3D
				backdrop.material_override = backdrop_mat
				backdrop_mat.albedo_color = Color("#8296a0")

func _show_notice(message: String) -> void:
	if notice_label == null:
		return
	var localized := message
	if message.begins_with("Mission ready: "):
		var mission_name := message.trim_prefix("Mission ready: ")
		for mission_id in GameState.missions:
			if str(GameState.missions[mission_id].title) == mission_name:
				mission_name = _mission_title(str(mission_id))
				break
		localized = ("مهمة جاهزة: " if GameState.language == "ar" else "Mission ready: ") + mission_name
	elif message.begins_with("Offline earnings: "):
		localized = _t("أرباح أثناء الغياب: ", "Offline earnings: ") + message.trim_prefix("Offline earnings: ")
	elif message == "Daily work completed":
		localized = _t("أنهيت الوردية واستلمت أجرك","Shift completed and wages received")
	elif message == "Manager appointed":
		localized = _t("تم تعيين المدير", "Manager appointed")
	elif message == "Investment purchased":
		localized = _t("تم شراء الاستثمار", "Investment purchased")
	elif message == "Mission reward claimed":
		localized = _t("تم استلام مكافأة المهمة", "Mission reward claimed")
	elif message.begins_with("Acquired "):
		localized = _t("تم الاستحواذ على نشاط تجاري", "Business acquired")
	elif message.begins_with("Upgraded "):
		localized = _t("تم تطوير النشاط التجاري", "Business upgraded")
	elif message.begins_with("Hired "):
		localized = _t("تم تعيين موظف جديد", "New employee hired")
	elif message.begins_with("Unlocked "):
		localized = _t("تم فتح حي جديد", "New district unlocked")
	if GameState.language == "en":
		var notice_translations := {
			"تم شراء النشاط":"Business acquired", "الرصيد غير كافٍ أو الحي مغلق":"Insufficient funds or district locked",
			"تمت الترقية":"Upgrade complete", "تم فتح الحي":"District unlocked", "الرصيد غير كافٍ":"Insufficient funds",
			"تم تعيين الموظف":"Employee hired", "تعذر تعيين المدير":"Could not hire manager",
			"تم إنهاء خدمة الموظف":"Employee dismissed", "تعذر إنهاء الخدمة":"Could not dismiss employee",
			"تم إنهاء عقد المدير":"Manager contract terminated", "تعذر إنهاء عقد المدير":"Could not terminate manager contract",
			"تم شراء الحصة":"Share purchased", "تم استلام المكافأة":"Reward claimed", "لم تتحقق شروط المهمة بعد":"Mission requirements not met"
		}
		localized = str(notice_translations.get(localized, localized))
	notice_label.text = localized
	notice_panel.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_pick_business(event.position)


func _interact_with_target() -> void:
	if camera_rig == null:
		return
	if not GameState.accepted_job_id.is_empty():
		var job: Dictionary = GameState.daily_jobs.get(GameState.accepted_job_id, {})
		var workplace: Vector3 = job.get("location", Vector3.ZERO)
		if camera_rig.global_position.distance_to(workplace) <= 8.0:
			if GameState.job_work_active:
				var current_task := _job_task_name(GameState.accepted_job_id,GameState.job_work_actions_completed)
				var completed := GameState.perform_daily_job_action(GameState.accepted_job_id)
				if completed and GameState.job_work_active:
					var next_task := _job_task_name(GameState.accepted_job_id,GameState.job_work_actions_completed)
					_show_notice(_t("أنجزت: %s. المهمة التالية: %s","Completed: %s. Next task: %s") % [current_task,next_task])
				elif not completed:
					_show_notice(_t("تعذر تنفيذ خطوة العمل. تحقق من حالة الوردية.","Could not perform the work task. Check the shift status."))
			else:
				if GameState.start_daily_job_work(GameState.accepted_job_id):
					_show_notice(_t("بدأت الوردية. مهمتك الأولى: %s. اضغط USE عند إتمامها.","Shift started. First task: %s. Press USE when it is done.") % _job_task_name(GameState.accepted_job_id,0))
				else:
					_show_notice(_t("طاقتك غير كافية لبدء العمل. أنهِ اليوم لاستعادة طاقتك.","Not enough energy. End the day to recover."))
			return
	var camera := camera_rig.get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		return
	var center := get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(center)
	var direction := camera.project_ray_normal(center)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 80.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	if collider is Node and collider.has_meta("property_id"):
		_open_tab("properties")
		var menu := hud_root.get_node_or_null("ManagementPanel") as Control
		if menu != null:
			menu.visible = true
		status_label.text = _t("عقار معروض للبيع","Property listed for sale")
		return
	if collider is Node and collider.has_meta("business_id"):
		var id := str(collider.get_meta("business_id"))
		selected_business_id = id
		_open_tab("businesses")
		status_label.text = _t("النشاط المحدد: ", "Selected business: ") + _business_name(id)
		var menu := hud_root.get_node_or_null("ManagementPanel") as Control
		if menu != null:
			menu.visible = true

func _pick_business(screen_position: Vector2) -> void:
	var camera := camera_rig.get_node("Camera3D") as Camera3D
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 300.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	if collider is Node and collider.has_meta("business_id"):
		var id := str(collider.get_meta("business_id"))
		selected_business_id = id
		_open_tab("businesses")
		if BUSINESS_DATA.has(id):
			camera_rig.travel_to(BUSINESS_DATA[id].position + Vector3(0,0,14))
			camera_rig.zoom(-4.0)
		status_label.text = _t("النشاط المحدد: ", "Selected business: ") + _business_name(id)


func _business_name(id: String) -> String:
	return {
		"corner_store":_t("متجر الحي","Corner Store"), "fashion_shop":_t("متجر الأزياء","Fashion Boutique"), "coffee_house":_t("مقهى المدينة","City Cafe"),
		"restaurant":_t("مطعم المدينة","City Restaurant"), "factory":_t("مصنع الإنتاج","Manufacturing Plant"), "delivery_company":_t("شركة التوصيل","Delivery Company"),
		"hotel":_t("الفندق الكبير","Grand Hotel"), "software_company":_t("شركة البرمجيات","Software Company"), "investment_firm":_t("شركة الاستثمار","Investment Firm")
	}.get(id, id)

func _job_title(id: String) -> String:
	return {
		"shop_assistant":_t("مساعد متجر","Shop assistant"),
		"construction":_t("عامل إنشاءات","Construction labourer"),
		"courier":_t("مندوب توصيل","Food and parcel courier"),
		"farmhand":_t("عامل مزرعة","Farm hand"),
		"waiter":_t("مضيف مقهى ومطعم","Cafe and restaurant waiter"),
		"warehouse":_t("عامل مستودع","Warehouse loader"),
		"campus_assistant":_t("مساعد جامعي","Campus assistant"),
		"event_staff":_t("طاقم فعاليات","Event crew member"),
		"coastal_vendor":_t("مساعد سوق الواجهة البحرية","Coastal market assistant")
	}.get(id,id)

func _job_employer(id: String) -> String:
	return {
		"shop_assistant":_t("متاجر السوق","Market Stores"),
		"construction":_t("أعمال المدينة","Urban Works"),
		"courier":_t("توصيل المدينة","City Delivery"),
		"farmhand":_t("مزرعة الوادي الأخضر","Green Valley Farm"),
		"waiter":_t("الضيافة المركزية","Central Hospitality"),
		"warehouse":_t("لوجستيات الشمال","North Logistics"),
		"campus_assistant":_t("جامعة المدينة","City University"),
		"event_staff":_t("الفعاليات الكبرى","Grand Events"),
		"coastal_vendor":_t("سوق المرفأ","Harbour Market")
	}.get(id,id)

func _district_name(id: String) -> String:
	return {
		"commercial":_t("الحي التجاري","Commercial District"), "restaurants":_t("حي المطاعم والترفيه","Dining & Leisure"), "industrial":_t("الحي الصناعي","Industrial District"),
		"logistics":_t("حي الخدمات اللوجستية","Logistics District"), "real_estate":_t("حي العقارات","Real Estate District"), "technology":_t("حي التقنية","Technology District"),
		"financial":_t("الحي المالي","Financial District"), "rural":_t("الريف والمزارع","Rural & Farms"),
		"residential":_t("الضواحي السكنية","Residential Suburbs"), "university":_t("الحي الجامعي","University Quarter"),
		"entertainment":_t("حي الترفيه","Entertainment Quarter"), "coastal":_t("الواجهة البحرية","Coastal District")
	}.get(id, id)

func _role_name(id: String) -> String:
	return {"worker":_t("عامل","Worker"), "sales":_t("اختصاصي مبيعات","Sales Specialist"), "accountant":_t("محاسب","Accountant"), "manager":_t("مدير","Manager")}.get(id, id)

func _company_role_name(id: String) -> String:
	return {"worker":_t("عامل","Worker"),"sales":_t("اختصاصي مبيعات","Sales specialist"),"accountant":_t("محاسب","Accountant"),"manager":_t("مدير","Manager")}.get(id,id)

func _investment_name(id: String) -> String:
	return {"bluechip":_t("مجموعة الشركات الكبرى","Bluechip Holdings"), "greenenergy":_t("شركة الطاقة الخضراء","Green Energy Co."), "techindex":_t("مؤشر التقنية","Technology Index")}.get(id, id)

func _mission_title(id: String) -> String:
	return {
		"first_purchase":_t("أول استحواذ","First Acquisition"), "three_upgrades":_t("التطوير المستمر","Continuous Improvement"), "five_employees":_t("بناء فريق العمل","Build a Team"),
		"millionaire":_t("المليونير","Millionaire"), "five_businesses":_t("إمبراطورية الأعمال","Business Empire"), "district_pioneer":_t("رائد الأحياء","District Pioneer"),
		"major_investor":_t("المستثمر الكبير","Major Investor")
	}.get(id, id)

func _mission_description(id: String) -> String:
	return {
		"first_purchase":_t("اشترِ نشاطك التجاري الأول.","Acquire your first business."),
		"three_upgrades":_t("نفّذ ثلاث ترقيات للأنشطة التجارية.","Purchase three business upgrades."),
		"five_employees":_t("وظّف خمسة أشخاص في شركاتك.","Hire five employees."),
		"millionaire":_t("ارفع رصيدك النقدي إلى مليون دولار.","Reach $1,000,000 in cash."),
		"five_businesses":_t("امتلك خمسة أنشطة تجارية مختلفة.","Own five different businesses."),
		"district_pioneer":_t("افتح ثلاثة أحياء في المدينة.","Unlock three city districts."),
		"major_investor":_t("امتلك خمس حصص استثمارية.","Own five investment shares.")
	}.get(id, "")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		call_deferred("_apply_hud_layout")
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		GameState.save_game()
