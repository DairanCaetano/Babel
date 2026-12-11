extends ProjectileComponent
class_name ProjectileAxe

@export var _attack_damage: int = 3 # dano com ataque base 5 (escala com a força do Tola)
@export var rotation_speed: float = 720.0

# 👻 GHOST TRAIL
var ghost_timer: float = 0.0
@export var ghost_interval: float = 0.03
@export var ghost_trail_scene: PackedScene

@export_category("Objects")
@export var _texture: AnimatedSprite2D

@export_category("Som")
## Som do machado girando, em LOOP enquanto ele existe (vazio = usa o padrão)
@export var som_giro: AudioStream
const SOM_GIRO_PADRAO: String = "res://Sound/SFX/WeaponsSound/Axe_FX _denielcz-bamboo-whoosh-429156.ogg"
@export var som_giro_volume_db: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	ghost_timer = 0.0
	
	if direction.x < 0:
		_texture.flip_h = true
	else:
		_texture.flip_h = false
	_tocar_som_giro()


## Loop do giro: o player é filho do machado, então para sozinho quando ele some
func _tocar_som_giro() -> void:
	var base: AudioStream = som_giro if som_giro else load(SOM_GIRO_PADRAO) as AudioStream
	if base == null:
		return
	var stream: AudioStream = base.duplicate()
	stream.set("loop", true)
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = som_giro_volume_db
	add_child(p)
	p.play()

# ✅ COLISÃO COM INIMIGOS via hurtbox (Area2D)
func _on_area_entered(area: Area2D) -> void:
	# ✅ Quebráveis recebem o golpe do machado (paredes já contam via player_attack)
	if area.has_method("receber_golpe_subarma"):
		_tocar_hit_subarma(area.get("usar_som_hit_base") != true)
		area.receber_golpe_subarma(global.character.scale_damage(_attack_damage), global_position, self)
	
	# Objetos destrutíveis
	if area.is_in_group("destructible_objects"):
		if not area.has_method("receber_golpe_subarma"):
			_tocar_hit_subarma(true)
		global.spawn_effect(
			"res://Scenes/FX/hit_effect.tscn", 
			Vector2(36, 0), global_position, global.character._character_texture.flip_h
		)
		queue_free()
		return
	
	# Hurtbox do inimigo
	if not area.is_in_group("enemy_hitbox"):
		return
	
	var enemy = global.get_damage_target(area)
	if not enemy.has_method("update_health"):
		return
	
	global.spawn_effect(
		"res://Scenes/FX/hit_effect.tscn", 
		Vector2(36, 0), global_position, global.character._character_texture.flip_h
	)
	_tocar_hit_subarma(false)
	enemy.update_health(
		global.character.scale_damage(_attack_damage), 
		global.character
	)
	queue_free()

# ✅ COLISÃO COM PAREDES
func _on_body_entered(_body) -> void:
	if _body is TileMapLayer:
		global.spawn_effect(
			"res://Scenes/FX/hit_effect.tscn", 
			Vector2(36, 0), global_position, global.character._character_texture.flip_h
		)
		queue_free()

func _physics_process(_delta: float) -> void:
	# ✅ MOVIMENTO (uma vez só!)
	translate(direction * _delta * _move_speed)
	
	# ✅ ROTAÇÃO
	rotation += deg_to_rad(rotation_speed * _delta)
	
	# ✅ GHOST TRAIL
	ghost_timer += _delta
	if ghost_timer >= ghost_interval:
		spawn_ghost_trail()
		ghost_timer = 0.0

func spawn_ghost_trail() -> void:
	if not ghost_trail_scene:
		return
	
	var ghost = ghost_trail_scene.instantiate()
	get_tree().current_scene.add_child(ghost)
	ghost.global_position = global_position
	ghost.global_rotation = global_rotation
	
	ghost.setup(_texture)


## 🔊 Som padrão de acerto (o mesmo da espada): inimigo ou objeto
func _tocar_hit_subarma(em_objeto: bool) -> void:
	var tola = global.character
	if not is_instance_valid(tola) or not tola.get("_audio"):
		return
	if em_objeto:
		tola._audio.play_attack_hit_object()
	else:
		tola._audio.play_attack_hit()
