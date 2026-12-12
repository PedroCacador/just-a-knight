extends CanvasLayer
## Tela de morte: aparece quando o jogador morre e reinicia a fase ao pressionar R.

@export var show_delay: float = 1.2 ## Espera antes de mostrar a tela (deixa a animação de morte tocar)

@onready var root: Control = $Root

var can_restart: bool = false


func _ready() -> void:
	root.visible = false
	root.modulate.a = 0.0
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_signal("died"):
		player.died.connect(_on_player_died)


func _on_player_died() -> void:
	await get_tree().create_timer(show_delay).timeout
	root.visible = true
	var tween := create_tween()
	tween.tween_property(root, "modulate:a", 1.0, 0.8)
	await tween.finished
	can_restart = true


func _unhandled_input(event: InputEvent) -> void:
	if not can_restart:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		can_restart = false
		get_tree().reload_current_scene()
