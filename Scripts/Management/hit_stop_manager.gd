extends Node
class_name  HitStop

## Escala do tempo durante o hit stop.
## ⚠️ NUNCA 0: com o tempo exatamente parado, a física dos corpos rígidos
## (cacos e moedas) divide por zero e a posição vira NaN. Aí a física
## passava a ~300 ms por quadro até os cacos sumirem (travamento ao bater
## na parede do Egito 1_2 com cacos no ar, ou levar dano perto deles).
## 0.02 = praticamente parado na tela, mas seguro para a física.
const ESCALA_PARADA: float = 0.02

func hit_stop_short():
	Engine.time_scale = ESCALA_PARADA
	await  get_tree().create_timer(0.15, true, false, true).timeout
	Engine.time_scale = 1
	
	
func hit_stop_medium():
	Engine.time_scale = ESCALA_PARADA
	await  get_tree().create_timer(0.25, true, false, true).timeout
	Engine.time_scale = 1
	
	
func hit_stop_long():
	Engine.time_scale = ESCALA_PARADA
	await  get_tree().create_timer(0.5, true, false, true).timeout
	Engine.time_scale = 1
	
	
func slow_motion_short():
	Engine.time_scale = 0.5
	await  get_tree().create_timer(0.5, true, false, true).timeout
	Engine.time_scale = 1
