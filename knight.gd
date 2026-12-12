extends CharacterBody2D

signal health_changed(current: int, maximum: int) ## Emitido quando a vida muda
signal stamina_changed(current: float, maximum: float) ## Emitido quando o vigor muda
signal died ## Emitido quando o personagem morre

@onready var animationCharacter: AnimatedSprite2D = $AnimatedSprite2D ## Variável de animação do personagem
@onready var sprite_offset_x: float = animationCharacter.position.x
@onready var attack_area: Area2D = $AttackHitbox ## Área do golpe da espada
@onready var attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D
@onready var attack_offset_x: float = absf(attack_shape.position.x)

const SPEED = 200.0 ## Velocidade de andar
const ROLL_SPEED = 160.0 ## Velocidade do rolamento para frente
const JUMP_VELOCITY = -400.0 ## Velocidade de pulo
const COMBO_WINDOW = 0.35 ## Janela de tempo (em segundos) para encadear o segundo ataque

## Frames de cada animação em que a espada causa dano.
const ATTACK_ACTIVE_FRAMES = {
	"attack": [1, 2],
	"attack_2": [2, 3],
}

@export_group("Vida")
@export var max_health: int = 2 ## Vida máxima (morre com 2 hits)
@export var invincibility_time: float = 0.8 ## Tempo invulnerável após levar dano
@export var knockback_force: float = 140.0 ## Força do empurrão ao levar dano

@export_group("Combate")
@export var attack_damage: int = 1 ## Dano de cada golpe da espada
@export var roll_iframe_time: float = 0.35 ## Janela de invencibilidade no início do rolamento (i-frames)

@export_group("Vigor")
@export var max_stamina: float = 100.0 ## Vigor máximo
@export var stamina_regen_rate: float = 30.0 ## Vigor recuperado por segundo
@export var stamina_regen_delay: float = 0.6 ## Espera após gastar vigor antes de regenerar
@export var attack_cost: float = 30.0 ## Custo do primeiro ataque
@export var attack_2_cost: float = 40.0 ## Custo do segundo ataque do combo
@export var roll_cost: float = 50.0 ## Custo do rolamento
@export var jump_cost: float = 20.0 ## Custo do pulo

var health: int
var stamina: float
var is_dead: bool = false
var invincibility_timer: float = 0.0
var roll_iframe_timer: float = 0.0
var knockback_timer: float = 0.0
var stamina_regen_timer: float = 0.0

var is_rolling: bool = false ## "Estou rolando? Não!"
var roll_direction: int = 1
var facing: int = 1 ## 1 = direita, -1 = esquerda
var is_attacking: bool = false
var combo_step: int = 0 ## 0 = sem combo, 1 = attack, 2 = attack_2
var queued_attack_2: bool = false
var combo_window_timer: float = 0.0
var hit_targets: Array[Node] = [] ## Inimigos já atingidos no golpe atual


func _ready() -> void:
	add_to_group("player")
	health = max_health
	stamina = max_stamina
	_setup_extra_animations()
	# Garante que ataque, rolamento, dano e morte nunca fiquem em loop
	for anim_name in ["attack", "attack_2", "roll", "hit", "death"]:
		if animationCharacter.sprite_frames.has_animation(anim_name):
			animationCharacter.sprite_frames.set_animation_loop(anim_name, false)
	animationCharacter.animation_finished.connect(_on_animation_finished)
	health_changed.emit(health, max_health)
	stamina_changed.emit(stamina, max_stamina)


## Cria a animação "death" a partir do spritesheet, caso ainda não exista no SpriteFrames.
func _setup_extra_animations() -> void:
	var frames := animationCharacter.sprite_frames
	_add_animation_from_sheet(frames, "death", preload("res://sprites/knight/_DeathNoMovement.png"), 10.0)


func _add_animation_from_sheet(frames: SpriteFrames, anim_name: String, sheet: Texture2D, fps: float) -> void:
	if frames.has_animation(anim_name):
		return
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	var frame_count := floori(sheet.get_width() / 120.0)
	for i in frame_count:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(i * 120, 40, 120, 40)
		frames.add_frame(anim_name, atlas)


func _physics_process(delta: float) -> void:
	# Adiciona gravidade.
	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_dead:
		velocity.x = move_toward(velocity.x, 0.0, SPEED * delta * 4.0)
		move_and_slide()
		return

	_update_timers(delta)

	# Durante o empurrão do dano o jogador perde o controle por um instante.
	if knockback_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)
		animationCharacter.play("hit")
		move_and_slide()
		return

	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor() and not is_rolling and not is_attacking:
		if _use_stamina(jump_cost):
			velocity.y = JUMP_VELOCITY
			combo_window_timer = 0.0

	# Adiciona rolar.
	if Input.is_action_just_pressed("roll") and is_on_floor() and not is_rolling and not is_attacking:
		if _use_stamina(roll_cost):
			_start_roll()

	# Adiciona ataque e combo de 2 golpes (attack -> attack_2).
	if Input.is_action_just_pressed("attack") and not is_rolling:
		if not is_attacking:
			if combo_window_timer > 0.0:
				if _use_stamina(attack_2_cost):
					_start_attack_2()
			elif _use_stamina(attack_cost):
				_start_attack_1()
		elif combo_step == 1 and stamina >= attack_2_cost:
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
			_set_facing(1)
		elif direction < 0:
			_set_facing(-1)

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
	_process_attack_hitbox()


func _update_timers(delta: float) -> void:
	if combo_window_timer > 0.0:
		combo_window_timer -= delta

	if knockback_timer > 0.0:
		knockback_timer -= delta

	if roll_iframe_timer > 0.0:
		roll_iframe_timer -= delta

	# Invulnerabilidade pós-dano: pisca o sprite enquanto estiver ativa.
	if invincibility_timer > 0.0:
		invincibility_timer -= delta
		animationCharacter.visible = int(invincibility_timer * 20.0) % 2 == 0
		if invincibility_timer <= 0.0:
			animationCharacter.visible = true

	# Regeneração de vigor (não regenera enquanto ataca ou rola).
	if stamina_regen_timer > 0.0:
		stamina_regen_timer -= delta
	elif stamina < max_stamina and not is_attacking and not is_rolling:
		stamina = minf(stamina + stamina_regen_rate * delta, max_stamina)
		stamina_changed.emit(stamina, max_stamina)


## Aplica dano aos inimigos dentro da área da espada durante os frames ativos do golpe.
func _process_attack_hitbox() -> void:
	if not is_attacking:
		return
	var anim := String(animationCharacter.animation)
	if not ATTACK_ACTIVE_FRAMES.has(anim):
		return
	if not ATTACK_ACTIVE_FRAMES[anim].has(animationCharacter.frame):
		return

	for body in attack_area.get_overlapping_bodies():
		if body in hit_targets or not body.is_in_group("enemies"):
			continue
		if body.has_method("take_damage"):
			hit_targets.append(body)
			body.take_damage(attack_damage, float(facing))


## Tenta gastar vigor. Retorna false (e não executa a ação) se não houver vigor suficiente.
func _use_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina -= amount
	stamina_regen_timer = stamina_regen_delay
	stamina_changed.emit(stamina, max_stamina)
	return true


## Chamado pelos inimigos ao acertar o jogador.
func take_damage(amount: int, knockback_dir: float = 0.0) -> void:
	# I-frames do rolamento ou invencibilidade pós-dano: ignora o golpe.
	if is_dead or roll_iframe_timer > 0.0 or invincibility_timer > 0.0:
		return

	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)

	# Interrompe ataques e rolamentos em andamento.
	is_attacking = false
	combo_step = 0
	queued_attack_2 = false
	if is_rolling:
		_end_roll()

	if health <= 0:
		_die()
		return

	invincibility_timer = invincibility_time
	knockback_timer = 0.25
	if knockback_dir == 0.0:
		knockback_dir = -float(facing)
	velocity.x = signf(knockback_dir) * knockback_force
	velocity.y = -120.0
	animationCharacter.stop()
	animationCharacter.play("hit")


func heal(amount: int) -> void:
	if is_dead:
		return
	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)


func _die() -> void:
	is_dead = true
	is_attacking = false
	is_rolling = false
	invincibility_timer = 0.0
	animationCharacter.visible = true
	set_collision_layer_value(2, false) # Inimigos param de acertar o corpo
	animationCharacter.play("death")
	died.emit()


func _set_facing(dir: int) -> void:
	facing = dir
	animationCharacter.flip_h = dir < 0
	animationCharacter.position.x = sprite_offset_x * dir
	attack_shape.position.x = attack_offset_x * dir


func _start_roll() -> void:
	is_rolling = true
	combo_window_timer = 0.0
	roll_iframe_timer = roll_iframe_time # I-frames apenas no início do rolamento
	set_collision_mask_value(3, false) # Atravessa inimigos durante o rolamento
	var input_dir := Input.get_axis("move_left", "move_right")
	if input_dir != 0.0:
		roll_direction = 1 if input_dir > 0.0 else -1
		_set_facing(roll_direction)
	else:
		roll_direction = facing
	animationCharacter.play("roll")


func _end_roll() -> void:
	is_rolling = false
	roll_iframe_timer = 0.0
	set_collision_mask_value(3, true)


func _start_attack_1() -> void:
	is_attacking = true
	combo_step = 1
	queued_attack_2 = false
	combo_window_timer = 0.0
	hit_targets.clear()
	animationCharacter.play("attack")


func _start_attack_2() -> void:
	is_attacking = true
	combo_step = 2
	queued_attack_2 = false
	combo_window_timer = 0.0
	hit_targets.clear()
	var direction := Input.get_axis("move_left", "move_right")
	if direction > 0:
		_set_facing(1)
	elif direction < 0:
		_set_facing(-1)
	animationCharacter.play("attack_2")


func _on_animation_finished() -> void:
	if is_dead:
		return
	if is_rolling and animationCharacter.animation == "roll":
		_end_roll()
	elif is_attacking and animationCharacter.animation == "attack":
		if queued_attack_2 and _use_stamina(attack_2_cost):
			_start_attack_2()
		else:
			is_attacking = false
			combo_step = 0
			queued_attack_2 = false
			combo_window_timer = COMBO_WINDOW
	elif is_attacking and animationCharacter.animation == "attack_2":
		is_attacking = false
		combo_step = 0
		combo_window_timer = 0.0
