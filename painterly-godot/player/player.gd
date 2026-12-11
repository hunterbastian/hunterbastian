extends CharacterBody3D
## Third-person capsule. WASD to move, mouse to look, Space to jump, Shift to run.

@export var walk_speed := 6.0
@export var run_speed := 12.0
@export var jump_velocity := 6.5
@export var mouse_sensitivity := 0.0025

@onready var pivot: Node3D = $CameraPivot

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("jump", KEY_SPACE)
	_add_key("run", KEY_SHIFT)
	position.y = TerrainGen.height(position.x, position.z) + 1.5


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation.y -= event.relative.x * mouse_sensitivity
		pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * mouse_sensitivity, -1.2, 0.6)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (Basis(Vector3.UP, pivot.rotation.y) * Vector3(input.x, 0.0, input.y)).normalized()
	var speed := run_speed if Input.is_action_pressed("run") else walk_speed
	velocity.x = move_toward(velocity.x, dir.x * speed, speed * delta * 8.0)
	velocity.z = move_toward(velocity.z, dir.z * speed, speed * delta * 8.0)
	move_and_slide()

	if position.y < -20.0:
		position = Vector3(-20.0, TerrainGen.height(-20.0, 0.0) + 2.0, 0.0)
		velocity = Vector3.ZERO


func _add_key(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)
