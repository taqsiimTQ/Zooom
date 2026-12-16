extends CharacterBody3D

# Unity applies forces at 50 Hz to a 1.5 kg body.
const MASS := 1.5
const STEP := 0.02
const ACCEL := 4500.0 * STEP / MASS
const GROUND := 1
const WALL := 2
const HEIGHT := 2.455644

@onready var camera: Camera3D = $Camera
@onready var launcher: MeshInstance3D = $Camera/Launcher
@onready var rope: MeshInstance3D = $Rope
var targetable := false
var attached := false
var anchor := Vector3.ZERO
var rope_end := Vector3.ZERO
var rest_length := 0.0
var grace := 0.0
var cooldown := 0.0
var wall_side := 0
var crouched := false

func _ready():
	get_viewport().size_changed.connect(position_launcher)
	position_launcher()

func position_launcher():
	var view := get_viewport().get_visible_rect().size
	launcher.position.x = minf(1.06, 0.59625 * view.aspect())

func _unhandled_input(event):
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(deg_to_rad(-event.screen_relative.x * 0.1))
		camera.rotation.x = clampf(camera.rotation.x - deg_to_rad(event.screen_relative.y * 0.1), -PI/2, PI/2)

func ray(origin: Vector3, offset: Vector3, layers: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + offset, layers)
	return get_world_3d().direct_space_state.intersect_ray(query)

func launch(pad: Area3D):
	velocity.y = 0
	velocity += pad.global_basis.y * 50.0 / MASS
	grace = 0
	cooldown = 0.25

func crouch(active: bool):
	if active == crouched:
		return
	var shift := (HEIGHT - 1.0) * 0.5
	if not active and test_move(global_transform, Vector3.UP * shift * 2):
		return
	crouched = active
	$Collision.shape.height = 1.0 if active else HEIGHT
	position.y += -shift if active else shift
	camera.position.y = 0.288 if active else 0.707

func _physics_process(dt: float):
	var move := Input.get_vector("left","right","forward","back")
	var slide := Input.is_action_pressed("slide")
	var grounded := is_on_floor() and velocity.y <= 0
	cooldown -= dt
	grace = 0.2 if grounded else grace - dt
	var normal := Vector3.ZERO
	wall_side = 0
	if not grounded and move.y < 0 and not ray(position, Vector3.DOWN * 2, GROUND):
		for side in [1,-1]:
			var hit := ray(position, basis.x * side * 0.7, WALL)
			if hit and absf(hit.normal.y) <= cos(deg_to_rad(70)):
				wall_side = side
				normal = hit.normal
				break
	crouch(slide and not wall_side)
	var jump := Input.is_action_pressed("jump") and cooldown <= 0
	if wall_side:
		var along := normal.cross(Vector3.UP).normalized()
		if along.dot(-basis.z) < 0:
			along = -along
		velocity += along * 100.0 / MASS * dt
		velocity.y = Input.get_axis("slide","climb") * 1.5
		if jump:
			velocity += (normal - basis.z) * 8.0
			velocity.y = 16.5
			cooldown = 0.25
			grace = 0
		elif move.x * wall_side >= 0:
			velocity -= normal * 100.0 / MASS * dt
	else:
		var local := basis.inverse() * velocity
		var flat := Vector2(local.x,local.z)
		if grounded and crouched:
			flat = flat.move_toward(Vector2.ZERO,3.6 * dt)
			move.y = 0
		for axis in 2:
			if grounded and not crouched and move[axis] * flat[axis] <= 0:
				flat[axis] *= maxf(0,1 - 10.5 * dt)
			if flat[axis] * signf(move[axis]) < 20:
				var air := 0.5 if axis == 0 else 0.25
				flat[axis] += move[axis] * ACCEL * (1.0 if grounded else air) * dt
		if grounded:
			flat = flat.limit_length(50 if crouched else 20)
		velocity = basis * Vector3(flat.x,velocity.y,flat.y)
		if grounded and get_floor_normal().y < 0.999:
			var floor_n := get_floor_normal()
			velocity += Vector3.DOWN.slide(floor_n).normalized() * 50 * floor_n.angle_to(Vector3.UP) / (PI/4) * dt
		if jump and grace > 0:
			velocity.y = 1100.0 * STEP / MASS
			cooldown = 0.25
			grace = 0
		else:
			velocity.y -= 30.1333 * dt
	camera.rotation.z = lerpf(camera.rotation.z,wall_side * deg_to_rad(15),5 * dt)
	grapple(dt)
	move_and_slide()
	draw_rope(dt)

func grapple(dt: float):
	var hit := ray(camera.global_position,-camera.global_basis.z * 100,GROUND | WALL)
	targetable = not hit.is_empty()
	if Input.is_action_just_pressed("grapple") and targetable:
		attached = true
		anchor = hit.position
		rest_length = position.distance_to(anchor)
		rope_end = launcher.global_position
	if not Input.is_action_pressed("grapple"):
		attached = false
	if attached:
		var offset := anchor - position
		var distance := offset.length()
		var stretch := distance - clampf(distance,rest_length * 0.25,rest_length * 0.8)
		if stretch != 0:
			var direction := offset.normalized()
			var force := 30 * stretch - 7 * velocity.dot(direction)
			velocity += direction * force * (4.5 / MASS) * dt

func draw_rope(dt: float):
	rope.visible = attached
	var aim := Basis.IDENTITY
	if attached:
		var delta_local := camera.to_local(anchor) - launcher.position
		if delta_local.length_squared() > 0.001 and absf(delta_local.normalized().y) < 0.9999:
			aim = Basis.looking_at(delta_local)
	launcher.basis = launcher.basis.slerp(aim,5 * dt).orthonormalized()
	if attached:
		var tip := launcher.global_position - launcher.global_basis.z * 0.14
		rope_end = rope_end.lerp(anchor,8 * dt)
		var line := rope_end - tip
		if line.length() > 0.001:
			var up := Vector3.RIGHT if absf(line.normalized().y) > 0.99 else Vector3.UP
			rope.global_transform = Transform3D(Basis.looking_at(line,up).scaled_local(Vector3(1,1,line.length())),tip + line/2)
