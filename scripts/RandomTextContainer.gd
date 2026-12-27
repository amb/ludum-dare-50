extends VBoxContainer

var my_labels = {}

func setText(label, value):
	var outputText = "%s: %s" % [label, str(value)]
	if not my_labels.has(label):
		var newLabel = Label.new()
		my_labels[label] = newLabel
		newLabel.text = outputText
		add_child(newLabel)
	else:
		my_labels[label].text = outputText

# An icon with a short text on it
func setIcon(label, icon: Texture2D, text: String):
	if not my_labels.has(label):
		var image := preload("res://scripts/UpgradeIcon.gd").new()
		image.icon = icon
		image.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		add_child(image)
		my_labels[label] = image
	my_labels[label].text = text
