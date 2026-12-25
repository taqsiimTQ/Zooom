extends Node
## Hold E on a floating part to move it with the mouse. It snaps into its marked spot when it gets
## close. Letting go early sends it back to where it was floating.

signal hint_changed(text: String)

const REACH := 70.0
const MIN_DISTANCE := 8.0
const LAYERS := 15
const HINT_GRAB := "Hold E  grab"
const HINT_CARRY := "Move it to the glowing outline"

var held: Node3D

var _hint := ""
var _player: CharacterBody3D
var _camera: Camera3D

func setup(player: CharacterBody3D, camera: Camera3D) -> void:
	_player = player
	_camera = camera

func step() -> void:
	var from := _camera.global_position
	var look := -_camera.global_basis.z
	if held == null:
		var part := _find_part(from, look)
		if part != null:
			part.aimed_at()
			# Holding E and sweeping onto the next part also works, which keeps a run fast.
			if Input.is_action_pressed("grab"):
				held = part
				part.grab(_player)
	elif not Input.is_action_pressed("grab"):
		held.release()
	if held != null and not held.held:
		held = null
	if held != null:
		# Carried as far away as its spot, so pointing at the spot is all it takes.
		var distance := clampf(from.distance_to(held.rest), MIN_DISTANCE, REACH)
		held.move_to(from + look * distance)
		_set_hint(HINT_CARRY)
	else:
		_set_hint(HINT_GRAB if _find_part(from, look) != null else "")

func _find_part(from: Vector3, look: Vector3) -> Node3D:
	var hit: Dictionary = _player.ray(from, look * REACH, LAYERS)
	if hit.is_empty() or not hit.collider.has_method("can_grab") or not hit.collider.can_grab():
		return null
	return hit.collider

func _set_hint(text: String) -> void:
	if text != _hint:
		_hint = text
		hint_changed.emit(text)
