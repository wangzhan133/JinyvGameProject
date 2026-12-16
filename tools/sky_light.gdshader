shader_type canvas_item;
render_mode unshaded;
#include "res://tools/pixel/surface.gdshaderinc"

uniform sampler2D scene_view : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D pass_view : source_color, filter_nearest, repeat_disable;
// 64³ 个位置展开为 8×8 个色块。整幅合成图共享一个稳定的 256 色色板。
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform vec4 lights[32];
uniform int light_count;
uniform vec2 traveler;
uniform int debug_layer;

vec3 to_palette(vec3 color) {
	vec3 index = floor(clamp(color,0.,1.)*63.+.5);
	vec2 tile = vec2(mod(index.b,8.),floor(index.b/8.));
	return texture(palette,(tile*64.+index.rg+.5)/512.).rgb;
}

void fragment() {
	vec2 pixel = SCREEN_UV*vec2(640.,360.);
	// 人物和武器已按输出尺寸最近邻绘制，不再压回 640×360 后二次取样。
	vec3 raw = texture(scene_view,SCREEN_UV).rgb;
	vec2 p = world(floor(pixel-pan)+.5);
	float casting = field(p*.44+vec2(wind_travel*4.,clock*.9));
	float soft = smoothstep(.35,.71,casting);
	float shadow = mix(floor(soft*5.)*.2,soft,.3);
	float lighting = 1.065-shadow*(.12+.105*clouds)-.068*clouds;
	vec3 day = mix(vec3(1.03,1.01,.99),vec3(.97,1.,1.045),clouds);
	day *= lighting;
	day *= mix(vec3(1.),vec3(1.29,.85,.69),dusk);
	vec3 tint = mix(day,vec3(.27,.38,.57),night);
	vec3 lamp = vec3(0.);
	float power = max(night,dusk*.63);
	if(power>.001) {
		for(int i=0;i<32;i++) {
			if(i>=light_count) break;
			vec4 l = lights[i];
			vec2 dist = (pixel-l.xy)/l.z;
			float d2 = dot(dist,dist);
			float pool = max(0.,1.-d2);
			lamp += vec3(1.,.65,.26) * (pool*pool*.79+exp(-d2*19.)*.68)
				*l.w*(.96+.04*sin(clock*3.+float(i)));
		}
	}
	float around = 1.-smoothstep(15.,95.,length(pixel-traveler)/magnification);
	tint += vec3(.39,.38,.33)*night*around;
	tint += lamp*power;
	vec3 color = raw*tint;
	color *= .62+.38*smoothstep(.10,.225,max(max(raw.r,raw.g),raw.b));
	color += .12*lamp*power;
	// 蓝绿极光、灯蕊和夜间水花保留自身亮度。
	float glints = smoothstep(.19,.46,raw.g-raw.r) * smoothstep(.23,.67,raw.b);
	float star = smoothstep(.54,.84,min(raw.b,raw.g))*smoothstep(.0,.19,raw.b-raw.r);
	float amber = smoothstep(.78,.98,raw.r)*smoothstep(.56,.81,raw.g);
	color = mix(color,raw,clamp(glints+amber+star,0.,1.)*night*.76);
	vec2 edge = abs(pixel/vec2(320.,180.)-1.);
	color *= 1.-smoothstep(.66,1.46,length(edge))*(.04+night*.16);
	if(zone==0) {
		// 树冠下的青色环境光。岸边、雪地及夜间减弱，保持肤色和行走通道清晰。
		vec4 biome = texture(field_map,(mod(p,land_size)+4.)/land_size);
		float canopy = smoothstep(.49,.59,biome.g)*smoothstep(.66,.94,biome.r);
		float far = smoothstep(.38,1.32,length(edge));
		float amount = canopy*(1.-snow_cover*.76)*(1.-night*.82)*(1.-around*.73);
		color *= mix(vec3(1.),vec3(.94,.95,.98)-far*vec3(.27,.20,.135),amount);
	}
	if (debug_layer==0) color = to_palette(color);
	else if(debug_layer==4) color = tint*.7;
	else if(debug_layer!=5) color = texture(pass_view,(pixel-pan)/vec2(640.,360.)).rgb;
	COLOR = vec4(color,1.);
}
