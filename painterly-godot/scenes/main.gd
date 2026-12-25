extends Node3D
## Demo controls: Tab toggles the effect, 1-4 switch the debug view.

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var label: Label = $HUD/Label

const VIEW_NAMES := ["Final", "Base paint (guided blur)", "Detail mask (DoG)", "Original"]


func _ready() -> void:
	_update_label()


func _effect() -> PainterlyEffect:
	return world_env.compositor.compositor_effects[0] as PainterlyEffect


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo:
		return
	var fx := _effect()
	match key.physical_keycode:
		KEY_TAB:
			fx.enabled = not fx.enabled
		KEY_1, KEY_2, KEY_3, KEY_4:
			fx.enabled = true
			fx.view_mode = key.physical_keycode - KEY_1
		KEY_H:
			label.visible = not label.visible
		_:
			return
	_update_label()


func _update_label() -> void:
	var fx := _effect()
	var mode: String = VIEW_NAMES[fx.view_mode] if fx.enabled else "Off"
	label.text = "Painterly: %s\nTab toggle · 1–4 views · H hide\nWASD move · mouse look · Space jump · Shift run" % mode
