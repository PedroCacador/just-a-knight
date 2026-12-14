extends CharacterBody2D
## Bomba arremessada pelo Goblin: descreve um arco com gravidade, quica no chão
## e explode em área após um curto pavio (ou ao acertar o jogador diretamente).

@export var damage: int = 1 ## Dano da explosão
@export var fuse_time: float = 0.65 ## Tempo no chão antes de explodir
@export var max_lifetime: float = 2.5 ## Tempo máximo de vida caso não toque o chão
@export var bounce_damping: float = 0.45 ## Amortecimento ao quicar

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var blast_area: Area2D = $BlastArea

var exploding: bool = false
var landed: bool = false
var fuse_timer: float = 0.0
var lifetime_timer: float = 0.0


func _ready() -> void:
	fuse_timer = fuse_time
	lifetime_timer = max_lifetime
	animated_sprite.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	if exploding:
		return

	lifetime_timer -= delta
	if lifetime_timer <= 0.0:
		_explode()
		return

	if not is_on_floor():
		velocity += get_gravity() * delta

	var prev_vy: float = velocity.y
	move_and_slide()

	if is_on_floor():
		if not landed:
			landed = true
			animated_sprite.play("fuse")
			if absf(prev_vy) > 60.0:
				velocity.y = -absf(prev_vy) * bounce_damping
			velocity.x *= 0.55
		else:
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)

	if landed:
		fuse_timer -= delta
		if fuse_timer <= 0.0:
			_explode()
			return

	# Explode imediatamente em contato direto próximo ao jogador (fora dos i-frames).
	for body in blast_area.get_overlapping_bodies():
		if body.is_in_group("player") and global_position.distance_to(body.global_position) <= 14.0:
			if body.get("roll_iframe_timer") != null and body.roll_iframe_timer > 0.0:
				continue
			_explode()
			return


func _explode() -> void:
	if exploding or not is_inside_tree():
		return
	exploding = true
	velocity = Vector2.ZERO
	animated_sprite.play("explode")

	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("shake_camera") and global_position.distance_to(player.global_position) <= 180.0:
		player.shake_camera(3.0, 0.18)

	for body in blast_area.get_overlapping_bodies():
		if not body.is_in_group("player"):
			continue
		if body.get("roll_iframe_timer") != null and body.roll_iframe_timer > 0.0:
			continue
		if body.has_method("take_damage"):
			var dir := signf(body.global_position.x - global_position.x)
			body.take_damage(damage, dir if dir != 0.0 else 1.0)


func _on_animation_finished() -> void:
	if animated_sprite.animation == "explode":
		queue_free()
