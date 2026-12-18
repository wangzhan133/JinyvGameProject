shader_type canvas_item;
render_mode unshaded;

// 椭圆从原有脚底接触影伸出，三阶硬边。屏幕上的四边形已经按地面和桥坡投影。
uniform float strength = 1.;
uniform float opacity = .30;

void fragment() {
	vec2 p = UV*2.-1.;
	p.x *= 1.+.19*p.y;
	float d = dot(p,p);
	float ink = 1.-.22*step(.39,d)-.27*step(.76,d);
	COLOR = vec4(.028,.065,.135,opacity*strength*ink*(1.-step(1.,d)));
}
