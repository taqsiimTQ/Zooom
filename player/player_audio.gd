extends Node
## All sounds the player makes: one-shots for events, loops that follow speed and state.

const STEP_LENGTH := 4.6
const LOOP_FADE := 9.0
const STEPS_METAL := [preload("res://assets/sfx/step_metal_1.wav"), preload("res://assets/sfx/step_metal_2.wav"), preload("res://assets/sfx/step_metal_3.wav"), preload("res://assets/sfx/step_metal_4.wav")]
const JUMP := preload("res://assets/sfx/jump.wav")
const WALL_JUMP := preload("res://assets/sfx/wall_jump.wav")
const LAND := preload("res://assets/sfx/land.wav")
const SLIDE_START := preload("res://assets/sfx/slide_start.wav")
const BLAST := preload("res://assets/sfx/blast.wav")
const PULL_START := preload("res://assets/sfx/pull_start.wav")
const PULL_END := preload("res://assets/sfx/pull_end.wav")
const GRAB := preload("res://assets/sfx/part_move.wav")
# Loudest level of each loop, in linear volume.
const LOOPS := {
	"wind": [preload("res://assets/sfx/loop_wind.wav"), 0.5],
	"slide": [preload("res://assets/sfx/loop_slide.wav"), 0.3],
	"ice": [preload("res://assets/sfx/loop_ice.wav"), 0.3],
	"wall": [preload("res://assets/sfx/loop_wall_run.wav"), 0.32],
	"pull": [preload("res://assets/sfx/loop_pull.wav"), 0.4],
	"carry": [preload("res://assets/sfx/loop_carry.wav"), 0.2],
}

var _player: CharacterBody3D
var _shots: AudioStreamPlayer
var _loops := {}
var _walked := 0.0
var _last_step := -1
var _pulling := false
var _carrying := false

func setup(player: CharacterBody3D) -> void:
	_player = player
	_shots = AudioStreamPlayer.new()
	var voices := AudioStreamPolyphonic.new()
	voices.polyphony = 16
	_shots.stream = voices
	add_child(_shots)
	_shots.play()
	for key in LOOPS:
		var loop := AudioStreamPlayer.new()
		loop.stream = LOOPS[key][0]
		loop.volume_linear = 0.0
		add_child(loop)
		_loops[key] = loop
	player.jumped.connect(_shot.bind(JUMP, 0.4))
	player.wall_jumped.connect(_shot.bind(WALL_JUMP, 0.55))
	player.slide_started.connect(_shot.bind(SLIDE_START, 0.35))
	player.landed.connect(func(speed): _shot(LAND, clampf(speed / 40.0, 0.18, 0.75)))
	player.grapple.blasted.connect(_shot.bind(BLAST, 0.75))

func update(dt: float) -> void:
	# Loops follow how fast this feels for the current course.
	var speed: float = _player.velocity.length() / _player.movement.pace
	var flat := Vector2(_player.velocity.x, _player.velocity.z).length()
	var relative: float = flat / _player.movement.pace
	var on_floor := _player.is_on_floor()
	var on_wall: bool = _player.wall_run.wall_side != 0
	var sliding: bool = _player.movement.sliding and on_floor
	var on_ice: bool = sliding and _player.on_ice
	if _player.grapple.attached != _pulling:
		_pulling = not _pulling
		_shot(PULL_START if _pulling else PULL_END, 0.45 if _pulling else 0.3)
	if (_player.grab.held != null) != _carrying:
		_carrying = not _carrying
		if _carrying:
			_shot(GRAB, 0.4)
	var rush := clampf(inverse_lerp(16.0, 48.0, speed), 0.0, 1.0)
	var pace := clampf(relative / 35.0, 0.0, 1.0)
	_set_loop("wind", rush * rush, 0.8 + rush * 0.5, dt)
	_set_loop("slide", pace if sliding and not on_ice else 0.0, 0.8 + pace * 0.4, dt)
	_set_loop("ice", pace if on_ice else 0.0, 0.8 + pace * 0.4, dt)
	_set_loop("wall", 1.0 if on_wall else 0.0, 0.75 + relative / 90.0, dt)
	_set_loop("pull", 1.0 if _pulling else 0.0, 0.8 + clampf(speed / 46.0, 0.0, 1.0) * 0.7, dt)
	_set_loop("carry", 1.0 if _carrying else 0.0, 1.0, dt)
	_step_feet(dt, flat, (on_floor and not sliding) or on_wall)

## Stops everything, for the win and fall screens.
func silence() -> void:
	_shots.stop()
	for loop in _loops.values():
		loop.stop()

func _step_feet(dt: float, speed: float, touching: bool) -> void:
	if not touching or speed < 2.0:
		# The first step after starting to move comes quickly.
		_walked = STEP_LENGTH * 0.7
		return
	_walked += speed * dt
	if _walked < STEP_LENGTH:
		return
	_walked = fmod(_walked, STEP_LENGTH)
	var pick := (_last_step + randi_range(1, STEPS_METAL.size() - 1)) % STEPS_METAL.size()
	_last_step = pick
	_shot(STEPS_METAL[pick], 0.14 if _player.crouch_controller.crouched else 0.32)

func _set_loop(key: String, amount: float, pitch: float, dt: float) -> void:
	var loop: AudioStreamPlayer = _loops[key]
	var target: float = amount * LOOPS[key][1]
	loop.volume_linear = lerpf(loop.volume_linear, target, 1.0 - exp(-LOOP_FADE * dt))
	loop.pitch_scale = pitch
	if target > 0.0 and not loop.playing:
		loop.play(randf() * loop.stream.get_length())
	elif target == 0.0 and loop.playing and loop.volume_linear < 0.002:
		loop.stop()

func _shot(sound: AudioStream, volume: float) -> void:
	if not _shots.playing:
		return
	var voice: AudioStreamPlaybackPolyphonic = _shots.get_stream_playback()
	voice.play_stream(sound, 0.0, linear_to_db(volume), randf_range(0.94, 1.06))
