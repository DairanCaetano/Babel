@tool
extends Node
class_name SerpopardoEditorPoses

## FERRAMENTA DO EDITOR (não faz nada no jogo).
## PONTO DO PESCOÇO: escolha sprite/quadro do corpo, arraste o Neck_1 até onde
## o pescoço encosta no corpo e clique "Gravar ponto do Neck_1 neste quadro".
## No jogo o Neck_1 fica grudado nesse ponto em cada quadro.
## Para ajustar uma pose do pescoço vendo o sprite do corpo:
##   1. Escolha a "pose" e o sprite/quadro do corpo e clique "Mostrar pose".
##   2. Mova Head e Neck_1..Neck_5 na cena (olhando para a ESQUERDA).
##   3. Clique "Gravar pose": salva em serpopardo_poses.tres, que o jogo usa.
##   4. Antes de salvar a cena, clique "Voltar ao normal".

const ARQUIVO: String = "res://Scripts/Enemies/serpopardo_poses.tres"
const ORDEM: Array[String] = ["Head", "Neck_1", "Neck_2", "Neck_3", "Neck_4", "Neck_5"]
const CORPO_NORMAL: Texture2D = preload("res://sprites/Enemies/Serpopardo/Serpopardo.png")
const CORPO_NORMAL_QUADROS: int = 16
const CORPO_BOTE: Texture2D = preload("res://sprites/Enemies/Serpopardo/Serpopardo_Attack_2.png")
const LARGURA_QUADRO: int = 200

@export_enum("_idle_positions", "_antic_kf1", "_antic_kf2", "_atk_low_kf1", "_atk_low_kf2", "_atk_low_kf3", "_atk_low_retorno", "_atk_recoil", "_atk_high_kf1", "_atk_high_kf2", "_atk_high_c1", "_atk_high_c2", "_atk2_antic_start", "_atk2_antic_kf1", "_atk2_strike_kf1", "_atk2_strike_kf2", "_atk2_strike_kf3", "_atk2_strike_kf4", "_bote_inicio", "_bote_penultimo", "_bote_antic", "_bote_strike_kf1", "_bote_strike_kf2", "_bote_strike_kf3", "_bote_strike_kf4") var pose: String = "_idle_positions"
@export_enum("Normal (Serpopardo.png)", "Bote duplo (Serpopardo_Attack_2)") var sprite_corpo: int = 0
@export var quadro_corpo: int = 0:
	set(v):
		quadro_corpo = maxi(v, 0)
		if Engine.is_editor_hint() and is_inside_tree():
			_aplicar_corpo()

@export_tool_button("Mostrar pose", "Play") var _botao_mostrar: Callable = mostrar_pose
@export_tool_button("Gravar pose", "Save") var _botao_gravar: Callable = gravar_pose
@export_tool_button("Gravar ponto do Neck_1 neste quadro", "Pin") var _botao_ancora: Callable = gravar_ancora
@export_tool_button("Voltar ao normal", "Reload") var _botao_normal: Callable = voltar_normal


func _serpopardo() -> Node2D:
	return get_parent() as Node2D


func _carregar() -> SerpopardoPoses:
	var r := load(ARQUIVO) as SerpopardoPoses
	if r == null:
		r = SerpopardoPoses.new()
	return r


func mostrar_pose() -> void:
	var s := _serpopardo()
	if s == null:
		return
	var r := _carregar()
	if not r.poses.has(pose):
		push_warning("Pose '%s' ainda não gravada" % pose)
	else:
		var pts: Array = r.poses[pose]
		for i in ORDEM.size():
			var n := s.get_node_or_null(ORDEM[i]) as Node2D
			if n and i < pts.size():
				n.position = pts[i]
		var cab := s.get_node_or_null("Head") as Node2D
		if cab:
			cab.rotation = float(pts[6]) if pts.size() > 6 else 0.0
	_aplicar_corpo()
	print("🐆 Pose mostrada: ", pose)


func gravar_pose() -> void:
	var s := _serpopardo()
	if s == null:
		return
	var pts: Array = []
	for nome in ORDEM:
		var n := s.get_node_or_null(nome) as Node2D
		pts.append(n.position.round() if n else Vector2.ZERO)
	# Rotação da cabeça (se girada) vai como 7º valor, em radianos
	var cab := s.get_node_or_null("Head") as Node2D
	if cab and absf(wrapf(cab.rotation, -PI, PI)) > 0.01:
		pts.append(snappedf(cab.rotation, 0.0001))
	var r := _carregar()
	r.poses[pose] = pts
	var err := ResourceSaver.save(r, ARQUIVO)
	if err == OK:
		print("✅ Pose gravada: ", pose, " = ", pts)
	else:
		push_error("❌ Não consegui gravar a pose (erro %d)" % err)


func _chave_ancora() -> String:
	return "_ancora_bote" if sprite_corpo == 1 else "_ancora_normal"


func gravar_ancora() -> void:
	var s := _serpopardo()
	var n1 := s.get_node_or_null("Neck_1") as Node2D if s else null
	if n1 == null:
		return
	var r := _carregar()
	var chave := _chave_ancora()
	var lista: Array = r.poses.get(chave, [])
	while lista.size() <= quadro_corpo:
		lista.append(n1.position.round())
	lista[quadro_corpo] = n1.position.round()
	r.poses[chave] = lista
	var err := ResourceSaver.save(r, ARQUIVO)
	if err == OK:
		print("📌 Ponto do Neck_1 gravado: ", chave, "[", quadro_corpo, "] = ", lista[quadro_corpo])
	else:
		push_error("❌ Não consegui gravar o ponto (erro %d)" % err)


## Põe o Neck_1 no ponto gravado do quadro atual (pra ver/ajustar)
func _mostrar_ancora() -> void:
	var s := _serpopardo()
	var n1 := s.get_node_or_null("Neck_1") as Node2D if s else null
	if n1 == null:
		return
	var lista: Array = _carregar().poses.get(_chave_ancora(), [])
	if quadro_corpo < lista.size():
		n1.position = lista[quadro_corpo]


func voltar_normal() -> void:
	sprite_corpo = 0
	quadro_corpo = 0
	pose = "_idle_positions"
	mostrar_pose()


func _aplicar_corpo() -> void:
	var s := _serpopardo()
	if s == null:
		return
	var corpo := s.get_node_or_null("Body") as Sprite2D
	if corpo == null:
		return
	if sprite_corpo == 1:
		corpo.texture = CORPO_BOTE
		corpo.hframes = maxi(int(CORPO_BOTE.get_width() / LARGURA_QUADRO), 1)
	else:
		corpo.texture = CORPO_NORMAL
		corpo.hframes = CORPO_NORMAL_QUADROS
	corpo.frame = clampi(quadro_corpo, 0, corpo.hframes - 1)
	_mostrar_ancora()
