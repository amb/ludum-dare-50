extends PanelContainer

# Screen pixels per art pixel, the same as the camera zoom
const PIXEL_SIZE = 2

var powerups = {}
#var mutex
@export var mod_manager_path: NodePath
@onready var vbox_container: VBoxContainer = $VBoxContainer
var modManager: Node
var offered: Array[String] = []
signal panelFinished

func _ready():
	modManager = get_node(mod_manager_path)
	visible = false
#	mutex = Mutex.new()

func _button_press(foo):
	_choose(foo)
	_deactivate()

func _choose(foo):
	modManager.powerupMod(foo)
	get_tree().call_group("run_recorder", "upgrade_chosen", offered.duplicate(), foo)

func _get_big_icon(icon: Texture2D) -> Texture2D:
	var texture := ImageTexture.create_from_image(icon.get_image())
	texture.set_size_override(Vector2i(icon.get_size()) * PIXEL_SIZE)
	return texture

func activate():
#	mutex.lock()
	# Pick random mods
	var mods = modManager.getPowerupNames()
	var picked = mods.keys()
	picked.shuffle()
	picked = picked.slice(0, 3)
	offered.assign(picked)
	
	# Nothing to choose from, so the menu stays closed
	if picked.is_empty():
		return
	if picked.size() == 1:
		_choose(picked[0])
		return
	
	get_tree().paused = true
	visible = true
	
	# Create buttons
#	var box_width = 0.0
#	var total_height = 0.0
	var first: Button = null
	for m in picked:
		var new_button = Button.new()
		vbox_container.add_child(new_button)
		if first == null:
			first = new_button
		new_button.text = mods[m]
		new_button.icon = _get_big_icon(modManager.mods[m].icon)
		new_button.name = m
		new_button.connect("pressed", Callable(self, "_button_press").bind(m))
#		total_height += new_button.size.y
#		total_height += 3
#		if box_width < new_button.rect_size.x:
#			box_width = new_button.rect_size.x
#		total_height += $VBoxContainer.theme.separation
#	$VBoxContainer.emit_signal("item_rect_changed")
	
#	self.rect_min_size.y = total_height + 20
#	self.rect_min_size.x = box_width + 40
#	print(total_height + 20, ", ", box_width + 40)
	# Not by name, buttons of the last menu with the same name can still be around
	first.grab_focus()

func _deactivate():
	for child in vbox_container.get_children():
		child.hide()
		child.queue_free()
	get_tree().paused = false
	visible = false
	emit_signal("panelFinished")
#	mutex.unlock()
