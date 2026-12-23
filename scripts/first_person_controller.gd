extends CharacterBody3D
signal interact_requested
## First-person on-foot controller with mobile touch controls.

@export var walk_speed: float = 5.2
@export var sprint_speed: float = 7.8
@export var look_sensitivity: float = 0.0032
@export var gravity: float = 19.0
@export var jump_velocity: float = 6.2

var camera: Camera3D
var yaw: float = 0.0
var pitch: float = -0.06
var movement_flags: Dictionary = {"forward":false,"back":false,"left":false,"right":false,"sprint":false,"jump":false}
var look_touch_index: int = -1
var last_look_position: Vector2 = Vector2.ZERO
var touch_layer: CanvasLayer
const CITY_PLAYABLE_LIMIT: float = 117.2
const CITY_RESPAWN_POSITION := Vector3(0, 0.1, 10)

func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.8
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.9
	add_child(collision)
	camera = get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		add_child(camera)
	camera.position = Vector3(0, 1.62, 0)
	camera.current = true
	camera.fov = 78.0
	floor_snap_length = 0.25
	apply_control_settings(GameState.control_sensitivity,GameState.walk_speed_setting,GameState.sprint_speed_setting,GameState.touch_controls_enabled)
	_create_touch_controls()
	if touch_layer != null:
		touch_layer.visible = GameState.touch_controls_enabled


func apply_control_settings(sensitivity: float, walking_speed: float, running_speed: float, touch_enabled: bool) -> void:
	look_sensitivity = clampf(sensitivity,0.0015,0.007)
	walk_speed = clampf(walking_speed,3.0,8.0)
	sprint_speed = clampf(running_speed,4.5,12.0)
	if touch_layer != null:
		touch_layer.visible = touch_enabled

func _physics_process(delta: float) -> void:
	# Rotate the view camera, not the CharacterBody3D collision capsule.
	# This keeps the collision body upright while looking around.
	var view_basis: Basis = camera.global_transform.basis if camera != null else global_transform.basis
	var forward := -view_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := view_basis.x
	right.y = 0.0
	right = right.normalized()
	var input_vector := Vector2.ZERO
	input_vector.y = (1.0 if bool(movement_flags.forward) else 0.0) - (1.0 if bool(movement_flags.back) else 0.0)
	input_vector.x = (1.0 if bool(movement_flags.right) else 0.0) - (1.0 if bool(movement_flags.left) else 0.0)
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_vector.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_vector.y -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_vector.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_vector.x += 1.0
	if input_vector.length_squared() > 1.0:
		input_vector = input_vector.normalized()
	var speed := sprint_speed if movement_flags.sprint or Input.is_key_pressed(KEY_SHIFT) else walk_speed
	var direction := right * input_vector.x + forward * input_vector.y
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.2
	if bool(movement_flags.jump):
		if is_on_floor():
			velocity.y = jump_velocity
		movement_flags.jump = false
	move_and_slide()
	_apply_world_safety()

func _apply_world_safety() -> void:
	# Safety net in addition to the physical perimeter walls.
	if global_position.y < -3.0:
		global_position = CITY_RESPAWN_POSITION
		velocity = Vector3.ZERO
		return
	var safe_position := global_position
	safe_position.x = clampf(safe_position.x, -CITY_PLAYABLE_LIMIT, CITY_PLAYABLE_LIMIT)
	safe_position.z = clampf(safe_position.z, -CITY_PLAYABLE_LIMIT, CITY_PLAYABLE_LIMIT)
	if not safe_position.is_equal_approx(global_position):
		global_position = safe_position
		if absf(global_position.x) >= CITY_PLAYABLE_LIMIT - 0.01:
			velocity.x = 0.0
		if absf(global_position.z) >= CITY_PLAYABLE_LIMIT - 0.01:
			velocity.z = 0.0

func set_movement(action: String, pressed: bool) -> void:
	if movement_flags.has(action):
		movement_flags[action] = pressed

func travel_to(world_position: Vector3) -> void:
	global_position = world_position + Vector3(0, 0.15, 0)
	global_position.x = clampf(global_position.x, -CITY_PLAYABLE_LIMIT, CITY_PLAYABLE_LIMIT)
	global_position.z = clampf(global_position.z, -CITY_PLAYABLE_LIMIT, CITY_PLAYABLE_LIMIT)
	if global_position.y < -3.0:
		global_position = CITY_RESPAWN_POSITION
	velocity = Vector3.ZERO

func zoom(amount: float) -> void:
	if camera != null:
		camera.fov = clampf(camera.fov + amount * 0.8, 62.0, 92.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x > get_viewport().get_visible_rect().size.x * 0.48:
			look_touch_index = event.index
			last_look_position = event.position
		elif not event.pressed and event.index == look_touch_index:
			look_touch_index = -1
	elif event is InputEventScreenDrag and event.index == look_touch_index:
		var look_delta: Vector2 = event.position - last_look_position
		last_look_position = event.position
		_apply_look(look_delta)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		movement_flags.jump = true
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_apply_look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		interact_requested.emit()

func _apply_look(delta: Vector2) -> void:
	yaw -= delta.x * look_sensitivity
	pitch = clampf(pitch - delta.y * look_sensitivity, -1.15, 1.05)
	if camera != null:
		camera.rotation = Vector3(pitch, yaw, 0.0)

func _create_touch_controls() -> void:
	touch_layer = CanvasLayer.new()
	touch_layer.name = "MovementControls"
	touch_layer.layer = 20
	add_child(touch_layer)
	var root := Control.new()
	root.name = "TouchControlsRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	touch_layer.add_child(root)

	_add_touch_button(root, "MoveForward", "▲", "forward", false, Vector2(82, -178), Vector2(58, 54))
	_add_touch_button(root, "MoveBack", "▼", "back", false, Vector2(82, -62), Vector2(58, 54))
	_add_touch_button(root, "MoveLeft", "◀", "left", false, Vector2(20, -120), Vector2(58, 54))
	_add_touch_button(root, "MoveRight", "▶", "right", false, Vector2(144, -120), Vector2(58, 54))
	_add_touch_button(root, "Sprint", "RUN", "sprint", true, Vector2(-108, -88), Vector2(84, 56))
	_add_touch_button(root, "Jump", "JUMP", "jump", true, Vector2(-202, -78), Vector2(82, 56))

	var interact_button := Button.new()
	interact_button.name = "Interact"
	interact_button.text = "USE"
	interact_button.focus_mode = Control.FOCUS_NONE
	interact_button.mouse_filter = Control.MOUSE_FILTER_STOP
	interact_button.pressed.connect(func() -> void: interact_requested.emit())
	_style_touch_button(interact_button, true)
	_place_touch_button(interact_button, true, Vector2(-108, -154), Vector2(84, 56))
	root.add_child(interact_button)

	var crosshair := Label.new()
	crosshair.name = "AimReticle"
	crosshair.text = "+"
	crosshair.add_theme_font_size_override("font_size", 22)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-12, -16)
	crosshair.size = Vector2(24, 32)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	_layout_touch_controls()

func _add_touch_button(root: Control, node_name: String, caption: String, action: String, right_side: bool, offsets: Vector2, dimensions: Vector2) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.button_down.connect(set_movement.bind(action, true))
	button.button_up.connect(set_movement.bind(action, false))
	_style_touch_button(button, action in ["sprint", "jump"])
	_place_touch_button(button, right_side, offsets, dimensions)
	root.add_child(button)

func _style_touch_button(button: Button, accent: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#8c7049", 0.88) if accent else Color("#182b38", 0.78)
	normal.border_color = Color("#e6c88f", 0.94) if accent else Color("#9eabb0", 0.78)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(15)
	normal.content_margin_left = 5
	normal.content_margin_right = 5
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#d0a968", 0.96) if accent else Color("#426477", 0.94)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", pressed)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color("#fff8e9"))
	button.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	button.add_theme_font_size_override("font_size", 14)

func _place_touch_button(button: Control, right_side: bool, offsets: Vector2, dimensions: Vector2) -> void:
	var horizontal_anchor := 1.0 if right_side else 0.0
	button.anchor_left = horizontal_anchor
	button.anchor_right = horizontal_anchor
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = offsets.x
	button.offset_right = offsets.x + dimensions.x
	button.offset_top = offsets.y
	button.offset_bottom = offsets.y + dimensions.y

func _layout_touch_controls() -> void:
	if touch_layer == null:
		return
	var root := touch_layer.get_node_or_null("TouchControlsRoot") as Control
	if root == null:
		return
	var screen := get_viewport().get_visible_rect().size
	var compact_height := screen.y < 520.0
	var dpad_y := -150.0 if compact_height else -178.0
	var bottom_y := -54.0 if compact_height else -62.0
	_place_touch_button(root.get_node("MoveForward") as Control, false, Vector2(82, dpad_y), Vector2(58, 54))
	_place_touch_button(root.get_node("MoveBack") as Control, false, Vector2(82, bottom_y), Vector2(58, 54))
	_place_touch_button(root.get_node("MoveLeft") as Control, false, Vector2(20, dpad_y + 58), Vector2(58, 54))
	_place_touch_button(root.get_node("MoveRight") as Control, false, Vector2(144, dpad_y + 58), Vector2(58, 54))
	_place_touch_button(root.get_node("Sprint") as Control, true, Vector2(-108, -82 if compact_height else -88), Vector2(84, 52))
	_place_touch_button(root.get_node("Jump") as Control, true, Vector2(-202, -74 if compact_height else -78), Vector2(82, 52))
	_place_touch_button(root.get_node("Interact") as Control, true, Vector2(-108, -142 if compact_height else -154), Vector2(84, 52))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		call_deferred("_layout_touch_controls")
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		for action in movement_flags:
			movement_flags[action] = false
