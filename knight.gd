extends CharacterBody2D
@onready var animationCharacter: AnimatedSprite2D = $AnimatedSprite2D ## Variável de animação do personagem
@onready var sprite_offset_x: float = animationCharacter.position.x

const SPEED = 200.0 ## Velocidade de andar
const ROLL_SPEED = 160.0 ## Velocidade do rolamento para frente
const JUMP_VELOCITY = -400.0 ## Velocidade de pulo
const COMBO_WINDOW = 0.35 ## Janela de tempo (em segundos) para encadear o segundo ataque

var is_rolling: bool = false ## "Estou rolando? Não!"
var roll_direction: int = 1
var is_attacking: bool = false
var combo_step: int = 0 ## 0 = sem combo, 1 = attack, 2 = attack_2
var queued_attack_2: bool = false
var combo_window_timer: float = 0.0


func _ready() -> void:
	add_to_group("player")
	# Garante que ataque e rolamento nunca fiquem em loop
	if animationCharacter.sprite_frames:
		for anim_name in ["attack", "attack_2", "roll"]:
			if animationCharacter.sprite_frames.has_animation(anim_name):
				animationCharacter.sprite_frames.set_animation_loop(anim_name, false)
	animationCharacter.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	# Adiciona gravidade.
	if not is_on_floor():
		velocity += get_gravity() * delta

	if combo_window_timer > 0.0:
		combo_window_timer -= delta

	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor() and not is_rolling and not is_attacking:
		velocity.y = JUMP_VELOCITY
		combo_window_timer = 0.0

	# Adiciona rolar.
	if Input.is_action_just_pressed("roll") and is_on_floor() and not is_rolling and not is_attacking:
		is_rolling = true
		combo_window_timer = 0.0
		set_collision_mask_value(3, false) # Ignora colisão com inimigos (layer 3)
		set_collision_layer_value(2, false) # Invulnerável à hitbox dos inimigos durante o rolamento
		var input_dir := Input.get_axis("move_left", "move_right")
		if input_dir != 0.0:
			roll_direction = 1 if input_dir > 0.0 else -1
			animationCharacter.flip_h = roll_direction < 0
			animationCharacter.position.x = sprite_offset_x * roll_direction
		else:
			roll_direction = -1 if animationCharacter.flip_h else 1
		animationCharacter.play("roll")

	# Adiciona ataque e combo de 2 golpes (attack -> attack_2).
	if Input.is_action_just_pressed("attack") and not is_rolling:
		if not is_attacking:
			if combo_window_timer > 0.0:
				_start_attack_2()
			else:
				_start_attack_1()
		elif combo_step == 1:
			queued_attack_2 = true

	# Get the input direction and handle the movement/deceleration.
	var direction := Input.get_axis("move_left", "move_right")
	if is_attacking:
		velocity.x = 0.0
	elif is_rolling:
		velocity.x = roll_direction * ROLL_SPEED
	elif direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED)

	if not is_attacking and not is_rolling:
		if direction > 0:
			animationCharacter.flip_h = false
			animationCharacter.position.x = sprite_offset_x
		elif direction < 0:
			animationCharacter.flip_h = true
			animationCharacter.position.x = -sprite_offset_x

	if not is_rolling and not is_attacking:
		if not is_on_floor():
			if velocity.y < -120.0:
				animationCharacter.play("jump")
			elif velocity.y <= 120.0:
				animationCharacter.play("jump_fall")
			else:
				animationCharacter.play("fall")
		elif direction != 0:
			animationCharacter.play("walk")
		else:
			animationCharacter.play("idle")

	move_and_slide()


func _start_attack_1() -> void:
	is_attacking = true
	combo_step = 1
	queued_attack_2 = false
	combo_window_timer = 0.0
	animationCharacter.play("attack")


func _start_attack_2() -> void:
	is_attacking = true
	combo_step = 2
	queued_attack_2 = false
	combo_window_timer = 0.0
	var direction := Input.get_axis("move_left", "move_right")
	if direction > 0:
		animationCharacter.flip_h = false
		animationCharacter.position.x = sprite_offset_x
	elif direction < 0:
		animationCharacter.flip_h = true
		animationCharacter.position.x = -sprite_offset_x
	animationCharacter.play("attack_2")


func _on_animation_finished() -> void:
	if is_rolling and animationCharacter.animation == "roll":
		is_rolling = false
		set_collision_mask_value(3, true)
		set_collision_layer_value(2, true)
	elif is_attacking and animationCharacter.animation == "attack":
		if queued_attack_2:
			_start_attack_2()
		else:
			is_attacking = false
			combo_step = 0
			combo_window_timer = COMBO_WINDOW
	elif is_attacking and animationCharacter.animation == "attack_2":
		is_attacking = false
		combo_step = 0
		combo_window_timer = 0.0
