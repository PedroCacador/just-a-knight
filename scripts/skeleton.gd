extends CharacterBody2D

enum State {
	IDLE,
	PATROL,
	CHASE,
	ATTACK,
	HIT,
	DEATH,
}

@export var max_health: int = 5 ## Vida máxima do esqueleto (golpes para morrer)
@export var patrol_speed: float = 35.0 ## Velocidade de patrulha
@export var chase_speed: float = 70.0 ## Velocidade perseguindo o jogador
@export var detection_range: float = 140.0 ## Distância para detectar o jogador
@export var lose_interest_range: float = 200.0 ## Distância para desistir da perseguição
@export var attack_range: float = 32.0 ## Distância para iniciar o ataque
@export var attack_damage: int = 1 ## Dano causado pelo ataque
@export var attack_cooldown: float = 0.8 ## Tempo de espera entre ataques
@export var stagger_cooldown: float = 6.0 ## Tempo imune a interrupção (hit) após sofrer um stagger
@export var idle_duration: float = 1.5 ## Tempo parado entre patrulhas
@export var patrol_duration: float = 2.5 ## Tempo andando na patrulha

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var hitbox: Area2D = $Hitbox
@onready var hitbox_collision: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var floor_check: RayCast2D = $FloorCheck

var state: State = State.IDLE
var health: int = max_health
var facing_direction: int = 1 ## 1 = direita, -1 = esquerda
var state_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var stagger_cooldown_timer: float = 0.0
var turn_cooldown_timer: float = 0.0
var has_hit_player: bool = false
var player: Node2D = null

@onready var hitbox_offset_x: float = absf(hitbox_collision.position.x)
@onready var floor_check_offset_x: float = absf(floor_check.position.x)


func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	hitbox.monitoring = false

	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.frame_changed.connect(_on_frame_changed)
	hitbox.body_entered.connect(_on_hitbox_body_entered)

	_enter_state(State.PATROL)


func _physics_process(delta: float) -> void:
	# Aplica gravidade
	if not is_on_floor():
		velocity += get_gravity() * delta

	if state == State.DEATH:
		velocity.x = move_toward(velocity.x, 0.0, 200.0 * delta)
		move_and_slide()
		if is_on_floor() and not animated_sprite.is_playing():
			body_collision.set_deferred("disabled", true)
			set_physics_process(false)
		return

	if attack_cooldown_timer > 0.0:
		attack_cooldown_timer -= delta
	if stagger_cooldown_timer > 0.0:
		stagger_cooldown_timer -= delta
	if turn_cooldown_timer > 0.0:
		turn_cooldown_timer -= delta

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D

	match state:
		State.IDLE:
			_process_idle(delta)
		State.PATROL:
			_process_patrol(delta)
		State.CHASE:
			_process_chase()
		State.ATTACK:
			velocity.x = 0.0
		State.HIT:
			velocity.x = move_toward(velocity.x, 0.0, 250.0 * delta)

	move_and_slide()


func _process_idle(delta: float) -> void:
	velocity.x = 0.0
	if _can_see_player(detection_range):
		_enter_state(State.CHASE)
		return

	state_timer -= delta
	if state_timer <= 0.0:
		_set_facing(-facing_direction)
		_enter_state(State.PATROL)


func _process_patrol(delta: float) -> void:
	if _can_see_player(detection_range):
		_enter_state(State.CHASE)
		return

	if is_on_floor() and turn_cooldown_timer <= 0.0 and (is_on_wall() or not floor_check.is_colliding()):
		_set_facing(-facing_direction)
		turn_cooldown_timer = 0.25

	velocity.x = facing_direction * patrol_speed

	state_timer -= delta
	if state_timer <= 0.0:
		_enter_state(State.IDLE)


func _process_chase() -> void:
	if not _can_see_player(lose_interest_range):
		_enter_state(State.IDLE)
		return

	var dx: float = player.global_position.x - global_position.x
	var dist_x: float = absf(dx)

	if dist_x > 4.0:
		_set_facing(1 if dx > 0.0 else -1)

	if dist_x <= attack_range and attack_cooldown_timer <= 0.0:
		_enter_state(State.ATTACK)
		return

	# Evita cair de beiradas durante a perseguição
	if is_on_floor() and not floor_check.is_colliding():
		velocity.x = 0.0
		animated_sprite.play("idle")
		return

	if dist_x > attack_range * 0.8:
		velocity.x = facing_direction * chase_speed
		animated_sprite.play("walk")
	else:
		velocity.x = 0.0
		animated_sprite.play("idle")


func _enter_state(new_state: State) -> void:
	state = new_state
	hitbox.monitoring = false

	match state:
		State.IDLE:
			state_timer = idle_duration
			velocity.x = 0.0
			animated_sprite.play("idle")
		State.PATROL:
			state_timer = patrol_duration
			animated_sprite.play("walk")
		State.CHASE:
			animated_sprite.play("walk")
		State.ATTACK:
			velocity.x = 0.0
			has_hit_player = false
			animated_sprite.play("attack")
		State.HIT:
			# Reinicia a animação mesmo se já estiver tomando dano (golpes seguidos).
			animated_sprite.stop()
			animated_sprite.play("hit")
		State.DEATH:
			velocity.x = 0.0
			z_index = -1 # Mantém o corpo atrás do protagonista ao passar por cima
			# Sai da layer de inimigos (o jogador passa por cima do corpo),
			# mas continua colidindo com o chão até pousar completamente.
			set_deferred("collision_layer", 0)
			hitbox.set_deferred("monitoring", false)
			hitbox_collision.set_deferred("disabled", true)
			remove_from_group("enemies")
			animated_sprite.play("death")


func _set_facing(dir: int) -> void:
	if dir == 0 or dir == facing_direction:
		return
	facing_direction = dir
	animated_sprite.flip_h = facing_direction < 0
	hitbox_collision.position.x = hitbox_offset_x * facing_direction
	floor_check.position.x = floor_check_offset_x * facing_direction


func _can_see_player(max_distance: float) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var diff: Vector2 = player.global_position - global_position
	return absf(diff.x) <= max_distance and absf(diff.y) <= 64.0


func take_damage(amount: int, knockback_dir: float = 0.0) -> void:
	if state == State.DEATH:
		return

	health -= amount
	_flash()

	if health <= 0:
		_enter_state(State.DEATH)
		return

	# Primeiro golpe interrompe (stagger) e ativa cooldown de resistência (hyper-armor).
	# Golpes seguintes durante o cooldown causam dano, mas não interrompem o ataque/ação.
	if stagger_cooldown_timer <= 0.0:
		stagger_cooldown_timer = stagger_cooldown
		if knockback_dir != 0.0:
			_set_facing(-1 if knockback_dir > 0.0 else 1)
		velocity.x = knockback_dir * 80.0
		velocity.y = -60.0
		_enter_state(State.HIT)
	elif state != State.ATTACK and knockback_dir != 0.0:
		_set_facing(-1 if knockback_dir > 0.0 else 1)


## Pisca em branco/vermelho rapidamente ao levar dano.
func _flash() -> void:
	animated_sprite.modulate = Color(1.0, 0.4, 0.4)
	var tween := create_tween()
	tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.2)


func _on_frame_changed() -> void:
	if state != State.ATTACK:
		return
	# Ativa a hitbox apenas nos frames do golpe do machado (frames 7 a 9)
	var active_swing: bool = animated_sprite.frame >= 7 and animated_sprite.frame <= 9
	hitbox.monitoring = active_swing


func _on_animation_finished() -> void:
	match state:
		State.ATTACK:
			hitbox.monitoring = false
			attack_cooldown_timer = attack_cooldown
			if _can_see_player(lose_interest_range):
				_enter_state(State.CHASE)
			else:
				_enter_state(State.IDLE)
		State.HIT:
			if _can_see_player(lose_interest_range):
				_enter_state(State.CHASE)
			else:
				_enter_state(State.IDLE)
		State.DEATH:
			# Mantém o corpo no último frame da animação, sem colisão e sem física ativa.
			if is_on_floor():
				body_collision.set_deferred("disabled", true)
				set_physics_process(false)


func _on_hitbox_body_entered(body: Node2D) -> void:
	if has_hit_player or not body.is_in_group("player"):
		return
	has_hit_player = true
	if body.has_method("take_damage"):
		body.take_damage(attack_damage, facing_direction)
	else:
		print("Skeleton acertou o jogador! Dano: ", attack_damage)
