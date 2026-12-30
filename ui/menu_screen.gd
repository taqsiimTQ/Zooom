extends Control
## Draws the menu from the ship's own hull plates, hazard stripes and light strips, over a
## live view of the level. The real buttons are invisible and only handle input and focus.

const HULL := preload("res://assets/materials/ship/hull_albedo.png")
const HAZARD := preload("res://assets/materials/ship/hazard_albedo.png")
const MOVE_SOUND := preload("res://assets/sfx/menu_move.wav")
const SELECT_SOUND := preload("res://assets/sfx/menu_select.wav")
const NAVY := Color(0.02, 0.035, 0.09)
const PLATE := Color(0.42, 0.52, 0.82)
const DARK_PLATE := Color(0.2, 0.26, 0.46)
const LIGHT := Color(0.4, 0.82, 1.0)
const FROST := Color(0.9, 0.96, 1.0)
const CORE := Color(1.0, 0.12, 0.08)
const GRAVITY := Color(1.0, 0.38, 0.86)
const TILT := -0.06
const LEAN := -0.18
const ITEM_X := 92.0
const ITEM_STEP := 74.0
const INTRO := 0.45

@onready var _title: Label = $Menu/Title
@onready var _result: Label = $Menu/Result
@onready var _items: Array[Button] = [$Menu/Play, $Menu/Level, $Menu/Fullscreen, $Menu/Exit]

var _font := SystemFont.new()
var _sound := AudioStreamPlayer.new()
var _time := 0.0
var _picked: Array[float] = [0.0, 0.0, 0.0, 0.0]

func _ready() -> void:
	_font.font_names = PackedStringArray(["Bahnschrift", "Arial Narrow", "Arial", "sans-serif"])
	_font.font_weight = 700
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sound.volume_db = -8.0
	add_child(_sound)
	for i in _items.size():
		var item := _items[i]
		item.self_modulate.a = 0.0
		item.rotation = TILT
		item.focus_neighbor_top = item.get_path_to(_items[(i + _items.size() - 1) % _items.size()])
		item.focus_neighbor_bottom = item.get_path_to(_items[(i + 1) % _items.size()])
		item.mouse_entered.connect(item.grab_focus)
		item.mouse_exited.connect(_on_item_left.bind(item))
		item.focus_entered.connect(_on_item_focused)
		item.pressed.connect(_play.bind(SELECT_SOUND))
	visibility_changed.connect(_on_visibility_changed)
	resized.connect(_layout)
	_layout()

func _on_visibility_changed() -> void:
	_time = 0.0

func _on_item_left(item: Button) -> void:
	if item.has_focus():
		item.release_focus()

## Nothing is selected until the mouse is on a button, so the first arrow key picks one.
func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _items.any(func(item: Button) -> bool: return item.has_focus()):
		return
	if event.is_action_pressed("ui_down"):
		_items[0].grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up"):
		_items[-1].grab_focus()
		get_viewport().set_input_as_handled()

func _on_item_focused() -> void:
	# Silent while the menu is only just appearing.
	if is_visible_in_tree() and _time > INTRO:
		_play(MOVE_SOUND)

func _play(sound: AudioStream) -> void:
	_sound.stream = sound
	_sound.play()

func _layout() -> void:
	for i in _items.size():
		_fit_item(i)

## Keeps the clickable area on the bar the player sees. The left edge stays put while the
## bar slides out, or the button would move away from under the mouse.
func _fit_item(index: int) -> void:
	var picked := _picked[index]
	var grow := 1.0 + picked * 0.1
	var area := Vector2((_text_width(index) + 64.0) * grow + 18.0 * picked, 66.0 * grow)
	_items[index].position = _item_position(index) + Vector2(0.0, -area.y * 0.5).rotated(TILT)
	_items[index].size = area

func _item_font_size(index: int) -> int:
	return 36 if index == 1 or index == 2 else 52

func _text_width(index: int) -> float:
	return _font.get_string_size(_items[index].text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, _item_font_size(index)).x

func _item_position(index: int) -> Vector2:
	return Vector2(ITEM_X - index * 8.0, size.y * 0.52 + index * ITEM_STEP)

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_time += dt
	for i in _items.size():
		var wanted := 1.0 if _items[i].has_focus() else 0.0
		_picked[i] = lerpf(_picked[i], wanted, 1.0 - exp(-18.0 * dt))
		_fit_item(i)
	queue_redraw()

## 0 to 1 with a fast start, beginning after the given delay.
func _arrive(delay: float) -> float:
	return 1.0 - pow(1.0 - clampf((_time - delay) / INTRO, 0.0, 1.0), 3.0)

func _draw() -> void:
	_draw_shade()
	_draw_door()
	_draw_title()
	if _result.visible:
		_draw_tag(_result.text.to_upper(), 34, size.y * 0.41, LIGHT, NAVY)
	else:
		_draw_tag("HULL BREACH  /  BAY 07", 20, size.y * 0.40, CORE, FROST)
	for i in _items.size():
		_draw_item(i)
	_draw_help()
	draw_set_transform_matrix(Transform2D.IDENTITY)

## Darkens the view behind the panel and along the bottom so text stays readable.
func _draw_shade() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var clear := Color(NAVY, 0.0)
	var dim := Color(NAVY, 0.75)
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * 0.85, 0), Vector2(w * 0.7, h), Vector2(0, h)]), PackedColorArray([dim, clear, clear, dim]))
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.8), Vector2(w, h * 0.8), Vector2(w, h), Vector2(0, h)]), PackedColorArray([clear, clear, dim, dim]))

## A slanted blast door half, sliding in from the left.
func _draw_door() -> void:
	draw_set_transform(Vector2((_arrive(0.0) - 1.0) * 800.0, 0.0))
	var h := size.y
	var top := 590.0
	var bottom := 440.0
	var notch := h * 0.47
	var at := lerpf(top, bottom, 0.47)
	var edge := PackedVector2Array([Vector2(top, -10), Vector2(at, notch), Vector2(at - 34, notch + 30), Vector2(bottom - 34, h + 10)])
	var face := PackedVector2Array([Vector2(-40, -10)])
	face.append_array(edge)
	face.append(Vector2(-40, h + 10))
	_plate(face, HULL, DARK_PLATE, 560.0)
	_band(edge, -12.0, 30.0, HAZARD, Color(0.95, 0.95, 0.95), 170.0)
	var pulse := 0.85 + 0.15 * sin(_time * 2.2)
	_band(edge, 14.0, 26.0, null, Color(LIGHT, 0.16 * pulse), 1.0)
	_band(edge, 20.0, 6.0, null, LIGHT * pulse, 1.0)

## Each letter is a bolted plate. The O's are gravity orbs like the one in the gun.
func _draw_title() -> void:
	var text := _title.text.to_upper()
	var letter := clampf(900.0 / maxf(1.0, text.length()), 52.0, 128.0)
	var x := 64.0
	for i in text.length():
		var ch := text[i]
		if ch == " ":
			x += letter * 0.4
			continue
		var pop := _arrive(0.12 + i * 0.035)
		var wobble := sin(i * 12.9898)
		var font_size := int(letter)
		var width := _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var half := Vector2(maxf(width, letter * 0.34) * 0.5 + letter * 0.13, letter * 0.6)
		x += half.x
		var place := Vector2(x, size.y * 0.22 + wobble * letter * 0.07 - x * 0.06 - (1.0 - pop) * 260.0)
		draw_set_transform_matrix(Transform2D(TILT + wobble * 0.05, Vector2.ONE, LEAN * 0.5, place))
		draw_colored_polygon(_cut_plate(half + Vector2(4, 4), letter * 0.16), LIGHT if ch != "O" else GRAVITY)
		_plate(_cut_plate(half, letter * 0.15), HULL, PLATE if ch != "O" else DARK_PLATE.darkened(0.3), 300.0, Vector2(i * 0.37, i * 0.21))
		if ch == "O":
			_draw_orb(letter * 0.36, i)
		else:
			draw_string(_font, Vector2(-width * 0.5 + 3.0, _baseline(font_size) + 4.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, NAVY)
			draw_string(_font, Vector2(-width * 0.5, _baseline(font_size)), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, FROST)
		x += half.x + 9.0

func _draw_orb(radius: float, seed_value: int) -> void:
	var beat := 1.0 + 0.05 * sin(_time * 3.0 + seed_value)
	draw_circle(Vector2.ZERO, radius * 1.18 * beat, Color(GRAVITY, 0.18))
	draw_circle(Vector2.ZERO, radius * beat, Color(0.42, 0.04, 0.42))
	draw_arc(Vector2.ZERO, radius * beat, 0.0, TAU, 40, GRAVITY, radius * 0.16, true)
	for ring in 2:
		var from := _time * (1.6 - ring * 2.9) + seed_value + ring * 2.0
		draw_arc(Vector2.ZERO, radius * (0.66 - ring * 0.28), from, from + 4.2, 28, GRAVITY.lightened(0.35), radius * 0.11, true)
	draw_circle(Vector2.ZERO, radius * 0.16, FROST)

## A small slanted label under the title.
func _draw_tag(text: String, font_size: int, y: float, back: Color, ink: Color) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_set_transform_matrix(Transform2D(TILT, Vector2.ONE, LEAN, Vector2(80.0 + (1.0 - _arrive(0.3)) * -600.0, y)))
	draw_colored_polygon(_bar(width + 36.0, font_size * 1.5), back)
	draw_string(_font, Vector2(18.0, _baseline(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)

func _draw_item(index: int) -> void:
	var text := _items[index].text.to_upper()
	var picked := _picked[index]
	var font_size := _item_font_size(index)
	var width := _text_width(index)
	var slide := (1.0 - _arrive(0.2 + index * 0.07)) * -700.0
	var grow := 1.0 + picked * 0.1
	draw_set_transform_matrix(Transform2D(TILT, Vector2(grow, grow), LEAN, _item_position(index) + Vector2(slide + picked * 18.0, 0.0)))
	if picked > 0.02:
		# Switched on like one of the ship's light strips.
		var length := (width + 64.0) * picked + 1.0
		draw_colored_polygon(_shifted(_bar(length + 28.0, 92.0), Vector2(-14, 0)), Color(LIGHT, 0.2 * picked))
		draw_colored_polygon(_bar(length, 66.0), LIGHT.lerp(FROST, 0.25 + 0.15 * sin(_time * 5.0)))
		_plate(_bar(22.0, 66.0), HAZARD, Color.WHITE, 90.0)
	else:
		draw_colored_polygon(_bar(6.0, 40.0), Color(LIGHT, 0.55))
	draw_string(_font, Vector2(38.0, _baseline(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, FROST.lerp(NAVY, clampf(picked * 1.6, 0.0, 1.0)))

func _draw_help() -> void:
	var text := "UP / DOWN  CHOOSE        ENTER  CONFIRM"
	if _items[1].has_focus():
		text = "ENTER  CHANGE COURSE"
	elif _items[2].has_focus():
		text = "ENTER  TOGGLE FULLSCREEN"
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, LEAN, Vector2(size.x - width - 80.0 + (1.0 - _arrive(0.35)) * 500.0, size.y - 40.0)))
	draw_colored_polygon(_bar(width + 40.0, 36.0), Color(NAVY, 0.85))
	draw_colored_polygon(_bar(5.0, 36.0), LIGHT)
	draw_string(_font, Vector2(20.0, _baseline(18)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, FROST)

## Offset that centres a line of text vertically on zero.
func _baseline(font_size: int) -> float:
	return (_font.get_ascent(font_size) - _font.get_descent(font_size)) * 0.5

## Fills a shape with a tiling texture. "tile" is how many pixels one repeat covers.
func _plate(shape: PackedVector2Array, texture: Texture2D, tint: Color, tile: float, offset := Vector2.ZERO) -> void:
	var uvs := PackedVector2Array()
	for point in shape:
		uvs.append(point / tile + offset)
	draw_colored_polygon(shape, tint, uvs, texture)

## A stripe that follows a line from top to bottom, starting "inset" pixels to its right.
func _band(line: PackedVector2Array, inset: float, width: float, texture: Texture2D, tint: Color, tile: float) -> void:
	for i in line.size() - 1:
		var a := line[i] + Vector2(inset, 0)
		var b := line[i + 1] + Vector2(inset, 0)
		var piece := PackedVector2Array([a, a + Vector2(width, 0), b + Vector2(width, 0), b])
		if texture != null:
			_plate(piece, texture, tint, tile)
		else:
			draw_colored_polygon(piece, tint)

## A plate with two cut corners.
func _cut_plate(half: Vector2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-half.x + cut, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y - cut), Vector2(half.x - cut, half.y), Vector2(-half.x, half.y), Vector2(-half.x, -half.y + cut)])

## A bar starting at zero, centred vertically.
func _bar(width: float, height: float) -> PackedVector2Array:
	var h := height * 0.5
	return PackedVector2Array([Vector2(0, -h), Vector2(width, -h), Vector2(width, h), Vector2(0, h)])

func _shifted(shape: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in shape:
		out.append(point + by)
	return out
