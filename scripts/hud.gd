extends CanvasLayer
## HUD com as barras de vida e vigor do jogador.

@onready var health_bar: ProgressBar = $Margin/Bars/HealthBar
@onready var stamina_bar: ProgressBar = $Margin/Bars/StaminaBar


func _ready() -> void:
	# Aguarda um frame para garantir que o jogador já entrou no grupo "player".
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		push_warning("HUD: nenhum nó no grupo 'player' encontrado.")
		return

	player.health_changed.connect(_on_health_changed)
	player.stamina_changed.connect(_on_stamina_changed)
	_on_health_changed(player.health, player.max_health)
	_on_stamina_changed(player.stamina, player.max_stamina)


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maximum
	health_bar.value = current


func _on_stamina_changed(current: float, maximum: float) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = current
