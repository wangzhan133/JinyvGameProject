shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
uniform float night;
uniform float dusk;
uniform float clouds;
uniform float rain;
uniform float drift;
uniform vec2 traveler;
uniform bool field;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 pos) {
	vec2 cell = floor(pos);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(pos));
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1)), f.x), f.y);
}

void fragment() {
	vec3 rgb = textureLod(scene, SCREEN_UV, 0.0).rgb;
	vec2 p = floor(world);
	float shadow = noise((p + vec2(drift * 6.0, drift * 1.6)) / vec2(104.0, 61.0));
	float overcast = clouds * (0.45 + 0.55 * smoothstep(0.18, 0.8, shadow));
	float light = dot(rgb, vec3(0.299, 0.587, 0.114));
	vec3 base = mix(rgb, vec3(light), 0.28 * overcast);
	base *= vec3(1.0) - overcast * vec3(0.29, 0.19, 0.09);
	float sunset = dusk * (1.0 - 0.5 * clouds);
	base = mix(base, base * vec3(1.03, 0.76, 0.62) + vec3(0.069, 0.03, 0.051), sunset);
	// 月色保留蓝紫色阴影，玩家脚边留一圈柔光。上层的交互文字和战斗预警不参与调色。
	vec3 moon = mix(rgb, vec3(light), 0.26) * vec3(0.29, 0.40, 0.72);
	moon += vec3(0.028, 0.046, 0.105) * (1.0 - 0.38 * light);
	moon *= 1.0 - overcast * 0.16;
	if (field) {
		moon = mix(moon, rgb, 0.17);
	}
	vec2 d = (world - traveler) / vec2(57.0, 51.0);
	float pool = exp(-dot(d, d));
	vec3 lit = mix(base, moon, night);
	lit = mix(lit, rgb * vec3(0.97, 1.0, 1.09), pool * (0.76 * night + 0.18 * overcast));
	float edge = smoothstep(0.24, 0.80, length(SCREEN_UV - 0.5));
	lit *= 1.0 - edge * (night * 0.27 + clouds * 0.09);
	lit += vec3(0.034, 0.049, 0.075) * rain * (1.0 - 0.5 * night);
	COLOR = vec4(lit, 1.0);
}
