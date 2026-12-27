extends HBoxContainer
# The upgrades the player has, in the order they were first picked

const UpgradeIcon = preload("res://scripts/UpgradeIcon.gd")

# Upgrade id -> its icon
var icons := {}

func set_upgrade(id: String, icon: Texture2D, text: String) -> void:
	if not icons.has(id):
		icons[id] = UpgradeIcon.new()
		icons[id].icon = icon
		add_child(icons[id])
	icons[id].text = text
