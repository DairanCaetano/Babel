shader_type canvas_item;

// Aberração cromática com vinheta (base: "Chromatic Aberration Vignette", Ructoon / godotshaders).
// Ajustes para o Babel: pixel art (filtro nearest e deslocamento em pixels inteiros do jogo),
// deslocamento radial opcional e um único controle "intensidade" (0 = nada, 1 = tela toda).

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_nearest;

// 0 = desligado | 1 = deslocamento máximo e vinheta cobrindo a tela inteira
uniform float intensidade : hint_range(0.0, 1.0) = 0.0;
// Deslocamento máximo das cores, em pixels do jogo
uniform float deslocamento_max = 4.0;
// Ligado: cores se afastam do centro para fora | Desligado: usa "direcao"
uniform bool radial = true;
uniform vec2 direcao = vec2(1.0, 0.0);
// Distância (0 = centro, 1 = borda) onde o efeito começa com intensidade 0
uniform float raio_inicial : hint_range(0.0, 1.5) = 0.75;
// Largura da transição suave da vinheta
uniform float suavidade : hint_range(0.01, 1.0) = 0.35;
// Resolução do jogo (um "pixel" do pixel art)
uniform vec2 resolucao_jogo = vec2(480.0, 270.0);

void fragment() {
	vec2 c = SCREEN_UV - vec2(0.5);
	float aspecto = resolucao_jogo.x / resolucao_jogo.y;
	float dist = length(vec2(c.x * aspecto, c.y)) / (0.5 * aspecto);

	// A vinheta fecha em direção ao centro conforme a intensidade sobe
	float raio = mix(raio_inicial, -suavidade, intensidade);
	float mascara = smoothstep(raio, raio + suavidade, dist);

	vec2 dir = normalize(direcao);
	if (radial) {
		dir = length(c) > 0.0001 ? normalize(c) : vec2(0.0);
	}
	float d = floor(deslocamento_max * intensidade + 0.5);
	// Em pixels inteiros do jogo, para não borrar o pixel art
	vec2 off = round(dir * d) / resolucao_jogo;

	vec3 base = texture(SCREEN_TEXTURE, SCREEN_UV).rgb;
	float r = texture(SCREEN_TEXTURE, SCREEN_UV + off).r;
	float b = texture(SCREEN_TEXTURE, SCREEN_UV - off).b;
	vec3 aberrado = vec3(r, base.g, b);

	COLOR = vec4(mix(base, aberrado, mascara), 1.0);
}
