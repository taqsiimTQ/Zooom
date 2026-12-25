extends CharacterBody3D

signal targetable_changed(is_targetable: bool)
signal surface_in_range_changed(in_range: bool)
signal jumped
signal wall_jumped
signal slide_started
signal landed(speed: float)

const GROUND := 1
const WALL := 2
const JUMP_COOLDOWN := 0.25
const COYOTE_TIME := 0.15
const JUMP_BUFFER := 0.13
const SOFT_LANDING := 4.0

@onready var camera: Camera3D = $Camera
@onready var crouch_controller: Node = $Crouch
@onready var movement: Node = $Movement
@onready var wall_run: Node = $WallRun
@onready var grapple: Node = $Grapple
@onready var grab: Node = $Grab
@onready var audio: Node = $Audio

var targetable := false
var on_ice := false
var on_grip := false
var grace := 0.0
var cooldown := 0.0
var _jump_buffer := 0.0

func _ready() -> void:
	camera.setup(self)
	crouch_controller.setup(self, $Collision)
	movement.setup(self)
	wall_run.setup(self)
	grab.setup(self, camera)
	grapple.setup(self, camera, $Camera/Launcher, $GravityFx)
	audio.setup(self)
	crouch_controller.crouch_changed.connect(camera.set_crouched)
	grapple.targetable_changed.connect(_on_targetable_changed)
	grapple.surface_in_range_changed.connect(surface_in_range_changed.emit)

func _on_targetable_changed(is_targetable: bool) -> void:
	targetable = is_targetable
	targetable_changed.emit(is_targetable)

## Performs a 3D physics raycast using a start position, offset vector, and collision mask.
func ray(origin: Vector3, offset: Vector3, layers: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + offset, layers)
	return get_world_3d().direct_space_state.intersect_ray(query)

## Returns whether the floor underfoot is in the given group.
func _floor_is(group: String) -> bool:
	var hit := ray(global_position, Vector3.DOWN * 2.4, collision_mask)
	return not hit.is_empty() and hit.collider.is_in_group(group)

## Lets floating parts feel the player's landing and weight.
func _press_floor(was_on_floor: bool, fall_speed: float) -> void:
	if not is_on_floor():
		return
	if not was_on_floor and fall_speed > SOFT_LANDING:
		camera.land(fall_speed)
		landed.emit(fall_speed)
	var hit := ray(global_position, Vector3.DOWN * 2.4, collision_mask)
	if hit.is_empty() or not hit.collider.has_method("stood_on"):
		return
	hit.collider.stood_on(hit.position)
	if not was_on_floor:
		hit.collider.landed_on(hit.position, fall_speed)

## Launches the player from a jump pad.
func launch(pad: Area3D) -> void:
	movement.launch(pad)

## Returns whether a buffered or grounded jump can trigger.
func can_jump(jump_pressed: bool) -> bool:
	return jump_pressed and grace > 0.0

## Resets coyote grace and applies jump cooldown.
func consume_jump() -> void:
	cooldown = JUMP_COOLDOWN
	grace = 0.0
	_jump_buffer = 0.0
	movement.cancel_short_jump()

func _physics_process(dt: float) -> void:
	camera.snap_to_body()
	var move := Input.get_vector("left", "right", "forward", "back")
	var slide := Input.is_action_pressed("slide")
	# The gravity pull lifts the player off any floor, including ice.
	var grounded: bool = is_on_floor() and velocity.y <= 0.0 and not grapple.attached
	on_ice = grounded and _floor_is("ice")
	on_grip = grounded and _floor_is("grip")
	cooldown -= dt
	grace = COYOTE_TIME if grounded else grace - dt
	# A press slightly before landing or touching a wall is remembered.
	_jump_buffer = JUMP_BUFFER if Input.is_action_just_pressed("jump") else _jump_buffer - dt
	var pressed := _jump_buffer > 0.0 and cooldown <= 0.0
	var wall_side: int = wall_run.detect(dt, grounded, move)
	crouch_controller.set_crouched(slide and wall_side == 0)
	if wall_run.try_jump(pressed and not grounded):
		pass
	elif wall_side != 0:
		movement.sliding = false
		wall_run.step(dt, move)
	else:
		var jump := pressed or (Input.is_action_pressed("jump") and cooldown <= 0.0)
		movement.step(dt, move, grounded, crouch_controller.crouched, jump)
	grab.step()
	grapple.step(dt)
	var fall_speed := maxf(0.0, -velocity.y)
	var was_on_floor := is_on_floor()
	move_and_slide()
	_press_floor(was_on_floor, fall_speed)

func _process(dt: float) -> void:
	camera.follow(dt)
	grapple.update_visuals(dt)
	audio.update(dt)
