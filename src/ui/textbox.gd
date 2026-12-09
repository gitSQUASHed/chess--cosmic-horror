class_name Textbox
extends CanvasLayer
## Bottom-covering textbox for cutscenes and important story text, drawn like the rest of the
## game: the pixel font (GameFont) at whole-number sizes, only the screen palette's colours, a
## hard pixel frame. A line "Speaker: text" shows the speaker in a tag above the text. Letters
## type out; confirm (Space) completes the line, then advances. While it is open it can pause the
## game. Not a persistent HUD element.

signal finished
## Emitted whenever a line appears, with its index in the lines passed to play().
signal line_shown(index: int)

## Lines of the virtual screen per font-pixel unit: the box scales in whole steps with the window.
const LINES_PER_UNIT := 360.0
const LETTERS_PER_SECOND := 45.0
const PROMPT_BLINK_SECONDS := 0.5
## Screen palette ramp the box draws with (void, deep, mid, light).
const RAMP := Palette.SCREEN_PHASE_ONE

var pause_game := true

var _lines: Array[String] = []
var _index := 0
var _panel: Panel
var _style: StyleBoxFlat
var _speaker: Label
var _label: Label
var _prompt: Label
var _open := false
var _typed := 0.0
var _blink := 0.0


func _ready() -> void:
	layer = 130
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Panel.new()
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.72
	_panel.anchor_bottom = 1.0
	_panel.visible = false
	_style = StyleBoxFlat.new()
	_style.bg_color = RAMP[0]
	_style.border_color = RAMP[3]
	_style.anti_aliasing = false
	_panel.add_theme_stylebox_override("panel", _style)
	add_child(_panel)
	_speaker = _make_label(RAMP[2])
	_panel.add_child(_speaker)
	_label = _make_label(RAMP[3])
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_label)
	_prompt = _make_label(RAMP[2])
	_prompt.text = ">"
	_panel.add_child(_prompt)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _make_label(colour: Color) -> Label:
	var label := Label.new()
	label.add_theme_color_override("font_color", colour)
	var font := GameFont.get_font()
	if font != null:
		label.add_theme_font_override("font", font)
	return label


## Sizes everything in whole font-pixel units, so the pixel font stays crisp at any window size.
func _layout() -> void:
	var unit := maxi(1, roundi(get_viewport().get_visible_rect().size.y / LINES_PER_UNIT))
	var font_size := GameFont.size(unit)
	var border := 2 * unit
	_style.set_border_width_all(border)
	for label in [_speaker, _label, _prompt]:
		label.add_theme_font_size_override("font_size", font_size)
	var margin := float(12 * unit)
	_speaker.position = Vector2(margin, float(border + 2 * unit))
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = margin
	_label.offset_right = -margin
	_label.offset_top = float(border + 2 * unit + font_size)
	_label.offset_bottom = -margin
	_prompt.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_prompt.offset_left = -margin - font_size
	_prompt.offset_top = -margin - font_size
	_prompt.offset_right = -margin
	_prompt.offset_bottom = -margin


func is_open() -> bool:
	return _open


## Shows the lines one after another. Emits `finished` after the last one is confirmed.
func play(lines: Array[String]) -> void:
	if lines.is_empty():
		finished.emit()
		return
	_lines = lines
	_index = 0
	_open = true
	_panel.visible = true
	_show_line()
	if pause_game:
		get_tree().paused = true


func _process(delta: float) -> void:
	if not _open:
		return
	if _typing():
		_typed += delta * LETTERS_PER_SECOND
		_label.visible_characters = int(_typed)
		_prompt.visible = false
	else:
		_label.visible_characters = -1
		_blink += delta
		_prompt.visible = fmod(_blink, PROMPT_BLINK_SECONDS * 2.0) < PROMPT_BLINK_SECONDS


func _typing() -> bool:
	return int(_typed) < _label.get_total_character_count()


func _show_line() -> void:
	var line := _lines[_index]
	var split := line.find(": ")
	# "Speaker: text" puts the speaker in the tag; narration has none.
	if split > 0 and split < 24:
		_speaker.text = line.substr(0, split)
		_label.text = line.substr(split + 2)
	else:
		_speaker.text = ""
		_label.text = line
	_typed = 0.0
	_blink = 0.0
	_label.visible_characters = 0
	line_shown.emit(_index)


func _unhandled_input(event: InputEvent) -> void:
	if not _open or not event.is_action_pressed("confirm"):
		return
	get_viewport().set_input_as_handled()
	if _typing():
		_typed = float(_label.get_total_character_count())
		return
	_index += 1
	if _index >= _lines.size():
		_close()
	else:
		_show_line()


func _close() -> void:
	_open = false
	_panel.visible = false
	if pause_game:
		get_tree().paused = false
	finished.emit()


func _exit_tree() -> void:
	if _open and pause_game and get_tree() != null:
		get_tree().paused = false
