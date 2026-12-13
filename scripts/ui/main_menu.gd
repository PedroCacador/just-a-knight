extends Control

const GAME_SCENE := "res://scene/game.tscn"

@onready var buttons_box: VBoxContainer = $MenuAnchor/MenuVBox/ButtonsBox
@onready var highlight_beam: ColorRect = $HighlightBeam
@onready var fade_overlay: ColorRect = $FadeOverlay
@onready var settings_panel: PanelContainer = $SettingsPanel
@onready var volume_slider: HSlider = $SettingsPanel/Margin/VBox/VolumeRow/VolumeSlider
@onready var fullscreen_check: CheckButton = $SettingsPanel/Margin/VBox/FullscreenRow/FullscreenCheck

var _menu_buttons: Array[Button] = []
var _target_beam_y: float = 0.0
var _is_transitioning: bool = false


func _ready() -> void:
	settings_panel.visible = false
	fade_overlay.visible = true
	fade_overlay.modulate.a = 1.0

	var tween := create_tween()
	tween.tween_property(fade_overlay, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): fade_overlay.visible = false)

	for child in buttons_box.get_children():
		if child is Button:
			_menu_buttons.append(child)
			child.mouse_entered.connect(_on_button_focused.bind(child))
			child.focus_entered.connect(_on_button_focused.bind(child))

	$MenuAnchor/MenuVBox/ButtonsBox/BtnContinue.pressed.connect(_on_start_game)
	$MenuAnchor/MenuVBox/ButtonsBox/BtnNewGame.pressed.connect(_on_start_game)
	$MenuAnchor/MenuVBox/ButtonsBox/BtnLoadGame.pressed.connect(_on_start_game)
	$MenuAnchor/MenuVBox/ButtonsBox/BtnSettings.pressed.connect(_on_settings_pressed)
	$MenuAnchor/MenuVBox/ButtonsBox/BtnQuit.pressed.connect(_on_quit_pressed)

	$SettingsPanel/Margin/VBox/BtnBack.pressed.connect(_on_settings_back)
	volume_slider.value = db_to_linear(AudioServer.get_bus_volume_db(0)) * 100.0
	volume_slider.value_changed.connect(_on_volume_changed)
	fullscreen_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)

	await get_tree().process_frame
	if _menu_buttons.size() > 0:
		_menu_buttons[0].grab_focus()
		_snap_beam_to(_menu_buttons[0])


func _process(delta: float) -> void:
	highlight_beam.position.y = lerpf(highlight_beam.position.y, _target_beam_y, clampf(delta * 16.0, 0.0, 1.0))


func _on_button_focused(btn: Button) -> void:
	_target_beam_y = btn.global_position.y + (btn.size.y - highlight_beam.size.y) * 0.5
	for b in _menu_buttons:
		var is_active := b == btn
		b.add_theme_color_override("font_color", Color(0.98, 0.89, 0.68) if is_active else Color(0.70, 0.67, 0.62))


func _snap_beam_to(btn: Button) -> void:
	_target_beam_y = btn.global_position.y + (btn.size.y - highlight_beam.size.y) * 0.5
	highlight_beam.position.y = _target_beam_y
	_on_button_focused(btn)


func _on_start_game() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	fade_overlay.visible = true
	fade_overlay.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(fade_overlay, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func(): get_tree().change_scene_to_file(GAME_SCENE))


func _on_settings_pressed() -> void:
	settings_panel.visible = true
	$SettingsPanel/Margin/VBox/BtnBack.grab_focus()


func _on_settings_back() -> void:
	settings_panel.visible = false
	$MenuAnchor/MenuVBox/ButtonsBox/BtnSettings.grab_focus()


func _on_volume_changed(val: float) -> void:
	var lin := clampf(val / 100.0, 0.0001, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(lin))


func _on_fullscreen_toggled(toggled: bool) -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if toggled else DisplayServer.WINDOW_MODE_WINDOWED
	)


func _on_quit_pressed() -> void:
	get_tree().quit()
