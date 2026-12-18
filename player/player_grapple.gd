extends Node

signal targetable_changed(is_targetable: bool)

const MAX_RANGE := 100.0
const SPRING_DAMPING := 7.0
const MIN_PULL_ACCEL := 45.0
const MAX_PULL_ACCEL := 85.0
const PULL_PER_METER := 2.5
const AIM_SPEED := 5.0
const ROPE_SPEED := 8.0

var targetable := false
var attached := false
var anchor := Vector3.ZERO
var rope_end := Vector3.ZERO
var rest_length := 0.0

var _player: CharacterBody3D
var _camera: Camera3D
var _launcher: MeshInstance3D
var _rope: MeshInstance3D

## Initializes grapple physics and visuals, and connects viewport resize updates.
func setup(player: CharacterBody3D, camera: Camera3D, launcher: MeshInstance3D, rope: MeshInstance3D) -> void:
	_player = player
	_camera = camera
	_launcher = launcher
	_rope = rope
	if not get_viewport().size_changed.is_connected(position_launcher):
		get_viewport().size_changed.connect(position_launcher)
	position_launcher()

## Keeps the launcher offset fitted to the current viewport aspect ratio.
func position_launcher() -> void:
	if _launcher == null:
		return
	var view := get_viewport().get_visible_rect().size
	_launcher.position.x = minf(1.06, 0.59625 * view.aspect())

## Updates target detection, grapple attach/detach state, and spring pull velocity.
func step(dt: float) -> void:
	var hit: Dictionary = _player.ray(_camera.global_position, -_camera.global_basis.z * MAX_RANGE, _player.GROUND | _player.WALL)
	var next_targetable := not hit.is_empty()
	if next_targetable != targetable:
		targetable = next_targetable
		targetable_changed.emit(targetable)
	if Input.is_action_just_pressed("grapple") and targetable:
		attached = true
		anchor = hit.position
		rest_length = _player.position.distance_to(anchor)
		rope_end = _launcher.global_position
	if not Input.is_action_pressed("grapple"):
		attached = false
	if attached:
		var offset := anchor - _player.position
		var dist := offset.length()
		if dist > 0.5:
			var direction := offset / dist
			var away_speed := _player.velocity.dot(-direction)
			if away_speed > 0.0:
				_player.velocity += direction * away_speed * minf(1.0, SPRING_DAMPING * dt)
			var pull_accel := clampf(MIN_PULL_ACCEL + dist * PULL_PER_METER, MIN_PULL_ACCEL, MAX_PULL_ACCEL)
			_player.velocity += direction * pull_accel * dt

## Updates launcher orientation and rope cable transform after player movement.
func draw_rope(dt: float) -> void:
	_rope.visible = attached
	var aim := Basis.IDENTITY
	if attached:
		var delta_local := _camera.to_local(anchor) - _launcher.position
		if delta_local.length_squared() > 0.001 and absf(delta_local.normalized().y) < 0.9999:
			aim = Basis.looking_at(delta_local)
	_launcher.basis = _launcher.basis.slerp(aim, AIM_SPEED * dt).orthonormalized()
	if attached:
		var tip := _launcher.global_position - _launcher.global_basis.z * 0.14
		rope_end = rope_end.lerp(anchor, ROPE_SPEED * dt)
		var line := rope_end - tip
		if line.length() > 0.001:
			var up := Vector3.RIGHT if absf(line.normalized().y) > 0.99 else Vector3.UP
			_rope.global_transform = Transform3D(Basis.looking_at(line, up).scaled_local(Vector3(1, 1, line.length())), tip + line / 2)
