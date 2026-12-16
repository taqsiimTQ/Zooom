extends Node

const WALL_FORCE := 100.0
const WALL_CHECK_DIST := 0.7
const GROUND_CLEARANCE := 2.0
const WALL_ANGLE_LIMIT_DEG := 70.0
const CLIMB_SPEED := 1.5
const WALL_JUMP_PUSH := 8.0
const WALL_JUMP_Y := 16.5

var wall_side := 0
var wall_normal := Vector3.ZERO
var _max_wall_normal_y := cos(deg_to_rad(WALL_ANGLE_LIMIT_DEG))
var _player: CharacterBody3D

## Initializes wall-run detection and movement with the player body.
func setup(player: CharacterBody3D) -> void:
	_player = player

## Detects whether the player is airborne beside a runnable wall and returns the side (-1, 0, 1).
func detect(grounded: bool, move: Vector2) -> int:
	wall_side = 0
	wall_normal = Vector3.ZERO
	if not grounded and move.y < 0.0 and not _player.ray(_player.position, Vector3.DOWN * GROUND_CLEARANCE, _player.GROUND):
		for side in [1, -1]:
			var hit: Dictionary = _player.ray(_player.position, _player.basis.x * side * WALL_CHECK_DIST, _player.WALL)
			if hit and absf(hit.normal.y) <= _max_wall_normal_y:
				wall_side = side
				wall_normal = hit.normal
				break
	return wall_side

## Applies wall-run propulsion, vertical climb/descend control, and wall-jump impulses.
func step(dt: float, move: Vector2, jump: bool) -> void:
	var along := wall_normal.cross(Vector3.UP).normalized()
	if along.dot(-_player.basis.z) < 0.0:
		along = -along
	_player.velocity += along * WALL_FORCE / _player.MASS * dt
	_player.velocity.y = Input.get_axis("slide", "climb") * CLIMB_SPEED
	if jump:
		_player.velocity += (wall_normal - _player.basis.z) * WALL_JUMP_PUSH
		_player.velocity.y = WALL_JUMP_Y
		_player.consume_jump()
	elif move.x * wall_side >= 0.0:
		_player.velocity -= wall_normal * WALL_FORCE / _player.MASS * dt
