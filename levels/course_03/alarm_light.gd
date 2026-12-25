extends OmniLight3D
## Slow red pulse for the hull breach alarm.

@export var offset := 0.0
const SPEED := 0.55

var _time := 0.0
var _energy := 0.0

func _ready() -> void:
	_energy = light_energy

func _process(dt: float) -> void:
	_time += dt
	light_energy = _energy * pow(0.5 + 0.5 * sin((_time * SPEED + offset) * TAU), 2.0)
