extends Node
## Wall running and wall jumping. Hold W beside a runnable wall while in the air.

# Starts at running speed and keeps building for as long as the player stays on the wall.
const START_SPEED := 20.0
const START_ACCEL := 45.0
const TOP_SPEED := 36.0
const BUILD_ACCEL := 13.0
const CLIMB_SPEED := 3.0
# Upward or downward speed at contact settles smoothly instead of stopping dead.
const SETTLE := 45.0
const MAX_ENTRY_RISE := 7.0
const STICK_SPEED := 6.0
const WALL_CHECK_DIST := 0.95
const GROUND_CLEARANCE := 2.0
const WALL_ANGLE_LIMIT_DEG := 70.0
const WALL_JUMP_PUSH := 9.0
const WALL_JUMP_FORWARD := 5.0
const WALL_JUMP_Y := 16.0
# After a wall jump the wall is ignored briefly, or it would cancel the jump.
const REGRAB_DELAY := 0.25
# A jump pressed just after running off the end still counts.
const LATE_JUMP_TIME := 0.15
const SCENERY := 8

var wall_side := 0
var wall_normal := Vector3.ZERO
var _last_normal := Vector3.ZERO
var _late_jump := 0.0
var _regrab := 0.0
var _max_wall_normal_y := cos(deg_to_rad(WALL_ANGLE_LIMIT_DEG))
var _player: CharacterBody3D

func setup(player: CharacterBody3D) -> void:
	_player = player

## Finds a runnable wall beside the player and returns its side (-1 left, 0 none, 1 right).
func detect(dt: float, grounded: bool, move: Vector2) -> int:
	var was_running := wall_side != 0
	wall_side = 0
	_regrab -= dt
	_late_jump = 0.0 if grounded else _late_jump - dt
	if grounded or move.y >= 0.0 or _regrab > 0.0:
		return 0
	if _player.ray(_player.position, Vector3.DOWN * GROUND_CLEARANCE, _player.GROUND):
		return 0
	if was_running and _touch(-wall_normal):
		# Already on it: keep hold even if the player looks around.
		wall_side = 1 if _player.basis.x.dot(wall_normal) < 0.0 else -1
	else:
		for side in [1, -1]:
			if _touch(_player.basis.x * side):
				wall_side = side
				break
	if wall_side != 0:
		_last_normal = wall_normal
		_late_jump = LATE_JUMP_TIME
	return wall_side

func _touch(direction: Vector3) -> bool:
	var hit: Dictionary = _player.ray(_player.position, direction * WALL_CHECK_DIST, _player.WALL | SCENERY)
	if hit.is_empty() or not _is_runnable(hit.collider) or absf(hit.normal.y) > _max_wall_normal_y:
		return false
	wall_normal = hit.normal
	return true

func _is_runnable(body: CollisionObject3D) -> bool:
	return body.collision_layer & _player.WALL != 0

func step(dt: float, move: Vector2) -> void:
	var along := wall_normal.cross(Vector3.UP).normalized()
	var speed := _player.velocity.dot(along)
	# Keep going the way the player already moves; look direction only decides from a standstill.
	if (speed if absf(speed) > 5.0 else along.dot(-_player.basis.z)) < 0.0:
		along = -along
		speed = -speed
	var pace: float = _player.movement.pace
	if speed < START_SPEED * pace:
		speed = minf(START_SPEED * pace, maxf(speed, 0.0) + START_ACCEL * dt)
	elif speed < TOP_SPEED * pace:
		speed = minf(TOP_SPEED * pace, speed + BUILD_ACCEL * pace * dt)
	var rise := minf(_player.velocity.y, MAX_ENTRY_RISE)
	rise = move_toward(rise, Input.get_axis("slide", "climb") * CLIMB_SPEED, SETTLE * dt)
	# Steering away from the wall lets go of it.
	var push := 4.0 if move.x * wall_side < 0.0 else -STICK_SPEED
	_player.velocity = along * speed + Vector3(wall_normal.x, 0.0, wall_normal.z).normalized() * push + Vector3.UP * rise

## Jumps off the current wall, or one left a moment ago. Returns whether it did.
func try_jump(pressed: bool) -> bool:
	if not pressed or _late_jump <= 0.0:
		return false
	var away := Vector3(_last_normal.x, 0.0, _last_normal.z).normalized()
	var into := minf(0.0, _player.velocity.dot(away))
	_player.velocity += away * (WALL_JUMP_PUSH - into) - _player.basis.z * WALL_JUMP_FORWARD
	_player.velocity.y = WALL_JUMP_Y
	_player.consume_jump()
	_player.movement.hold_course(1.0)
	_player.wall_jumped.emit()
	_regrab = REGRAB_DELAY
	_late_jump = 0.0
	wall_side = 0
	return true
