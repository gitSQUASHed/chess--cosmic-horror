class_name GameFont
extends RefCounted
## The game's pixel font (VT323, SIL Open Font License, see src/assets/fonts/OFL.txt), set up for
## crisp pixels: no antialiasing, hinting or subpixel positioning. Used by the textbox and the
## text in the world (speech, clock).

const PATH := "res://src/assets/fonts/pixel.ttf"
## VT323's pixel grid: one font pixel per this many points of font size. Sizes that are whole
## multiples of it keep every font pixel the same size on screen.
const GRID := 16

static var _font: FontFile


## The configured font, or null if the file is missing (the default font is used then).
static func get_font() -> FontFile:
	if _font == null and ResourceLoader.exists(PATH):
		_font = load(PATH) as FontFile
		if _font != null:
			_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			_font.hinting = TextServer.HINTING_NONE
			_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return _font


## A font size of `multiple` whole font-pixel grids.
static func size(multiple: int) -> int:
	return GRID * maxi(multiple, 1)
