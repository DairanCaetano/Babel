extends CanvasLayer

## TELA DO MAPA. Quem abre e fecha é o MapManager.
## Navegação: move_up / move_down / move_left / move_right
## Fechar: Map ou close_menu

## Quantos pixels da tela cada pixel do mapa ocupa
@export_range(1, 6) var zoom: int = 2
## Velocidade de rolagem, em pixels da tela por segundo
@export var velocidade: float = 180.0
## Texto da porcentagem (%d = número)
@export var texto_explorado: String = "Mapa explorado: %d%%"
@export var cor_moldura: Color = Color8(110, 85, 60)
@export var cor_tola: Color = Color8(255, 255, 255)
@export var cor_save: Color = Color8(90, 210, 120)

@export_group("Viagem rápida")
## Cor do save selecionado (pisca)
@export var cor_selecao: Color = Color8(255, 230, 120)
## Cor do nome selecionado na lista
@export var cor_lista_selecao: Color = Color8(255, 230, 120)
## Cor dos outros nomes da lista
@export var cor_lista: Color = Color8(200, 190, 170)
## Suavidade da câmera indo até o save escolhido (maior = mais rápido)
@export var velocidade_camera_viagem: float = 10.0

@onready var _janela: Control = $Janela
@onready var _porcentagem: Label = $Porcentagem
@onready var _titulo: Label = $TituloTexture/Titulo
@onready var _lista_box: Control = $ListaViagem
@onready var _lista: VBoxContainer = $ListaViagem/Itens
@onready var _titulo_box: Control = $TituloTexture
@onready var _destino: Control = $DestinoViagem
@onready var _destino_area: Label = $DestinoViagem/Area
@onready var _destino_local: Label = $DestinoViagem/Local

var _manager: Node = null
var _camadas: Array = []   # [{"fase": MapLevelData, "tex": ImageTexture, "vis": PackedByteArray}]
var _centro: Vector2 = Vector2.ZERO
var _limites: Rect2 = Rect2()
var _tola_px: Vector2 = Vector2.ZERO
var _tem_tola: bool = false

# ✈️ Viagem rápida
var _viagem: bool = false
var _pontos: Array = []
var _sel: int = 0
var _espera_input: bool = false
var _titulo_padrao: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_janela.draw.connect(_desenhar)
	_titulo_padrao = _titulo.text
	_lista_box.visible = false
	_destino.visible = false


func abrir(manager: Node) -> void:
	_manager = manager
	_viagem = false
	_lista_box.visible = false
	_destino.visible = false
	_titulo_box.visible = true
	_titulo_padrao = _traduzir("MAP_TITLE", _titulo_padrao)
	_titulo.text = _titulo_padrao
	_porcentagem.visible = true
	_montar()
	visible = true
	_janela.queue_redraw()


func fechar() -> void:
	visible = false
	_camadas.clear()
	_viagem = false
	_lista_box.visible = false
	_destino.visible = false
	_titulo_box.visible = true


## ✈️ Abre no modo viagem: cima/baixo trocam o destino, a câmera centraliza nele.
func abrir_viagem(manager: Node, pontos: Array, atual: String) -> void:
	_manager = manager
	_viagem = true
	_pontos = pontos
	_sel = 0
	for i in _pontos.size():
		if _pontos[i]["chave"] == atual:
			_sel = i
			break
	_montar()
	_porcentagem.visible = false
	# Sem a caixa de lista: no topo à esquerda, ÁREA e embaixo o nome do local
	_lista_box.visible = false
	_titulo_box.visible = false
	_destino.visible = true
	_atualizar_destino()
	_centro = _pontos[_sel]["px"]
	_espera_input = true   # o botão que abriu a viagem não pode confirmar no mesmo quadro
	visible = true
	_janela.queue_redraw()


func _montar_lista() -> void:
	for c in _lista.get_children():
		c.queue_free()
	for i in _pontos.size():
		var l := Label.new()
		l.label_settings = _porcentagem.label_settings.duplicate()
		_lista.add_child(l)
	_atualizar_lista()


func _atualizar_lista() -> void:
	var labels := _lista.get_children().filter(func(c): return not c.is_queued_for_deletion())
	for i in labels.size():
		var l: Label = labels[i]
		var selecionado: bool = i == _sel
		l.text = ("> " if selecionado else "  ") + String(_pontos[i]["nome"])
		l.label_settings.font_color = cor_lista_selecao if selecionado else cor_lista


func _atualizar_destino() -> void:
	if _pontos.is_empty():
		return
	var p: Dictionary = _pontos[_sel]
	_destino_area.text = String(p.get("area", p.get("regiao", ""))).to_upper()
	_destino_local.text = String(p.get("local", p.get("nome", "")))


func _processar_viagem(delta: float) -> void:
	if _espera_input:
		_espera_input = false
		_janela.queue_redraw()
		return
	if Input.is_action_just_pressed("close_menu") or Input.is_action_just_pressed("Map"):
		_manager.cancelar_viagem()
		return
	if Input.is_action_just_pressed("EquipWeapon") or Input.is_action_just_pressed("ui_accept"):
		_manager.confirmar_viagem(_pontos[_sel])
		return
	var n := _pontos.size()
	if Input.is_action_just_pressed("move_up"):
		_sel = (_sel - 1 + n) % n
		_atualizar_destino()
	elif Input.is_action_just_pressed("move_down"):
		_sel = (_sel + 1) % n
		_atualizar_destino()
	# Câmera desliza até o save escolhido e mantém ele no centro
	var alvo: Vector2 = _pontos[_sel]["px"]
	_centro = _centro.lerp(alvo, minf(1.0, delta * velocidade_camera_viagem))
	_janela.queue_redraw()


func _process(delta: float) -> void:
	if not visible or _manager == null:
		return

	if _viagem:
		_processar_viagem(delta)
		return

	if Input.is_action_just_pressed("Map") or Input.is_action_just_pressed("close_menu"):
		_manager.fechar_tela()
		return

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		_centro += dir * velocidade * delta / float(zoom)
		_centro = _centro.clamp(_limites.position, _limites.end)

	_janela.queue_redraw()   # também faz o marcador do Tola piscar


# ------------------------------------------------------------------
# Montagem das imagens (só o que foi revelado)
# ------------------------------------------------------------------

func _montar() -> void:
	var mundo: MapWorldData = _manager.dados
	var r: Dictionary = _manager.montar()
	var visiveis: Dictionary = r["visiveis"]
	_camadas.clear()

	for f in mundo.fases:
		var vis: PackedByteArray = visiveis[f]
		var w := f.mascara.get_width()
		var h := f.mascara.get_height()
		var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var tem_algo := false
		for y in h:
			for x in w:
				if vis[y * w + x] == 0:
					continue
				tem_algo = true
				var cor := f.cor
				if _e_borda(vis, w, h, x, y):
					cor = cor.lightened(0.3)
				img.set_pixel(x, y, cor)
		if tem_algo:
			_camadas.append({"fase": f, "tex": ImageTexture.create_from_image(img), "vis": vis})

	_porcentagem.text = _traduzir("MAP_EXPLORED", texto_explorado) % int(r["porcentagem"])
	_limites = Rect2(mundo.limites)

	var fase: MapLevelData = _manager.fase_atual()
	var t: Node2D = _manager.tola()
	_tem_tola = fase != null and t != null
	if _tem_tola:
		_tola_px = _manager.pixel_do_mundo(t.global_position, fase)
		_centro = _tola_px.clamp(_limites.position, _limites.end)
	else:
		_centro = _limites.get_center()


func _e_borda(vis: PackedByteArray, w: int, h: int, x: int, y: int) -> bool:
	if x == 0 or y == 0 or x == w - 1 or y == h - 1:
		return true
	return vis[y * w + x + 1] == 0 or vis[y * w + x - 1] == 0 or vis[(y + 1) * w + x] == 0 or vis[(y - 1) * w + x] == 0


# ------------------------------------------------------------------
# Desenho
# ------------------------------------------------------------------

func _desenhar() -> void:
	var tam := _janela.size
	var base := (tam * 0.5 - _centro * zoom).floor()

	for c in _camadas:
		var f: MapLevelData = c["fase"]
		var tex: ImageTexture = c["tex"]
		_janela.draw_texture_rect(tex, Rect2(base + Vector2(f.origem) * zoom, Vector2(tex.get_size()) * zoom), false)
		if not _viagem:
			for s in f.saves:
				if _visivel(c, s):
					_ponto(base + s * zoom, cor_save)

	# ✈️ Destinos da viagem: o selecionado pisca, maior
	if _viagem:
		var pisca: bool = (Time.get_ticks_msec() / 250) % 2 == 0
		for i in _pontos.size():
			var pc: Vector2 = base + _pontos[i]["px"] * zoom
			if i == _sel:
				if pisca:
					_ponto_grande(pc, cor_selecao)
				else:
					_ponto(pc, cor_save)
			else:
				_ponto(pc, cor_save)

	# Tola piscando
	if _tem_tola and (Time.get_ticks_msec() / 300) % 2 == 0:
		_ponto(base + _tola_px * zoom, cor_tola)

	# Moldura da janela
	_janela.draw_rect(Rect2(Vector2.ZERO, tam), cor_moldura, false, 1.0)


func _visivel(camada: Dictionary, p: Vector2) -> bool:
	var f: MapLevelData = camada["fase"]
	var vis: PackedByteArray = camada["vis"]
	var w := f.mascara.get_width()
	var h := f.mascara.get_height()
	var l := Vector2i(p.floor()) - f.origem
	for dy in [0, -1, 1]:
		var y: int = l.y + dy
		if l.x < 0 or l.x >= w or y < 0 or y >= h:
			continue
		if vis[y * w + l.x] != 0:
			return true
	return false


func _ponto(centro: Vector2, cor: Color) -> void:
	var c := centro.floor()
	_janela.draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), Color.BLACK)
	_janela.draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), cor)


func _ponto_grande(centro: Vector2, cor: Color) -> void:
	var c := centro.floor()
	_janela.draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), Color.BLACK)
	_janela.draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), cor)


## Texto no idioma atual; se a chave não existir, usa o texto padrão
func _traduzir(chave: String, padrao: String) -> String:
	var t: String = str(tr(chave))
	return padrao if t == chave else t
