extends "res://tests/test_case.gd"

const Palette := preload("res://scripts/palette_grid.gd")
const SETTINGS_SCENE := preload("res://scenes/settings.tscn")

var settings: Node:
	get:
		return tree.root.get_node("Settings")


func test_colors_unlock_by_best_score() -> void:
	var green := Color(0.1, 0.8, 0.2)
	for key in ["ball", "square", "bg"]:
		settings.set_color(key, green)
	settings.best = 19
	check_eq(settings.color("ball"), settings.DEFAULT_BALL, "ball locked below 20")
	settings.best = 20
	check_eq(settings.color("ball"), green, "ball unlocked at 20")
	check_eq(settings.color("square"), settings.DEFAULT_SQUARE, "square locked below 30")
	settings.best = 30
	check_eq(settings.color("square"), green, "square unlocked at 30")
	check_eq(settings.color("bg"), settings.DEFAULT_BG, "background locked below 40")
	settings.best = 40
	check_eq(settings.color("bg"), green, "background unlocked at 40")


func test_settings_persist() -> void:
	settings.best = 45
	settings.vibration = false
	settings.set_color("bg", Color.BLUE)
	settings.best = 0
	settings.load_save()
	check_eq(settings.best, 45, "best")
	check_eq(settings.vibration, false, "vibration")
	check_eq(settings.color("bg"), Color.BLUE, "background color")


func test_submit_score_only_raises_best() -> void:
	check(settings.submit_score(12), "first score is a best")
	check(not settings.submit_score(5), "lower score is not")
	check_eq(settings.best, 12, "best kept")


func test_game_over_saves_best() -> void:
	game._score = 33
	game._die()
	check_eq(settings.best, 33, "saved through Settings")


func test_audio_format_detection() -> void:
	check_eq(settings.audio_format("OggS1234".to_ascii_buffer()), "ogg", "ogg")
	check_eq(settings.audio_format("RIFF1234".to_ascii_buffer()), "wav", "wav")
	check_eq(settings.audio_format("ID3x1234".to_ascii_buffer()), "mp3", "mp3 with tag")
	check_eq(settings.audio_format(PackedByteArray([0xFF, 0xFB, 0x90, 0])), "mp3", "mp3 frame")
	check_eq(settings.audio_format("fLaC1234".to_ascii_buffer()), "", "flac unsupported")


func test_display_name() -> void:
	check_eq(settings.display_name("/sdcard/Music/My Song.mp3"), "My Song", "file path")
	check_eq(
		settings.display_name("content://x/document/primary%3AMusic%2FTheme.ogg"),
		"Theme",
		"content uri"
	)


func test_music_is_copied_and_survives_original_removal() -> void:
	var src := "user://test_song.wav"
	var wav := preload("res://scripts/sfx.gd").explosion()
	wav.save_to_wav(src)
	var err: String = settings.set_music("game", src)
	check_eq(err, "", "no error")
	DirAccess.remove_absolute(src)  # the original is gone...
	settings.load_save()
	check_eq(settings.music_name("game"), "test_song", "...the choice is still there")
	check(FileAccess.file_exists(settings.music_file("game")), "copy kept in user://music")
	check(settings.load_stream(settings.music_file("game")) != null, "copy loads as audio")
	settings.clear_music("game")
	check_eq(settings.music_name("game"), "", "cleared")


func test_unsupported_music_rejected() -> void:
	var src := "user://test_song.flac"
	var f := FileAccess.open(src, FileAccess.WRITE)
	f.store_buffer("fLaC not really".to_ascii_buffer())
	f.close()
	check(settings.set_music("menu", src) != "", "error message")
	check_eq(settings.music_name("menu"), "", "nothing stored")
	DirAccess.remove_absolute(src)


func test_display_name_from_media_uri() -> void:
	check_eq(
		settings.display_name(
			"content://com.android.providers.media.documents/document/audio%3A1234"
		),
		"Song",
		"numeric media id is not a name"
	)


func test_song_title_from_tags() -> void:
	var title := func(file: String) -> String:
		return settings.audio_title(FileAccess.get_file_as_bytes("res://tests/data/" + file))
	check_eq(title.call("tagged.mp3"), "Snow Theme", "ID3v2.3 title")
	check_eq(title.call("tagged_v24.mp3"), "Šaltas Rytas", "ID3v2.4 UTF-8 title")
	check_eq(title.call("tagged.ogg"), "Night Ride", "Vorbis title")


func test_palette_is_20_by_15() -> void:
	var colors := Palette.all_colors()
	check_eq(colors.size(), 300, "300 colors")
	var unique := {}
	for c in colors:
		unique[c.to_html()] = true
	check(unique.size() >= 295, "colors are distinct (%d unique)" % unique.size())
	check_eq(Palette.palette_color(0, 0), Color.WHITE, "white first")
	check_eq(Palette.palette_color(14, 0), Color.BLACK, "black at end of grey row")


func test_settings_screen_locks() -> void:
	settings.best = 25
	var screen: Control = SETTINGS_SCENE.instantiate()
	tree.root.add_child(screen)
	check(not screen.get_node("Scroll/Margin/VBox/BallColor").disabled, "ball color open at 25")
	check(screen.get_node("Scroll/Margin/VBox/SquareColor").disabled, "square color locked")
	check(screen.get_node("Scroll/Margin/VBox/BgColor").disabled, "background locked")
	screen.open_palette("ball")
	screen._on_color_picked(Color.ORANGE)
	check_eq(settings.color("ball"), Color.ORANGE, "picked color applied")
	screen._toggle_vibration()
	check_eq(settings.vibration, false, "vibration toggled off")
	screen.free()
