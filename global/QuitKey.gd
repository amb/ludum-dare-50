extends Node
# Esc quits the game from anywhere, so this also runs while the game is paused.

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_tree().call_group("run_recorder", "player_quit")
		get_tree().quit()
