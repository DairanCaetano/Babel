shader_type canvas_item;

// =====================================================================
//  QUEDA D'ÁGUA — estética estilo Animal Well.
//  Portado do animal-well-recreation (GeordieTomo, licença MIT),
//  preso ao mundo (não escorrega com a câmera).
//  Lê o que está atrás, faz os pixels tremerem na vertical, tinge de azul
//  e passa listras de "gotas" descendo, com velocidade diferente por coluna.
// =====================================================================

#include "res://Shaders/includes/caustic_noise.gdshaderinc"

uniform sampler2D tela : hint_screen_texture, filter_nearest, repeat_disable;

// ----- Preenchidos pelo queda_dagua.gd (não precisa mexer) -----
uniform vec2 px_para_uv = vec2(0.002083, 0.003704);
uniform float largura_px = 16.0;

group_uniforms Cor;
// Cor que tinge o que está atrás da queda (multiplica).
uniform vec4 tinta : source_color = vec4(0.434557, 0.452498, 0.930014, 1.0);
// Cor das listras de gotas que descem.
uniform vec4 cor_gotas : source_color = vec4(0.55, 0.8, 1.0, 1.0);
// Força das listras.
uniform float gotas_forca : hint_range(0.0, 1.0) = 0.6;
// Como as listras se misturam com a queda.
// Sobrepor (Overlay): cinza 50% = neutro; mais claro clareia, mais escuro escurece.
uniform int gotas_modo : hint_enum("Multiplicar", "Sobrepor (Overlay)", "Luz Suave (Soft Light)", "Tela (Screen)", "Cobrir com a cor") = 1;
group_uniforms;

group_uniforms Borda;
// Contorno claro nas laterais, em traços de tamanhos diferentes descendo.
uniform vec4 borda_cor : source_color = vec4(0.75, 0.92, 1.0, 1.0);
// Opacidade do contorno (0 = sem contorno).
uniform float borda_forca : hint_range(0.0, 1.0) = 0.8;
// Espessura do contorno em cada lado (px), por FORA da queda.
uniform float borda_largura : hint_range(1.0, 4.0) = 1.0;
// Liga = traços (estilo Animal Well) | Desliga = linha contínua.
uniform bool borda_tracejada = true;
// Comprimento médio dos traços (px).
uniform float borda_tamanho : hint_range(2.0, 60.0) = 10.0;
// Limiar do ruído: maior = traços mais curtos e espaçados.
uniform float borda_limiar : hint_range(-0.5, 0.6) = 0.1;
// Velocidade com que os traços descem.
uniform float borda_velocidade : hint_range(0.0, 20.0) = 4.0;
group_uniforms;

group_uniforms Movimento;
// Velocidade das listras descendo (o exemplo usa 5).
uniform float velocidade : hint_range(0.0, 20.0) = 5.0;
// Quanto a velocidade varia entre colunas (0 = todas iguais).
uniform float variacao_colunas : hint_range(0.0, 1.0) = 0.75;
// Comprimento das listras (px). Maior = listras mais longas.
uniform float listra_tamanho : hint_range(2.0, 80.0) = 18.0;
// Limiar do ruído: maior = menos gotas.
uniform float listra_limiar : hint_range(-0.5, 0.6) = 0.2;
// Tremor vertical do que está atrás (px).
uniform float tremor_px : hint_range(0.0, 4.0) = 1.0;
uniform float tremor_velocidade : hint_range(0.0, 30.0) = 10.0;
group_uniforms;

varying vec2 world_pos;
varying vec2 local_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	local_pos = VERTEX;
}

float hash1(float x) {
	return fract(sin(x) * 43758.5453123);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float fade(float t) {
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

vec2 grad(vec2 p) {
	float h = hash2(p) * 6.2831853;
	return vec2(cos(h), sin(h));
}

float perlin2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float n00 = dot(grad(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0));
	float n10 = dot(grad(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float n01 = dot(grad(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float n11 = dot(grad(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	vec2 u = vec2(fade(f.x), fade(f.y));
	return mix(mix(n00, n10, u.x), mix(n01, n11, u.x), u.y);
}

void fragment() {
	float coluna = floor(world_pos.x);
	float linha = floor(world_pos.y) + 0.5;

	// Tremor vertical por coluna (em px inteiros do jogo)
	float tremor = floor(0.5 + tremor_px * sin(TIME * tremor_velocidade + coluna * 2.0));
	vec3 atras = texture(tela, SCREEN_UV + vec2(0.0, tremor * px_para_uv.y)).rgb;

	// Listras de gotas descendo, cada coluna numa velocidade
	float vel = -TIME * velocidade * ((1.0 - variacao_colunas) + variacao_colunas * hash1(coluna));
	float n = perlin2(vec2(linha / listra_tamanho + vel, TIME / 15.0));
	float gota = step(listra_limiar, n);

	vec3 queda = atras * tinta.rgb;
	vec3 col = mix(queda, cn_blend(queda, cor_gotas.rgb, gotas_modo), gota * gotas_forca);

	// Contorno por FORA da queda: traços de tamanhos diferentes descendo.
	// O script desenha uma faixa extra de "borda_largura" px de cada lado.
	float dentro = step(0.0, local_pos.x) * step(local_pos.x, largura_px);
	float vel_borda = TIME * borda_velocidade * (0.6 + 0.4 * hash1(coluna + 3.1));
	float ruido_borda = perlin2(vec2(linha / borda_tamanho - vel_borda, coluna * 0.71));
	float traco = mix(1.0, step(borda_limiar, ruido_borda), float(borda_tracejada));
	float alfa_borda = traco * borda_forca;
	vec3 cor_borda = mix(atras, borda_cor.rgb, alfa_borda);

	vec3 final_rgb = mix(cor_borda, col, dentro);
	// Fora da queda, sem traço = transparente
	float final_a = mix(step(0.001, alfa_borda), 1.0, dentro) * COLOR.a;
	COLOR = vec4(final_rgb, final_a);
}
