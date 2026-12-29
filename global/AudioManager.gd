extends Node
# Plays sounds that are the same everywhere, for nodes that may be gone before the
# sound ends. A sound never overlaps with itself, so many at once don't get louder.

# In ms. The same sound again sooner than this is left out.
const SHORTEST_GAP = 10

# One player for all sounds. It never stops, because after 3 seconds without any player
# Godot puts the audio device to sleep on macOS, and waking it up freezes the game.
var player := AudioStreamPlayer.new()
var playback: AudioStreamPlaybackPolyphonic
# AudioStream -> its id in the playback, and when it was last played
var voices := {}
var lastPlayed := {}

func _ready():
	player.stream = AudioStreamPolyphonic.new()
	add_child(player)
	player.play()
	playback = player.get_stream_playback()

func play(sound: AudioStream) -> void:
	var now := Time.get_ticks_msec()
	if lastPlayed.has(sound) and now - lastPlayed[sound] <= SHORTEST_GAP:
		return
	lastPlayed[sound] = now
	if voices.has(sound):
		playback.stop_stream(voices[sound])
	voices[sound] = playback.play_stream(sound)
