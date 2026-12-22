extends Node
## One gain envelope per conversation. A new line or a fast reopen reverses
## the fade in place. Never change the player's Music bus setting.
var effect: AudioEffectAmplify
var _fade: Tween


func lower(active: bool) -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	if bus < 0: return
	if effect == null:
		if not active: return
		effect = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(bus, effect)
	if is_instance_valid(_fade): _fade.kill()
	_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade.tween_property(effect, "volume_db", -5.0 if active else 0.0, .13 if active else .42)
	if not active: _fade.tween_callback(_release)


func _release() -> void:
	if effect == null: return
	var bus := AudioServer.get_bus_index(&"Music")
	if bus >= 0:
		for i in range(AudioServer.get_bus_effect_count(bus)):
			if AudioServer.get_bus_effect(bus, i) == effect:
				AudioServer.remove_bus_effect(bus, i)
				break
	effect = null


func _exit_tree() -> void:
	if is_instance_valid(_fade): _fade.kill()
	_release()
