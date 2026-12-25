extends Camera3D
## First-person view. Physics moves the player 60 times a second; the view is placed every
## drawn frame between those steps, so it stays smooth on any monitor.

const SENSITIVITY := 0.1
const STAND_Y := 0.707
const CROUCH_Y := 0.288
const SIDE_OFFSET := -0.11
const BASE_FOV := 60.0
const SPEED_FOV := 9.0
const SPEED_FOV_FROM := 20.0
const SPEED_FOV_TO := 46.0
const WALL_TILT := 11.0
const STRAFE_TILT := 1.2
const TILT_SPEED := 9.0
const CROUCH_EASE := 14.0
const LAND_SPRING := 170.0
const LAND_DAMPING := 20.0

## Up and down look angle, in radians.
var pitch := 0.0
## Extra field of view asked for by the gravity gun effects.
var extra_fov := 0.0

var _player: CharacterBody3D
var _tilt := 0.0
var _eye := STAND_Y
var _crouch_offset := 0.0
var _land := 0.0
var _land_speed := 0.0
var _fov := BASE_FOV

func setup(player: CharacterBody3D) -> void:
	_player = player
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	snap_to_body()

func _unhandled_input(event: InputEvent) -> void:
	if _player == null:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_player.rotate_y(deg_to_rad(-event.screen_relative.x * SENSITIVITY))
		pitch = clampf(pitch - deg_to_rad(event.screen_relative.y * SENSITIVITY), -PI / 2, PI / 2)

## Changes eye height. The body shifts at once, the view eases there.
func set_crouched(active: bool, body_shift: float) -> void:
	var eye := CROUCH_Y if active else STAND_Y
	_crouch_offset += _eye - eye - body_shift
	_eye = eye

func land(speed: float) -> void:
	_land_speed -= minf(speed * 0.11, 3.2)

## Lines the camera up exactly with the body, so physics aims from the true position.
func snap_to_body() -> void:
	_place(_player.global_position)

## Places the camera for the frame about to be drawn.
func follow(dt: float) -> void:
	_crouch_offset = lerpf(_crouch_offset, 0.0, 1.0 - exp(-CROUCH_EASE * dt))
	# A long frame must not blow up the spring.
	var spring_dt := minf(dt, 0.033)
	_land_speed += (-LAND_SPRING * _land - LAND_DAMPING * _land_speed) * spring_dt
	_land += _land_speed * spring_dt
	var side: float = _player.wall_run.wall_side * deg_to_rad(WALL_TILT)
	if side == 0.0:
		side = -Input.get_axis("left", "right") * deg_to_rad(STRAFE_TILT)
	_tilt = lerpf(_tilt, side, 1.0 - exp(-TILT_SPEED * dt))
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var rush := clampf(inverse_lerp(SPEED_FOV_FROM, SPEED_FOV_TO, speed / _player.movement.pace), 0.0, 1.0)
	_fov = lerpf(_fov, BASE_FOV + SPEED_FOV * rush, 1.0 - exp(-6.0 * dt))
	fov = _fov + extra_fov
	_place(_player.get_global_transform_interpolated().origin)

func _place(body: Vector3) -> void:
	var look := Basis(Vector3.UP, _player.rotation.y)
	var eye := look.x * SIDE_OFFSET + Vector3.UP * (_eye + _crouch_offset + _land)
	global_transform = Transform3D(look * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, _tilt), body + eye)
