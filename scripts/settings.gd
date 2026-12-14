extends Node
## Autoload "Settings": everything stored in save.cfg (best score, colors, vibration,
## music choices, debug overlay, cheats). Colors only apply once unlocked by the best score.

signal changed

const DEFAULT_PATH := "user://save.cfg"
const MUSIC_DIR := "user://music"

const DEFAULT_BALL := Color(0.9, 0.08, 0.08)
const DEFAULT_SQUARE := Color(0.08, 0.08, 0.1)
const DEFAULT_BG := Color.WHITE

# Best score needed to unlock each color choice.
const UNLOCK_BALL := 20
const UNLOCK_SQUARE := 30
const UNLOCK_BG := 40

const COLOR_KEYS := {"ball": DEFAULT_BALL, "square": DEFAULT_SQUARE, "bg": DEFAULT_BG}
const UNLOCKS := {"ball": UNLOCK_BALL, "square": UNLOCK_SQUARE, "bg": UNLOCK_BG}
const MUSIC_SLOTS := ["menu", "game"]
const CHEAT_BEST := 100  # HIGHSCORECHEAT raises the best score to this
const SLOW_FACTOR := 2.0  # SPEEDHACK: rows take this many times longer to cross
const SHIELDS := 3  # INVINCIBILITY3: cube hits passed through per run

## Tests point this at a scratch file so they never touch the real save.
var save_path := DEFAULT_PATH

var best := 0
var vibration := true
var debug_overlay := false
# Cheats: the menu button appears once found (7 taps on the title).
var cheats_found := false
var ghost := false  # ball passes through cubes; such runs don't count for best
var unlock_all := false  # every color choice unlocked regardless of best
var slow_motion := false  # game runs at half speed
var shields := false  # the first SHIELDS cube hits of each run pass through
# Chosen colors, kept even while locked (applied by color()).
var _colors := {}
# slot -> {"name": shown name, "file": copy inside user://music}
var _music := {}


func _ready() -> void:
	load_save()


func load_save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(save_path)  # missing file -> defaults
	best = int(cfg.get_value("score", "best", 0))
	vibration = bool(cfg.get_value("settings", "vibration", true))
	debug_overlay = bool(cfg.get_value("settings", "debug_overlay", false))
	cheats_found = bool(cfg.get_value("cheats", "found", false))
	ghost = bool(cfg.get_value("cheats", "ghost", false))
	unlock_all = bool(cfg.get_value("cheats", "unlock_all", false))
	slow_motion = bool(cfg.get_value("cheats", "slow_motion", false))
	shields = bool(cfg.get_value("cheats", "shields", false))
	_colors.clear()
	for key in COLOR_KEYS:
		_colors[key] = cfg.get_value("colors", key, COLOR_KEYS[key])
	_music.clear()
	for slot in MUSIC_SLOTS:
		var file: String = cfg.get_value("music", slot + "_file", "")
		if file != "" and FileAccess.file_exists(file):
			_music[slot] = {"name": cfg.get_value("music", slot + "_name", ""), "file": file}
	changed.emit()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(save_path)  # keep anything we don't know about
	cfg.set_value("score", "best", best)
	cfg.set_value("settings", "vibration", vibration)
	cfg.set_value("settings", "debug_overlay", debug_overlay)
	cfg.set_value("cheats", "found", cheats_found)
	cfg.set_value("cheats", "ghost", ghost)
	cfg.set_value("cheats", "unlock_all", unlock_all)
	cfg.set_value("cheats", "slow_motion", slow_motion)
	cfg.set_value("cheats", "shields", shields)
	for key in _colors:
		cfg.set_value("colors", key, _colors[key])
	for slot in MUSIC_SLOTS:
		var m: Dictionary = _music.get(slot, {})
		cfg.set_value("music", slot + "_name", m.get("name", ""))
		cfg.set_value("music", slot + "_file", m.get("file", ""))
	cfg.save(save_path)
	changed.emit()


## Records a finished run's score; returns true if it is a new best.
func submit_score(score: int) -> bool:
	if score <= best:
		return false
	best = score
	save()
	return true


# --- Cheats ------------------------------------------------------------------


## Applies a typed cheat code (case and spaces ignored); returns the message to show.
##   GHOST      toggle: pass through cubes (best score isn't saved meanwhile)
##   RAINBOW    toggle: unlock every color choice
##   BEST <n>   set the best score (so Continue reaches n - 30)
##   HIGHSCORECHEAT  raise the best score to 100
##   SPEEDHACK  toggle: the game runs at half speed
##   INVINCIBILITY3  toggle: the first 3 cube hits of each run pass through
##   NOCHEATS   turn every cheat off
func apply_cheat(code: String) -> String:
	var c := code.strip_edges().to_upper().replace(" ", "")
	var number := c.substr(4)  # for BEST <n>
	if c.begins_with("BEST") and number.is_valid_int():
		c = "BEST"
	var msg := ""
	match c:
		"GHOST":
			ghost = not ghost
			msg = "Ghost mode %s" % ("ON" if ghost else "OFF")
		"RAINBOW":
			unlock_all = not unlock_all
			msg = "All colors %s" % ("unlocked" if unlock_all else "locked again")
		"BEST":
			best = clampi(int(number), 0, 100000)
			msg = "Best score set to %d" % best
		"HIGHSCORECHEAT":
			best = maxi(best, CHEAT_BEST)
			msg = "Best score is now %d" % best
		"SPEEDHACK":
			slow_motion = not slow_motion
			msg = "Half speed %s" % ("ON" if slow_motion else "OFF")
		"INVINCIBILITY3":
			shields = not shields
			msg = "%d shields per run %s" % [SHIELDS, "ON" if shields else "OFF"]
		"NOCHEATS":
			ghost = false
			unlock_all = false
			slow_motion = false
			shields = false
			msg = "Cheats off"
		_:
			return "Unknown code"
	save()
	return msg


## Short list of the cheats that are on, "" if none.
func active_cheats() -> String:
	var on: Array[String] = []
	if ghost:
		on.append("Ghost")
	if unlock_all:
		on.append("Rainbow")
	if slow_motion:
		on.append("Speedhack")
	if shields:
		on.append("Invincibility3")
	return ", ".join(on)


# --- Colors ------------------------------------------------------------------


func is_unlocked(key: String) -> bool:
	return unlock_all or best >= UNLOCKS[key]


## The color in use: the chosen one if unlocked, else the default.
func color(key: String) -> Color:
	return _colors.get(key, COLOR_KEYS[key]) if is_unlocked(key) else COLOR_KEYS[key]


## The chosen color (also while locked), for the picker.
func chosen_color(key: String) -> Color:
	return _colors.get(key, COLOR_KEYS[key])


func set_color(key: String, c: Color) -> void:
	_colors[key] = c
	save()


## Black or white, whichever reads better on the background color.
func text_color() -> Color:
	return Color(0.1, 0.07, 0.05) if color("bg").get_luminance() > 0.45 else Color(1, 0.97, 0.92)


# --- Music -------------------------------------------------------------------


func music_name(slot: String) -> String:
	return _music.get(slot, {}).get("name", "")


func music_file(slot: String) -> String:
	return _music.get(slot, {}).get("file", "")


## Copies the picked song into the game's own storage, so it keeps working for as long as
## the game is installed (even if the original is moved or renamed). Returns "" on success,
## else an error message.
func set_music(slot: String, source: String) -> String:
	var bytes := FileAccess.get_file_as_bytes(source)
	if bytes.is_empty():
		return "Could not read the file"
	var ext := audio_format(bytes)
	if ext == "":
		return "Unsupported format (use MP3, OGG or WAV)"
	DirAccess.make_dir_recursive_absolute(MUSIC_DIR)
	clear_music(slot, false)
	var file := "%s/%s.%s" % [MUSIC_DIR, slot, ext]
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		return "Could not save the file"
	f.store_buffer(bytes)
	f.close()
	var title := audio_title(bytes)
	_music[slot] = {"name": title if title != "" else display_name(source), "file": file}
	save()
	return ""


func clear_music(slot: String, save_now := true) -> void:
	var file := music_file(slot)
	if file != "":
		DirAccess.remove_absolute(file)
	_music.erase(slot)
	if save_now:
		save()


## "mp3" / "ogg" / "wav" from the file's first bytes, "" if not a supported format.
static func audio_format(bytes: PackedByteArray) -> String:
	if bytes.size() < 4:
		return ""
	var head := bytes.slice(0, 4).get_string_from_ascii()
	if head == "OggS":
		return "ogg"
	if head == "RIFF":
		return "wav"
	if head.begins_with("ID3") or (bytes[0] == 0xFF and (bytes[1] & 0xE0) == 0xE0):
		return "mp3"
	return ""


static func load_stream(file: String) -> AudioStream:
	var bytes := FileAccess.get_file_as_bytes(file)
	var stream: AudioStream = null
	match file.get_extension():
		"mp3":
			stream = AudioStreamMP3.load_from_buffer(bytes)
		"ogg":
			stream = AudioStreamOggVorbis.load_from_buffer(bytes)
		"wav":
			stream = AudioStreamWAV.load_from_buffer(bytes)
	return stream


## Readable song name from a picked path or content:// URI ("Song" if the URI has none).
static func display_name(path: String) -> String:
	var name := path.uri_decode().get_file()
	if name.contains(":"):  # e.g. "audio:1234" or "primary:Music/song.mp3"
		name = name.get_slice(":", name.get_slice_count(":") - 1).get_file()
	if name.get_extension() in ["mp3", "ogg", "wav"]:
		name = name.get_basename()
	return "Song" if name == "" or name.is_valid_int() else name


## The song's title from its tags (MP3 ID3v2 "TIT2", OGG "TITLE="), or "".
static func audio_title(bytes: PackedByteArray) -> String:
	match audio_format(bytes):
		"mp3":
			return _id3_title(bytes)
		"ogg":
			var head := bytes.slice(0, mini(bytes.size(), 65536))
			for key in ["TITLE=", "title=", "Title="]:
				var i := _find_bytes(head, key.to_ascii_buffer())
				if i >= 4:
					var length := head.decode_u32(i - 4)  # comment length, little-endian
					if length > 6 and length < 512:
						return head.slice(i + 6, i + length).get_string_from_utf8().strip_edges()
	return ""


static func _find_bytes(hay: PackedByteArray, needle: PackedByteArray) -> int:
	var i := hay.find(needle[0])
	while i != -1 and i + needle.size() <= hay.size():
		if hay.slice(i, i + needle.size()) == needle:
			return i
		i = hay.find(needle[0], i + 1)
	return -1


static func _id3_title(b: PackedByteArray) -> String:
	if b.size() < 10 or b.slice(0, 3).get_string_from_ascii() != "ID3":
		return ""
	var version := b[3]
	var tag_end := mini(10 + _syncsafe(b, 6), b.size())
	var i := 10
	while i + 10 <= tag_end:
		var id := b.slice(i, i + 4).get_string_from_ascii()
		var size := _syncsafe(b, i + 4) if version >= 4 else _u32_be(b, i + 4)
		if id.strip_edges() == "" or size <= 0:
			break
		if id == "TIT2":
			return _id3_text(b.slice(i + 10, mini(i + 10 + size, tag_end)))
		i += 10 + size
	return ""


static func _u32_be(b: PackedByteArray, at: int) -> int:
	return (b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3]


## ID3 sizes use 7 bits per byte.
static func _syncsafe(b: PackedByteArray, at: int) -> int:
	return (b[at] << 21) | (b[at + 1] << 14) | (b[at + 2] << 7) | b[at + 3]


## ID3 text frame body: encoding byte, then the text.
static func _id3_text(body: PackedByteArray) -> String:
	if body.is_empty():
		return ""
	var data := body.slice(1)
	var text := ""
	match body[0]:
		0, 3:
			text = data.get_string_from_utf8()
		1, 2:
			if body[0] == 2 or (data.size() >= 2 and data[0] == 0xFE):  # big-endian -> swap
				for k in range(0, data.size() - 1, 2):
					var t := data[k]
					data[k] = data[k + 1]
					data[k + 1] = t
			if data.size() >= 2 and data[0] == 0xFF and data[1] == 0xFE:
				data = data.slice(2)
			text = data.get_string_from_utf16()
	return text.strip_edges()


## Gives every Label under `root` the text color that reads well on the background.
func apply_text_color(root: Node) -> void:
	var c := text_color()
	for node in root.find_children("*", "Label", true, false):
		(node as Label).add_theme_color_override("font_color", c)
