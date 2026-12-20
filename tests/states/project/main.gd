extends Node
## The fixture's rules: a round of two seconds, won by collecting three times and lost when the
## time runs out; Escape pauses; the settings keep the volume in user://settings.cfg. A file in
## res://variants/ turns one part off, for the tests of the states check.

const SETTINGS := "user://settings.cfg"

var _time := 0.0
var _collected := 0
var _playing := false
var _settings_from: Control = null

@onready var _world: Node2D = $World
@onready var _hud: Control = $Hud/Hud
@onready var _score: Label = $Hud/Hud/Margin/Bar/Row/Score
@onready var _clock: Label = $Hud/Hud/Margin/Bar/Row/Clock
@onready var _title: Control = $Screens/TitleScreen
@onready var _pause: Control = $Screens/PauseScreen
@onready var _settings: Control = $Screens/SettingsScreen
@onready var _fail: Control = $Screens/FailScreen
@onready var _win: Control = $Screens/WinScreen
@onready var _volume: HSlider = $Screens/SettingsScreen/Center/Panel/Rows/Volume/VolumeSlider


static func variant(name: String) -> bool:
	return FileAccess.file_exists("res://variants/%s.txt" % name)


func _ready() -> void:
	if variant("no-gamepad"):
		for action in InputMap.get_actions():
			if not str(action).begins_with("ui_"):
				for event in InputMap.action_get_events(action):
					if event is InputEventJoypadButton:
						InputMap.action_erase_event(action, event)
	if variant("resize-late"):
		# A game that sets its own window size a moment after it starts.
		get_tree().create_timer(0.3, true).timeout.connect(func() -> void: get_window().size = Vector2i(1000, 600))
	if variant("low-contrast"):
		$Screens/PauseScreen/Center/Panel/Rows/Hint.theme_type_variation = &"DimHint"
	$Screens/TitleScreen/Center/Panel/Rows/PlayButton.pressed.connect(_start)
	$Screens/TitleScreen/Center/Panel/Rows/SettingsButton.pressed.connect(_open_settings.bind(_title))
	$Screens/PauseScreen/Center/Panel/Rows/ResumeButton.pressed.connect(_resume)
	$Screens/PauseScreen/Center/Panel/Rows/SettingsButton.pressed.connect(_open_settings.bind(_pause))
	$Screens/SettingsScreen/Center/Panel/Rows/BackButton.pressed.connect(_close_settings)
	$Screens/FailScreen/Center/Panel/Rows/RetryButton.pressed.connect(_start)
	$Screens/WinScreen/Center/Panel/Rows/AgainButton.pressed.connect(_start)
	_volume.value_changed.connect(_volume_changed)
	var saved := ConfigFile.new()
	if saved.load(SETTINGS) == OK:
		_volume.set_value_no_signal(float(saved.get_value("audio", "volume", 1.0)))
	_apply_volume()
	_world.visible = false
	_hud.visible = false
	_show(_title)


func _show(screen: Control) -> void:
	for one in [_title, _pause, _settings, _fail, _win]:
		one.visible = one == screen
	if screen != null:
		var first := screen.find_child("*Button", true, false) as Control
		if screen == _settings:
			first = _volume
		if first != null:
			first.grab_focus.call_deferred()


func _start() -> void:
	_collected = 0
	_time = 2.0
	_playing = true
	_world.visible = true
	_hud.visible = true
	get_tree().paused = false
	_show(null)


func _process(delta: float) -> void:
	if not _playing or get_tree().paused:
		return
	_time = maxf(0.0, _time - delta)
	_score.text = "Collected %d / 3" % _collected
	_clock.text = "Time %.1f" % _time
	if _time <= 0.0:
		_playing = false
		_show(_fail)


func _unhandled_input(event: InputEvent) -> void:
	if _settings.visible and event.is_action_pressed("ui_cancel"):
		_close_settings()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and not variant("no-pause"):
		if _pause.visible:
			_resume()
		elif _playing and not get_tree().paused:
			get_tree().paused = true
			_show(_pause)
		get_viewport().set_input_as_handled()
	elif _playing and not get_tree().paused and event.is_action_pressed("collect"):
		_collected += 1
		if _collected >= 3:
			_playing = false
			_show(_win)


func _resume() -> void:
	get_tree().paused = false
	_show(null)


func _open_settings(from: Control) -> void:
	_settings_from = from
	_show(_settings)


func _close_settings() -> void:
	_show(_settings_from)


func _volume_changed(value: float) -> void:
	_apply_volume()
	if not variant("no-save"):
		var saved := ConfigFile.new()
		saved.set_value("audio", "volume", value)
		saved.save(SETTINGS)


func _apply_volume() -> void:
	if not variant("silent-volume"):
		AudioServer.set_bus_volume_linear(0, _volume.value)
