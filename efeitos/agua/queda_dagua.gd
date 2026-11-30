@tool
extends Node2D
class_name QuedaDagua

## Queda d'água estilo Animal Well (shader queda_dagua.gdshader).
## O nó marca o canto superior esquerdo da queda; ela desce "altura" px.
## Só visual: não tem colisão nem interage com a água.
## Na ponta de baixo saem gotas de 1 px (partículas).

## Largura da queda (px)
@export var largura: int = 16:
	set(v):
		largura = maxi(v, 1)
		queue_redraw()
		_ajustar_gotas()
		_ajustar_som()
## Altura da queda (px), do topo até onde ela termina
@export var altura: int = 160:
	set(v):
		altura = maxi(v, 1)
		queue_redraw()
		_ajustar_gotas()
		_ajustar_som()

@export_group("Gotas")
## Liga/desliga as gotas saindo da ponta
@export var gotas_ativas: bool = true:
	set(v):
		gotas_ativas = v
		_ajustar_gotas()
## Cor das gotas
@export var gotas_cor: Color = Color(0.75, 0.92, 1.0, 1.0):
	set(v):
		gotas_cor = v
		_ajustar_gotas()
## Quantas gotas existem ao mesmo tempo
@export_range(1, 64) var gotas_quantidade: int = 10:
	set(v):
		gotas_quantidade = v
		_ajustar_gotas()
## Velocidade com que as gotas saltam (px/s)
@export var gotas_velocidade: float = 40.0:
	set(v):
		gotas_velocidade = v
		_ajustar_gotas()
## Abertura do salto (graus). 0 = todas para cima
@export_range(0.0, 90.0) var gotas_abertura: float = 55.0:
	set(v):
		gotas_abertura = v
		_ajustar_gotas()
## Quanto tempo cada gota dura (s)
@export var gotas_vida: float = 0.5:
	set(v):
		gotas_vida = maxf(v, 0.05)
		_ajustar_gotas()
## Gravidade das gotas (px/s²)
@export var gotas_gravidade: float = 220.0:
	set(v):
		gotas_gravidade = v
		_ajustar_gotas()

@export_group("Som")
## Som em loop da queda (o loop é ligado pelo script)
@export var som: AudioStream:
	set(v):
		som = v
		_ajustar_som()
## Volume do som (dB)
@export_range(-40.0, 12.0) var som_volume: float = 0.0:
	set(v):
		som_volume = v
		_ajustar_som()
## Distância (px) até onde o som ainda é ouvido; mais longe = mudo
@export var som_alcance: float = 160.0:
	set(v):
		som_alcance = maxf(v, 1.0)
		_ajustar_som()
## Bus de áudio
@export var som_bus: StringName = &"SFX":
	set(v):
		som_bus = v
		_ajustar_som()

var _mat: ShaderMaterial = null
var _bb: BackBufferCopy = null
var _gotas: GPUParticles2D = null
var _som: AudioStreamPlayer2D = null


func _ready() -> void:
	queue_redraw()
	_ajustar_gotas()
	_ajustar_som()
	if not material is ShaderMaterial:
		return
	if not Engine.is_editor_hint():
		material = material.duplicate()
		# Foto própria da tela, para não reaproveitar a de outro efeito
		call_deferred("_criar_backbuffer")
	_mat = material as ShaderMaterial
	if not RenderingServer.frame_pre_draw.is_connected(_atualizar_shader):
		RenderingServer.frame_pre_draw.connect(_atualizar_shader)
	_atualizar_shader()


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_atualizar_shader):
		RenderingServer.frame_pre_draw.disconnect(_atualizar_shader)
	if is_instance_valid(_bb):
		_bb.queue_free()


func _criar_backbuffer() -> void:
	var pai := get_parent()
	if pai == null or is_instance_valid(_bb):
		return
	_bb = BackBufferCopy.new()
	_bb.name = name + "_BackBuffer"
	_bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_bb.z_index = z_index
	_bb.z_as_relative = z_as_relative
	pai.add_child(_bb)
	pai.move_child(_bb, get_index())


func _atualizar_shader() -> void:
	if _mat == null or not is_inside_tree():
		return
	var tela: Vector2 = get_viewport().get_visible_rect().size
	if tela.x <= 0.0 or tela.y <= 0.0:
		return
	var escala: Vector2 = get_global_transform_with_canvas().get_scale()
	_mat.set_shader_parameter("px_para_uv", Vector2(escala.x / tela.x, escala.y / tela.y))
	_mat.set_shader_parameter("largura_px", float(largura))


# Gotas de 1 px (partícula sem textura) saindo da ponta de baixo.
# Criadas por código: não ficam salvas na cena.
func _ajustar_gotas() -> void:
	if not is_inside_tree():
		return
	if _gotas == null:
		_gotas = GPUParticles2D.new()
		_gotas.name = "Gotas"
		_gotas.local_coords = false
		_gotas.process_material = ParticleProcessMaterial.new()
		add_child(_gotas)
	var pm := _gotas.process_material as ParticleProcessMaterial
	pm.particle_flag_disable_z = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(largura * 0.5, 0.5, 1.0)
	pm.direction = Vector3(0.0, -1.0, 0.0)
	pm.spread = gotas_abertura
	pm.initial_velocity_min = gotas_velocidade * 0.5
	pm.initial_velocity_max = gotas_velocidade
	pm.gravity = Vector3(0.0, gotas_gravidade, 0.0)
	pm.color = gotas_cor
	_gotas.amount = gotas_quantidade
	_gotas.lifetime = gotas_vida
	_gotas.position = Vector2(largura * 0.5, altura)
	_gotas.emitting = gotas_ativas
	_gotas.visible = gotas_ativas


# Som posicional no meio da queda: o Godot abaixa o volume com a distância
# e fica mudo além de "som_alcance". Só toca com o jogo rodando.
func _ajustar_som() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if som == null:
		if is_instance_valid(_som):
			_som.stop()
		return
	if _som == null:
		_som = AudioStreamPlayer2D.new()
		_som.name = "Som"
		add_child(_som)
	_som.position = Vector2(largura * 0.5, altura * 0.5)
	_som.volume_db = som_volume
	_som.max_distance = som_alcance
	_som.bus = som_bus
	# Garante o loop mesmo se o áudio foi importado sem "Loop"
	if "loop" in som:
		som.set("loop", true)
	if _som.stream != som:
		_som.stream = som
		_som.play()
	elif not _som.playing:
		_som.play()


func _draw() -> void:
	# Faixa extra de cada lado para o contorno por fora (largura vem do material)
	var margem := 0
	if material is ShaderMaterial:
		var v = (material as ShaderMaterial).get_shader_parameter("borda_largura")
		if v != null:
			margem = int(ceil(float(v)))
	draw_rect(Rect2(-margem, 0, largura + margem * 2, altura), Color.WHITE)
