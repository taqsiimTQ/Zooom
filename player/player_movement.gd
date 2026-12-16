extends Node

const SLIDE_DECEL := 3.6
const GROUND_STOP_RATE := 10.5
const MAX_WALK_SPEED := 20.0
const MAX_SLIDE_SPEED := 50.0
const AIR_STRAFE_MULT := 0.5
const AIR_ACCEL_MULT := 0.25
const SLOPE_FORCE := 50.0
const JUMP_IMPULSE := 1100.0
const GRAVITY := 30.1333
const LAUNCH_IMPULSE := 50.0

var _player: CharacterBody3D
var _accel := 0.0
var _jump_velocity := 0.0

## Initializes ground and air locomotion using the player's physics constants.
func setup(player: CharacterBody3D) -> void:
	_player = player
	_accel = 4500.0 * _player.STEP / _player.MASS
	_jump_velocity = JUMP_IMPULSE * _player.STEP / _player.MASS

## Launches the player upward along a jump pad's orientation.
func launch(pad: Area3D) -> void:
	_player.velocity.y = 0.0
	_player.velocity += pad.global_basis.y * LAUNCH_IMPULSE / _player.MASS
	_player.consume_jump()

## Steps standard ground/air movement, sliding, slopes, jumping, and gravity.
func step(dt: float, move: Vector2, grounded: bool, crouched: bool, jump: bool) -> void:
	var local := _player.basis.inverse() * _player.velocity
	var flat := Vector2(local.x, local.z)
	if grounded and crouched:
		flat = flat.move_toward(Vector2.ZERO, SLIDE_DECEL * dt)
		move.y = 0.0
	for axis in 2:
		if grounded and not crouched and move[axis] * flat[axis] <= 0:
			flat[axis] *= maxf(0.0, 1.0 - GROUND_STOP_RATE * dt)
		if flat[axis] * signf(move[axis]) < MAX_WALK_SPEED:
			var air := AIR_STRAFE_MULT if axis == 0 else AIR_ACCEL_MULT
			flat[axis] += move[axis] * _accel * (1.0 if grounded else air) * dt
	if grounded:
		flat = flat.limit_length(MAX_SLIDE_SPEED if crouched else MAX_WALK_SPEED)
	_player.velocity = _player.basis * Vector3(flat.x, _player.velocity.y, flat.y)
	if grounded and _player.get_floor_normal().y < 0.999:
		var floor_n := _player.get_floor_normal()
		_player.velocity += Vector3.DOWN.slide(floor_n).normalized() * SLOPE_FORCE * floor_n.angle_to(Vector3.UP) / (PI / 4) * dt
	if _player.can_jump(jump):
		_player.velocity.y = _jump_velocity
		_player.consume_jump()
	else:
		_player.velocity.y -= GRAVITY * dt
