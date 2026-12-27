extends PanelContainer

func _ready():
	showIcons([])

func showIcons(icons: Array):
	var slots := $HBoxContainer.get_children()
	for i in slots.size():
		slots[i].visible = i < icons.size()
		if i < icons.size():
			slots[i].get_child(0).texture = icons[i]
