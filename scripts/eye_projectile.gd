extends Area2D
## Projétil disparado pelo Olho Voador. Explode ao tocar no chão ou no jogador.
## O jogador consegue atravessá-lo durante os i-frames do rolamento.

@export var speed: float = 110.0 ## Velocidade do projétil
@export var damage: int = 1 ## Dano causado ao jogador
@export var lifetime: float = 4.0 ## Tempo até sumir sozinho

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var direction: Vector2 = Vector2.RIGHT
var exploding: bool = false


func _ready() -> void:
	rotation = direction.angle()
	body_entered.connect(_on_body_entered)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	get_tree().create_timer(lifetime).timeout.connect(_explode)


func _physics_process(delta: float) -> void:
	if not exploding:
		global_position += direction * speed * delta


func _on_body_entered(body: Node2D) -> void:
	if exploding:
		return

	if body.is_in_group("player"):
		# Rolou na hora certa: o projétil passa direto (estilo Dark Souls).
		if body.get("roll_iframe_timer") != null and body.roll_iframe_timer > 0.0:
			return
		if body.has_method("take_damage"):
			body.take_damage(damage, signf(direction.x))
	_explode()


func _explode() -> void:
	if exploding or not is_inside_tree():
		return
	exploding = true
	set_deferred("monitoring", false)
	animated_sprite.play("explode")


func _on_animation_finished() -> void:
	if animated_sprite.animation == "explode":
		queue_free()
