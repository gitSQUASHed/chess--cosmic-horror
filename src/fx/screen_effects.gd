class_name ScreenEffects
extends Node
## Drives the screen shader per phase and from the guiding-hand threat value.
## Phase 1: light grain and static, wide palette ramp. Phase 2 at calm follows
## docs/plan/style/reference/phase2_target.png: its own palette ramp, visible grain, faint static,
## a barely visible vignette and fisheye. The guiding-hand threat
## brightens the screen (white bloom) and raises grain, static, vignette, fisheye, shake and
## pixel size. Bloom is capped so the king stays readable. Each effect can be toggled for
## debugging (F5 to F9; F9 is the green palette).

enum Mode { NONE, PHASE_ONE, PHASE_TWO }

const BLOOM_MAX := 0.45
## Shader uniforms of the palette ramp, in the order of Palette.SCREEN_PHASE_*.
const PALETTE_UNIFORMS: Array[StringName] = [&"color_dark", &"color_deep", &"color_mid", &"color_light"]
const SMOOTHING := 4.0

## Debug switches: vignette, grain, fisheye, bloom.
var enabled := {"vignette": true, "grain": true, "fisheye": true, "bloom": true}

var _layer: PixelationLayer
var _camera: CameraRig
var _mode: Mode = Mode.NONE
var _threat := 0.0
var _vignette := 0.0
var _grain := 0.0
var _static := 0.0
var _fisheye := 0.0
var _bloom := 0.0
var _boost := 0.0
var _palette_on := true


func setup(pixelation: PixelationLayer, camera: CameraRig) -> void:
	_layer = pixelation
	_camera = camera


func set_mode(mode: Mode) -> void:
	_mode = mode
	var ramp := Palette.SCREEN_PHASE_TWO if mode == Mode.PHASE_TWO else Palette.SCREEN_PHASE_ONE
	for index in range(PALETTE_UNIFORMS.size()):
		_layer.set_effect(PALETTE_UNIFORMS[index], ramp[index])
	if mode != Mode.PHASE_TWO:
		_threat = 0.0


## 0 (calm) to 1 (immediate danger). Only used in Phase 2.
func set_threat(value: float) -> void:
	_threat = clampf(value, 0.0, 1.0)


func _process(delta: float) -> void:
	var target_vignette := 0.0
	var target_grain := 0.0
	var target_static := 0.0
	var target_fisheye := 0.0
	var target_bloom := 0.0
	var target_boost := 0.0
	match _mode:
		Mode.PHASE_ONE:
			target_grain = 0.08
			target_static = 0.15
		Mode.PHASE_TWO:
			target_vignette = 0.1 + 0.25 * _threat
			target_grain = 0.16 + 0.18 * _threat
			target_static = 0.05 + 0.2 * _threat
			# Strong barrel: tiles at the centre look about twice as big as those at the edge of
			# the revealed island.
			target_fisheye = 0.75 + 0.1 * _threat
			target_bloom = BLOOM_MAX * _threat * _threat
			target_boost = Presets.THREAT_BOOST * _threat
			if _threat > 0.5:
				_camera.shake(0.08 * _threat, 0.12)
	var blend := 1.0 - exp(-SMOOTHING * delta)
	_vignette = lerpf(_vignette, target_vignette, blend)
	_grain = lerpf(_grain, target_grain, blend)
	_static = lerpf(_static, target_static, blend)
	_fisheye = lerpf(_fisheye, target_fisheye, blend)
	_bloom = lerpf(_bloom, target_bloom, blend)
	_boost = lerpf(_boost, target_boost, blend)
	_layer.set_effect(&"vignette", _vignette if enabled["vignette"] else 0.0)
	_layer.set_effect(&"grain", _grain if enabled["grain"] else 0.0)
	_layer.set_effect(&"static_amount", _static if enabled["grain"] else 0.0)
	_layer.set_effect(&"fisheye", _fisheye if enabled["fisheye"] else 0.0)
	_layer.set_effect(&"bloom", _bloom if enabled["bloom"] else 0.0)
	_layer.set_effect(&"pixel_boost", _boost)


func _unhandled_input(event: InputEvent) -> void:
	if not DebugTools.enabled() or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).keycode:
		KEY_F5:
			enabled["vignette"] = not enabled["vignette"]
		KEY_F6:
			enabled["grain"] = not enabled["grain"]
		KEY_F7:
			enabled["fisheye"] = not enabled["fisheye"]
		KEY_F8:
			enabled["bloom"] = not enabled["bloom"]
		KEY_F9:
			_palette_on = not _palette_on
			_layer.set_palette_enabled(_palette_on)
