extends CanvasLayer
## HUD estilo Dark Souls com barras de vida e vigor.
## - A barra principal desce rápido; uma "trilha" clara fica para trás e esvazia depois (mostra o dano levado).
## - Com vida baixa, a barra de vida pulsa.
## - A barra de vigor pisca quando o vigor acaba.

@export var trail_delay: float = 0.45 ## Espera antes de a trilha começar a descer
@export var trail_duration: float = 0.5 ## Tempo para a trilha alcançar o valor atual
@export var low_health_ratio: float = 0.5 ## Abaixo desta fração a barra de vida pulsa

@onready var health_box: Control = $Margin/Bars/Health
@onready var health_fill: ProgressBar = $Margin/Bars/Health/Fill
@onready var health_trail: ProgressBar = $Margin/Bars/Health/Trail
@onready var stamina_box: Control = $Margin/Bars/Stamina
@onready var stamina_fill: ProgressBar = $Margin/Bars/Stamina/Fill
@onready var stamina_trail: ProgressBar = $Margin/Bars/Stamina/Trail

var health_trail_tween: Tween
var stamina_trail_tween: Tween
var low_health_tween: Tween
var stamina_empty_flashed: bool = false
var last_health: int = -1


func _ready() -> void:
	# Aguarda um frame para garantir que o jogador já entrou no grupo "player".
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		push_warning("HUD: nenhum nó no grupo 'player' encontrado.")
		return

	player.health_changed.connect(_on_health_changed)
	player.stamina_changed.connect(_on_stamina_changed)

	# Valores iniciais sem animação.
	_set_bar_range(health_fill, health_trail, player.max_health)
	health_fill.value = player.health
	health_trail.value = player.health
	last_health = player.health
	_set_bar_range(stamina_fill, stamina_trail, player.max_stamina)
	stamina_fill.value = player.stamina
	stamina_trail.value = player.stamina


func _set_bar_range(fill: ProgressBar, trail: ProgressBar, maximum: float) -> void:
	fill.max_value = maximum
	trail.max_value = maximum


func _on_health_changed(current: int, maximum: int) -> void:
	_set_bar_range(health_fill, health_trail, maximum)

	if current < last_health:
		# Dano: a barra principal cai na hora, a trilha dourada desce depois.
		health_fill.value = current
		_shake(health_box)
		if health_trail_tween:
			health_trail_tween.kill()
		health_trail_tween = create_tween()
		health_trail_tween.tween_interval(trail_delay)
		health_trail_tween.tween_property(health_trail, "value", float(current), trail_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		# Cura: a trilha acompanha e a barra principal sobe suavemente.
		health_trail.value = current
		create_tween().tween_property(health_fill, "value", float(current), 0.3)

	last_health = current
	_update_low_health(float(current) / float(maxi(maximum, 1)))


func _on_stamina_changed(current: float, maximum: float) -> void:
	_set_bar_range(stamina_fill, stamina_trail, maximum)

	if current < stamina_fill.value - 0.5:
		# Gasto de vigor: mesma ideia da trilha, mas mais rápida.
		stamina_fill.value = current
		if stamina_trail_tween:
			stamina_trail_tween.kill()
		stamina_trail_tween = create_tween()
		stamina_trail_tween.tween_interval(trail_delay * 0.6)
		stamina_trail_tween.tween_property(stamina_trail, "value", current, trail_duration * 0.6)
	else:
		# Regeneração contínua.
		stamina_fill.value = current
		if stamina_trail.value < current:
			stamina_trail.value = current

	# Pisca quando o vigor fica quase vazio.
	var empty := current < maximum * 0.1
	if empty and not stamina_empty_flashed:
		stamina_empty_flashed = true
		var t := create_tween()
		t.tween_property(stamina_box, "modulate", Color(1.6, 0.6, 0.6), 0.08)
		t.tween_property(stamina_box, "modulate", Color.WHITE, 0.25)
	elif not empty:
		stamina_empty_flashed = false


func _update_low_health(ratio: float) -> void:
	var low := ratio > 0.0 and ratio <= low_health_ratio
	if low and low_health_tween == null:
		low_health_tween = create_tween().set_loops()
		low_health_tween.tween_property(health_fill, "modulate", Color(1.5, 1.1, 1.1), 0.45).set_trans(Tween.TRANS_SINE)
		low_health_tween.tween_property(health_fill, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_SINE)
	elif not low and low_health_tween != null:
		low_health_tween.kill()
		low_health_tween = null
		health_fill.modulate = Color.WHITE


## Pequeno tremor na barra ao levar dano.
func _shake(target: Control) -> void:
	var t := create_tween()
	for offset_x in [2.0, -2.0, 1.0, -1.0]:
		t.tween_property(target, "position:x", offset_x, 0.03)
	t.tween_property(target, "position:x", 0.0, 0.03)
