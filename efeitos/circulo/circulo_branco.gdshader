shader_type canvas_item;

// Círculo de cor sólida, pixel perfect: decide dentro/fora por PIXEL DO JOGO (480x270),
// então a borda sai em degraus de pixel mesmo com a janela ampliada.

// Centro e raio em pixels do jogo
uniform vec2 centro = vec2(240.0, 135.0);
uniform float raio = 0.0;
uniform vec4 cor : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Resolução do jogo (um "pixel" do pixel art)
uniform vec2 resolucao_jogo = vec2(480.0, 270.0);

void fragment() {
	vec2 p = floor(SCREEN_UV * resolucao_jogo) + vec2(0.5);
	float dentro = step(distance(p, floor(centro) + vec2(0.5)), floor(raio));
	COLOR = vec4(cor.rgb, cor.a * dentro);
}
