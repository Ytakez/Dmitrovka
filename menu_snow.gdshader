shader_type canvas_item;
// Экранный снегопад для меню: шесть слоёв хлопьев от далёких мелких до крупных расфокусированных.
// Один и тот же шейдер рисует задний план (с затемнением слева и виньеткой) и передний (только крупные хлопья).

uniform vec2 view_size = vec2(1280.0, 720.0);
uniform float layer_from = 0.0;
uniform float layer_to = 6.0;
uniform float intensity = 1.0;
uniform float density = 0.4;   // доля клеток с хлопьями (1.0 = как раньше)
uniform float wind = 0.45;
uniform float scrim = 1.0;
uniform float scrim_w = 0.62;
uniform float vignette = 1.0;
uniform vec3 flake_tint : source_color = vec3(0.88, 0.94, 1.0);
uniform vec3 ink : source_color = vec3(0.025, 0.045, 0.085);

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

vec2 h22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// один слой: i = 0 (далеко) ... 5 (у самого объектива)
float flake_layer(vec2 p, float i, float t) {
	float d = i / 5.0;
	float cells = mix(19.0, 4.4, d);                 // клеток по высоте экрана
	float fall = mix(0.045, 0.30, d);                // скорость падения (экранов в секунду)
	vec2 uv = p * cells;
	uv.y -= t * fall * cells + i * 7.3;
	uv.x -= t * wind * fall * cells * 0.9 + sin(t * 0.35 + i * 1.7) * 0.6 * d;
	vec2 id = floor(uv);
	vec2 f = fract(uv);
	vec2 r = h22(id + i * 31.7);
	float present = step(r.x, mix(0.82, 0.30, d) * density);    // не в каждой клетке есть хлопок
	float sway = sin(t * (0.9 + r.y * 1.4) + r.x * 40.0) * 0.16;
	vec2 c = vec2(0.5 + (r.y - 0.5) * 0.30 + sway, 0.5 + (h11(r.x * 91.0 + i) - 0.5) * 0.45);
	float rad = mix(0.055, 0.15, d) * (0.6 + 0.8 * h11(r.y * 57.0 + i));
	float dist = length(f - c);
	float soft = mix(0.30, 0.75, d);                  // дальние чёткие, ближние размытые
	float core = smoothstep(rad, rad * (1.0 - soft), dist);
	// у крупных хлопьев яркий ободок, как у боке в объективе
	float rim = smoothstep(rad * 0.55, rad * 0.95, dist) * smoothstep(rad, rad * 0.9, dist);
	float a = mix(core, core * 0.75 + rim * 0.22, smoothstep(0.6, 1.0, d));
	float op = mix(0.9, 0.30, d * d);
	float twinkle = 0.8 + 0.2 * sin(t * 2.3 + r.x * 60.0);
	return a * op * twinkle * present;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 p = vec2(uv.x * view_size.x / view_size.y, uv.y);
	float t = TIME;
	float acc = 0.0;
	for (int k = 0; k < 6; k++) {
		float fk = float(k);
		if (fk >= layer_from && fk < layer_to) {
			float a = flake_layer(p, fk, t);
			acc = 1.0 - (1.0 - acc) * (1.0 - a);
		}
	}
	acc *= intensity;

	// тёмная холодная плашка слева под название и кнопки
	float sc = smoothstep(scrim_w, 0.0, uv.x);
	sc = sc * sc * 0.78 * scrim;
	// мягкая виньетка по углам
	float vg = smoothstep(0.55, 1.25, length((uv - vec2(0.55, 0.5)) * vec2(1.15, 1.0)));
	vg = vg * 0.62 * vignette;
	float base_a = clamp(sc + vg * (1.0 - sc), 0.0, 1.0);

	float out_a = acc + base_a * (1.0 - acc);
	vec3 base_rgb = ink;
	vec3 rgb = (flake_tint * acc + base_rgb * base_a * (1.0 - acc)) / max(out_a, 0.0001);
	COLOR = vec4(rgb, out_a);
}
