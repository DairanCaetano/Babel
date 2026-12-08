extends RefCounted
class_name SamyazaDialogos
## Diálogos do Samyaza no Santuário.
## Cada vez que o jogador escolhe "Falar", toca o PRIMEIRO diálogo desbloqueado
## que ele ainda não ouviu (na ordem da lista abaixo). Quando não sobra nenhum
## novo, toca o diálogo de repetição.
##
## Condições:
##   "sempre"                 → sempre desbloqueado
##   "chefe:<id>"             → chefe derrotado SEM aliança (defeated_bosses)
##   "alianca:<id>"           → aliança feita com o chefe ("<id>_alliance")
##   "arcanjo:<nome>"         → flag "arcanjo_<nome>" = true no game_data
##   "regiao:<nome>"          → Tola descansou num save point da região
##
## Textos: cada fala usa a chave DIALOG_SAMYAZA_SANTUARIO_<ID>_<n>_<PERSONAGEM>.
## Enquanto a chave não existir no texts.csv, usa o RASCUNHO abaixo (pt_BR).

const CHAVE_OUVIDOS := "samyaza_dialogos_ouvidos"
const CHAVE_REGIOES := "regioes_descanso"
const ID_REPETICAO := "REPETICAO"

## Ordem = prioridade. [id, condição, [[personagem, rascunho], ...]]
const DIALOGOS: Array = [
	["PRIMEIRO", "sempre", [
		["samyaza", "Chegaram. Eu disse que os caminhos convergem aqui."],
		["tola", "Você vai ficar neste lugar?"],
		["samyaza", "Alguém precisa guardar o que a torre deixa para trás."],
		["samyaza", "Fragmentos. Se trouxer o bastante, posso trocá-los por algo útil."],
	]],
	["ALIANCA_BAAL_BERITE", "alianca:baal_berith", [
		["samyaza", "Você poupou Baal Berite."],
		["tola", "Ele também estava preso aqui."],
		["samyaza", "Então a torre tem mais prisioneiros do que eu pensava."],
	]],
	["CHEFE_BAAL_BERITE", "chefe:baal_berith", [
		["samyaza", "Baal Berite caiu."],
		["tola", "Ele não me deu escolha."],
		["samyaza", "Ídolos raramente dão."],
	]],
	["ALIANCA_RA", "alianca:ra", [
		["samyaza", "Você deixou Rá viver."],
		["tola", "Ele escolheu não lutar mais."],
		["samyaza", "Escolher. Uma palavra rara nesta torre."],
	]],
	["CHEFE_RA", "chefe:ra", [
		["samyaza", "O disco do sol se apagou."],
		["tola", "Rá lutou até o fim."],
		["samyaza", "Deuses costumam fazer isso."],
	]],
	["ARCANJO_MICHAEL", "arcanjo:michael", [
		["samyaza", "Micha'el. Você o encontrou."],
		["tola", "Ele estava escondido no Egito."],
		["samyaza", "Se até ele se esconde, temos menos tempo do que imaginei."],
	]],
	["REGIAO_TEBES", "regiao:tebes", [
		["samyaza", "Você descansou em Tebes."],
		["tola", "Ainda há fumaça sobre aquelas muralhas."],
		["samyaza", "Cidades lembram o fogo por mais tempo que os homens."],
	]],
	["REGIAO_EGITO", "regiao:egito", [
		["samyaza", "O Egito. A areia guarda nomes que ninguém mais pronuncia."],
		["tola", "E templos que ninguém mais visita."],
		["samyaza", "Ainda assim, alguém mantém as lanças afiadas."],
	]],
]

const REPETICAO: Array = [
	["samyaza", "Os caminhos ainda convergem. Volte quando tiver algo novo."],
]

## Escolhe o próximo diálogo e o marca como ouvido. Retorna o dialog_data pronto.
static func proximo_dialogo() -> Dictionary:
	var ouvidos: Array = serialization.game_data.get(CHAVE_OUVIDOS, [])
	for d in DIALOGOS:
		var id: String = d[0]
		if id in ouvidos:
			continue
		if not desbloqueado(d[1]):
			continue
		ouvidos.append(id)
		serialization.game_data[CHAVE_OUVIDOS] = ouvidos
		serialization.save_data()
		return _montar(id, d[2])
	return _montar(ID_REPETICAO, REPETICAO)

static func desbloqueado(condicao: String) -> bool:
	if condicao == "sempre":
		return true
	var partes := condicao.split(":")
	if partes.size() != 2:
		return false
	var tipo: String = partes[0]
	var valor: String = partes[1]
	var gd: Dictionary = serialization.game_data
	match tipo:
		"chefe":
			if gd.get(valor + "_alliance", false):
				return false
			return valor in gd.get("defeated_bosses", [])
		"alianca":
			return gd.get(valor + "_alliance", false)
		"arcanjo":
			return gd.get("arcanjo_" + valor, false)
		"regiao":
			return valor in gd.get(CHAVE_REGIOES, [])
	return false

## Registra a região do save point onde a Tola descansou (Tebes, Egito...).
## A região vem da pasta da cena: res://Scenes/Fases/<Regiao>/...
static func registrar_descanso(cena: String) -> void:
	var regiao := regiao_da_cena(cena)
	if regiao == "":
		return
	var lista: Array = serialization.game_data.get(CHAVE_REGIOES, [])
	if not regiao in lista:
		lista.append(regiao)
		serialization.game_data[CHAVE_REGIOES] = lista

static func regiao_da_cena(cena: String) -> String:
	var marcador := "/Fases/"
	var i := cena.find(marcador)
	if i == -1:
		return ""
	var resto := cena.substr(i + marcador.length())
	var barra := resto.find("/")
	if barra == -1:
		return ""
	return resto.substr(0, barra).to_lower()

static func _montar(id: String, falas: Array) -> Dictionary:
	var linhas: Array = []
	for n in falas.size():
		var personagem: String = falas[n][0]
		var chave := "DIALOG_SAMYAZA_SANTUARIO_%s_%d_%s" % [id, n, personagem.to_upper()]
		var texto: String = str(TranslationServer.translate(chave))
		if texto == chave:
			texto = falas[n][1]
		linhas.append({"character": personagem, "text": texto})
	return {
		"dialog_name": "samyaza_santuario_" + id.to_lower(),
		"dialog_type": "samyaza_santuario",
		"lines": linhas,
	}
