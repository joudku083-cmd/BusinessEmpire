extends CharacterBody3D
signal interact_requested
## First-person on-foot controller with mobile touch controls.

@export var walk_speed: float = 5.2
@export var sprint_speed: float = 7.8
@export var look_sensitivity: float = 0.0032
@export var gravity: float = 19.0

var camera: Camera3D
var yaw: float = 0.0
var pitch: float = -0.06
var movement_flags: Dictionary = {"forward":false,"back":false,"left":false,"right":false,"sprint":false}
var look_touch_index: int = -1
var last_look_position: Vector2 = Vector2.ZERO
var touch_layer: CanvasLayer

func _ready() -> void:
	name = "PlayerCharacter"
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
	_create_touch_controls()

func _physics_process(delta: float) -> void:
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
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
	move_and_slide()

func set_movement(action: String, pressed: bool) -> void:
	if movement_flags.has(action):
		movement_flags[action] = pressed

func travel_to(world_position: Vector3) -> void:
	global_position = world_position + Vector3(0, 0.15, 0)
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
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_apply_look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		interact_requested.emit()

func _apply_look(delta: Vector2) -> void:
	yaw -= delta.x * look_sensitivity
	pitch = clampf(pitch - delta.y * look_sensitivity, -1.15, 1.05)
	rotation.y = yaw
	if camera != null:
		camera.rotation.x = pitch

func _create_touch_controls() -> void:
	touch_layer = CanvasLayer.new()
	touch_layer.name = "MovementControls"
	add_child(touch_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	touch_layer.add_child(root)
	var buttons := [
		["forward","▲",Vector2(94,-190)],
		["back","▼",Vector2(94,-78)],
		["left","◀",Vector2(36,-134)],
		["right","▶",Vector2(152,-134)]
	]
	for spec in buttons:
		var button := Button.new()
		button.text = str(spec[1])
		button.position = Vector2(spec[2].x, get_viewport().get_visible_rect().size.y + spec[2].y)
		button.size = Vector2(54,54)
		button.modulate = Color(1,1,1,0.82)
		button.focus_mode = Control.FOCUS_NONE
		button.button_down.connect(set_movement.bind(str(spec[0]),true))
		button.button_up.connect(set_movement.bind(str(spec[0]),false))
		root.add_child(button)
	var sprint_button := Button.new()
	sprint_button.text = "RUN"
	sprint_button.position = Vector2(get_viewport().get_visible_rect().size.x - 104, get_viewport().get_visible_rect().size.y - 94)
	sprint_button.size = Vector2(82,58)
	sprint_button.modulate = Color(1,1,1,0.82)
	sprint_button.focus_mode = Control.FOCUS_NONE
	sprint_button.button_down.connect(set_movement.bind("sprint",true))
	sprint_button.button_up.connect(set_movement.bind("sprint",false))
	root.add_child(sprint_button)
	var interact_button := Button.new()
	interact_button.text = "USE"
	interact_button.position = Vector2(get_viewport().get_visible_rect().size.x - 104, get_viewport().get_visible_rect().size.y - 168)
	interact_button.size = Vector2(82,58)
	interact_button.modulate = Color(0.91,0.79,0.57,0.9)
	interact_button.focus_mode = Control.FOCUS_NONE
	interact_button.pressed.connect(func() -> void: interact_requested.emit())
	root.add_child(interact_button)
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.add_theme_font_size_override("font_size", 22)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-12,-16)
	crosshair.size = Vector2(24,32)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
