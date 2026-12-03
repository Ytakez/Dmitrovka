shader_type canvas_item;
// Заливка названия: от тёплого снежного белого сверху к ледяному голубому снизу, мелкие блёстки инея.

uniform float y0 = 0.1;
uniform float y1 = 0.4;
uniform vec3 top_col : source_color = vec3(1.0, 0.99, 0.96);
uniform vec3 bot_col : source_color = vec3(0.66, 0.80, 0.95);

float h(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float t = clamp((SCREEN_UV.y - y0) / max(y1 - y0, 0.001), 0.0, 1.0);
	vec3 g = mix(top_col, bot_col, smoothstep(0.1, 1.0, t));
	vec2 q = floor(FRAGCOORD.xy / 2.0);
	float n = h(q);
	float spark = step(0.992, n) * (0.55 + 0.45 * sin(TIME * 2.0 + n * 300.0));
	COLOR.rgb *= g;
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), spark);
}
