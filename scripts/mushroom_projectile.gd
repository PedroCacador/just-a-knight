extends Area2D
## Esporo disparado pelo Cogumelo: flutua em arco suave com gravidade baixa
## e estoura ao atingir o jogador ou o chão (pode ser esquivado nos i-frames do rolamento).

@export var damage: int = 1 ## Dano ao acertar o jogador
@export var gravity_factor: float = 0.28 ## Fração da gravidade normal (esporo leve)
@export var lifetime: float = 3.5 ## Tempo máximo de vida

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var velocity: Vector2 = Vector2.ZERO
var exploding: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	get_tree().create_timer(lifetime).timeout.connect(_explode)


func _physics_process(delta: float) -> void:
	if exploding:
		return
	velocity.y += ProjectSettings.get_setting("physics/2d/default_gravity", 980.0) * gravity_factor * delta
	global_position += velocity * delta


func _on_body_entered(body: Node2D) -> void:
	if exploding:
		return

	if body.is_in_group("player"):
		if body.get("roll_iframe_timer") != null and body.roll_iframe_timer > 0.0:
			return
		if body.has_method("take_damage"):
			var dir := signf(velocity.x)
			body.take_damage(damage, dir if dir != 0.0 else 1.0)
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
