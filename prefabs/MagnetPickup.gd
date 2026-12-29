extends Area2D
# Pulls in every gem there is, however far away. Walk over it to use it.

const MINIMAP_COLOR = Color("ff4040")
const MINIMAP_FROM_AFAR = true

var age := 0.0

func _process(delta):
	age += delta
	$Sprite.position.y = -9.0 + roundf(sin(age * 4.0))

func _on_body_entered(body):
	if not body.has_method("addExperience") or body.stats.health <= 0.0:
		return
	var gems := get_tree().get_nodes_in_group("gem")
	for gem in gems:
		gem.vacuum.call_deferred(body)
	get_tree().call_group("run_recorder", "magnet_used", gems.size())
	AudioManager.play(preload("res://audio/gem_pickup.sfxr"))
	queue_free()
