shader_type canvas_item;
render_mode unshaded;

// x 是屏幕上的水线，y 是倍率，z 是物理时间，w 区分倒影。
uniform vec4 water = vec4(0.);

// 在日照和色板查找前分开黑衣的明暗层次，保留轮廓墨色、眼睛与金属高光。
void fragment() {
	float value = max(COLOR.r, max(COLOR.g, COLOR.b));
	float cloth = smoothstep(.065, .19, value) * (1. - smoothstep(.3, .78, value));
	COLOR.rgb *= 1. + .32 * cloth;
	if(water.y>.0) {
		vec2 p = SCREEN_UV*vec2(640.,360.);
		float wave = round(sin(p.x*.27+water.z*4.5)*.68);
		float below = (p.y-water.x)/water.y + wave;
		if(water.w>.5) {
			if(below<0.) discard;
		} else if(below>=0.) {
			COLOR.rgb = mix(COLOR.rgb,vec3(.096,.31,.48),.54);
			COLOR.a *= mix(.61,.24,smoothstep(0.,20.,below));
			if(below<1.1) {
				COLOR.rgb = vec3(.63,.86,.94);
				COLOR.a *= 1.4;
			}
		}
	}
}
