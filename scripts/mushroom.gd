extends CharacterBody2D
## Cogumelo: inimigo pesado com poise (resistência a interrupção) que avança lentamente
## e dispara uma rajada de esporos em leque pelo chapéu.

enum State {
	IDLE,
	PATROL,
	CHASE,
	ATTACK,
	HIT,
	DEATH,
}

const SPORE_SCENE := preload("res://entities/mushroom_projectile.tscn")

@export var max_health: int = 4 ## Golpes para morrer
@export var patrol_speed: float = 25.0 ## Velocidade de patrulha
@export var chase_speed: float = 45.0 ## Velocidade perseguindo o jogador
@export var detection_range: float = 150.0 ## Distância para detectar o jogador
@export var lose_interest_range: float = 210.0 ## Distância para desistir
@export var attack_range: float = 115.0 ## Distância para lançar esporos
@export var attack_cooldown: float = 2.4 ## Intervalo entre rajadas de esporos
@export var stagger_cooldown: float = 4.0 ## Tempo imune a interrupção após um stagger
@export var burst_frame: int = 4 ## Frame da animação "attack" em que os esporos saem
@export var idle_duration: float = 1.8
@export var patrol_duration: float = 2.5

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var floor_check: RayCast2D = $FloorCheck

var state: State = State.IDLE
var health: int
var facing_direction: int = 1
var state_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var stagger_cooldown_timer: float = 0.0
var turn_cooldown_timer: float = 0.0
var has_fired: bool = false
var player: Node2D = null

@onready var sprite_offset_x: float = absf(animated_sprite.position.x)
@onready var floor_check_offset_x: float = absf(floor_check.position.x)


func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.frame_changed.connect(_on_frame_changed)
	_enter_state(State.PATROL)


func _physics_process(delta: float) -> void:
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
			velocity.x = move_toward(velocity.x, 0.0, 240.0 * delta)
			state_timer -= delta
			if state_timer <= 0.0:
				_enter_state(State.CHASE if _can_see_player(lose_interest_range) else State.IDLE)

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
		_set_facing(1 if dx >= 0.0 else -1)

	if dist_x <= attack_range and attack_cooldown_timer <= 0.0:
		_enter_state(State.ATTACK)
		return

	if is_on_floor() and not floor_check.is_colliding():
		velocity.x = 0.0
		animated_sprite.play("idle")
		return

	if dist_x > attack_range * 0.7:
		velocity.x = facing_direction * chase_speed
		animated_sprite.play("walk")
	else:
		velocity.x = 0.0
		animated_sprite.play("idle")


func _enter_state(new_state: State) -> void:
	state = new_state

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
			has_fired = false
			animated_sprite.stop()
			animated_sprite.play("attack")
		State.HIT:
			state_timer = 0.25
			animated_sprite.stop()
			animated_sprite.play("hit")
		State.DEATH:
			velocity.x = 0.0
			z_index = -1
			set_deferred("collision_layer", 0)
			remove_from_group("enemies")
			animated_sprite.play("death")
			# Achata e escurece o cogumelo morto no chão.
			var tween := create_tween()
			tween.tween_property(animated_sprite, "scale", Vector2(1.15, 0.55), 0.25)
			tween.parallel().tween_property(animated_sprite, "position:y", 6.0, 0.25)
			tween.parallel().tween_property(animated_sprite, "modulate", Color(0.55, 0.5, 0.5), 0.25)


func _set_facing(dir: int) -> void:
	if dir == 0 or dir == facing_direction:
		return
	facing_direction = dir
	animated_sprite.flip_h = facing_direction < 0
	animated_sprite.position.x = sprite_offset_x * facing_direction
	floor_check.position.x = floor_check_offset_x * facing_direction


func _can_see_player(max_distance: float) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if player.get("is_dead") == true:
		return false
	var diff: Vector2 = player.global_position - global_position
	return absf(diff.x) <= max_distance and absf(diff.y) <= 80.0


func _on_frame_changed() -> void:
	if state == State.ATTACK and not has_fired and animated_sprite.frame == burst_frame:
		has_fired = true
		_fire_spores()


## Dispara 3 esporos em leque (um mirando no jogador e dois em arcos laterais/altos).
func _fire_spores() -> void:
	var origin := global_position + Vector2(2.0 * facing_direction, -10.0)
	var base_velocities: Array[Vector2] = [
		Vector2(85.0 * facing_direction, -95.0),
		Vector2(115.0 * facing_direction, -60.0),
		Vector2(55.0 * facing_direction, -125.0),
	]
	for vel in base_velocities:
		var spore := SPORE_SCENE.instantiate()
		spore.global_position = origin
		spore.velocity = vel
		get_tree().current_scene.add_child(spore)


func take_damage(amount: int, knockback_dir: float = 0.0) -> void:
	if state == State.DEATH:
		return

	health -= amount
	_flash()

	if health <= 0:
		_enter_state(State.DEATH)
		return

	if stagger_cooldown_timer <= 0.0:
		stagger_cooldown_timer = stagger_cooldown
		if knockback_dir != 0.0:
			_set_facing(-1 if knockback_dir > 0.0 else 1)
		velocity.x = knockback_dir * 70.0
		velocity.y = -50.0
		_enter_state(State.HIT)
	elif state != State.ATTACK and knockback_dir != 0.0:
		_set_facing(-1 if knockback_dir > 0.0 else 1)


func _flash() -> void:
	animated_sprite.modulate = Color(1.0, 0.4, 0.4)
	var tween := create_tween()
	tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.2)


func _on_animation_finished() -> void:
	match state:
		State.ATTACK:
			attack_cooldown_timer = attack_cooldown
			_enter_state(State.CHASE if _can_see_player(lose_interest_range) else State.IDLE)
		State.DEATH:
			if is_on_floor():
				body_collision.set_deferred("disabled", true)
				set_physics_process(false)
