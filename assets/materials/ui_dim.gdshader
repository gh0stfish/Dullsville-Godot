shader_type canvas_item;
// The room goes quiet while someone talks: the game behind the paper loses
// some colour and light, and the bottom of the screen goes dark behind the
// card. Covers the screen, over the game and under the UI (story_ui.gd).

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
/// 0 = the game as it is, 1 = fully dimmed.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
/// How much colour is left.
uniform float colour : hint_range(0.0, 1.0) = 0.6;
/// How much light is left in the bright parts. Dark parts keep more, so night
/// scenes don't go black.
uniform float bright : hint_range(0.0, 1.0) = 0.5;
uniform float dark : hint_range(0.0, 1.0) = 0.95;
uniform float tint : hint_range(0.0, 1.0) = 0.24;
uniform float vignette : hint_range(0.0, 1.0) = 0.7;
/// Where the dark behind the card starts and where it's full (0 top, 1 bottom).
uniform vec2 desk = vec2(0.636, 0.778);

const vec3 INDIGO = vec3(0.263, 0.263, 0.416);
const vec3 NIGHT = vec3(0.047, 0.047, 0.063);

void fragment() {
	vec3 game = texture(screen, SCREEN_UV).rgb;
	float grey = dot(game, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(vec3(grey), game, colour);
	c = mix(c, INDIGO * grey * 2.125, tint);
	float lit = smoothstep(0.15, 0.8, grey);
	c *= mix(dark, bright, lit);
	vec2 from_middle = (UV - vec2(0.5, 0.45)) * 2.0;
	c *= 1.0 - vignette * mix(0.6, 1.0, lit) * clamp(dot(from_middle, from_middle) * 0.62 - 0.12, 0.0, 1.0);
	c = mix(c, NIGHT, clamp((UV.y - desk.x) / (desk.y - desk.x), 0.0, 1.0) * 0.93);
	COLOR = vec4(mix(game, c, amount), 1.0);
}
