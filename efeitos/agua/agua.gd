@tool
extends Node2D
class_name AguaDinamica

## Água 2D com superfície dinâmica, pixel perfect (efeitos inspirados em Celeste).
## A superfície é uma fileira de "molas": cada uma volta ao repouso oscilando,
## puxa as vizinhas (a onda viaja) e recebe impulso quando a Tola entra, sai ou anda nela.
## O nó marca o canto superior esquerdo da água (a superfície em repouso).
## Só visual: não muda a física da Tola.
## Por ser @tool, a marola também aparece no editor.

@export_group("Tamanho")
## Largura da água (px)
@export var largura: int = 160:
	set(v):
		largura = maxi(v, 8)
		_montar()
## Profundidade até o fundo (px)
@export var profundidade: int = 24:
	set(v):
		profundidade = maxi(v, 4)
		_montar()
## Largura de cada degrau da superfície (px). Maior = degraus mais visíveis
@export_range(2, 32) var espacamento: int = 8:
	set(v):
		espacamento = v
		_montar()

## Liga = superfície suave entre as molas | Desliga = degraus retos (mais "pixel")
@export var suavizar: bool = false

@export_group("Cores")
@export var cor_agua: Color = Color(0.25, 0.55, 0.85, 0.55)
## Linha clara no topo da água
@export var cor_superficie: Color = Color(0.75, 0.92, 1.0, 0.9)

@export_group("Brilho da superfície")
## Linha clara contínua no topo. Desligado = só os traços em movimento
@export var linha_continua: bool = false
## A superfície alterna trechos na altura normal (fileira 1) e trechos 1 px abaixo
## (fileira 2); a água azul começa sempre logo abaixo do brilho do trecho.
## Comprimento de cada traço claro (px)
@export var traco_tamanho: int = 24
## Espaço entre um traço e outro (px)
@export var traco_espaco: int = 24
## Velocidade com que os traços correm (px/s). Negativo = para a esquerda
@export var traco_velocidade: float = -12.0
## Deslocamento da 2ª fileira (1 px abaixo) em relação à 1ª (px)
@export var traco_defasagem: int = 24

@export_group("Ondas")
## Força com que cada mola volta ao repouso
@export_range(0.001, 0.2) var tensao: float = 0.025
## Quanto a oscilação perde por quadro (maior = para mais rápido)
@export_range(0.0, 0.2) var amortecimento: float = 0.03
## Quanto cada mola puxa as vizinhas (maior = onda viaja mais longe)
@export_range(0.0, 0.5) var espalhamento: float = 0.12
## Quantas vezes por quadro a onda passa para as vizinhas (menos = viaja mais devagar)
@export_range(1, 8) var passos_espalhamento: int = 2
## Altura máxima da onda (px), para cima e para baixo
@export var altura_maxima: float = 16.0
## Ondulação leve contínua (0 = água parada quando ninguém mexe)
@export_range(0.0, 2.0) var marola: float = 0.3
## Distância entre as ondinhas da marola (maior = ondas mais largas)
@export_range(0.05, 2.0) var marola_frequencia: float = 0.6

@export_group("Respingo")
## Profundidade máxima do buraco onde a Tola cai (px)
@export var impacto_profundidade: float = 28.0
## Velocidade de queda (px/s) que já dá o buraco máximo
@export var impacto_velocidade_max: float = 350.0
## Quanto as molas vizinhas afundam junto (0 = só o ponto do impacto)
@export_range(0.0, 1.0) var impacto_vizinhas: float = 0.35
## Quantas molas de cada lado afundam junto (largura da vala)
@export_range(0, 6) var impacto_largura: int = 2
## Força mínima da queda (0..1): mesmo caindo devagar, a vala tem pelo menos isso
@export_range(0.0, 1.0) var impacto_minimo: float = 0.5
## Saindo da água pulando: força com que a água sobe atrás (bem menor que a entrada)
@export var saida_forca: float = 0.015
## Limite do empurrão ao sair (px por quadro), para a onda não ir longe
@export var saida_maxima: float = 3.0
## Multiplica a velocidade da Tola para virar força na onda
@export var forca_respingo: float = 0.06
## Força mínima ao andar dentro da água
@export var forca_andar: float = 0.1
## Camada da Tola (1 = "Player")
@export_flags_2d_physics var mascara_jogador: int = 1
## Quantos px ACIMA da superfície a água já detecta a Tola (0 = só quando o corpo encosta na água)
@export var deteccao_acima: float = 0.0

@export_group("Splash")
## Sprites das gotas (vazio = usa os Water-splash- de sprites/FX/WATER)
@export var splash_texturas: Array[Texture2D] = []
## Quantas gotas: queda fraca usa o mínimo, queda forte o máximo
@export var splash_min: int = 4
@export var splash_max: int = 7
## Força para o lado (px/s): mínimo e máximo sorteados
@export var splash_vel_x: Vector2 = Vector2(15, 55)
## Força para cima (px/s): mínimo e máximo sorteados
@export var splash_vel_y: Vector2 = Vector2(90, 180)
## Gravidade das gotas (px/s²)
@export var splash_gravidade: float = 500.0
## Tempo de vida de cada gota (s): mínimo e máximo sorteados
@export var splash_duracao: Vector2 = Vector2(0.3, 0.5)
## Força do splash ao sair pulando (0..1, em relação à queda mais forte)
@export_range(0.0, 1.0) var splash_saida: float = 0.5
## Giro das gotas (graus/s): mínimo e máximo sorteados, sentido aleatório
@export var splash_giro: Vector2 = Vector2(180, 540)
## Coluna d'água grande na queda (sheet com quadros lado a lado; vazio = Water_Splash_Large-sheet)
@export var splash_grande_textura: Texture2D = null
## Quantos quadros tem a sheet
@export var splash_grande_quadros: int = 5
## Velocidade da animação (quadros por segundo)
@export var splash_grande_fps: float = 14.0
## Deslocamento do pé do splash em relação à superfície (px; positivo = mais para baixo)
@export var splash_grande_offset: Vector2 = Vector2(0, 10)
## Opacidade do splash grande (0..1)
@export_range(0.0, 1.0) var splash_grande_opacidade: float = 0.8
## Pontinhos de spray (1–2 px) que acompanham as gotas
@export var particulas_min: int = 6
@export var particulas_max: int = 12
## Força das partículas (px/s): mínimo e máximo sorteados (leque para cima)
@export var particulas_vel: Vector2 = Vector2(200, 380)
## Tempo de vida das partículas (s): mínimo e máximo sorteados
@export var particulas_duracao: Vector2 = Vector2(0.2, 0.4)
## Cor das partículas (alfa 0 = usa a cor_superficie)
@export var particulas_cor: Color = Color(0, 0, 0, 0)

const SPLASH_PADRAO: Array[String] = [
	"res://sprites/FX/WATER/Water-splash-0001_Layer 2.png",
	"res://sprites/FX/WATER/Water-splash-0001_Layer 3.png",
	"res://sprites/FX/WATER/Water-splash-0001_Layer 4.png",
]
const SPLASH_GRANDE_PADRAO: String = "res://sprites/FX/WATER/Water_Splash_Large-sheet.png"
var _gotas: Array = []
var _particulas: Array = []
var _grandes: Array = []
var _spray: Node2D = null

@export_group("Som")
## Sons da queda na água (vazio = usa Water_Splash_1 e Water_splash_4); toca um sorteado
@export var som_splash: Array[AudioStream] = []
@export var som_pitch_min: float = 0.9
@export var som_pitch_max: float = 1.1
@export var som_volume_db: float = -8.0
## Volume extra (dB) do som ao sair pulando, em relação à queda
@export var som_saida_volume_db: float = -4.0
## Quantas vezes seguidas o mesmo som pode repetir antes de trocar (1 = toca no máx. 2x seguidas)
@export var som_max_repeticoes: int = 1
@export var som_bus: StringName = &"SFX"

const SOM_SPLASH_PADRAO: Array[String] = [
	"res://Sound/SFX/InteractablesSound/Water_Splash_1universfield-water-splash-229315.mp3",
	"res://Sound/SFX/InteractablesSound/Water_splash_4ribhavagrawal-water-splash-type-4-265467.mp3",
]
var _som_player: AudioStreamPlayer = null
var _ultimo_som: int = -1
var _repeticoes: int = 0

var _alturas: PackedFloat32Array = PackedFloat32Array()
var _velocidades: PackedFloat32Array = PackedFloat32Array()
var _area: Area2D = null
var _forma: CollisionShape2D = null
var _corpos: Array[Node2D] = []
var _tempo: float = 0.0
var _rolagem: float = 0.0
var _mat: ShaderMaterial = null
var _bb: BackBufferCopy = null


func _ready() -> void:
	_montar()
	_preparar_estetica()


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_atualizar_estetica):
		RenderingServer.frame_pre_draw.disconnect(_atualizar_estetica)
	if is_instance_valid(_bb):
		_bb.queue_free()


# Estética (agua_estetica.gdshader): reflexo + escurecimento.
# Só age se o nó tiver um ShaderMaterial; a física não depende disso.
func _preparar_estetica() -> void:
	if not material is ShaderMaterial:
		return
	# Em jogo, cada água usa a própria cópia (posições diferentes na tela)
	if not Engine.is_editor_hint():
		material = material.duplicate()
		# Foto própria da tela, para enxergar o que outros efeitos (ex.: queda d'água) desenharam antes
		call_deferred("_criar_backbuffer")
	_mat = material as ShaderMaterial
	if not RenderingServer.frame_pre_draw.is_connected(_atualizar_estetica):
		RenderingServer.frame_pre_draw.connect(_atualizar_estetica)
	_atualizar_estetica()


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


# Envia ao shader onde a superfície está na tela (roda logo antes de desenhar,
# depois da câmera se mover, para o reflexo não "escorregar")
func _atualizar_estetica() -> void:
	if _mat == null or not is_inside_tree():
		return
	var tela: Vector2 = get_viewport().get_visible_rect().size
	if tela.x <= 0.0 or tela.y <= 0.0:
		return
	var xf: Transform2D = get_global_transform_with_canvas()
	var escala: Vector2 = xf.get_scale()
	_mat.set_shader_parameter("superficie_uv_y", xf.origin.y / tela.y)
	_mat.set_shader_parameter("px_para_uv", Vector2(escala.x / tela.x, escala.y / tela.y))
	_mat.set_shader_parameter("cor_superficie_ref", cor_superficie)
	# Alturas das molas: faixas e escurecimento seguem as ondas (máx. 128 molas)
	var alturas := PackedFloat32Array(_alturas)
	alturas.resize(128)
	_mat.set_shader_parameter("alturas", alturas)
	_mat.set_shader_parameter("n_molas", mini(_alturas.size(), 128))
	_mat.set_shader_parameter("espacamento_px", float(espacamento))
	_mat.set_shader_parameter("suavizar_molas", suavizar)


func _montar() -> void:
	var n := int(ceil(float(largura) / float(espacamento))) + 1
	_alturas.resize(n)
	_velocidades.resize(n)
	_alturas.fill(0.0)
	_velocidades.fill(0.0)
	if not is_inside_tree():
		return
	_montar_area()
	queue_redraw()


# Área de detecção cobrindo a água (criada por código, não salva na cena)
func _montar_area() -> void:
	if Engine.is_editor_hint():
		return
	if _area == null:
		_area = Area2D.new()
		_area.monitorable = false
		_area.collision_layer = 0
		_forma = CollisionShape2D.new()
		_forma.shape = RectangleShape2D.new()
		_area.add_child(_forma)
		add_child(_area)
		_area.body_entered.connect(_ao_entrar)
		_area.body_exited.connect(_ao_sair)
	_area.collision_mask = mascara_jogador
	# Começa na superfície: só reage quando o corpo da Tola encosta na água
	var topo := -maxf(deteccao_acima, 0.0)
	(_forma.shape as RectangleShape2D).size = Vector2(largura, profundidade - topo)
	_forma.position = Vector2(largura * 0.5, (profundidade + topo) * 0.5)


func _physics_process(_delta: float) -> void:
	_atualizar_gotas(_delta)
	_atualizar_particulas(_delta)
	_atualizar_grandes(_delta)
	var n := _alturas.size()
	if n == 0:
		return
	_tempo += _delta
	_rolagem += traco_velocidade * _delta

	# Tola andando dentro da água: ondulação contínua onde ela está
	for corpo in _corpos:
		if is_instance_valid(corpo) and "velocity" in corpo:
			var vx: float = absf(corpo.velocity.x)
			if vx > 10.0:
				respingar(to_local(corpo.global_position).x, -forca_andar * vx / 100.0)

	# Molas: cada uma volta ao repouso
	for i in n:
		var alvo := sin(_tempo * 2.0 + i * marola_frequencia) * marola
		var acel := -tensao * (_alturas[i] - alvo) - amortecimento * _velocidades[i]
		_velocidades[i] += acel
		_alturas[i] = clampf(_alturas[i] + _velocidades[i], -altura_maxima, _limite_fundo())

	# Espalhamento: cada mola puxa as vizinhas (a onda viaja)
	for _passo in passos_espalhamento:
		var esq := PackedFloat32Array()
		var dir := PackedFloat32Array()
		esq.resize(n)
		dir.resize(n)
		for i in n:
			if i > 0:
				esq[i] = espalhamento * (_alturas[i] - _alturas[i - 1])
				_velocidades[i - 1] += esq[i]
			if i < n - 1:
				dir[i] = espalhamento * (_alturas[i] - _alturas[i + 1])
				_velocidades[i + 1] += dir[i]
		for i in n:
			if i > 0:
				_alturas[i - 1] += esq[i]
			if i < n - 1:
				_alturas[i + 1] += dir[i]

	queue_redraw()


## Dá um impulso na superfície na posição x (local, em px).
## Força positiva afunda a água; negativa levanta.
func respingar(x_local: float, forca: float) -> void:
	var n := _alturas.size()
	if n == 0:
		return
	var i := clampi(int(round(x_local / espacamento)), 0, n - 1)
	_velocidades[i] += forca
	# Espalha um pouco para as vizinhas, para o respingo não ficar num ponto só
	if i > 0:
		_velocidades[i - 1] += forca * 0.5
	if i < n - 1:
		_velocidades[i + 1] += forca * 0.5


func _ao_entrar(corpo: Node2D) -> void:
	if not ("velocity" in corpo):
		return
	if not _corpos.has(corpo):
		_corpos.append(corpo)
	# Caindo na água: abre um buraco fundo e localizado no ponto da queda;
	# depois as ondas se espalham para os lados
	var vy: float = corpo.velocity.y
	var intensidade := clampf(vy / impacto_velocidade_max, impacto_minimo, 1.0)
	impacto(to_local(corpo.global_position).x, impacto_profundidade * intensidade)
	if vy > 0.0:
		splash(to_local(corpo.global_position).x, intensidade)
		splash_grande(to_local(corpo.global_position).x)
		tocar_som_splash()
	if corpo.has_method("entrar_agua"):
		corpo.entrar_agua(self)


## Afunda a superfície direto no ponto x (local), em px: o "buraco" do mergulho.
func impacto(x_local: float, profundidade_px: float) -> void:
	var n := _alturas.size()
	if n == 0:
		return
	var i := clampi(int(floor(x_local / espacamento)), 0, n - 1)
	var limite := _limite_fundo()
	_alturas[i] = clampf(_alturas[i] + profundidade_px, -altura_maxima, limite)
	_velocidades[i] += profundidade_px * forca_respingo * 4.0
	# Vala: as vizinhas afundam cada vez menos até a borda da vala
	for d in range(1, impacto_largura + 1):
		var fator := lerpf(1.0, impacto_vizinhas, float(d) / float(maxi(impacto_largura, 1)))
		for k in [i - d, i + d]:
			if k >= 0 and k < n:
				_alturas[k] = clampf(_alturas[k] + profundidade_px * fator, -altura_maxima, limite)


# Até onde a superfície pode afundar (a vala pode passar da altura_maxima)
func _limite_fundo() -> float:
	return maxf(altura_maxima, impacto_profundidade)


func _ao_sair(corpo: Node2D) -> void:
	_corpos.erase(corpo)
	if corpo.has_method("sair_agua"):
		corpo.sair_agua(self)
	if not ("velocity" in corpo):
		return
	# Saindo pulando: a água sobe atrás dela
	var vy: float = corpo.velocity.y
	if vy < 0.0:
		var forca := clampf(vy * saida_forca, -saida_maxima, 0.0)
		respingar(to_local(corpo.global_position).x, forca)


## Desenha coluna a coluna (1 px de largura), com altura em pixels inteiros.
func _draw() -> void:
	var n := _alturas.size()
	if n == 0:
		return
	for x in largura:
		# Interpola entre as duas molas mais próximas
		var f := float(x) / float(espacamento)
		var i := mini(int(floor(f)), n - 1)
		var h: float = _alturas[i]
		if suavizar:
			var j := mini(i + 1, n - 1)
			h = lerpf(_alturas[i], _alturas[j], f - float(i))
		var topo := int(round(h))
		
		# Trecho da superfície: fileira 1 (altura normal) ou fileira 2 (1 px abaixo)
		var periodo: int = maxi(traco_tamanho + traco_espaco, 1)
		var desloc: int = int(floor(_rolagem))
		var na_fileira_1: bool = posmod(x - desloc, periodo) < traco_tamanho
		var na_fileira_2: bool = posmod(x - desloc + traco_defasagem, periodo) < traco_tamanho
		var superficie := topo
		if not na_fileira_1:
			superficie = topo + 1
		
		var altura_coluna := profundidade - superficie
		if altura_coluna <= 0:
			continue
		# Azul começa logo abaixo da superfície do trecho (acompanha o brilho)
		draw_rect(Rect2(x, superficie, 1, altura_coluna), cor_agua)
		if linha_continua or na_fileira_1 or na_fileira_2:
			draw_rect(Rect2(x, superficie, 1, 1), cor_superficie)


## Y global da superfície em repouso (não segue as ondas, para quem flutua não tremer).
func get_superficie_global() -> float:
	return global_position.y


# ==================== SPLASH (gotas) ====================

## Splash na posição x global da superfície (usado pela Tola ao pular da água).
func splash_em(x_global: float, intensidade: float = -1.0) -> void:
	if intensidade < 0.0:
		intensidade = splash_saida
	var x_local: float = to_local(Vector2(x_global, global_position.y)).x
	splash(x_local, intensidade)
	splash_grande(x_local)
	tocar_som_splash(som_saida_volume_db)


## Joga gotas para a esquerda e a direita (sorteado) a partir da superfície em x (local).
## intensidade 0..1: mais forte = mais gotas, mais longe.
func splash(x_local: float, intensidade: float) -> void:
	if Engine.is_editor_hint():
		return
	if splash_texturas.is_empty():
		for caminho in SPLASH_PADRAO:
			if ResourceLoader.exists(caminho):
				splash_texturas.append(load(caminho))
	if splash_texturas.is_empty():
		return
	intensidade = clampf(intensidade, 0.0, 1.0)
	var qtd := roundi(lerpf(float(splash_min), float(maxi(splash_max, splash_min)), intensidade))
	var escala := lerpf(0.6, 1.0, intensidade)
	for _i in qtd:
		var gota := Sprite2D.new()
		gota.texture = splash_texturas.pick_random()
		var lado := -1.0 if randf() < 0.5 else 1.0
		# Sprites do projeto olham para a esquerda: espelha as que vão para a direita
		gota.flip_h = lado > 0.0
		var pos := Vector2(x_local + randf_range(-4.0, 4.0), -2.0)
		gota.position = pos.round()
		gota.rotation = randf_range(0.0, TAU)
		add_child(gota)
		var giro := deg_to_rad(randf_range(splash_giro.x, splash_giro.y)) * (-1.0 if randf() < 0.5 else 1.0)
		var vel := Vector2(
			lado * randf_range(splash_vel_x.x, splash_vel_x.y),
			-randf_range(splash_vel_y.x, splash_vel_y.y)
		) * escala
		_gotas.append({"s": gota, "p": pos, "v": vel, "w": giro, "t": 0.0, "d": randf_range(splash_duracao.x, splash_duracao.y)})
	_soltar_particulas(x_local, intensidade)


# Spray: pontinhos de 1–2 px num leque para cima, mais rápidos e curtos que as gotas.
# Desenhados num nó filho próprio, fora do shader da água.
func _soltar_particulas(x_local: float, intensidade: float) -> void:
	if _spray == null:
		_spray = Node2D.new()
		_spray.name = "Spray"
		_spray.z_index = 1  # por cima do splash grande
		_spray.draw.connect(_desenhar_particulas)
		add_child(_spray)
	var qtd := roundi(lerpf(float(particulas_min), float(maxi(particulas_max, particulas_min)), intensidade))
	var escala := lerpf(0.6, 1.0, intensidade)
	for _i in qtd:
		var ang := deg_to_rad(randf_range(-160.0, -20.0))  # leque para cima
		var vel := Vector2(cos(ang), sin(ang)) * randf_range(particulas_vel.x, particulas_vel.y) * escala
		_particulas.append({
			"p": Vector2(x_local + randf_range(-3.0, 3.0), -1.0),
			"v": vel,
			"t": 0.0,
			"d": randf_range(particulas_duracao.x, particulas_duracao.y),
			"tam": 1 if randf() < 0.5 else 2,
		})


func _atualizar_gotas(delta: float) -> void:
	for i in range(_gotas.size() - 1, -1, -1):
		var g: Dictionary = _gotas[i]
		var gota: Sprite2D = g["s"]
		g["t"] += delta
		if not is_instance_valid(gota) or g["t"] >= g["d"]:
			if is_instance_valid(gota):
				gota.queue_free()
			_gotas.remove_at(i)
			continue
		g["v"] += Vector2(0.0, splash_gravidade * delta)
		g["p"] += g["v"] * delta
		gota.position = (g["p"] as Vector2).round()
		gota.rotation += g["w"] * delta
		# Some rápido no fim da vida
		var f: float = g["t"] / g["d"]
		gota.modulate.a = 1.0 if f < 0.6 else 1.0 - (f - 0.6) / 0.4


# ==================== SOM ====================

## Toca um dos sons de queda (sorteado), com pitch aleatório.
func tocar_som_splash(volume_extra_db: float = 0.0) -> void:
	if Engine.is_editor_hint():
		return
	if som_splash.is_empty():
		for caminho in SOM_SPLASH_PADRAO:
			if ResourceLoader.exists(caminho):
				som_splash.append(load(caminho))
	if som_splash.is_empty():
		return
	if _som_player == null:
		_som_player = AudioStreamPlayer.new()
		if AudioServer.get_bus_index(som_bus) != -1:
			_som_player.bus = som_bus
		add_child(_som_player)
	# Sorteia, mas não deixa o mesmo som repetir mais que som_max_repeticoes vezes seguidas
	var idx := randi() % som_splash.size()
	if som_splash.size() > 1 and idx == _ultimo_som and _repeticoes >= som_max_repeticoes:
		idx = (idx + 1 + randi() % (som_splash.size() - 1)) % som_splash.size()
	if idx == _ultimo_som:
		_repeticoes += 1
	else:
		_repeticoes = 0
	_ultimo_som = idx
	_som_player.stream = som_splash[idx]
	_som_player.volume_db = som_volume_db + volume_extra_db
	_som_player.pitch_scale = randf_range(som_pitch_min, som_pitch_max)
	_som_player.play()


func _atualizar_particulas(delta: float) -> void:
	if _spray == null:
		return
	for i in range(_particulas.size() - 1, -1, -1):
		var q: Dictionary = _particulas[i]
		q["t"] += delta
		if q["t"] >= q["d"]:
			_particulas.remove_at(i)
			continue
		q["v"] += Vector2(0.0, splash_gravidade * delta)
		q["p"] += q["v"] * delta
	if _spray:
		_spray.queue_redraw()


func _desenhar_particulas() -> void:
	var cor_base: Color = particulas_cor if particulas_cor.a > 0.0 else cor_superficie
	for q in _particulas:
		var f: float = q["t"] / q["d"]
		var cor := cor_base
		cor.a *= 1.0 if f < 0.5 else 1.0 - (f - 0.5) / 0.5
		var tam: int = q["tam"]
		var pos: Vector2 = (q["p"] as Vector2).round()
		_spray.draw_rect(Rect2(pos, Vector2(tam, tam)), cor)


# ==================== SPLASH GRANDE (coluna d'água) ====================

## Toca a animação da coluna d'água com o pé na superfície, em x (local).
func splash_grande(x_local: float) -> void:
	if Engine.is_editor_hint():
		return
	if splash_grande_textura == null and ResourceLoader.exists(SPLASH_GRANDE_PADRAO):
		splash_grande_textura = load(SPLASH_GRANDE_PADRAO)
	if splash_grande_textura == null:
		return
	var spr := Sprite2D.new()
	spr.texture = splash_grande_textura
	spr.hframes = maxi(splash_grande_quadros, 1)
	spr.frame = 0
	spr.centered = true
	spr.modulate.a = splash_grande_opacidade
	# Pé do sprite na superfície (o sprite é centralizado)
	var altura: float = splash_grande_textura.get_height()
	spr.position = (Vector2(x_local, -altura * 0.5) + splash_grande_offset).round()
	add_child(spr)
	_grandes.append({"s": spr, "t": 0.0})


func _atualizar_grandes(delta: float) -> void:
	for i in range(_grandes.size() - 1, -1, -1):
		var g: Dictionary = _grandes[i]
		var spr: Sprite2D = g["s"]
		g["t"] += delta
		var quadro := int(g["t"] * splash_grande_fps)
		if not is_instance_valid(spr) or quadro >= spr.hframes:
			if is_instance_valid(spr):
				spr.queue_free()
			_grandes.remove_at(i)
			continue
		spr.frame = quadro
