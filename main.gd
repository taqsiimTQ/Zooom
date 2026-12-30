extends Node3D

# Set to true to skip the menu and start the first course right away.
const AUTO_START := false
# "pace" scales how fast the player runs, slides, wall-runs and is pulled in that course.
const COURSES = [
	{"name": "Course 3: Cubes", "scene": preload("res://levels/course_03/level_3.tscn"), "pace": 0.7,
		"menu_view": {"from": Vector3(0.6, 87.5, 7.0), "to": Vector3(3.6, 91.3, 17.0)}},
	{"name": "Course 2: Spaceship", "scene": preload("res://levels/course_02/level_2.tscn"), "pace": 1.0,
		"menu_view": {"from": Vector3(-0.2, 15.9, 0.4), "to": Vector3(3.8, 16.4, 12.4)}},
	{"name": "Course 1: Grid", "scene": preload("res://levels/course_01/level_1.tscn"), "pace": 1.0,
		"menu_view": {"from": Vector3(-0.2, 15.9, 0.4), "to": Vector3(3.8, 16.4, 12.4)}},
]
const PLAYER = preload("res://player/player.tscn")
const RESTART = preload("res://assets/sfx/Re_Zero.mp3")
const WIN_SOUND = preload("res://assets/sfx/win.wav")
const FALL_SOUND = preload("res://assets/sfx/fall.wav")
enum State { INTRO, MENU, RUNNING, FALLING, RESULT, RESTARTING }

@onready var menu = $UI/Center/Menu
@onready var default_environment: Environment = $World.environment
var state := State.MENU
var level: Node3D
var player: CharacterBody3D
var destination: Marker3D
var elapsed := 0.0
var transition: Tween
var course_index := 0
var _intro_started := false

func _ready():
	get_tree().auto_accept_quit = false
	menu.get_node("Level").pressed.connect(cycle_level)
	menu.get_node("Level").text = COURSES[course_index].name
	menu.get_node("Fullscreen").pressed.connect(toggle_fullscreen)
	update_fullscreen_label()
	menu.get_node("Play").pressed.connect(play)
	menu.get_node("Exit").pressed.connect(exit_menu)
	if AUTO_START:
		$UI/Intro.queue_free()
		start_run()
	else:
		start_intro()

func start_intro():
	state = State.INTRO
	_intro_started = false
	$UI/Center.hide()
	$UI/Intro.show()
	$UI/Intro/Video.loop = false
	$UI/Intro/Video.finished.connect(finish_intro, CONNECT_ONE_SHOT)
	$UI/Intro/Video.play()

func finish_intro():
	if state != State.INTRO:
		return
	if has_node("UI/Intro"):
		$UI/Intro/Video.stop()
		$UI/Intro.hide()
		$UI/Intro.queue_free()
	show_menu()

func _process(_dt):
	if state == State.INTRO and has_node("UI/Intro"):
		var video := $UI/Intro/Video as VideoStreamPlayer
		if video.is_playing():
			_intro_started = true
		elif _intro_started:
			finish_intro()

func cycle_level():
	course_index = (course_index + 1) % COURSES.size()
	menu.get_node("Level").text = COURSES[course_index].name
	if state == State.MENU:
		show_backdrop()

func toggle_fullscreen():
	var mode := DisplayServer.window_get_mode()
	var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	update_fullscreen_label()

func update_fullscreen_label():
	var mode := DisplayServer.window_get_mode()
	var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	menu.get_node("Fullscreen").text = "Fullscreen: On" if is_full else "Fullscreen: Off"

func reset_run():
	if transition:
		transition.kill()
	Engine.time_scale = 1
	if level:
		remove_child(level)
		level.queue_free()
		level = null
		player = null
	$World.environment = default_environment
	$Sun.visible = true
	$Effects.stop()
	$UI/Fade.color = Color.TRANSPARENT
	$UI/Timer.hide()
	$UI/Crosshair.hide()
	$UI/GrabHint.hide()

func show_menu():
	show_backdrop()
	state = State.MENU
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.get_node("Title").text = "ZoooM"
	menu.get_node("Play").text = "Play"
	menu.get_node("Exit").text = "Quit"
	menu.get_node("Result").hide()
	$UI/Center.show()

func exit_menu():
	if state == State.MENU:
		quit_game()
	else:
		show_menu()

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()

func quit_game():
	set_process_unhandled_input(false)
	if transition:
		transition.kill()
	if player:
		player.audio.silence()
	if level:
		for sound in level.find_children("*", "AudioStreamPlayer3D", true, false):
			sound.stop()
	$Effects.stop()
	# Allow the audio mixer to release the active streams before teardown.
	await get_tree().create_timer(0.1, true, false, true).timeout
	get_tree().quit()

func load_level():
	level = COURSES[course_index].scene.instantiate()
	add_child(level)
	# A level can bring its own lighting mood.
	if level.has_node("LevelEnvironment"):
		$World.environment = level.get_node("LevelEnvironment").environment
	$Sun.visible = not level.has_node("Sun")

## Puts the chosen course behind the menu.
func show_backdrop():
	reset_run()
	load_level()
	var view: Dictionary = COURSES[course_index].menu_view
	$MenuCamera.look_at_from_position(view.from, view.to)
	$MenuCamera.reset_physics_interpolation()
	$MenuCamera.make_current()

func play():
	if state == State.MENU or state == State.RESULT:
		start_run()

func start_run():
	reset_run()
	state = State.RUNNING
	load_level()
	destination = level.get_node_or_null("pointB")
	player = PLAYER.instantiate()
	player.position = Vector3(-0.11842,15.17737,0.41811)
	if level.has_node("Spawn"):
		player.position = level.get_node("Spawn").position
	player.rotation.y = PI
	level.add_child(player)
	player.movement.pace = COURSES[course_index].pace
	player.camera.make_current()
	player.targetable_changed.connect(_on_player_targetable_changed)
	player.surface_in_range_changed.connect(func(_in_range): update_crosshair())
	player.grab.hint_changed.connect(func(text):
		$UI/GrabHint.text = text
		$UI/GrabHint.visible = text != "")
	update_crosshair()
	for pad in get_tree().get_nodes_in_group("pads"):
		pad.body_entered.connect(func(body):
			if body == player and state == State.RUNNING:
				player.launch(pad))
	for zone in get_tree().get_nodes_in_group("kill_zones"):
		zone.body_entered.connect(func(body):
			if body == player and state == State.RUNNING:
				finish(false))
	level.get_node("Goal").body_entered.connect(func(body):
		if body == player and state == State.RUNNING:
			finish(true))
	elapsed = 0
	$UI/Timer.text = "00:00.00"
	$UI/Timer.show()
	$UI/Crosshair.show()
	$UI/Center.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(dt):
	if state != State.RUNNING:
		return
	if destination:
		var platform := level.get_node("MovingPlatform") as AnimatableBody3D
		var next := platform.position.move_toward(destination.position,7 * dt)
		platform.position = next
		if next.is_equal_approx(destination.position):
			destination = level.get_node("pointA" if destination.name == "pointB" else "pointB")
	elapsed += dt
	var ticks := int(elapsed * 100)
	$UI/Timer.text = "%02d:%02d.%02d" % [ticks / 6000,ticks / 100 % 60,ticks % 100]
	if player.position.y < -80:
		finish(false)

func _on_player_targetable_changed(_is_targetable: bool) -> void:
	update_crosshair()

## White: nothing to pull to. Red: can pull. Pink ring: close enough to a surface to blast.
func update_crosshair():
	var color := Color.RED if player.targetable else Color.WHITE
	if player.grapple.surface_in_range:
		color = Color(1, 0.35, 0.85)
	$UI/Crosshair.text = "◉" if player.grapple.surface_in_range else "●"
	$UI/Crosshair.add_theme_color_override("font_color", color)

func finish(won: bool):
	player.process_mode = Node.PROCESS_MODE_DISABLED
	$UI/Crosshair.hide()
	$UI/GrabHint.hide()
	$UI/Timer.hide()
	player.audio.silence()
	$Effects.stream = WIN_SOUND if won else FALL_SOUND
	$Effects.play()
	transition = create_tween().set_ignore_time_scale()
	if won:
		$UI/Fade.color = Color(0,0,0,0.6)
		show_result(true)
		transition.tween_interval(10)
		transition.tween_callback(start_run)
	else:
		state = State.FALLING
		Engine.time_scale = 0.1
		$UI/Fade.color = Color(1,1,1,0)
		transition.tween_property($UI/Fade,"color",Color.WHITE,1)
		transition.tween_interval(2)
		transition.tween_property($UI/Fade,"color",Color.BLACK,1)
		transition.tween_interval(0.5)
		transition.tween_callback(show_result.bind(false))

func show_result(won: bool):
	state = State.RESULT
	Engine.time_scale = 1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.get_node("Title").text = "LEVEL COMPLETE!" if won else "YOU FELL!"
	menu.get_node("Result").text = ("Final Time: " if won else "Time: ") + $UI/Timer.text
	menu.get_node("Result").show()
	menu.get_node("Play").text = "Restart"
	menu.get_node("Exit").text = "Exit"
	$UI/Center.show()

func _unhandled_input(event):
	if state == State.INTRO:
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE):
			get_viewport().set_input_as_handled()
			finish_intro()
		return
	if state == State.MENU:
		return
	if event.is_action_pressed("ui_cancel"):
		show_menu()
	elif event.is_action_pressed("reset"):
		start_run()

func _exit_tree():
	Engine.time_scale = 1
