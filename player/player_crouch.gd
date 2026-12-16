extends Node

signal crouch_changed(active: bool)

const STAND_HEIGHT := 2.455644
const CROUCH_HEIGHT := 1.0

var crouched := false
var _player: CharacterBody3D
var _collision: CollisionShape3D

## Initializes crouch handling with the player body and capsule collision shape.
func setup(player: CharacterBody3D, collision: CollisionShape3D) -> void:
	_player = player
	_collision = collision

## Toggles crouch state when ceiling clearance allows standing back up.
func set_crouched(active: bool) -> void:
	if active == crouched:
		return
	var shift := (STAND_HEIGHT - CROUCH_HEIGHT) * 0.5
	if not active and _player.test_move(_player.global_transform, Vector3.UP * shift * 2):
		return
	crouched = active
	(_collision.shape as CapsuleShape3D).height = CROUCH_HEIGHT if active else STAND_HEIGHT
	_player.position.y += -shift if active else shift
	crouch_changed.emit(active)
