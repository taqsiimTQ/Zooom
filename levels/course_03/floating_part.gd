@tool
extends AnimatableBody3D
## A broken piece of wall drifting in the air. The player can carry it, and it snaps flat into its
## marked spot when it gets close. It always hovers a little and dips gently when landed on.

const Builder = preload("res://levels/course_03/shard_builder.gd")
const LOCK_SOUND := preload("res://assets/sfx/part_lock.wav")
const FOLLOW_SPEED := 14.0
# How close to its spot a carried part must be before it snaps in.
const SNAP_RADIUS := 4.5
const SNAP_TIME := 0.18
const RETURN_TIME := 0.6
# How far it swings past the end of a snap before settling.
const OVERSHOOT := 0.9
const DRIFT_TURN := 0.25
const GLOW := Color(0.85, 0.3, 1.0, 0.35)
const OUTLINE := Color(0.4, 0.82, 1.0)
# Hover.
const BOB_HEIGHT := 0.22
const BOB_SPEED := 1.3
const SWAY := 0.022
# Reaction to weight and impacts.
const SPRING := 38.0
const DAMPING := 6.5
const LANDING_KICK := 0.2
const MAX_KICK := 4.5
const STAND_WEIGHT := 5.0
const TIP_PER_METER := 0.035
const MAX_TIP := 0.12

enum State { DRIFTING, HELD, SNAPPING, LOCKED, RETURNING }

@export var polygon: PackedVector2Array
@export var thickness := 1.6
@export var face_material: Material
@export var edge_material: Material
## The spot the part snaps into, in world space.
@export var rest := Vector3.ZERO

var held: bool:
	get: return _state == State.HELD
var _state := State.DRIFTING
var _progress := 0.0
var _start := Transform3D.IDENTITY
var _goal := Transform3D.IDENTITY
# Where it floats until it is placed.
var _float_home := Transform3D.IDENTITY
var _target := Vector3.ZERO
var _carrier: Node3D
var _layer := 0
var _aimed := false
var _outline: MeshInstance3D
var _outline_material := StandardMaterial3D.new()
var _sound: AudioStreamPlayer3D
# Where the part rests, before hover and impacts are added.
var _home := Transform3D.IDENTITY
var _time := 0.0
var _dip := 0.0
var _dip_speed := 0.0
var _tip := Vector3.ZERO
var _tip_speed := Vector3.ZERO
var _stood_at := Vector3.ZERO
var _stood := false
var _glow := StandardMaterial3D.new()

func _ready() -> void:
	Builder.build(self, polygon, thickness, face_material, edge_material)
	_home = global_transform
	_time = position.z * 1.7
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = GLOW
	if Engine.is_editor_hint():
		return
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 14.0
	_sound.max_distance = 90.0
	_sound.volume_db = -5.0
	add_child(_sound)
	_float_home = _home
	_layer = collision_layer
	_make_outline()

## A glowing copy of the part that shows where it will snap in.
func _make_outline() -> void:
	_outline_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_outline = MeshInstance3D.new()
	_outline.mesh = $Mesh.mesh
	_outline.material_override = _outline_material
	_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outline.top_level = true
	_outline.visible = false
	add_child(_outline)
	_outline.global_transform = Transform3D(Basis.IDENTITY, rest)

func can_grab() -> bool:
	return _state == State.DRIFTING or _state == State.RETURNING

## Called by the player every step while looking at this part.
func aimed_at() -> void:
	_aimed = true

func grab(carrier: Node3D) -> void:
	_state = State.HELD
	_carrier = carrier
	_target = _home.origin
	# No collision while carried, so it can never shove or trap the player.
	collision_layer = 0
	$Mesh.material_overlay = _glow

func move_to(target: Vector3) -> void:
	_target = target

func release() -> void:
	if _state == State.HELD:
		_fly_to(_float_home, State.RETURNING)

func _fly_to(goal: Transform3D, state: State) -> void:
	_state = state
	_start = _home
	_goal = goal
	_progress = 0.0
	$Mesh.material_overlay = null

func _fly(dt: float) -> void:
	var snapping := _state == State.SNAPPING
	_progress = minf(1.0, _progress + dt / (SNAP_TIME if snapping else RETURN_TIME))
	var eased := smoothstep(0.0, 1.0, _progress)
	var turn := Basis(_start.basis.get_rotation_quaternion().slerp(_goal.basis.get_rotation_quaternion(), eased))
	if snapping:
		var left := _progress - 1.0
		eased = 1.0 + (OVERSHOOT + 1.0) * left * left * left + OVERSHOOT * left * left
	_home = Transform3D(turn, _start.origin.lerp(_goal.origin, eased))
	if _progress >= 1.0:
		_state = State.LOCKED if snapping else State.DRIFTING

func _carry(dt: float) -> void:
	var weight := 1.0 - exp(-FOLLOW_SPEED * dt)
	_home.origin = _home.origin.lerp(_target, weight)
	_home.basis = Basis(_home.basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, weight))
	if _home.origin.distance_to(rest) < SNAP_RADIUS:
		_fly_to(Transform3D(Basis.IDENTITY, rest), State.SNAPPING)
		_sound.stream = LOCK_SOUND
		_sound.play()

## Turns solid again after being carried, once it is not inside the player.
func _solidify() -> void:
	if _carrier == null or held:
		return
	var box: AABB = $Mesh.get_aabb().grow(0.6)
	if not box.has_point(_home.affine_inverse() * _carrier.global_position):
		collision_layer = _layer
		_carrier = null

func _update_outline() -> void:
	_outline.visible = held or (_aimed and can_grab())
	_aimed = false
	_outline_material.albedo_color = Color(OUTLINE, (0.4 if held else 0.2) + 0.1 * sin(_time * 7.0))

## Called by the player on touchdown.
func landed_on(at: Vector3, speed: float) -> void:
	push_at(at, minf(speed * LANDING_KICK, MAX_KICK))

## Called by the player every step while standing here.
func stood_on(at: Vector3) -> void:
	_stood = true
	_stood_at = at

func push_at(at: Vector3, strength: float) -> void:
	_dip_speed -= strength
	_tip_speed += _tip_axis(at) * strength * 1.2

func _tip_axis(at: Vector3) -> Vector3:
	var arm := at - _home.origin
	return Vector3(arm.z, 0.0, -arm.x) * TIP_PER_METER

func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += dt
	_update_outline()
	if _state == State.DRIFTING:
		_home.basis = _home.basis.rotated(Vector3(0.0, 1.0, 0.3).normalized(), DRIFT_TURN * dt).orthonormalized()
	elif held:
		_carry(dt)
	elif _state != State.LOCKED:
		_fly(dt)
	_solidify()
	var load_push := -STAND_WEIGHT if _stood else 0.0
	var load_tip := _tip_axis(_stood_at) * 14.0 if _stood else Vector3.ZERO
	_stood = false
	_dip_speed += (load_push - SPRING * _dip - DAMPING * _dip_speed) * dt
	_dip += _dip_speed * dt
	_tip_speed += (load_tip - SPRING * _tip - DAMPING * _tip_speed) * dt
	_tip = (_tip + _tip_speed * dt).limit_length(MAX_TIP)
	var sway := _tip + Vector3(sin(_time * 0.9), 0.0, cos(_time * 0.7)) * SWAY
	var pose := _home
	pose.origin.y += _dip + sin(_time * BOB_SPEED) * BOB_HEIGHT
	pose.basis = Basis(sway.normalized(), sway.length()) * pose.basis
	global_transform = pose
