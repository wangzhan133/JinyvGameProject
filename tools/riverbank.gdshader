shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://tools/pixel/surface.gdshaderinc"

// 反射物、天空与独立波纹场。底色从画完干地的屏幕拷贝采样。
uniform sampler2D dry_view : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D mirror_view : source_color, filter_nearest, repeat_disable;
uniform sampler2D wave_view : filter_linear, repeat_disable;
uniform vec4 reflections[32]; // xy 为水线下的灯芯，z 画幅半径，w 有符号的暖/冷强度。
uniform int light_count;
uniform vec2 reflected_span = vec2(.22,.58); // 横向收窄，纵向沿倒影拉长，相对于正面灯池。
uniform float reflected_limit = .87;
uniform int debug_layer;

// 仅在实际水域、雨洼计算。与镜面读同一个波纹偏移，横纹绑定到水面，不用帧噪声。
vec3 reflected_light(vec2 pixel,float ripple) {
	vec2 amount = vec2(0.);
	for(int i=0;i<32;i++) {
		if(i>=light_count) break;
		vec4 l = reflections[i];
		vec2 d = (pixel-l.xy)/(l.z*reflected_span);
		float falloff = max(0.,1.-dot(d,d));
		float core = max(0.,1.-dot(d,d)*4.);
		amount += vec2(max(l.w,0.),max(-l.w,0.))*(.58*falloff*falloff+.46*core);
	}
	vec3 tint = vec3(1.,.59,.18)*amount.x+vec3(.21,.81,1.)*amount.y;
	return min(vec3(reflected_limit),tint*(.52+.18*floor(ripple*4.)));
}

float caustic(vec2 p) {
	float a = field(p*5.4+vec2(clock*5.1,clock*3.2));
	float b = field(p*4.2-vec2(clock*3.,clock*6.2));
	float vein = abs(a-b);
	return (1.-smoothstep(.006,.033,vein))*smoothstep(.4,.66,field(p*2.1+clock*3.));
}

// 一次反投影可以同时得到浅滩和落差。只在朝向相机的一侧露出竖直切面。
// 法线取世界坐标，转向时随新的观测方向重新分出远岸和近岸。
vec3 terrace(vec2 p, vec4 data) {
	float d = data.x - (waterline-.55)*20.;
	vec2 gradient = vec2(shore_height(p+vec2(4.,0.))-shore_height(p-vec2(4.,0.)),
		shore_height(p+vec2(0.,4.))-shore_height(p-vec2(0.,4.)))*.125;
	float slope = clamp(length(gradient),.70,3.2);
	float above = clamp(-dot(gradient/slope,axis_y*magnification),0.,1.35);
	float relief = (7.8-3.3*waterline)*above;
	float edge = d/slope;
	float width = 7.8+floor(field(p*2.7)*4.)-waterline*1.9;
	return vec3(edge, edge+relief, width);
}

vec3 stone_lip(vec2 p, vec3 band, vec3 ground) {
	// 以世界格点划分石块，明亮的石顶和暗色接缝从同一条棱线生成。
	vec3 slab = gravel(p*.78);
	float grain_value = field(p*8.2);
	float tier = floor(grain_value*4.)*.027;
	float top = .70+floor(slab.y*4.)*.084+tier;
	vec3 cap = vec3(.58,.49,.345)*top;
	if(slab.x<.39) cap += vec3(.083,.077,.055)*step(.27,slab.z);
	if(slab.x>.46 && slab.y>.29) cap *= .65;
	if(band.x>band.z-2.6) cap += vec3(.12,.104,.067);
	if(band.x>band.z-1.25) cap = vec3(.20,.20,.13);
	if(band.x<1.3) cap = vec3(.25,.205,.145);
	if(band.x<0.) {
		// 向上找崖顶对应的材质列，纵向纹理从石顶一直延伸到浪边。
		vec2 rock = p+axis_y*magnification*band.x*.73;
		float vein = field(rock*4.7);
		float cut = floor(vein*5.)*.046;
		float value = .68+cut+floor(field(rock*1.74)*4.)*.11;
		cap = vec3(.32,.244,.165)*value;
		if(vein<.33) cap *= .63;
		if(band.y<1.65) cap = vec3(.108,.109,.103);
	}
	if(band.x>=.5 && snow_cover>0.) cap = mix(cap,ground,snow_mask(p)*.84);
	return cap;
}

void fragment() {
	vec2 px = floor(UV*vec2(640.,360.))+.5;
	vec2 p = world(px);
	vec4 data = features(p);
	vec2 levels = (zone<=1 || zone==4) ? profiles(p,data) : vec2(1.);
	float wet = (zone==1 || zone==4) ? step(levels.x,waterline) : 0.;
	float basin = basin_at(p);
	float cutoff = .89-rain*.215;
	bool deck = on_bridge(p);
	bool possible = !deck && rain>.01 && basin>=cutoff-.02 && data.x>3.;
	if(possible && drains_to_water(p)) possible = false;
	float puddle = possible ? step(cutoff,basin) : 0.;
	float lip = cutoff+.006*sin(clock*2.6+field(p)*13.);
	float edge = possible ? (1.-smoothstep(.002,.012,abs(basin-lip))) : 0.;
	float stream = smoothstep(.2,.8,data.a);
	bool carved = zone==0 && !deck && abs(data.x)<51.;
	vec3 band = vec3(data.x,data.x,0.);
	bool ledge = false;
	if(zone==0) {
		if(carved) band = terrace(p,data);
		else band.xy -= vec2((waterline-.55)*20.);
		// 海岸铺沙、河道露岩。水线跟随潮汐，崖顶仍与水面有高度差。
		band.y = mix(band.x,band.y,stream);
		wet = step(band.y,0.);
		ledge = carved && band.y>0. && band.x<band.z && stream>.48;
	}
	if(deck) wet = 0.;
	if(wet>.5 || ledge) {
		puddle = 0.;
		edge = 0.;
	}
	if(debug_layer==1) {
		COLOR = vec4(levels.x,levels.y,puddle,1.);
	} else if(debug_layer==2) {
		COLOR = texture(mirror_view,UV);
	} else if(debug_layer==3) {
		COLOR = vec4(texture(wave_view,UV).rgb,1.);
	} else if(debug_layer==6) {
		// 三类水岸像素分色输出，连同积水最外侧的反光边一起检查。
		COLOR = vec4(wet,float(ledge),max(puddle,edge),1.);
	} else if(ledge) {
		COLOR = vec4(stone_lip(p,band,texture(dry_view,UV).rgb),1.);
	} else {
		if(wet+puddle+edge<.01) { discard; }
		vec3 wave = texture(wave_view,UV).rgb;
		float depth = clamp((waterline-levels.x)*1.8,0.,1.);
		vec2 flow = vec2(field(p*vec2(1.1,6.4)+vec2(clock*6.,clock*8.)),
			field(p*vec2(.9,4.)-vec2(clock*3.,clock*6.)))-.5;
		float strength = mix(clamp((basin-cutoff)*2.9,0.,1.),depth,wet);
		vec2 offset = flow*(1.7+1.8*strength)+(wave.gb-vec2(wave.r*.5))*4.5;
		vec2 uv = UV + round(offset)*SCREEN_PIXEL_SIZE;
		vec3 bed = texture(dry_view,uv).rgb;
		vec3 sky = texture(mirror_view,uv).rgb;
		vec3 col;
		if(wet<.5) {
			// 雨洼保持原地表的色相和纹理，仅有薄薄的反光。
			col = mix(bed*vec3(.82,.89,.90),sky,.09+strength*.43);
			col += vec3(.19,.219,.164)*edge*(.57+.27*flow.y);
			if(puddle<.5) col = mix(texture(dry_view,UV).rgb,col,edge*.42);
		} else {
			float light = caustic(p)*(.14+.15*depth)*(1.-night);
			bed += vec3(.46,.96,1.)*light;
			float rim = levels.y + (field(p*vec2(.9,5.3)+vec2(clock*4.,0.))-.5)*.10;
			float crest = step(waterline-.065,rim)-step(waterline+.04,rim);
			col = mix(bed,vec3(.13,.435,.44),.22+.56*depth);
			col = mix(col,sky,.22+.41*depth+night*.28);
			col += vec3(.69,.89,.81)*crest*(.43+.24*flow.x);
			if(zone==0) {
				float shelf = max(0.,-band.y);
				float deep = smoothstep(.6,23.,shelf);
				vec3 shallow = mix(vec3(.12,.51,.56),vec3(.24,.49,.625),stream);
				vec3 ink = mix(shallow,mix(vec3(.044,.207,.315),vec3(.068,.225,.385),stream),deep);
				float shade = floor((field(p*.69+vec2(clock*1.75,0.))-.5)*7.)*.014;
				float chop = field(p*vec2(.59,2.55)+vec2(clock*2.8,-clock*9.));
				ink += shade + floor((chop-.45)*6.)*.013;
				float swell = field(p*vec2(.31,1.28)+vec2(clock*3.2,-clock*10.));
				ink += vec3(.44,.78,.78)*(1.-stream)*deep*step(.74,swell)*step(.5,field(p*vec2(2.,6.)));
				col = mix(bed,ink,.63+.295*deep);
				col = mix(col,sky,.135+.13*deep+.47*night);
				col += vec3(.075,.136,.159)*light;
				float facing = clamp((band.y-band.x)*.3,0.,1.);
				col *= 1.-.42*facing*(1.-smoothstep(0.,7.,shelf));
				// 岩壁脚下的窄白边在远岸连成线，朝镜头的近岸只留短促泡沫。
				float lace = field(p*4.+vec2(clock*6.,0.));
				float width = mix(1.5,2.55,facing)+.8*(lace-.5);
				float foam = step(shelf,width*max(1.,.73/magnification))*step(.42-.39*facing,lace);
				float trail = step(abs(shelf-3.7-flow.x*3.),.84)*step(.68,chop);
				col = mix(col,vec3(.88,.974,.955),max(foam*.93,trail*.54));
			}
			float glint = step(.77,field(p*vec2(1.8,18.)+clock*8.))*step(.63,field(p*4.+clock*1.8));
			col += vec3(.25,.33,.37)*glint*(1.-.83*clouds)*(1.-.87*night);
		}
		col += vec3(.69,.90,.94)*wave.r*.62*max(wet,puddle);
		float mask = max(wet,max(puddle,edge));
		if(light_count>0 && mask>.01) {
			float ripple = field(p*vec2(1.1,16.)+vec2(clock*2.,clock*4.));
			vec3 gleam = reflected_light(uv*vec2(640.,360.),ripple);
			col += gleam*mix(.26+.24*strength,.96,wet)*mask*(1.-col*.61);
		}
		// 水体 A=.5，岸上 A=1。主画面据此阻止同一盏灯再次照在倒影上。
		COLOR = vec4(col,1.-.5*mask);
	}
}
