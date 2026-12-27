extends HBoxContainer
# The upgrades the player has, in the order they were first picked

const UpgradeIcon = preload("res://scripts/UpgradeIcon.gd")

# Upgrade id -> its icon
var icons := {}

func set_upgrade(mod: ModData) -> void:
	if not icons.has(mod.id):
		icons[mod.id] = UpgradeIcon.new()
		icons[mod.id].icon = mod.icon
		add_child(icons[mod.id])
	icons[mod.id].rank = "%d/%d" % [mod.level, mod.max_level]
	icons[mod.id].bonus = mod.get_bonus_text()
