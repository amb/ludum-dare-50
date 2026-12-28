extends TextureRect
# M mutes all sound, also while the game is paused. This icon shows while it is muted.

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.keycode == KEY_M:
		visible = not visible
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), visible)
