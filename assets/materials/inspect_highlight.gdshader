shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Inspect mode's glow over something worth a closer look (inspect_mode.gd puts
// it on the object's meshes as material_overlay): a pulsing tint, brightest at
// the silhouette.

uniform vec3 colour : source_color = vec3(0.45, 0.85, 1.0);
uniform float strength = 0.6;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float pulse = 0.65 + 0.35 * sin(TIME * 5.0);
	ALBEDO = colour * (0.35 + rim) * strength * pulse;
}
