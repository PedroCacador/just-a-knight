extends CharacterBody2D
@onready var animationCharacter: AnimatedSprite2D = $AnimatedSprite2D ## Variável de animação do personagem
@onready var sprite_offset_x: float = animationCharacter.position.x

const SPEED = 200.0 ## Velocidade de andar
const JUMP_VELOCITY = -400.0 ## Velocidade de pulo


func _physics_process(delta: float) -> void:
	# Adciona gravidade.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var direction := Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		
	
	if direction > 0:
		animationCharacter.flip_h = false
		animationCharacter.position.x = sprite_offset_x
	elif direction < 0:
		animationCharacter.flip_h = true
		animationCharacter.position.x = -sprite_offset_x

	if direction != 0:
		animationCharacter.play("walk")
	else:
		animationCharacter.play("idle")

	move_and_slide()
