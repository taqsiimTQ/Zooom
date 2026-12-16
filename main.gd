extends Node3D

const COURSE = preload("res://levels/course_01/level_1.tscn")
const PLAYER = preload("res://player/player.tscn")
const RESTART = preload("res://assets/sfx/Re_Zero.mp3")
const FALL = preload("res://assets/sfx/dioTimeStop.mp3")
const WIN = preload("res://assets/sfx/gameWin.wav")
enum State { MENU, RUNNING, FALLING, RESULT, RESTARTING }

@onready var menu = $UI/Center/Menu
var state := State.MENU
var level: Node3D
var player: CharacterBody3D
var destination: Marker3D
var elapsed := 0.0
var music_enabled := true
var fade_music: Tween
var transition: Tween

func _ready():
	get_tree().auto_accept_quit = false
	$MenuMusic.stream = preload("res://assets/sfx/menu.ogg")
	$LevelMusic.stream = preload("res://assets/sfx/level.ogg")
	for track in [$MenuMusic,$LevelMusic]:
		track.stream.loop = true
		track.volume_linear = 0
	$UI/Music.pressed.connect(toggle_music)
	menu.get_node("Play").pressed.connect(play)
	menu.get_node("Exit").pressed.connect(exit_menu)
	show_menu()

func toggle_music():
	music_enabled = not music_enabled
	$UI/Music.text = "Music on" if music_enabled else "Music off"
	update_music()

func update_music():
	if fade_music:
		fade_music.kill()
	fade_music = create_tween().set_parallel().set_ignore_time_scale()
	for track in [$MenuMusic,$LevelMusic]:
		var active: bool = music_enabled and ((state == State.MENU) == (track == $MenuMusic))
		if active and not track.playing:
			track.play()
		fade_music.tween_property(track,"volume_linear",0.5 if active else 0.0,1)
		if not active:
			fade_music.tween_callback(track.stop).set_delay(1)

func reset_run():
	if transition:
		transition.kill()
	Engine.time_scale = 1
	if level:
		remove_child(level)
		level.queue_free()
		level = null
		player = null
	$Effects.stop()
	$UI/Fade.color = Color.TRANSPARENT
	$UI/Timer.hide()
	$UI/Crosshair.hide()

func show_menu():
	reset_run()
	state = State.MENU
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	$MenuCamera.make_current()
	menu.get_node("Title").text = "ZoooM"
	menu.get_node("Play").text = "Play"
	menu.get_node("Exit").text = "Quit"
	menu.get_node("Result").hide()
	$UI/Center.show()
	$UI/Music.show()
	menu.get_node("Play").grab_focus()
	update_music()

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
	if fade_music:
		fade_music.kill()
	if transition:
		transition.kill()
	for track in [$MenuMusic, $LevelMusic, $Effects]:
		track.stop()
	# Allow the audio mixer to release the active streams before teardown.
	await get_tree().create_timer(0.1, true, false, true).timeout
	get_tree().quit()

func play():
	if state == State.MENU:
		start_run()
	elif state == State.RESULT:
		state = State.RESTARTING
		transition.kill()
		$Effects.stream = RESTART
		$Effects.play()
		transition = create_tween()
		transition.tween_interval(RESTART.get_length())
		transition.tween_callback(start_run)

func start_run():
	reset_run()
	state = State.RUNNING
	level = COURSE.instantiate()
	add_child(level)
	destination = level.get_node("pointB")
	player = PLAYER.instantiate()
	player.position = Vector3(-0.11842,15.17737,0.41811)
	player.rotation.y = PI
	level.add_child(player)
	player.camera.make_current()
	player.targetable_changed.connect(_on_player_targetable_changed)
	_on_player_targetable_changed(player.targetable)
	for pad in get_tree().get_nodes_in_group("pads"):
		pad.body_entered.connect(func(body):
			if body == player and state == State.RUNNING:
				player.launch(pad))
	level.get_node("Goal").body_entered.connect(func(body):
		if body == player and state == State.RUNNING:
			finish(true))
	elapsed = 0
	$UI/Timer.text = "00:00.00"
	$UI/Timer.show()
	$UI/Crosshair.show()
	$UI/Center.hide()
	$UI/Music.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	update_music()

func _physics_process(dt):
	if state != State.RUNNING:
		return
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

func _on_player_targetable_changed(is_targetable: bool) -> void:
	$UI/Crosshair.add_theme_color_override("font_color", Color.RED if is_targetable else Color.BLACK)

func finish(won: bool):
	player.process_mode = Node.PROCESS_MODE_DISABLED
	$UI/Crosshair.hide()
	$UI/Timer.hide()
	$Effects.stream = WIN if won else FALL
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
	menu.get_node("Play").grab_focus()

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel") and state != State.MENU:
		show_menu()

func _exit_tree():
	Engine.time_scale = 1
