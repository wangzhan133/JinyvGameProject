// 地面和水面共用相机逆矩阵。采样世界坐标，雨坑和雪边不会随镜头滑动。
uniform vec2 axis_x;
uniform vec2 axis_y;
uniform vec2 corner;
uniform vec2 pan;
uniform float magnification = 1.;
uniform vec2 land_size;
uniform sampler2D court_map : source_color, filter_nearest, repeat_disable;
uniform sampler2D depth_map : filter_nearest, repeat_disable;
uniform sampler2D field_map : filter_linear, repeat_enable;
uniform sampler2D grain_map : source_color, filter_nearest, repeat_disable;
uniform sampler2D noise_map : filter_linear, repeat_enable;
uniform sampler2D basin_map : filter_linear, repeat_enable;
uniform int zone;
uniform vec4 bridge;
uniform float clock;
uniform float night;
uniform float dusk;
uniform float clouds;
uniform float rain;
uniform float wet_stone; // 0 干燥，1 雨中。退雨反光与雨洼遮罩分开。
uniform float snow_cover;
uniform float waterline;
uniform float wind;
uniform float wind_travel;

vec2 world(vec2 pixel) {
	// 岸线恰好落在整数上时，不让矩阵尾数决定落到哪一侧。
	return floor(corner + axis_x * pixel.x + axis_y * pixel.y + .0005);
}

float field(vec2 p) {
	return texture(noise_map, (p+.5)/512.).r;
}

// 雨水优先汇入大片浅洼，叠加小尺度噪声打破边缘。脚步使用同一采样位置。
float basin_at(vec2 p) {
	return texture(basin_map,(p+.5)/512.).r*.67 + field(p)*.33;
}

float hash21(vec2 p) {
	vec3 r = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	r += dot(r,r.yzx+19.19);
	return fract((r.x+r.y)*r.z);
}

bool on_bridge(vec2 p) {
	// 旷野木桥贴地绘制。皇城石拱桥在水面以上，拱洞下仍然绘制河流。
	return zone == 0 && all(greaterThanEqual(p,bridge.xy)) && all(lessThan(p,bridge.zw));
}

vec4 climate_at(vec2 p) {
	return texture(field_map,(mod(p,land_size)+4.)/land_size);
}

float shore_height(vec2 p) {
	return (climate_at(p).r-.5)*192.;
}

// 降雨排入较近的天然水体。先排除整条滩岸，再沿八个方向检查陡坡和窄河湾。
// 太阳高光和脚步声也用同一条干带。只在可能出现雨洼的像素上调用。
bool drains_to_water(vec2 p) {
	if (zone==2 || zone==3) {
		vec2 q = clamp(floor(p/4.+.5)*4.,vec2(0.),land_size);
		return texture(field_map,(q+2.)/(land_size+4.)).a>.5;
	}
	if (zone==1 || zone==4) {
		vec2 border = min(p,land_size-p);
		float d = (texture(field_map,(clamp(p,vec2(0.),land_size)+2.)/(land_size+4.)).r-.5)*64.;
		return min(border.x,border.y)<20. || d<26.;
	}
	if (all(greaterThanEqual(p,bridge.xy-18.)) && all(lessThan(p,bridge.zw+18.))) return true;
	if (shore_height(p)<48.) return true;
	for(int i=0;i<2;i++) {
		float s = i==0 ? -1. : 1.;
		if (min(shore_height(p+vec2(s*26.,0.)),shore_height(p+vec2(0.,s*26.))) < 18.) return true;
		if (min(shore_height(p+vec2(s*18.,18.)),shore_height(p+vec2(s*18.,-18.))) < 18.) return true;
	}
	return false;
}

vec3 grain(vec2 p, vec2 cell) {
	return texture(grain_map, (mod(floor(p),256.)+.5+cell*256.)/512.).rgb;
}

float bounds(vec2 p) {
	if(zone==0) return 1000.;
	// 过了南侧环城河，桥头林道延伸到镜头以外。
	if(zone==1 && p.y>(bridge.y+bridge.w)*.5) return 1000.;
	vec2 edge = min(p, land_size-p);
	return min(edge.x, edge.y);
}

vec4 features(vec2 p) {
	// 半格偏置使纹素中心与双网格的共享格点精确相合。
	if (zone==0) {
		vec4 climate = climate_at(p);
		float d = (climate.r-.5)*192.;
		d += (field(p*5.)-.5)*3.2+(field(p*17.)-.5)*1.7;
		return vec4(d,d-mix(58.,40.,climate.a),0.,climate.a);
	}
	vec4 data = texture(field_map,(clamp(p,vec2(0.),land_size)+2.)/(land_size+4.));
	if(zone==4) {
		float rim=(field(p*3.)-.5)*2.7;
		return vec4((data.r-.5)*64.+rim,(data.g-.5)*80.,data.b,data.a);
	}
	if (zone>=2) return vec4(64.,24.,data.b,data.a);
	// 皇城边界以外为环城河。
	float edge = bounds(p);
	float d = (data.r-.5)*64.;
	if(edge < 0.) {
		d = min(d,edge+7.);
	}
	float broken = (field(p*5.)-.5)*3.2+(field(p*17.)-.5)*1.7;
	d += broken;
	return vec4(d,(data.g-.5)*48.+broken*2.,data.b,data.a);
}

// 带切面的卵石，由四角连续的距离场隆起。低水位时石顶露出。
vec3 gravel(vec2 p) {
	vec2 q = p/vec2(8.,7.);
	vec2 grid = floor(q);
	vec2 st = fract(q)-.5;
	float seed = hash21(grid);
	st += vec2(seed-.5,hash21(grid+51.)-.5)*.30;
	float r = length(st)*.64 + max(abs(st.x),abs(st.y))*.36;
	float face = floor((.62-r-dot(st,vec2(.46,.31)))*5.)/5.;
	return vec3(r, seed, face);
}

vec3 bank(vec2 p) {
	return texture(depth_map,(p+.5)/land_size).rgb;
}

// 双网格深度和高光各离散为多个水位层。城内方池、外海沿用连续岸高。
vec2 profiles(vec2 p, vec4 data) {
	vec3 rock = gravel(p);
	float crown = step(rock.x,.45)*step(.50,rock.y)*max(0.,1.-abs(data.x+6.)*.09);
	float side = clamp(.55+data.x*.052+crown*.29,0.,1.);
	float layer = floor(side*28.)/28.;
	float rim = floor((side+(field(p*6.)-.5)*.037)*25.)/25.;
	return vec2(layer,rim);
}

float snow_mask(vec2 p) {
	vec2 s = floor(p/2.)*2.;
	float v = field(s*1.43)*.71 + field(s*6.)*.24 + hash21(s)*.05;
	return step(1.02-snow_cover*.97,v);
}
