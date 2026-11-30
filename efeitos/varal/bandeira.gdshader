shader_type canvas_item;

// Bandeira / pano balançando, pixel perfect (efeitos inspirados em Celeste)
// Não funciona com sprite sheet: assume imagem única.

// 0 = presa em cima (varal, teto, formas em U/V) | 1 = presa na esquerda (mastro)
uniform int modo_ancora : hint_range(0, 1) = 0;
// Deslocamento máximo da ponta solta, em pixels
uniform float amplitude : hint_range(0.0, 8.0) = 1.5;
uniform float velocidade : hint_range(0.0, 10.0) = 2.0;
// Quantas "dobras" a onda tem ao longo do pano
uniform float frequencia : hint_range(0.0, 2.0) = 0.6;
// Inclinação constante (vento empurrando para um lado), em pixels
uniform float vento : hint_range(-8.0, 8.0) = 0.0;
// >1 = mais rígido perto da âncora | <1 = o pano todo mexe
uniform float curva : hint_range(0.5, 3.0) = 1.3;
// Defasagem, para bandeiras vizinhas não mexerem iguais
uniform float fase = 0.0;
// Espaço extra em volta do sprite, para o pano não ser cortado ao balançar
uniform float margem = 8.0;

varying vec4 cor_vertice;

void vertex() {
	vec2 tam = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 dir = UV * 2.0 - 1.0;
	VERTEX += dir * margem;
	UV = (UV * tam + dir * margem) / tam;
	cor_vertice = COLOR;
}

void fragment() {
	vec2 tam = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * tam);

	float eixo = modo_ancora == 0 ? px.y : px.x;
	float comprimento = modo_ancora == 0 ? tam.y : tam.x;
	float influencia = pow(clamp(eixo / comprimento, 0.0, 1.0), curva);

	float onda = sin(TIME * velocidade + fase - eixo * frequencia);
	// round() = deslocamento sempre em pixels inteiros (pixel perfect)
	float deslocamento = round((onda * amplitude + vento) * influencia);

	vec2 origem = px;
	if (modo_ancora == 0) {
		origem.x -= deslocamento;
	} else {
		origem.y -= deslocamento;
	}

	if (any(lessThan(origem, vec2(0.0))) || any(greaterThanEqual(origem, tam))) {
		COLOR = vec4(0.0);
	} else {
		COLOR = texture(TEXTURE, (origem + 0.5) / tam) * cor_vertice;
	}
}
