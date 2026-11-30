shader_type canvas_item;

// =====================================================================
//  ÁGUA — estética estilo Animal Well: reflexo + escurecimento.
//  Aplicado como material do nó AguaDinamica (efeitos/agua/agua.gd).
//  O script envia a posição da superfície na tela a cada quadro.
//  As cores de cor_agua / cor_superficie (do script) continuam valendo.
// =====================================================================

uniform sampler2D tela : hint_screen_texture, filter_nearest, repeat_disable;

// ----- Preenchidos pelo agua.gd (não precisa mexer) -----
uniform float superficie_uv_y = 0.5;
uniform vec2 px_para_uv = vec2(0.002083, 0.003704);
uniform vec4 cor_superficie_ref : source_color = vec4(0.75, 0.92, 1.0, 0.9);
// Altura de cada mola da superfície (px), para faixas e escurecimento seguirem as ondas
uniform float alturas[128];
uniform int n_molas = 0;
uniform float espacamento_px = 8.0;
uniform bool suavizar_molas = false;

group_uniforms Reflexo;
// Quanto o reflexo aparece logo abaixo da superfície (0 = sem reflexo).
uniform float reflexo_forca : hint_range(0.0, 1.0) = 0.5;
// Até quantos px de profundidade o reflexo vai sumindo.
uniform float reflexo_alcance : hint_range(1.0, 200.0) = 40.0;
// Cor que tinge o reflexo (branco = cores originais).
uniform vec4 reflexo_tinta : source_color = vec4(0.6, 0.8, 1.0, 1.0);
// Ondulação lateral do reflexo (px).
uniform float ondulacao_px : hint_range(0.0, 8.0) = 1.0;
// Quanto a ondulação cresce com a profundidade (por px).
uniform float ondulacao_crescimento : hint_range(0.0, 0.5) = 0.05;
// Distância entre as ondinhas do reflexo (maior = mais apertadas).
uniform float ondulacao_frequencia : hint_range(0.0, 3.0) = 0.7;
uniform float ondulacao_velocidade : hint_range(0.0, 10.0) = 3.0;
group_uniforms;

group_uniforms Escurecimento;
// Cor do fundo da água.
uniform vec4 fundo_cor : source_color = vec4(0.02, 0.05, 0.14, 1.0);
// Quanto escurece no ponto mais fundo (0 = nada).
uniform float fundo_forca : hint_range(0.0, 1.0) = 0.7;
// Profundidade (px) em que chega ao escuro máximo.
uniform float fundo_alcance : hint_range(1.0, 300.0) = 60.0;
// Degraus do escurecimento (pixel art). 0 = degradê suave.
uniform int fundo_degraus : hint_range(0, 8) = 4;
group_uniforms;

group_uniforms Faixas;
// Faixas horizontais que correm pela água, mais fortes perto do topo.
uniform vec4 faixas_cor : source_color = vec4(0.6, 0.85, 1.0, 1.0);
// Força das faixas logo abaixo da superfície (0 = sem faixas).
uniform float faixas_forca : hint_range(0.0, 1.0) = 0.35;
// Até quantos px de profundidade as faixas vão sumindo.
uniform float faixas_alcance : hint_range(1.0, 200.0) = 24.0;
// Comprimento das faixas (px). Maior = faixas mais longas.
uniform float faixas_tamanho : hint_range(2.0, 120.0) = 24.0;
// Velocidade das faixas. Negativo = para a esquerda.
uniform float faixas_velocidade : hint_range(-10.0, 10.0) = -1.5;
// Quanto a velocidade varia entre as linhas (0 = todas iguais).
uniform float faixas_variacao : hint_range(0.0, 1.0) = 0.75;
// Limiar do ruído: maior = menos faixas.
uniform float faixas_limiar : hint_range(-0.5, 0.6) = 0.3;
group_uniforms;

varying vec2 world_pos;
varying vec2 local_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	local_pos = VERTEX;
}

// Deslocamento da superfície (px) na coluna deste pixel, igual ao desenho do agua.gd
float altura_superficie(float x_local) {
	float h = 0.0;
	if (n_molas > 0) {
		float f = max(x_local, 0.0) / espacamento_px;
		int i = clamp(int(floor(f)), 0, min(n_molas, 128) - 1);
		h = alturas[i];
		if (suavizar_molas) {
			int j = min(i + 1, min(n_molas, 128) - 1);
			h = mix(alturas[i], alturas[j], fract(f));
		}
	}
	return floor(h + 0.5);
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
	vec4 base = COLOR;
	vec3 atras = texture(tela, SCREEN_UV).rgb;

	// Profundidade deste pixel em px do jogo, abaixo da superfície em repouso.
	float prof = floor((SCREEN_UV.y - superficie_uv_y) / px_para_uv.y);

	// A linha de brilho da superfície fica como está.
	float eh_superficie = step(distance(base, cor_superficie_ref), 0.01);

	// Água por cima do que está atrás (mesma mistura de antes).
	vec3 col = mix(atras, base.rgb, base.a);

	// ----- Reflexo: espelha o que está acima da superfície -----
	float onda = sin(prof * ondulacao_frequencia + TIME * ondulacao_velocidade);
	float desloc_px = floor(onda * ondulacao_px * (1.0 + prof * ondulacao_crescimento) + 0.5);
	vec2 uv_reflexo = vec2(
		SCREEN_UV.x + desloc_px * px_para_uv.x,
		superficie_uv_y - (prof + 1.0) * px_para_uv.y
	);
	vec3 reflexo = texture(tela, clamp(uv_reflexo, vec2(0.0), vec2(1.0))).rgb * reflexo_tinta.rgb;
	float forca_r = reflexo_forca * clamp(1.0 - prof / reflexo_alcance, 0.0, 1.0) * step(0.0, prof);
	col = mix(col, reflexo, forca_r * (1.0 - eh_superficie));

	// Profundidade medida a partir da superfície DEFORMADA (segue as molas)
	float prof_onda = prof - altura_superficie(local_pos.x);

	// ----- Escurecimento com a profundidade -----
	float t = clamp(prof_onda / fundo_alcance, 0.0, 1.0);
	if (fundo_degraus > 0) {
		t = floor(t * float(fundo_degraus) + 0.5) / float(fundo_degraus);
	}
	col = mix(col, fundo_cor.rgb, t * fundo_forca * (1.0 - eh_superficie));

	// ----- Faixas horizontais (presas ao mundo), mais fortes perto do topo -----
	float vel_linha = TIME * faixas_velocidade * ((1.0 - faixas_variacao) + faixas_variacao * hash1(prof_onda));
	float coluna = floor(world_pos.x) + 0.5;
	float ruido = perlin2(vec2(coluna / faixas_tamanho - vel_linha, prof_onda * 0.37 + TIME / 15.0));
	float faixa = step(faixas_limiar, ruido);
	float forca_f = faixas_forca * clamp(1.0 - prof_onda / faixas_alcance, 0.0, 1.0) * step(0.0, prof_onda);
	col = mix(col, faixas_cor.rgb, faixa * forca_f * (1.0 - eh_superficie));

	COLOR = vec4(col, 1.0);
}
