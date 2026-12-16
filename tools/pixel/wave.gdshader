shader_type canvas_item;
render_mode unshaded, blend_add;
// 用红色记录波峰亮度，绿蓝记录同一波峰的 x/y 扰动，供水面统一解码。
void fragment() {
	vec2 p = UV*2.-1.;
	float d = length(p);
	float radius = mix(.11,.88,COLOR.r);
	float a = (1.-smoothstep(.008,.13,abs(d-radius)))*COLOR.a;
	vec2 grad = p/max(.06,d) * sign(d-radius);
	COLOR = vec4(vec3(1.,.5+.5*grad)*a,1.);
}
