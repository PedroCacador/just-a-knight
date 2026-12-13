extends CharacterBody2D
## Olho Voador: inimigo aéreo que mantém distância, dispara projéteis
## e de vez em quando dá um rasante no jogador, ficando vulnerável logo depois.

enum State {
	IDLE,
	CHASE,
	SHOOT,
	DIVE,
	RECOVER,
	HIT,
	DEATH,
}

const PROJECTILE_SCENE := preload("res://entities/eye_projectile.tscn")

@export var max_health: int = 3 ## Golpes para morrer
@export var fly_speed: float = 55.0 ## Velocidade de voo normal
@export var dive_speed: float = 170.0 ## Velocidade do rasante
@export var detection_range: float = 170.0 ## Distância para detectar o jogador
@export var lose_interest_range: float = 260.0 ## Distância para desistir
@export var preferred_distance: float = 80.0 ## Distância horizontal que tenta manter do jogador
@export var hover_height: float = 38.0 ## Altura acima do jogador em que fica pairando
@export var shoot_cooldown: float = 2.4 ## Intervalo entre disparos
@export var dive_cooldown: float = 5.0 ## Intervalo entre rasantes
@export var recover_time: float = 1.0 ## Tempo vulnerável após o rasante
@export var contact_damage: int = 1 ## Dano do rasante
@export var shoot_frame: int = 4 ## Frame da animação "attack" em que o projétil sai

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox: Area2D = $Hitbox
@onready var sprite_offset_x: float = absf(animated_sprite.position.x)

var state: State = State.IDLE
var health: int
var facing: int = 1 ## 1 = direita, -1 = esquerda
var player: Node2D = null
var home_position: Vector2
var bob_time: float = 0.0
var state_timer: float = 0.0
var shoot_timer: float = 1.2
var dive_timer: float = 3.0
var has_shot: bool = false
var has_hit_player: bool = false
var dive_direction: Vector2 = Vector2.ZERO


func _ready() -> void:
	health = max_health
	home_position = global_position
	add_to_group("enemies")
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.frame_changed.connect(_on_frame_changed)
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	_enter_state(State.IDLE)


func _physics_process(delta: float) -> void:
	if state == State.DEATH:
		_process_death(delta)
		return

	bob_time += delta
	if shoot_timer > 0.0:
		shoot_timer -= delta
	if dive_timer > 0.0:
		dive_timer -= delta

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D

	match state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			_process_chase(delta)
		State.SHOOT:
			velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
		State.DIVE:
			_process_dive(delta)
		State.RECOVER:
			_process_recover(delta)
		State.HIT:
			velocity = velocity.move_toward(Vector2.ZERO, 350.0 * delta)
			state_timer -= delta
			if state_timer <= 0.0:
				_enter_state(State.CHASE)

	move_and_slide()


func _process_idle(delta: float) -> void:
	# Flutua parado no lugar de origem.
	var target := home_position + Vector2(0.0, sin(bob_time * 2.5) * 4.0)
	velocity = velocity.lerp((target - global_position) * 3.0, 5.0 * delta)
	if _can_see_player(detection_range):
		_enter_state(State.CHASE)


func _process_chase(delta: float) -> void:
	if not _can_see_player(lose_interest_range):
		home_position = global_position
		_enter_state(State.IDLE)
		return

	var to_player := player.global_position - global_position
	_set_facing(1 if to_player.x >= 0.0 else -1)

	# Fica de um dos lados do jogador, um pouco acima da cabeça dele.
	var side := -1.0 if to_player.x >= 0.0 else 1.0
	var target := player.global_position + Vector2(side * preferred_distance, -hover_height)
	target.y += sin(bob_time * 3.0) * 5.0

	var desired := (target - global_position)
	var desired_velocity := desired.limit_length(fly_speed) if desired.length() > 2.0 else Vector2.ZERO
	velocity = velocity.lerp(desired_velocity, 4.0 * delta)

	if dive_timer <= 0.0 and to_player.length() < detection_range:
		_enter_state(State.DIVE)
	elif shoot_timer <= 0.0 and to_player.length() < detection_range:
		_enter_state(State.SHOOT)


func _process_dive(delta: float) -> void:
	velocity = dive_direction * dive_speed
	state_timer -= delta
	# Termina o rasante ao bater no chão/parede ou depois de um tempo.
	if state_timer <= 0.0 or get_slide_collision_count() > 0:
		_enter_state(State.RECOVER)


func _process_recover(delta: float) -> void:
	# Janela de vulnerabilidade: fica baixo e lento antes de subir de novo.
	velocity = velocity.move_toward(Vector2(0.0, -12.0), 250.0 * delta)
	state_timer -= delta
	if state_timer <= 0.0:
		_enter_state(State.CHASE)


func _process_death(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 150.0 * delta)
	velocity += get_gravity() * delta
	move_and_slide()
	if is_on_floor() and not animated_sprite.is_playing():
		set_physics_process(false)


func _enter_state(new_state: State) -> void:
	state = new_state
	hitbox.set_deferred("monitoring", false)

	match state:
		State.IDLE, State.CHASE:
			animated_sprite.play("flight")
		State.SHOOT:
			has_shot = false
			animated_sprite.stop()
			animated_sprite.play("attack")
		State.DIVE:
			has_hit_player = false
			state_timer = 1.1
			# Mira um pouco à frente do centro do jogador.
			var aim := player.global_position + Vector2(0.0, 4.0)
			dive_direction = (aim - global_position).normalized()
			_set_facing(1 if dive_direction.x >= 0.0 else -1)
			hitbox.set_deferred("monitoring", true)
			animated_sprite.play("dive")
		State.RECOVER:
			state_timer = recover_time
			dive_timer = dive_cooldown
			velocity *= 0.2
			animated_sprite.play("flight")
		State.HIT:
			state_timer = 0.35
			animated_sprite.stop()
			animated_sprite.play("hit")
		State.DEATH:
			z_index = -1
			set_deferred("collision_layer", 0)
			set_collision_mask_value(1, true) # Continua caindo até o chão
			motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
			remove_from_group("enemies")
			animated_sprite.play("death")


func _set_facing(dir: int) -> void:
	if dir == facing:
		return
	facing = dir
	animated_sprite.flip_h = facing < 0
	animated_sprite.position.x = -sprite_offset_x * facing


func _can_see_player(max_distance: float) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if player.get("is_dead") == true:
		return false
	return global_position.distance_to(player.global_position) <= max_distance


func _on_frame_changed() -> void:
	if state == State.SHOOT and not has_shot and animated_sprite.frame == shoot_frame:
		has_shot = true
		_shoot()


func _shoot() -> void:
	if player == null or not is_instance_valid(player):
		return
	var projectile := PROJECTILE_SCENE.instantiate()
	var origin := global_position + Vector2(10.0 * facing, 2.0)
	projectile.direction = (player.global_position + Vector2(0.0, 2.0) - origin).normalized()
	projectile.global_position = origin
	get_tree().current_scene.add_child(projectile)


func take_damage(amount: int, knockback_dir: float = 0.0) -> void:
	if state == State.DEATH:
		return

	health -= amount
	_flash()

	if health <= 0:
		velocity = Vector2(knockback_dir * 60.0, -40.0)
		_enter_state(State.DEATH)
		return

	velocity = Vector2(knockback_dir * 120.0, -60.0)
	if knockback_dir != 0.0:
		_set_facing(-1 if knockback_dir > 0.0 else 1)
	_enter_state(State.HIT)


func _flash() -> void:
	animated_sprite.modulate = Color(1.0, 0.4, 0.4)
	var tween := create_tween()
	tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.2)


func _on_animation_finished() -> void:
	if state == State.SHOOT and animated_sprite.animation == "attack":
		shoot_timer = shoot_cooldown
		_enter_state(State.CHASE)


func _on_hitbox_body_entered(body: Node2D) -> void:
	if state != State.DIVE or has_hit_player or not body.is_in_group("player"):
		return
	has_hit_player = true
	if body.has_method("take_damage"):
		body.take_damage(contact_damage, signf(dive_direction.x))
