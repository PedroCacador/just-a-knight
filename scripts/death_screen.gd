extends CanvasLayer
## Tela de morte estilo Dark Souls: dessatura o jogo aos poucos para preto e branco,
## exibe o sprite "YOU DIED" e reinicia a fase ao pressionar R.

@export var grayscale_duration: float = 1.8 ## Tempo para o jogo ficar em preto e branco
@export var banner_delay: float = 0.5 ## Espera antes de o "YOU DIED" começar a aparecer
@export var banner_fade_duration: float = 1.2 ## Duração do fade-in do "YOU DIED"

@onready var root: Control = $Root
@onready var grayscale_overlay: ColorRect = $Root/GrayscaleOverlay
@onready var banner_band: ColorRect = $Root/BannerBand
@onready var you_died_image: TextureRect = $Root/YouDiedImage
@onready var hint_label: Label = $Root/Hint
@onready var death_sound: AudioStreamPlayer = $DeathSound

var can_restart: bool = false


func _ready() -> void:
	root.visible = false
	banner_band.modulate.a = 0.0
	you_died_image.modulate.a = 0.0
	hint_label.modulate.a = 0.0

	var mat := grayscale_overlay.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("amount", 0.0)
		mat.set_shader_parameter("darken", 0.0)

	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_signal("died"):
		player.died.connect(_on_player_died)


func _on_player_died() -> void:
	root.visible = true

	# 1. Transforma o jogo em preto e branco aos poucos.
	var mat := grayscale_overlay.material as ShaderMaterial
	if mat:
		var bw_tween := create_tween().set_parallel(true)
		bw_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("amount", v), 0.0, 1.0, grayscale_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		bw_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("darken", v), 0.0, 1.0, grayscale_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 2. Exibe a faixa escura e o sprite "YOU DIED" com fade-in suave (sem zoom para evitar trepidação).
	await get_tree().create_timer(banner_delay).timeout
	if death_sound.stream:
		death_sound.play()
	var banner_tween := create_tween().set_parallel(true)
	banner_tween.tween_property(banner_band, "modulate:a", 1.0, banner_fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	banner_tween.tween_property(you_died_image, "modulate:a", 1.0, banner_fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 3. Libera o reinício e mostra a dica de pressionar R.
	await get_tree().create_timer(banner_fade_duration * 0.7).timeout
	can_restart = true
	var hint_tween := create_tween()
	hint_tween.tween_property(hint_label, "modulate:a", 0.9, 0.6)


func _unhandled_input(event: InputEvent) -> void:
	if not can_restart:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		can_restart = false
		get_tree().reload_current_scene()
