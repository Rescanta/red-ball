extends Node
## Autoload "Music": plays the player's own songs (picked in Settings) on a loop.
## Menu music keeps playing across menu screens; game music starts anew every run.

var _player := AudioStreamPlayer.new()
var _slot := ""  # which song is loaded ("menu" / "game" / "")
var _file := ""


func _ready() -> void:
	_player.bus = "Master"
	add_child(_player)
	process_mode = Node.PROCESS_MODE_ALWAYS


## Menu screens: keep the menu song running if it already is, else start it.
func play_menu() -> void:
	_play("menu", false)


## A new run: the game song always starts from the beginning.
func play_game() -> void:
	_play("game", true)


func stop() -> void:
	_player.stop()
	_slot = ""
	_file = ""


func is_playing_slot(slot: String) -> bool:
	return _slot == slot and _player.playing


func _play(slot: String, restart: bool) -> void:
	var file := Settings.music_file(slot)
	if file == "":
		stop()
		return
	if slot == _slot and file == _file and _player.playing and not restart:
		return
	if file != _file:
		var stream := Settings.load_stream(file)
		if stream == null:
			stop()
			return
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		else:
			stream.loop = true
		_player.stream = stream
		_file = file
	_slot = slot
	_player.play()
