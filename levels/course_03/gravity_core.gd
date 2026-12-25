extends Node3D
## A caged gravity core to pull toward and fly through. Only its look moves; nothing blocks the player.

const CORE_SPIN := 0.7
const CAGE_SPIN := 0.22
const BOB_HEIGHT := 0.12

@onready var _core: Node3D = $Core
@onready var _cage: Node3D = $Cage
var _time := 0.0

func _process(dt: float) -> void:
	_time += dt
	_core.rotation = Vector3(_time * CORE_SPIN * 0.6, _time * CORE_SPIN, 0.0)
	_core.scale = Vector3.ONE * (1.0 + 0.04 * sin(_time * 3.0))
	_cage.rotation.y = -_time * CAGE_SPIN
	position.y = sin(_time * 1.4) * BOB_HEIGHT
