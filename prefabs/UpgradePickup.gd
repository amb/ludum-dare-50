extends Area2D
# An item that lets an upgrade go past its highest level. Walk over it to get it.

const MINIMAP_COLOR = Color("d77bba")
const MINIMAP_FROM_AFAR = false

var upgrade := ""
var amount := 1
var icon: Texture2D
var age := 0.0

func setup(mod: ModData, levels: int):
	upgrade = mod.id
	icon = mod.icon
	amount = levels

func _process(delta):
	age += delta
	$Icon.position.y = -20.0 + roundf(sin(age * 4.0))

func _on_icon_draw():
	var text := "MAX+%d" % amount
	var bounds := icon.get_size()
	$Icon.draw_texture(icon, -bounds / 2.0)
	PixelText.draw($Icon, text, Vector2(-floorf(PixelText.get_width(text) / 2.0), bounds.y / 2.0 - 1.0), Color.WHITE)

func _on_body_entered(body):
	if body.has_method("raiseMaxLevel") and body.stats.health > 0.0:
		body.raiseMaxLevel(upgrade, amount)
		AudioManager.play(preload("res://audio/gem_pickup.sfxr"))
		queue_free()
