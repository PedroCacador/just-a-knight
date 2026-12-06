extends CharacterBody2D
@onready var animationCharacter: AnimatedSprite2D = $AnimatedSprite2D ## Variável de animação do personagem
@onready var sprite_offset_x: float = animationCharacter.position.x

const SPEED = 200.0 ## Velocidade de andar
const JUMP_VELOCITY = -400.0 ## Velocidade de pulo
var is_rolling: bool = false ## "Estou rolando? Não!"
var is_attacking: bool = false


func _ready() -> void:
	add_to_group("player")


func _physics_process(delta: float) -> void:
	# Adciona gravidade.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		
	#adiciona rolar
	if Input.is_action_just_pressed("roll") and is_on_floor() and not is_rolling:
		is_rolling = true
		animationCharacter.play("roll")
		await animationCharacter.animation_finished
		is_rolling = false
		
	if Input.is_action_just_pressed("attack") and not is_attacking and not is_rolling:
		is_attacking = true
		animationCharacter.play("attack")
		await animationCharacter.animation_finished
		is_attacking = false

	# Get the input direction and handle the movement/deceleration.
	var direction := Input.get_axis("move_left", "move_right")
	if is_attacking:
		velocity.x = 0
	elif direction:
		velocity.x = direction * SPEED
	else: 
		velocity.x = move_toward(velocity.x, 0, SPEED)
		
	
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
