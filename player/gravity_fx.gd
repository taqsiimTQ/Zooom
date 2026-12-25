extends Node3D
## Visuals for the gravity gun: the floating anchor orb, crystals falling into it,
## the orb held in the gun's claws, the wall blast, and the screen rush.

const ORB_SHADER = preload("res://player/shaders/gravity_orb.gdshader")
const WAVE_SHADER = preload("res://player/shaders/gravity_wave.gdshader")
const RUSH_SHADER = preload("res://player/shaders/gravity_rush.gdshader")
const PINK := Color(1.0, 0.25, 0.75)
const VIOLET := Color(0.45, 0.18, 1.0)
const CRYSTALS := 30
const CRYSTAL_RADIUS := 4.5
const RUSH_FOV := 12.0

var _camera: Camera3D
var _orb: MeshInstance3D
var _gun_orb: MeshInstance3D
var _shockwave: MeshInstance3D
var _crystals: MultiMeshInstance3D
var _burst: CPUParticles3D
var _light: OmniLight3D
var _rush: ColorRect
var _normal := Vector3.UP
var _seeds: Array[Vector4] = []
var _time := 0.0
var _show := 0.0
var _carry := 0.0
var _pull := 0.0
var _blast_time := 1.0

func setup(camera: Camera3D, muzzle: Node3D) -> void:
	_camera = camera
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_orb = _make_orb(self)
	_shockwave = _make_orb(self)
	_shockwave.mesh = QuadMesh.new()
	_shockwave.mesh.size = Vector2(7.0, 7.0)
	_shockwave.material_override.shader = WAVE_SHADER
	_gun_orb = _make_orb(muzzle)
	_gun_orb.position.z = -0.08
	_light = OmniLight3D.new()
	_light.light_color = PINK
	_light.omni_range = 9.0
	add_child(_light)
	_make_crystals()
	_make_burst()
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_rush = ColorRect.new()
	_rush.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rush.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rush.material = ShaderMaterial.new()
	_rush.material.shader = RUSH_SHADER
	layer.add_child(_rush)
	_orb.hide()
	_shockwave.hide()
	_crystals.hide()
	_light.hide()
	_rush.hide()

func show_anchor(at: Vector3, normal: Vector3) -> void:
	_normal = normal
	_show = 0.0
	_orb.global_position = at

func hide_anchor() -> void:
	pass # update() shrinks the orb away once the gun lets go.

func blast(at: Vector3, normal: Vector3) -> void:
	_blast_time = 0.0
	_shockwave.global_position = at + normal * 0.1
	var up := Vector3.RIGHT if absf(normal.y) > 0.9 else Vector3.UP
	_shockwave.global_basis = Basis.looking_at(normal, up)
	_burst.global_position = at + normal * 0.2
	_burst.direction = normal
	_burst.restart()

func update(dt: float, anchor: Vector3, attached: bool, pull: float, carrying: bool) -> void:
	_time += dt
	_show = move_toward(_show, 1.0 if attached else 0.0, dt * (9.0 if attached else 5.0))
	_pull = lerpf(_pull, pull, minf(1.0, 10.0 * dt))
	_update_anchor(anchor, attached)
	_update_blast(dt)
	_carry = move_toward(_carry, 1.0 if carrying else 0.0, dt * 6.0)
	var charge := 0.045 + 0.035 * maxf(_show, _carry) + 0.004 * sin(_time * 9.0)
	_gun_orb.scale = Vector3.ONE * charge
	var kick := maxf(0.0, 1.0 - _blast_time * 3.0)
	_camera.extra_fov = RUSH_FOV * _pull + 6.0 * kick
	var strength := clampf(_pull + kick * 0.6, 0.0, 1.0)
	_rush.visible = strength > 0.01
	if _rush.visible:
		var center := Vector2(0.5, 0.5)
		if attached and not _camera.is_position_behind(anchor):
			center = _camera.unproject_position(anchor) / get_viewport().get_visible_rect().size
		_rush.material.set_shader_parameter("center", center.clamp(Vector2.ZERO, Vector2.ONE))
		_rush.material.set_shader_parameter("strength", strength)

func _update_anchor(anchor: Vector3, attached: bool) -> void:
	var on := _show > 0.0
	_orb.visible = on
	_crystals.visible = on
	_light.visible = on
	if not on:
		return
	var dist := _camera.global_position.distance_to(anchor)
	# Grows with distance so a far anchor is still easy to see.
	var radius := clampf(dist * 0.028, 0.35, 1.6)
	if attached:
		_orb.global_position = anchor + _normal * radius
	var pop := _show * (1.0 + 0.6 * sin(_show * PI))
	_orb.scale = Vector3.ONE * maxf(0.001, radius * pop * (1.0 + 0.05 * sin(_time * 14.0)))
	_light.global_position = _orb.global_position
	_light.light_energy = lerpf(0.8, 4.0, clampf(dist / 20.0, 0.0, 1.0)) * _show
	var size := radius / 0.9
	for i in CRYSTALS:
		var s := _seeds[i]
		var t := fmod(s.w + _time * 1.5, 1.0)
		var axis := Vector3(s.x, s.y, s.z)
		var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
		var fall := 1.0 - t * t
		var pos := side.rotated(axis, t * 5.0 + s.w * TAU) * CRYSTAL_RADIUS * fall * size
		var grow := sin(t * PI) * _show * size
		var shape := Basis.IDENTITY
		if pos.length() > 0.01:
			var to_center := -pos.normalized()
			shape = Basis.looking_at(to_center, Vector3.RIGHT if absf(to_center.y) > 0.99 else Vector3.UP)
		shape = shape.scaled_local(Vector3(0.09, 0.09, 0.2 + 0.7 * t) * maxf(grow, 0.001))
		_crystals.multimesh.set_instance_transform(i, Transform3D(shape, _orb.global_position + pos))

func _update_blast(dt: float) -> void:
	_blast_time = minf(1.0, _blast_time + dt)
	var t := _blast_time / 0.45
	_shockwave.visible = t < 1.0
	if t < 1.0:
		_shockwave.material_override.set_shader_parameter("progress", t)

func _make_orb(parent: Node) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	var orb := MeshInstance3D.new()
	orb.mesh = mesh
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.material_override = ShaderMaterial.new()
	orb.material_override.shader = ORB_SHADER
	parent.add_child(orb)
	return orb

func _crystal_mesh() -> BoxMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	var mesh := BoxMesh.new()
	mesh.material = material
	return mesh

func _make_crystals() -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _crystal_mesh()
	multi.instance_count = CRYSTALS
	for i in CRYSTALS:
		var axis := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		_seeds.append(Vector4(axis.x, axis.y, axis.z, randf()))
		multi.set_instance_color(i, VIOLET.lerp(PINK, randf()))
	_crystals = MultiMeshInstance3D.new()
	_crystals.multimesh = multi
	_crystals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crystals.custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000)
	add_child(_crystals)

func _make_burst() -> void:
	_burst = CPUParticles3D.new()
	_burst.mesh = _crystal_mesh()
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.amount = 36
	_burst.lifetime = 0.55
	_burst.spread = 75.0
	_burst.gravity = Vector3.ZERO
	_burst.initial_velocity_min = 5.0
	_burst.initial_velocity_max = 16.0
	_burst.damping_min = 12.0
	_burst.damping_max = 20.0
	_burst.scale_amount_min = 0.03
	_burst.scale_amount_max = 0.11
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	_burst.scale_amount_curve = shrink
	_burst.color = PINK
	_burst.hue_variation_min = -0.12
	_burst.hue_variation_max = 0.0
	add_child(_burst)
