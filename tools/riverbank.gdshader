shader_type canvas_item;
render_mode unshaded;

uniform sampler2D terrain : source_color, filter_nearest;
uniform vec2 world_size;

float grain(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

// 取原地形图集右下的水面，折返采样避免接缝。
vec3 stream(vec2 p) {
	vec2 tile = abs(mod(p * 3.0, 1248.0) - 624.0);
	return texture(terrain, (vec2(627.5) + min(tile, vec2(623.0))) / 1254.0).rgb;
}

void fragment() {
	vec2 p = floor(UV * world_size);
	vec4 banks = texture(TEXTURE, UV);
	float sand = min(p.x - banks.x, banks.w - p.x);
	if (sand < -4.0) {
		discard;
	}
	float pixel = grain(p);
	float fleck = grain(floor(p * 0.5));
	float edge = sand + 4.0 * (fleck - 0.5) + 2.0 * (pixel - 0.5);
	float depth = min(p.x - banks.y, banks.z - p.x);
	float wave = sin(p.y * 0.15 - TIME * 1.8) + 0.65 * sin(p.y * 0.32 + TIME);
	float wet = depth + wave + 1.6 * (pixel - 0.5);
	if (edge < 0.0) {
		discard;
	} else if (wet < 0.0) {
		vec3 dry = vec3(1.0, 0.867, 0.577);
		vec3 damp = vec3(0.837, 0.653, 0.423);
		vec3 beach = mix(damp, dry, smoothstep(2.0, 15.0, -wet + fleck * 3.0));
		beach += (pixel - 0.5) * 0.034 + (fleck - 0.5) * 0.042;
		beach += (grain(floor(p / vec2(7.0, 4.0))) - 0.5) * 0.025;
		if (fleck > 0.947) {
			beach *= pixel > 0.42 ? 0.84 : 1.10;
		}
		if (edge < 3.0) {
			beach = mix(vec3(0.52, 0.51, 0.22), beach, 0.2 + 0.23 * edge);
		}
		COLOR = vec4(beach, 1.0);
	} else {
		vec2 flow = vec2(2.0 * sin(p.y * 0.08 + TIME), -TIME * 5.0);
		vec3 water = stream(p + floor(flow * 2.0) * 0.5);
		vec3 shelf = vec3(0.34, 0.87, 0.79) + (water.g - 0.6) * 0.45;
		water = mix(shelf, water, smoothstep(1.0, 30.0, depth + wave * 2.0));
		if (wet < 1.6 + fleck || abs(wet - 5.0 + wave) < 0.7 && fleck > 0.45) {
			water = mix(water, vec3(0.94, 1.0, 0.92), 0.6 + 0.35 * pixel);
		}
		COLOR = vec4(water, 1.0);
	}
}
