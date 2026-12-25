extends Node
## Ground, air, slide, and ice movement. Speed gained is kept and steered rather than cut off.

const WALK_SPEED := 20.0
const GROUND_ACCEL := 75.0
# Letting go of the keys glides to a stop: strong at speed, gentle at the end.
const GLIDE_DRAG := 2.2
const GLIDE_STOP := 10.0
# Above walking speed: bleed off slowly and swing toward where the player steers.
const OVERSPEED_LOSS := 9.0
const GROUND_TURN := 12.0
const AIR_ACCEL := 45.0
const AIR_TURN := 3.5
# Crouching while fast slides, crouching while slow walks quietly.
const CROUCH_SPEED := 9.0
# "grip" floors bring anything faster down to walking speed.
const GRIP_BRAKE := 130.0
const SLIDE_MIN_SPEED := 11.0
const SLIDE_BOOST := 7.0
const SLIDE_BOOST_LIMIT := 30.0
const SLIDE_BOOST_DELAY := 1.2
const SLIDE_FRICTION := 6.0
const SLIDE_TURN := 2.5
const MAX_SLIDE_SPEED := 50.0
const SLOPE_FORCE := 50.0
const JUMP_VELOCITY := 13.6
const GRAVITY := 23.0
# Extra gravity while rising with jump let go, so a tap is a small hop.
const SHORT_JUMP_GRAVITY := 2.2
# Matched to GRAVITY so jump pads still throw the player along the same path.
const LAUNCH_VELOCITY := 29.12
# Ice: no grip to slow you down, quick sideways steering, and speed carries off the end.
const ICE_MAX_SPEED := 42.0
const ICE_ACCEL := 60.0
const ICE_STEER_ACCEL := 85.0
const ICE_STEER_SPEED := 22.0
const ICE_SIDE_GRIP := 2.5
const ICE_BRAKE := 10.0

## Scales running, sliding, wall-run and pull speeds. Set per course.
var pace := 1.0
var sliding := false
var _jump_rising := false
var _boost_wait := 0.0
var _free_flight := 0.0
var _player: CharacterBody3D

func setup(player: CharacterBody3D) -> void:
	_player = player

## Launches the player upward along a jump pad's orientation.
func launch(pad: Area3D) -> void:
	_player.velocity.y = 0.0
	_player.velocity += pad.global_basis.y * LAUNCH_VELOCITY
	_player.consume_jump()

## After being thrown by a wall jump or blast, holding forward does not bend the path back.
func hold_course(time: float) -> void:
	_free_flight = time

## Something other than a normal jump took over the player's upward speed.
func cancel_short_jump() -> void:
	_jump_rising = false

func step(dt: float, move: Vector2, grounded: bool, crouched: bool, jump: bool) -> void:
	_boost_wait -= dt
	_free_flight -= dt
	var flat := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var wish := _player.basis * Vector3(move.x, 0.0, move.y)
	if not grounded:
		sliding = false
		flat = _air(dt, flat, wish)
	elif _player.on_ice:
		sliding = true
		_step_ice(dt, move)
		_try_jump(jump)
		return
	elif not _player.on_grip and crouched and (sliding or flat.length() > SLIDE_MIN_SPEED * pace) and flat.length() > CROUCH_SPEED * pace:
		flat = _slide(dt, flat, wish)
	else:
		sliding = false
		if _player.on_grip and flat.length() > WALK_SPEED * pace:
			flat = flat.limit_length(maxf(WALK_SPEED * pace, flat.length() - GRIP_BRAKE * dt))
		flat = _ground(dt, flat, wish, (CROUCH_SPEED if crouched else WALK_SPEED) * pace)
	_player.velocity = Vector3(flat.x, _player.velocity.y, flat.z)
	if _try_jump(jump):
		return
	var gravity := GRAVITY
	if _player.velocity.y <= 0.0:
		_jump_rising = false
	elif _jump_rising and not Input.is_action_pressed("jump"):
		gravity *= SHORT_JUMP_GRAVITY
	_player.velocity.y -= gravity * dt

func _try_jump(jump: bool) -> bool:
	if not _player.can_jump(jump):
		return false
	_player.velocity.y = JUMP_VELOCITY
	_player.consume_jump()
	_player.jumped.emit()
	_jump_rising = true
	return true

func _ground(dt: float, flat: Vector3, wish: Vector3, top_speed: float) -> Vector3:
	if wish.is_zero_approx():
		return flat.move_toward(Vector3.ZERO, (GLIDE_STOP + GLIDE_DRAG * flat.length()) * dt)
	var speed := flat.length()
	# Slow, or pulling hard against the current direction: just go where the player steers.
	if speed <= top_speed + 0.5 or flat.dot(wish) < 0.0:
		return flat.move_toward(wish * top_speed, GROUND_ACCEL * dt)
	return _turn(flat, wish, GROUND_TURN * dt) * maxf(top_speed, speed - OVERSPEED_LOSS * dt)

func _air(dt: float, flat: Vector3, wish: Vector3) -> Vector3:
	if wish.is_zero_approx():
		return flat
	var speed := flat.length()
	if speed > 1.0 and flat.dot(wish) > 0.0 and _free_flight <= 0.0:
		flat = _turn(flat, wish, AIR_TURN * dt) * speed
	var room := WALK_SPEED * pace - flat.dot(wish.normalized())
	if room > 0.0:
		flat += wish * minf(AIR_ACCEL * dt, room)
	# Steering never adds speed beyond a walk, and never takes away what was earned.
	return flat.limit_length(maxf(WALK_SPEED * pace, speed))

func _slide(dt: float, flat: Vector3, wish: Vector3) -> Vector3:
	var speed := flat.length()
	if not sliding:
		sliding = true
		if _boost_wait <= 0.0 and speed < SLIDE_BOOST_LIMIT * pace:
			speed = minf(speed + SLIDE_BOOST * pace, SLIDE_BOOST_LIMIT * pace)
			_boost_wait = SLIDE_BOOST_DELAY
			_player.slide_started.emit()
	speed = maxf(0.0, speed - SLIDE_FRICTION * dt)
	if not wish.is_zero_approx() and flat.dot(wish) > 0.0:
		flat = _turn(flat, wish, SLIDE_TURN * dt)
	flat = flat.normalized() * speed
	var normal := _player.get_floor_normal()
	if normal.y < 0.999:
		var down := Vector3.DOWN.slide(normal).normalized()
		flat += Vector3(down.x, 0.0, down.z) * SLOPE_FORCE * normal.angle_to(Vector3.UP) / (PI / 4) * dt
	return flat.limit_length(MAX_SLIDE_SPEED * pace)

## Returns the direction of motion swung toward the wished direction.
func _turn(flat: Vector3, wish: Vector3, amount: float) -> Vector3:
	return flat.normalized().slerp(wish.normalized(), minf(1.0, amount)).normalized()

## Slides along an icy slope: gravity does the work, the player steers.
func _step_ice(dt: float, move: Vector2) -> void:
	var local := _player.basis.inverse() * _player.velocity
	var flat := Vector2(local.x, local.z)
	if move.x != 0.0 and flat.x * signf(move.x) < ICE_STEER_SPEED * pace:
		flat.x += move.x * ICE_STEER_ACCEL * dt
	elif move.x == 0.0:
		flat.x *= maxf(0.0, 1.0 - ICE_SIDE_GRIP * dt)
	if move.y < 0.0 and flat.y > -WALK_SPEED * pace:
		flat.y += move.y * ICE_ACCEL * dt
	elif move.y > 0.0:
		flat.y = move_toward(flat.y, 0.0, ICE_BRAKE * dt)
	var normal := _player.get_floor_normal()
	var velocity := _player.basis * Vector3(flat.x, 0.0, flat.y)
	velocity += Vector3.DOWN.slide(normal) * SLOPE_FORCE * pace * dt
	velocity.y = 0.0
	velocity = velocity.limit_length(ICE_MAX_SPEED * pace)
	# Follow the slope down so fast slides stay glued to it.
	velocity.y = minf(0.0, -(normal.x * velocity.x + normal.z * velocity.z) / normal.y) - GRAVITY * dt
	_player.velocity = velocity
