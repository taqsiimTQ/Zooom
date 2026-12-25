extends Node3D
## A two-part sliding door that opens when the player comes near and closes behind them.

const OPEN_SOUND := preload("res://assets/sfx/door.wav")
const SPEED := 2.6
const CLOSED_COLOR := Color(1.0, 0.08, 0.05)
const OPEN_COLOR := Color(0.1, 1.0, 0.45)

## How far each half slides into the wall.
@export var slide := 7.0

@onready var _left: AnimatableBody3D = $Left
@onready var _right: AnimatableBody3D = $Right
var _left_rest := Vector3.ZERO
var _right_rest := Vector3.ZERO
var _open := 0.0
var _target := 0.0
var _lamp := StandardMaterial3D.new()
var _sound := AudioStreamPlayer3D.new()

func _ready() -> void:
	_left_rest = _left.position
	_right_rest = _right.position
	_lamp.emission_enabled = true
	_set_lamp(CLOSED_COLOR)
	$LampA.material_override = _lamp
	$LampB.material_override = _lamp
	_sound.stream = OPEN_SOUND
	_sound.unit_size = 14.0
	_sound.max_distance = 80.0
	_sound.volume_db = -6.0
	add_child(_sound)
	$Sensor.body_entered.connect(func(_body: Node3D) -> void: _move_to(1.0))
	$Sensor.body_exited.connect(func(_body: Node3D) -> void: _move_to(0.0))

func _move_to(target: float) -> void:
	if target == _target or not is_inside_tree():
		return
	_target = target
	_set_lamp(OPEN_COLOR if target > 0.5 else CLOSED_COLOR)
	_sound.pitch_scale = 1.0 if target > 0.5 else 0.85
	_sound.play()

func _set_lamp(color: Color) -> void:
	_lamp.albedo_color = color
	_lamp.emission = color

func _physics_process(dt: float) -> void:
	if _open == _target:
		return
	_open = move_toward(_open, _target, SPEED * dt)
	var offset := Vector3.RIGHT * slide * smoothstep(0.0, 1.0, _open)
	_left.position = _left_rest + offset
	_right.position = _right_rest - offset
