shader_type canvas_item;
// A close-up printed as an old photo: paler colours, a little plum in them.

void fragment() {
	float grey = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	vec3 faded = mix(vec3(grey), COLOR.rgb, 0.66) * 0.88;
	COLOR.rgb = faded * 0.9 + vec3(0.294, 0.255, 0.345) * 0.1;
}
