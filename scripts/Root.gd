extends Node2D

var timer: Timer
var timerTicks : int = 0

@export var time_label_path: NodePath
@export var player_path: NodePath
var timeLabel: Node
var player: Node
signal scene_finished

func _timeout():
	timeLabel.text = "%s: %02d:%02d" % [tr("Time"), int(timerTicks / 60.0), timerTicks % 60]
	timerTicks += 1

func _player_dead():
	emit_signal("scene_finished")

func _ready():
#	TranslationServer.set_locale("fi")

	timeLabel = get_node(time_label_path)
	
	timer = Timer.new()
	timer.autostart = true
	timer.wait_time = 1.0
	add_child(timer)
	timer.connect("timeout", Callable(self, "_timeout"))

	player = get_node(player_path)
	
	# Player died, send signal
	if is_instance_valid(player):
		player.connect("death", Callable(self, "_player_dead"))
	
