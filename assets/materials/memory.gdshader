shader_type canvas_item;
// A memory: the game's picture with its colour turned down and soft dark edges.
// Covers the low-res picture, inside it (chapter_1_last_night_sequence.gd).

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
/// How much colour is left.
uniform float colour : hint_range(0.0, 1.0) = 0.38;
/// Old paper, over the bright parts.
uniform vec3 faded : source_color = vec3(1.0, 0.94, 0.84);
/// How dark the corners go, and how far out from the middle it starts.
uniform float edges : hint_range(0.0, 1.0) = 0.85;
uniform float edges_from = 0.55;

void fragment() {
	vec3 game = texture(screen, SCREEN_UV).rgb;
	float grey = dot(game, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(vec3(grey), game, colour) * faded;
	c = c * 0.94 + 0.025;   // blacks don't go quite black
	float out_from_middle = length((UV - 0.5) * vec2(2.0, 1.8));
	c *= 1.0 - edges * smoothstep(edges_from, 1.35, out_from_middle);
	COLOR = vec4(c, 1.0);
}
