shader_type canvas_item;
render_mode unshaded;
#include "res://tools/pixel/surface.gdshaderinc"

// DEV LOG.04 — 逐世界格哈希，星点按局部距离收尖；整片星野缓慢向东移动。
float stars(vec2 p, float span, float seed) {
	vec2 coords = (p+vec2(clock*.56,clock*.12))/span;
	vec2 id = floor(coords);
	float pick = hash21(id+seed);
	vec2 uv = fract(coords)-.5+(vec2(pick,hash21(id+13.))-.5)*.67;
	float d = length(uv)*span;
	float radius = .78+1.07*hash21(id-8.);
	float sparkle = .68+.32*sin(clock*(.86+pick*1.4)+seed*pick*70.);
	return (1.-smoothstep(.12,radius,d))*sparkle*step(.50,pick);
}

vec3 aurora(vec2 p) {
	// 曲线用低频噪声定形。沿倒影竖轴向下逐步累加每道薄光，蓝绿交界随时间漂移。
	vec2 q = p+vec2(clock*2.1,-clock*.77);
	float bend = 32.*sin(q.x*.018+clock*.23)+14.*sin(q.x*.036-clock*.30);
	float y = q.y-bend-64.*(field(q*.155)-.5);
	float fringe = field(vec2(q.x*3.6,clock*3.3));
	vec3 sum = vec3(0.);
	for(int i=0;i<24;i++) {
		float f = float(i)/23.;
		vec2 ray = vec2(q.x+f*3.,y-92.*f);
		float layer = floor((ray.y+8.)/138.);
		float height = mod(ray.y+8.,138.)-37.;
		float signal = field(vec2(ray.x*.19+layer*63.,layer*93.+clock*2.));
		float drift = (signal-.5)*55.;
		float bright = 1.-smoothstep(.35,12.,abs(height-drift));
		float density = smoothstep(.29,.73,signal)*(.84+.22*fringe);
		vec3 tint = mix(vec3(.22,.94,.34),vec3(.035,.72,.74),smoothstep(0.,.20,f));
		tint = mix(tint,vec3(.073,.21,.6),smoothstep(.16,.7,f));
		sum += tint*bright*bright*density*pow(1.-f,1.6)*.54;
	}
	return sum;
}

void fragment() {
	vec2 px = UV*vec2(640.,360.);
	// 远景只随视野和风变化。地表的反投影不能用于天空，否则斜走时天空会横向倒退。
	vec2 p = (px+pan-vec2(320.,180.))/magnification+vec2(320.,180.);
	vec2 air = p + vec2(wind_travel*5.,-clock*.38);
	float n = texture(basin_map,(air+49.)/512.).r*.68 + field(air*.47)*.32;
	float vapor = smoothstep(.38,.75,n);
	vec3 daylight = mix(vec3(.23,.47,.50),vec3(.73,.82,.74),floor(vapor*4.)*.25);
	daylight = mix(daylight,vec3(.14,.22,.25)+vec3(.29,.345,.34)*floor(vapor*4.)*.25,clouds*.88);
	daylight += vec3(.28,.07,-.065)*dusk;
	vec3 color = daylight;
	if(night>.002) {
		vec3 starscape = vec3(.024,.05,.115)+vec3(.14,.23,.33)*vapor*.45;
		starscape += vec3(1.46,1.54,1.75)*(stars(p,21.,57.)+stars(p,13.,103.)*.64);
		starscape = mix(starscape,vec3(.115,.19,.28),vapor*(clouds*.45+.23));
		starscape += aurora(p)*(1.06-.51*clouds)*(1.-vapor*clouds*.33);
		color = mix(daylight,starscape,night);
	}
	COLOR=vec4(color,1.);
}
