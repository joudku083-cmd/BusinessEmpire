extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed_scene := load("res://scenes/main.tscn") as PackedScene
	if packed_scene == null:
		push_error("Smoke test failed: main scene could not be loaded.")
		quit(1)
		return
	var instance := packed_scene.instantiate()
	if instance == null:
		push_error("Smoke test failed: main scene could not be instantiated.")
		quit(1)
		return
	root.add_child(instance)
	await process_frame
	await process_frame
	if instance.get_node_or_null("CameraRig/Camera3D") == null:
		push_error("Smoke test failed: camera rig is missing.")
		instance.queue_free()
		quit(1)
		return
	if instance.get_node_or_null("HUD") == null:
		push_error("Smoke test failed: HUD is missing.")
		instance.queue_free()
		quit(1)
		return
	if instance.get_node_or_null("City") == null:
		push_error("Smoke test failed: city is missing.")
		instance.queue_free()
		quit(1)
		return
	if instance.get_node_or_null("City/CityLifeAndTraffic") == null:
		push_error("Smoke test failed: city life and traffic layer is missing.")
		instance.queue_free()
		quit(1)
		return
	for job_id in ["shop_assistant","construction","courier","farmhand","waiter","warehouse","campus_assistant","event_staff","coastal_vendor"]:
		var job_site := instance.get_node_or_null("City/JobSite_" + job_id) as Node3D
		var work_prop := job_site.get_node_or_null("WorkProp") as Node3D if job_site != null else null
		if work_prop == null or work_prop.get_child_count() == 0:
			push_error("Smoke test failed: recognizable workplace props are missing for " + job_id)
			instance.queue_free()
			quit(1)
			return
	if root.get_node_or_null("GameState") == null:
		push_error("Smoke test failed: GameState autoload is missing.")
		instance.queue_free()
		quit(1)
		return
	var ui_root := instance.get_node_or_null("HUD/HUDRoot") as Control
	if ui_root == null:
		push_error("Smoke test failed: HUD root is missing.")
		instance.queue_free()
		quit(1)
		return
	if ui_root.layout_direction != Control.LAYOUT_DIRECTION_RTL:
		push_error("Smoke test failed: Arabic right-to-left HUD layout is missing. Direction: " + str(ui_root.layout_direction))
		instance.queue_free()
		quit(1)
		return
	var businesses_tab := ui_root.find_child("Tab_businesses", true, false) as Button
	if businesses_tab == null or businesses_tab.text != "الأعمال":
		push_error("Smoke test failed: Arabic business tab is missing.")
		instance.queue_free()
		quit(1)
		return
	var finance_tab := ui_root.find_child("Tab_finance", true, false) as Button
	if finance_tab == null or finance_tab.text != "المالية":
		push_error("Smoke test failed: financial dashboard tab is missing.")
		instance.queue_free()
		quit(1)
		return
	var settings_tab := ui_root.find_child("Tab_settings", true, false) as Button
	if settings_tab == null or settings_tab.text != "الإعدادات":
		push_error("Smoke test failed: performance and controls settings tab is missing.")
		instance.queue_free()
		quit(1)
		return
	var management_panel := ui_root.find_child("ManagementPanel", true, false) as PanelContainer
	if management_panel == null:
		push_error("HUD navigation test failed: management content panel is missing.")
		instance.queue_free()
		quit(1)
		return
	instance.call("_open_tab", "jobs")
	if not management_panel.visible:
		push_error("HUD navigation test failed: selecting Daily Work did not reveal its content panel.")
		instance.queue_free()
		quit(1)
		return
	var touch_root := instance.get_node_or_null("CameraRig/MovementControls/TouchControlsRoot") as Control
	if touch_root == null:
		push_error("Smoke test failed: mobile touch controls root is missing.")
		instance.queue_free()
		quit(1)
		return
	for control_name in ["MoveForward", "MoveBack", "MoveLeft", "MoveRight", "Sprint", "Jump", "Interact"]:
		var touch_button := touch_root.get_node_or_null(control_name) as Button
		if touch_button == null:
			push_error("Smoke test failed: touch control is missing: " + control_name)
			instance.queue_free()
			quit(1)
			return
		if control_name == "Jump" and touch_button.button_down.get_connections().is_empty():
			push_error("Smoke test failed: jump button is not connected.")
			instance.queue_free()
			quit(1)
			return
	var interact_button := touch_root.get_node("Interact") as Button
	if interact_button.pressed.get_connections().is_empty():
		push_error("Smoke test failed: interact button is not connected.")
		instance.queue_free()
		quit(1)
		return
	if str(ProjectSettings.get_setting("display/window/stretch/aspect")) != "expand":
		push_error("Smoke test failed: viewport is not configured to expand to the available screen.")
		instance.queue_free()
		quit(1)
		return
	var bounds_root := instance.get_node_or_null("City/WorldBounds") as Node3D
	if bounds_root == null or bounds_root.get_child_count() != 4:
		push_error("World bounds test failed: four perimeter walls are required.")
		instance.queue_free()
		quit(1)
		return
	for boundary_name in ["NorthBoundary", "SouthBoundary", "WestBoundary", "EastBoundary"]:
		var boundary := bounds_root.get_node_or_null(boundary_name) as StaticBody3D
		var boundary_shape := boundary.get_child(0) as CollisionShape3D if boundary != null and boundary.get_child_count() > 0 else null
		if boundary_shape == null or not (boundary_shape.shape is BoxShape3D):
			push_error("World bounds test failed: collision wall missing: " + boundary_name)
			instance.queue_free()
			quit(1)
			return
	var pedestrian_layer := instance.get_node_or_null("City/PedestrianPopulation") as Node3D
	if pedestrian_layer == null:
		push_error("World bounds test failed: pedestrian population is missing.")
		instance.queue_free()
		quit(1)
		return
	var pedestrian_waypoints: Array = pedestrian_layer.get("destinations")
	for waypoint in pedestrian_waypoints:
		if absf(waypoint.x) > 114.01 or absf(waypoint.z) > 114.01:
			push_error("World bounds test failed: pedestrian route extends outside the safe city area.")
			instance.queue_free()
			quit(1)
			return
	for resident in pedestrian_layer.get_children():
		if absf(resident.position.x) > 114.01 or absf(resident.position.z) > 114.01:
			push_error("World bounds test failed: resident spawned outside the safe city area.")
			instance.queue_free()
			quit(1)
			return
	if pedestrian_layer.get_child_count() < 12:
		push_error("Pedestrian behavior test failed: ambient population is too small.")
		instance.queue_free()
		quit(1)
		return
	if int(pedestrian_layer.get("active_population_count")) != 14:
		push_error("Performance test failed: balanced quality should simulate fourteen active pedestrians.")
		instance.queue_free()
		quit(1)
		return
	var traffic_layer := instance.get_node_or_null("City/CityLifeAndTraffic")
	if traffic_layer == null or int(traffic_layer.get("active_traffic_count")) != 4:
		push_error("Performance test failed: balanced quality should simulate four active traffic vehicles.")
		instance.queue_free()
		quit(1)
		return
	var test_resident_a := pedestrian_layer.get_child(0) as Node3D
	var test_resident_b := pedestrian_layer.get_child(1) as Node3D
	var saved_a := test_resident_a.position
	var saved_b := test_resident_b.position
	test_resident_a.position = Vector3(0, 0.12, 0)
	test_resident_b.position = Vector3(0.5, 0.12, 0)
	var crowd_separation: Vector3 = pedestrian_layer.call("_separation_force", 0)
	if crowd_separation.length() < 0.1:
		push_error("Pedestrian behavior test failed: nearby residents do not repel each other.")
		test_resident_a.position = saved_a
		test_resident_b.position = saved_b
		instance.queue_free()
		quit(1)
		return
	test_resident_a.position = saved_a
	test_resident_b.position = saved_b
	var player := instance.get_node("CameraRig") as CharacterBody3D
	var position_before_look := player.global_position
	var body_yaw_before_look := player.rotation.y
	player.call("_apply_look", Vector2(140.0, 0.0))
	if not player.global_position.is_equal_approx(position_before_look) or not is_equal_approx(player.rotation.y, body_yaw_before_look):
		push_error("Camera stability test failed: looking around moved or rotated the collision body.")
		instance.queue_free()
		quit(1)
		return
	player.call("travel_to", Vector3(500, 0.1, -500))
	if absf(player.global_position.x) > 117.21 or absf(player.global_position.z) > 117.21:
		push_error("World bounds test failed: travel_to allowed the player outside the playable area.")
		instance.queue_free()
		quit(1)
		return
	var city := instance.get_node("City") as Node3D
	var road_meshes: Array[MeshInstance3D] = []
	for child in city.get_children():
		if child is MeshInstance3D and (str(child.name).begins_with("MainRoad") or str(child.name).begins_with("Road")):
			road_meshes.append(child as MeshInstance3D)
	var district_ids := ["commercial", "restaurants", "industrial", "logistics", "real_estate", "technology", "financial", "rural", "residential", "university", "entertainment", "coastal"]
	var district_bounds: Array[AABB] = []
	for district_id in district_ids:
		var district_pad := city.get_node_or_null("DistrictPad_" + district_id) as MeshInstance3D
		if district_pad == null:
			push_error("City layout test failed: district pad missing: " + district_id)
			instance.queue_free()
			quit(1)
			return
		var pad_bounds: AABB = district_pad.global_transform * district_pad.get_aabb()
		for road in road_meshes:
			var road_bounds: AABB = road.global_transform * road.get_aabb()
			if pad_bounds.intersects(road_bounds):
				push_error("City layout test failed: district pad overlaps road " + road.name + ": " + district_id)
				instance.queue_free()
				quit(1)
				return
		for previous_pad in district_bounds:
			if pad_bounds.intersects(previous_pad):
				push_error("City layout test failed: district pads overlap: " + district_id)
				instance.queue_free()
				quit(1)
				return
		district_bounds.append(pad_bounds)
	var business_ids := ["corner_store", "fashion_shop", "coffee_house", "restaurant", "factory", "delivery_company", "hotel", "software_company", "investment_firm"]
	var facade_bounds: Array[AABB] = []
	for business_id in business_ids:
		var business := city.get_node_or_null("Business_" + business_id) as StaticBody3D
		var facade := business.get_node_or_null("Facade") as MeshInstance3D if business != null else null
		if facade == null:
			push_error("City layout test failed: missing facade for " + business_id)
			instance.queue_free()
			quit(1)
			return
		var facade_bounds_world: AABB = facade.global_transform * facade.get_aabb()
		for road in road_meshes:
			var road_bounds_world: AABB = road.global_transform * road.get_aabb()
			if facade_bounds_world.intersects(road_bounds_world):
				push_error("City layout test failed: business facade intersects road " + road.name + ": " + business_id)
				instance.queue_free()
				quit(1)
				return
		for previous_bounds in facade_bounds:
			if facade_bounds_world.intersects(previous_bounds):
				push_error("City layout test failed: business facades overlap: " + business_id)
				instance.queue_free()
				quit(1)
				return
		facade_bounds.append(facade_bounds_world)
	var property_bounds_list: Array[AABB] = []
	var property_ids := ["small_plot", "corner_shop_unit", "starter_home", "orchard_farm", "residential_apartment", "university_shop", "entertainment_venue", "coastal_plot", "residential_villa", "industrial_warehouse", "campus_cafe", "coastal_guesthouse", "livestock_farm"]
	for property_id in property_ids:
		var property_body := city.get_node_or_null("Property_" + property_id) as StaticBody3D
		var property_visual := property_body.get_node_or_null("PropertyVisual") as MeshInstance3D if property_body != null else null
		if property_visual == null:
			push_error("City layout test failed: missing property visual for " + property_id)
			instance.queue_free()
			quit(1)
			return
		var property_bounds: AABB = property_visual.global_transform * property_visual.get_aabb()
		for road in road_meshes:
			var road_bounds: AABB = road.global_transform * road.get_aabb()
			if property_bounds.intersects(road_bounds):
				push_error("City layout test failed: property intersects road " + road.name + ": " + property_id)
				instance.queue_free()
				quit(1)
				return
		for facade_bounds_world in facade_bounds:
			if property_bounds.intersects(facade_bounds_world):
				push_error("City layout test failed: property overlaps a business facade: " + property_id)
				instance.queue_free()
				quit(1)
				return
		for previous_property_bounds in property_bounds_list:
			if property_bounds.intersects(previous_property_bounds):
				push_error("City layout test failed: property lots overlap: " + property_id)
				instance.queue_free()
				quit(1)
				return
		property_bounds_list.append(property_bounds)
	var signal_layer := city.get_node_or_null("CityLifeAndTraffic") as Node3D
	if signal_layer == null:
		push_error("City layout test failed: traffic signal layer missing.")
		instance.queue_free()
		quit(1)
		return
	signal_layer.set("traffic_clock", 0.0)
	signal_layer.call("_update_signal_visuals")
	var horizontal_green := signal_layer.get_node("SignalLight_0_2") as MeshInstance3D
	var vertical_red := signal_layer.get_node("SignalLight_2_0") as MeshInstance3D
	var horizontal_green_material := horizontal_green.material_override as StandardMaterial3D
	var vertical_red_material := vertical_red.material_override as StandardMaterial3D
	if horizontal_green_material.emission_energy_multiplier < 0.8 or vertical_red_material.emission_energy_multiplier < 0.8:
		push_error("City layout test failed: traffic signals do not match the horizontal green phase.")
		instance.queue_free()
		quit(1)
		return
	signal_layer.set("traffic_clock", 10.1)
	signal_layer.call("_update_signal_visuals")
	var vertical_green := signal_layer.get_node("SignalLight_2_2") as MeshInstance3D
	var horizontal_red := signal_layer.get_node("SignalLight_0_0") as MeshInstance3D
	var vertical_green_material := vertical_green.material_override as StandardMaterial3D
	var horizontal_red_material := horizontal_red.material_override as StandardMaterial3D
	if vertical_green_material.emission_energy_multiplier < 0.8 or horizontal_red_material.emission_energy_multiplier < 0.8:
		push_error("City layout test failed: traffic signals do not match the vertical green phase.")
		instance.queue_free()
		quit(1)
		return
	for signal_index in range(4):
		var signal_pole := signal_layer.get_node_or_null("SignalPole_%d" % signal_index) as MeshInstance3D
		if signal_pole == null:
			push_error("City layout test failed: traffic signal pole missing.")
			instance.queue_free()
			quit(1)
			return
		var pole_bounds: AABB = signal_pole.global_transform * signal_pole.get_aabb()
		for road in road_meshes:
			var road_bounds: AABB = road.global_transform * road.get_aabb()
			if pole_bounds.intersects(road_bounds):
				push_error("City layout test failed: traffic signal pole intersects road " + road.name)
				instance.queue_free()
				quit(1)
				return
		for existing_facade_bounds in facade_bounds:
			if pole_bounds.intersects(existing_facade_bounds):
				push_error("City layout test failed: traffic signal intersects a business facade.")
				instance.queue_free()
				quit(1)
				return
	print("ROSY EMPIRE STARTUP, MOBILE CONTROLS AND CITY LAYOUT TEST: PASS")
	instance.queue_free()
	quit(0)
