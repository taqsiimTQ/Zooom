extends Node
## The gravity gun. Hold left mouse to fall toward an anchor, right mouse to blast off any surface.

signal targetable_changed(is_targetable: bool)
signal surface_in_range_changed(in_range: bool)
signal blasted

const MAX_RANGE := 60.0
const AIM_SPEED := 5.0
# Pull: a short hover, then gravity points at the anchor instead of down.
const HOVER_TIME := 0.12
const RAMP_TIME := 0.25
const PULL_ACCEL := 90.0
const MAX_PULL_SPEED := 46.0
const CURVE_DAMPING := 1.6
const ARRIVE_DISTANCE := 7.0
const HOLD_DISTANCE := 2.2
const ARRIVE_RESPONSE := 9.0
# Blast: works on any surface this close to where you are looking.
const BLAST_RANGE := 6.0
const BLAST_PUSH := 15.0
const BLAST_LIFT := 6.0
const BLAST_COOLDOWN := 0.6
const BLAST_MAX_RISE := 20.0
# Blasting a sloped floor also throws you the way it faces. Ice is fast enough without it.
const SLOPE_BOOST := 1.2
const GLASS := 4
const SCENERY := 8
# Bodies in the "slingshots" group sit on this layer: you fly through them and keep your speed.
const SLINGSHOT := 32
const SLINGSHOT_RELEASE := 4.0
const CORE_SKIP := 10.0

var targetable := false
var surface_in_range := false
var attached := false
var anchor := Vector3.ZERO

var _pull_time := 0.0
var _blast_cooldown := 0.0
var _recoil := 0.0
var _stride := 0.0
var _stride_amount := 0.0
var _lag := 0.0
var _anchor_body: Node3D
var _anchor_local := Vector3.ZERO
var _launcher_rest := Vector3.ZERO

var _player: CharacterBody3D
var _camera: Camera3D
var _launcher: Node3D
var _fx: Node3D

## Connects the gun to the player, camera, and visual effects.
func setup(player: CharacterBody3D, camera: Camera3D, launcher: Node3D, fx: Node3D) -> void:
	_player = player
	_camera = camera
	_launcher = launcher
	_launcher_rest = launcher.position
	_fx = fx
	_fx.setup(camera, launcher.get_node("Muzzle"))
	if not get_viewport().size_changed.is_connected(position_launcher):
		get_viewport().size_changed.connect(position_launcher)
	position_launcher()

## Keeps the launcher offset fitted to the current viewport aspect ratio.
func position_launcher() -> void:
	if _launcher == null:
		return
	var view := get_viewport().get_visible_rect().size
	_launcher_rest.x = minf(0.6, 0.3375 * view.aspect())

## Updates targeting, then applies the pull and blast to the player's velocity.
func step(dt: float) -> void:
	var look := -_camera.global_basis.z
	var hit: Dictionary = _player.ray(_camera.global_position, look * MAX_RANGE, _player.GROUND | _player.WALL | SLINGSHOT)
	# A core you are about to fly through must not block aiming at the next one.
	if not hit.is_empty() and hit.collider.is_in_group("slingshots") and _camera.global_position.distance_to(hit.position) < CORE_SKIP / 2.0:
		hit = _player.ray(_camera.global_position + look * CORE_SKIP, look * (MAX_RANGE - CORE_SKIP), _player.GROUND | _player.WALL | SLINGSHOT)
	_set_targetable(not hit.is_empty())
	if Input.is_action_just_pressed("grapple") and targetable and _player.grab.held == null:
		_attach(hit)
	if attached and (not Input.is_action_pressed("grapple") or not is_instance_valid(_anchor_body)):
		_detach()
	_step_blast(dt, look)
	if attached:
		_step_pull(dt)

func _attach(hit: Dictionary) -> void:
	attached = true
	_pull_time = 0.0
	_anchor_body = hit.collider
	_anchor_local = _anchor_body.to_local(hit.position)
	anchor = hit.position
	_fx.show_anchor(anchor, hit.normal)

func _detach() -> void:
	attached = false
	_anchor_body = null
	_fx.hide_anchor()

func _step_pull(dt: float) -> void:
	_pull_time += dt
	# The anchor sticks to moving platforms and flipping cubes.
	anchor = _anchor_body.to_global(_anchor_local)
	_player.velocity.y += _player.movement.GRAVITY * dt
	if _pull_time < HOVER_TIME:
		_player.velocity.y = lerpf(_player.velocity.y, 0.0, minf(1.0, 14.0 * dt))
		return
	var offset := anchor - _player.global_position
	var dist := offset.length()
	if dist < 0.01:
		return
	var direction := offset / dist
	if _anchor_body.is_in_group("slingshots"):
		if dist < SLINGSHOT_RELEASE:
			_detach()
			return
	elif dist < ARRIVE_DISTANCE:
		# Settle just short of the anchor instead of bouncing around it.
		var wanted := direction * (dist - HOLD_DISTANCE) * ARRIVE_RESPONSE
		_player.velocity = _player.velocity.lerp(wanted, minf(1.0, ARRIVE_RESPONSE * dt))
		return
	var toward := _player.velocity.dot(direction)
	var sideways := _player.velocity - direction * toward
	_player.velocity -= sideways * minf(1.0, CURVE_DAMPING * dt)
	var top_speed: float = MAX_PULL_SPEED * _player.movement.pace
	if toward < top_speed:
		var ramp := minf(1.0, (_pull_time - HOVER_TIME) / RAMP_TIME)
		_player.velocity += direction * minf(PULL_ACCEL * ramp * dt, top_speed - toward)

func _step_blast(dt: float, look: Vector3) -> void:
	_blast_cooldown = maxf(0.0, _blast_cooldown - dt)
	var hit: Dictionary = _player.ray(_camera.global_position, look * BLAST_RANGE, _player.GROUND | _player.WALL | GLASS | SCENERY | SLINGSHOT)
	if hit.is_empty() == surface_in_range:
		surface_in_range = not surface_in_range
		surface_in_range_changed.emit(surface_in_range)
	if not surface_in_range or _blast_cooldown > 0.0 or not Input.is_action_just_pressed("blast"):
		return
	_blast_cooldown = BLAST_COOLDOWN
	if attached:
		_detach()
	# Cancel any speed into the surface, then push straight back from where the gun points.
	var normal: Vector3 = hit.normal
	_player.velocity -= normal * minf(0.0, _player.velocity.dot(normal))
	# Floors push up fully. Walls only add a small lift, so they cannot be climbed by aiming down.
	var flatness := absf(normal.y)
	var push := -look * BLAST_PUSH
	push.y *= flatness
	if normal.y > -0.5:
		_player.velocity.y = maxf(_player.velocity.y, 0.0)
		push.y += BLAST_LIFT * (1.0 - flatness)
	if normal.y > 0.5 and not _player.on_ice:
		push += Vector3(normal.x, 0.0, normal.z) * BLAST_PUSH * SLOPE_BOOST
	if hit.collider.has_method("push_at"):
		hit.collider.push_at(hit.position, 2.5)
	_player.velocity += push
	_player.velocity.y = minf(_player.velocity.y, BLAST_MAX_RISE)
	_player.consume_jump()
	_player.movement.hold_course(0.35)
	_recoil = 1.0
	_fx.blast(hit.position, hit.normal)
	blasted.emit()

func _set_targetable(value: bool) -> void:
	if value != targetable:
		targetable = value
		targetable_changed.emit(value)

## Small gun motion from footsteps and vertical speed, so the view has some life.
func _sway(dt: float) -> Vector3:
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var walking: bool = _player.is_on_floor() and not _player.movement.sliding
	_stride += minf(speed, 22.0) * dt * 0.62
	_stride_amount = lerpf(_stride_amount, clampf(speed / 20.0, 0.0, 1.0) if walking else 0.0, minf(1.0, 8.0 * dt))
	_lag = lerpf(_lag, clampf(-_player.velocity.y * 0.0022, -0.05, 0.05), minf(1.0, 9.0 * dt))
	return Vector3(cos(_stride) * 0.012, -absf(sin(_stride)) * 0.016, 0.0) * _stride_amount + Vector3.UP * _lag

## Points the gun at the anchor, applies recoil, and drives the effects after movement.
func update_visuals(dt: float) -> void:
	if attached and is_instance_valid(_anchor_body):
		anchor = _anchor_body.get_global_transform_interpolated() * _anchor_local
	_recoil = move_toward(_recoil, 0.0, dt * 4.0)
	_launcher.position = _launcher_rest + Vector3(0.0, 0.03, 0.22) * _recoil * _recoil + _sway(dt)
	var aim := Basis.IDENTITY
	var carried: Node3D = _player.grab.held
	if attached or carried != null:
		var delta_local := _camera.to_local(anchor if attached else carried.global_position) - _launcher.position
		if delta_local.length_squared() > 0.001 and absf(delta_local.normalized().y) < 0.9999:
			aim = Basis.looking_at(delta_local)
	_launcher.basis = _launcher.basis.slerp(aim, minf(1.0, AIM_SPEED * dt)).orthonormalized()
	var pull := 0.0
	if attached:
		pull = clampf((_pull_time - HOVER_TIME) / RAMP_TIME, 0.0, 1.0) * clampf(_player.velocity.length() / (MAX_PULL_SPEED * _player.movement.pace), 0.0, 1.0)
	_fx.update(dt, anchor, attached, pull, carried != null)
