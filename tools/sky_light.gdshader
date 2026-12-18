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
uniform vec2 companion;
uniform vec2 focus_target;
// 线性倍率按原画通道分别设置。黑衣仍能分层，石板和积雪保留月夜的蓝调。
uniform vec3 moon_fill = vec3(.43,.555,.785);
uniform float lamp_limit = .92; // 重叠灯池的最高增益，避免灯下肤色和屋瓦剪白。
uniform float subject_fill = .94; // 衣甲与精灵在最暗处保留的原画照度。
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
	float lighting = 1.055-shadow*(.12+.085*clouds)-.064*clouds;
	vec3 day = mix(vec3(1.03,1.01,.99),vec3(.97,1.,1.045),clouds);
	day *= lighting;
	// 暖光落在向阳处，背阴的屋面和云下保留冷色，雨天压低色温反差。
	vec3 sunset = mix(vec3(1.24,.91,.76),vec3(.93,.88,1.04),shadow*.76);
	day *= mix(vec3(1.),sunset,dusk*(1.-.48*clouds));
	vec3 tint = mix(day,moon_fill,night);
	vec3 lamp = vec3(0.);
	if(light_count>0) {
		vec2 sum = vec2(0.);
		for(int i=0;i<32;i++) {
			if(i>=light_count) break;
			vec4 l = lights[i];
			vec2 dist = (pixel-l.xy)/l.z;
			float d2 = dot(dist,dist);
			float pool = max(0.,1.-d2);
			float core = max(0.,1.-d2*10.);
			sum += vec2(max(l.w,0.),max(-l.w,0.))*(pool*pool*.65+core*core*.47);
		}
		lamp = vec3(1.,.62,.235)*sum.x + vec3(.15,.76,1.)*sum.y;
	}
	lamp *= min(1.,lamp_limit/max(.001,max(lamp.r,lamp.b)));
	vec2 hero = (pixel-traveler)/magnification;
	float around = 1.-smoothstep(13.,91.,length(hero));
	tint += vec3(.21,.195,.13)*night*around;
	vec2 edge = abs(pixel/vec2(320.,180.)-1.);
	tint *= 1.-smoothstep(.66,1.46,length(edge))*(.04+night*.085);
	if(zone==0) {
		// 树冠下的青色环境光。岸边、雪地及夜间减弱，保持肤色和行走通道清晰。
		vec4 biome = texture(field_map,(mod(p,land_size)+4.)/land_size);
		float canopy = smoothstep(.49,.59,biome.g)*smoothstep(.66,.94,biome.r);
		float far = smoothstep(.38,1.32,length(edge));
		float amount = canopy*(1.-snow_cover*.76)*(1.-night*.82)*(1.-around*.73);
		tint *= mix(vec3(1.),vec3(.94,.95,.98)-far*vec3(.27,.20,.135),amount);
	}
	// 与合成前已经画好的地形逐像素对照。只给位于地形上方的内容补光，避免照亮一圈地砖。
	vec2 base_uv = (pixel-pan)/vec2(640.,360.);
	vec4 ground = texture(pass_view,base_uv);
	vec3 base = ground.rgb;
	vec3 diff = abs(raw-base);
	float front = smoothstep(.012,.069,max(max(diff.r,diff.g),diff.b));
	// 桥身和水上的角色仍用正面灯位，水面则只保留沿折射坐标采过的一份灯斑。
	// RGBA8 的水面半透明值量化为 128/255，避免灯池边缘残留一阶直射光。
	float reflection = (1.-front)*clamp((1.-ground.a)*(255./127.),0.,1.);
	lamp *= 1.-reflection;
	tint = mix(tint,vec3(.95,.97,1.),reflection*night*.36);
	tint += vec3(.065,.064,.052)*snow_cover*(.48+.52*night)*(1.-reflection);
	float subject = length(hero/vec2(27.,49.));
	float near_ally = min(length(pixel-companion),length(pixel-focus_target))/magnification;
	float body = front*(1.-smoothstep(.62,1.17,min(subject,near_ally/22.)));
	float value = max(max(raw.r,raw.g),raw.b);
	// 桥梁和台阶与人物同在前景。让浅灰石面沿用环境光，集中提亮墨色衣甲和彩色精灵。
	float chroma = value-min(min(raw.r,raw.g),raw.b);
	float detail = max(smoothstep(.11,.25,chroma),1.-smoothstep(.14,.32,value));
	body *= mix(.09,1.,detail);
	// 技能、预警、箭尖和受击高光可出现在视野边缘。色相判断只用于前景，不染红地表。
	float warning = smoothstep(.16,.41,raw.r-max(raw.g,raw.b));
	float magic = smoothstep(.12,.38,max(raw.g,raw.b)-raw.r);
	float bright = smoothstep(.77,.96,value);
	float signal = front*max(bright,max(warning,magic)*smoothstep(.36,.72,value));
	float combat = (zone==0 || zone==3) ? signal : front*bright*.48;
	float protect = max(body,combat);
	tint = mix(tint,vec3(subject_fill,subject_fill+.02,1.),body*night);
	tint += lamp*(1.-.86*protect);
	vec3 color = raw*tint + .078*lamp*(1.-protect);
	color *= mix(.75,1.,max(protect,smoothstep(.084,.20,value)));
	// 灯蕊、星光、极光和水花可见于地形本身。限制高亮的色偏，不给白雪整片自发光。
	float glints = smoothstep(.22,.46,raw.g-raw.r)*smoothstep(.23,.67,raw.b);
	float star = smoothstep(.54,.84,min(raw.b,raw.g))*smoothstep(.06,.21,raw.b-raw.r);
	float amber = smoothstep(.82,.98,raw.r)*smoothstep(.56,.81,raw.g)*smoothstep(.10,.29,raw.r-raw.b);
	float emission = max(amber,max(star,glints));
	float reflected_wick = reflection*smoothstep(.18,.41,raw.r-raw.b);
	color = mix(color,raw,max(max(combat,reflected_wick),max(body*.35,emission*night*.82)));
	color = min(color,vec3(1.));
	if (debug_layer==0) color = to_palette(color);
	else if(debug_layer==4) color = tint*.7;
	else if(debug_layer!=5) color = base;
	COLOR = vec4(color,1.);
}
