extends Camera3D

const SENSITIVITY := 0.1
const STAND_Y := 0.707
const CROUCH_Y := 0.288
const TILT_DEGREES := 15.0
const TILT_SPEED := 5.0

var _player: CharacterBody3D

## Initializes the camera controller with a reference to the player body.
func setup(player: CharacterBody3D) -> void:
	_player = player

func _unhandled_input(event: InputEvent) -> void:
	if _player == null:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_player.rotate_y(deg_to_rad(-event.screen_relative.x * SENSITIVITY))
		rotation.x = clampf(rotation.x - deg_to_rad(event.screen_relative.y * SENSITIVITY), -PI / 2, PI / 2)

## Updates camera height when the player crouches or stands.
func set_crouched(active: bool) -> void:
	position.y = CROUCH_Y if active else STAND_Y

## Smoothly tilts the camera toward the active wall-run side.
func update_tilt(wall_side: int, dt: float) -> void:
	rotation.z = lerpf(rotation.z, wall_side * deg_to_rad(TILT_DEGREES), TILT_SPEED * dt)
