class_name Guy
extends CharacterBody3D
## The player: walks, scratches his head, lies down to sleep, and carries the plate.

enum State { FREE, SCRATCHING, LYING_DOWN, SLEEPING, GETTING_UP }

## Ground speed at which the walk animation's feet do not slide when played at normal speed.
const WALK_CLIP_SPEED := 0.933
const LOOPING_CLIPS: Array[StringName] = [&"idle", &"idle_carry", &"walk", &"walk_carry", &"sleep"]
const JACKET_SHADER := preload("res://shaders/jacket.gdshader")
const EYES_CLOSED := preload("res://assets/textures/guy_head_eyes_closed.png")

@export var walk_speed := 1.5
@export var turn_speed := 9.0
@export var pick_up_distance := 1.3
@export var mouse_sensitivity := 0.003

var state := State.FREE
var plate: Node3D = null

var _eyes_open: Texture2D
var _head_material: StandardMaterial3D
var _plate_socket: BoneAttachment3D
var _blink_timer := 2.0

@onready var model: Node3D = $Model
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var animation: AnimationPlayer = model.find_child("AnimationPlayer")


func _ready() -> void:
	for clip in LOOPING_CLIPS:
		animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animation.animation_finished.connect(_on_animation_finished)
	_set_up_head()
	_set_up_jacket()
	_plate_socket = BoneAttachment3D.new()
	_plate_socket.name = "PlateSocket"
	model.find_child("Skeleton3D").add_child(_plate_socket)
	_plate_socket.bone_name = "Plate"
	spring_arm.add_excluded_object(get_rid())
	animation.play(&"idle")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		spring_arm.rotation.x = clampf(spring_arm.rotation.x - event.relative.y * mouse_sensitivity, -1.2, 0.25)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed(&"interact"):
		_use_plate()
	elif event.is_action_pressed(&"scratch_head"):
		_scratch_head()
	elif event.is_action_pressed(&"lie_down"):
		_toggle_lying()


func _physics_process(delta: float) -> void:
	var direction := Vector3.ZERO
	if state == State.FREE:
		var stick := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		direction = Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, camera_pivot.global_rotation.y)
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	velocity.y = 0.0 if is_on_floor() else velocity.y + get_gravity().y * delta
	move_and_slide()

	if state == State.FREE:
		if direction.length() > 0.1:
			# The model looks along +Z.
			model.rotation.y = lerp_angle(model.rotation.y, atan2(direction.x, direction.z), minf(turn_speed * delta, 1.0))
			_play(&"walk", direction.length() * walk_speed / WALK_CLIP_SPEED)
		else:
			_play(&"idle")
	_update_eyes(delta)


## The plate he could pick up right now, or null.
func plate_in_reach() -> Node3D:
	for candidate: Node3D in get_tree().get_nodes_in_group(&"plates"):
		if candidate != plate and candidate.global_position.distance_to(global_position) < pick_up_distance:
			return candidate
	return null


func _use_plate() -> void:
	if state != State.FREE:
		return
	if plate:
		var forward := model.global_basis.z.normalized()
		plate.reparent(get_parent())
		plate.global_transform = Transform3D(Basis.IDENTITY, global_position + forward * 0.5 + Vector3.UP * 0.005)
		plate = null
	else:
		plate = plate_in_reach()
		if plate:
			plate.reparent(_plate_socket, false)
			plate.transform = Transform3D.IDENTITY


func _scratch_head() -> void:
	if state == State.FREE:
		state = State.SCRATCHING
		_play(&"scratch_head")


func _toggle_lying() -> void:
	if state == State.FREE:
		state = State.LYING_DOWN
		_play(&"lie_down")
	elif state == State.SLEEPING:
		state = State.GETTING_UP
		animation.play(_clip(&"lie_down"), 0.2, -1.4, true)


func _on_animation_finished(_clip_name: StringName) -> void:
	match state:
		State.SCRATCHING, State.GETTING_UP:
			state = State.FREE
		State.LYING_DOWN:
			state = State.SLEEPING
			_play(&"sleep")


## Uses the version of a clip made for holding the plate, when there is one.
func _clip(clip: StringName) -> StringName:
	var carrying := StringName(clip + "_carry")
	return carrying if plate and animation.has_animation(carrying) else clip


func _play(clip: StringName, speed := 1.0) -> void:
	animation.play(_clip(clip), 0.2, speed)


func _set_up_head() -> void:
	var head: MeshInstance3D = model.find_child("Guy_Head")
	_head_material = head.get_active_material(0).duplicate()
	_eyes_open = _head_material.albedo_texture
	head.set_surface_override_material(0, _head_material)


func _set_up_jacket() -> void:
	var jacket: MeshInstance3D = model.find_child("Guy_Jacket")
	var material := ShaderMaterial.new()
	material.shader = JACKET_SHADER
	material.set_shader_parameter(&"albedo_texture", (jacket.get_active_material(0) as StandardMaterial3D).albedo_texture)
	jacket.set_surface_override_material(0, material)


## Blinks now and then, and keeps his eyes shut while he sleeps.
func _update_eyes(delta: float) -> void:
	_blink_timer -= delta
	if _blink_timer < -0.12:
		_blink_timer = randf_range(2.0, 5.0)
	var closed := state == State.SLEEPING or _blink_timer < 0.0
	_head_material.albedo_texture = EYES_CLOSED if closed else _eyes_open
