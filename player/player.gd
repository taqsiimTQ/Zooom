extends CharacterBody3D

signal targetable_changed(is_targetable: bool)

# Unity applies forces at 50 Hz to a 1.5 kg body.
const MASS := 1.5
const STEP := 0.02
const GROUND := 1
const WALL := 2
const JUMP_COOLDOWN := 0.25
const COYOTE_TIME := 0.2

@onready var camera: Camera3D = $Camera
@onready var crouch_controller: Node = $Crouch
@onready var movement: Node = $Movement
@onready var wall_run: Node = $WallRun
@onready var grapple: Node = $Grapple

var targetable := false
var grace := 0.0
var cooldown := 0.0

func _ready() -> void:
	camera.setup(self)
	crouch_controller.setup(self, $Collision)
	movement.setup(self)
	wall_run.setup(self)
	grapple.setup(self, camera, $Camera/Launcher, $Rope)
	crouch_controller.crouch_changed.connect(camera.set_crouched)
	grapple.targetable_changed.connect(_on_targetable_changed)

func _on_targetable_changed(is_targetable: bool) -> void:
	targetable = is_targetable
	targetable_changed.emit(is_targetable)

## Performs a 3D physics raycast using a start position, offset vector, and collision mask.
func ray(origin: Vector3, offset: Vector3, layers: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + offset, layers)
	return get_world_3d().direct_space_state.intersect_ray(query)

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

func _physics_process(dt: float) -> void:
	var move := Input.get_vector("left", "right", "forward", "back")
	var slide := Input.is_action_pressed("slide")
	var grounded := is_on_floor() and velocity.y <= 0.0
	cooldown -= dt
	grace = COYOTE_TIME if grounded else grace - dt
	var wall_side: int = wall_run.detect(grounded, move)
	crouch_controller.set_crouched(slide and wall_side == 0)
	var jump := Input.is_action_pressed("jump") and cooldown <= 0.0
	if wall_side != 0:
		wall_run.step(dt, move, jump)
	else:
		movement.step(dt, move, grounded, crouch_controller.crouched, jump)
	camera.update_tilt(wall_side, dt)
	grapple.step(dt)
	move_and_slide()
	grapple.draw_rope(dt)
