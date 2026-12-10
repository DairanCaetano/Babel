extends CharacterBody2D
class_name PushableObjects

const PUSH_SPEED = 100.0
const ACCELERATION = 600.0
const FRICTION = 0.75
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")
var is_hanging: bool = false
var is_being_pushed: bool = false

# ===== ENCOLHER AO EMPURRAR =====
# Enquanto é empurrada (ou cai), a colisão fica PUSH_SHRINK px mais baixa, com a base
# no mesmo lugar: assim a caixa passa por aberturas da mesma altura dela (ex.: 32x32).
# Parada e apoiada, volta ao tamanho cheio — só se houver espaço livre em cima.
## Quanto a altura da colisão diminui enquanto é empurrada (px)
@export var push_shrink: float = 1.0
## Tempo sem ser empurrada (s) antes de voltar ao tamanho cheio
@export var regrow_delay: float = 0.15

var _col: CollisionShape2D = null
var _shape: RectangleShape2D = null
var _full_size: Vector2 = Vector2.ZERO
var _base_pos_y: float = 0.0
var _is_shrunk: bool = false
var _time_since_push: float = 0.0

# ===== PILHA DE CAIXAS =====
# A caixa de baixo CARREGA as de cima quando anda (se nada segurar a de cima).
# Barreira segurando a de cima: a de baixo sai por baixo e a de cima fica.
# Barreira segurando a de baixo: a Tola pode empurrar a de cima sozinha.
# Caixa que cai (ou fica) em cima da Tola escorrega para o lado e sai de cima dela.
const GRUPO: String = "pushable_objects"
## Velocidade com que a caixa escorrega de cima da cabeça da Tola
@export var slide_off_speed: float = 140.0

var _apoio: PushableObjects = null      # caixa em que esta está apoiada
var _sobre_tola: Node2D = null          # a Tola, se esta caixa está apoiada nela


func _ready() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col and _col.shape is RectangleShape2D:
		# Cópia própria: o shape da cena é compartilhado entre todas as caixas
		_shape = (_col.shape as RectangleShape2D).duplicate()
		_col.shape = _shape
		_full_size = _shape.size
		_base_pos_y = _col.position.y
	add_to_group(GRUPO)
	# Caixa embaixo não "arrasta" a de cima pela física (velocidade de plataforma):
	# quem carrega é o _ser_carregada, que respeita barreiras e a Tola.
	platform_floor_layers &= ~collision_layer


func _physics_process(delta):
	velocity.y += gravity * delta
	
	if not is_being_pushed:
		velocity.x *= FRICTION
		if abs(velocity.x) < 5.0:
			velocity.x = 0
		_time_since_push += delta
	else:
		_time_since_push = 0.0
	
	is_being_pushed = false
	_escorregar_da_tola()
	
	# As caixas em cima não entram na conta deste movimento (senão a de baixo
	# fica presa entre o chão e a de cima). Depois elas são carregadas junto.
	var em_cima := _caixas_em_cima()
	for c in em_cima:
		add_collision_exception_with(c)
	var x_antes := global_position.x
	move_and_slide()
	for c in em_cima:
		if is_instance_valid(c):
			remove_collision_exception_with(c)
	_atualizar_apoio()
	
	var dx := global_position.x - x_antes
	if absf(dx) > 0.001:
		for c in em_cima:
			if is_instance_valid(c):
				c._ser_carregada(dx, self)
	
	# Parada, apoiada e sem empurrão há um tempinho: tenta voltar ao tamanho cheio
	if _is_shrunk and is_on_floor() and velocity.x == 0.0 and _time_since_push >= regrow_delay:
		_try_regrow()


## Caixas apoiadas diretamente nesta
func _caixas_em_cima() -> Array[PushableObjects]:
	var lista: Array[PushableObjects] = []
	for n in get_tree().get_nodes_in_group(GRUPO):
		if n != self and n is PushableObjects and (n as PushableObjects)._apoio == self:
			lista.append(n)
	return lista


## Quem está embaixo desta caixa (outra caixa ou a Tola)
func _atualizar_apoio() -> void:
	_apoio = null
	_sobre_tola = null
	if not is_on_floor():
		return
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y > -0.7:
			continue
		var quem := col.get_collider()
		if quem is PushableObjects:
			_apoio = quem
		elif quem is Node and (quem as Node).is_in_group("player"):
			_sobre_tola = quem


## A caixa de baixo andou dx: esta vai junto, até onde der (parede, Tola ou
## outra caixa seguram). O que esta andar, ela repassa para as de cima dela.
func _ser_carregada(dx: float, base: PushableObjects) -> void:
	var em_cima := _caixas_em_cima()
	add_collision_exception_with(base)
	for c in em_cima:
		add_collision_exception_with(c)
	var x_antes := global_position.x
	move_and_collide(Vector2(dx, 0.0))
	if is_instance_valid(base):
		remove_collision_exception_with(base)
	for c in em_cima:
		if is_instance_valid(c):
			remove_collision_exception_with(c)
	var meu_dx := global_position.x - x_antes
	if absf(meu_dx) > 0.001:
		for c in em_cima:
			if is_instance_valid(c):
				c._ser_carregada(meu_dx, self)


## Apoiada na cabeça da Tola: escorrega para o lado onde está a maior parte
## da caixa (se houver espaço), para cair do lado dela e não em cima.
func _escorregar_da_tola() -> void:
	if _sobre_tola == null or not is_instance_valid(_sobre_tola):
		return
	var lado := signf(global_position.x - _sobre_tola.global_position.x)
	if lado == 0.0:
		lado = 1.0
	if test_move(global_transform, Vector2(lado * 2.0, 0.0)):
		lado = -lado
		if test_move(global_transform, Vector2(lado * 2.0, 0.0)):
			return   # sem espaço dos dois lados: espera a Tola sair
	velocity.x = lado * slide_off_speed


var _frame_empurrao: int = -1

func slide_object(direction):
	# Uma vez por quadro (evita repetir na corrente de caixas)
	var quadro := Engine.get_physics_frames()
	if _frame_empurrao == quadro:
		return
	_frame_empurrao = quadro
	# Caixa encostada na frente: empurra ela também, no mesmo quadro (corrente)
	var frente := move_and_collide(Vector2(signf(direction.x) * 2.0, 0.0), true)
	if frente and absf(frente.get_normal().x) > 0.7 and frente.get_collider() is PushableObjects:
		(frente.get_collider() as PushableObjects).slide_object(direction)
	is_being_pushed = true
	_time_since_push = 0.0
	_shrink()
	var target_speed = direction.x * PUSH_SPEED
	velocity.x = move_toward(velocity.x, target_speed, ACCELERATION * get_physics_process_delta_time())


func apply_lift() -> void:
	global_position.y -= 9.0
	set_physics_process(false)
	await get_tree().create_timer(1.5).timeout
	set_physics_process(true)


func _shrink() -> void:
	if _is_shrunk or _shape == null:
		return
	_shape.size.y = _full_size.y - push_shrink
	_col.position.y = _base_pos_y + push_shrink * 0.5   # base continua no mesmo lugar
	_is_shrunk = true


func _try_regrow() -> void:
	if _shape == null or not _top_strip_is_free():
		return
	_shape.size.y = _full_size.y
	_col.position.y = _base_pos_y
	_is_shrunk = false


func _top_strip_is_free() -> bool:
	# Confere só a faixa de cima que a caixa vai ocupar ao crescer
	var strip := RectangleShape2D.new()
	strip.size = Vector2(maxf(_full_size.x - 4.0, 1.0), maxf(push_shrink - 0.2, 0.1))
	var top_y := _base_pos_y - _full_size.y * 0.5          # topo da caixa cheia (local)
	var center_y := top_y + push_shrink * 0.5               # meio da faixa nova
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = strip
	query.transform = Transform2D(0.0, global_position + Vector2(_col.position.x, center_y))
	# A Tola (camada 1) não impede a caixa de crescer: em pé em cima, ela só sobe 1 px.
	# Sem isso, com a Tola parada em cima (ex.: caixa num buraco), a caixa ficava
	# 1 px mais baixa que o chão e virava um degrau que a Tola não conseguia subir.
	query.collision_mask = collision_mask & ~1
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()
