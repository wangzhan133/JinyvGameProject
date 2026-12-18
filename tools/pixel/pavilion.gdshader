shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

// 先在独立的像素画布上计算建筑与桥梁的可见面。深度缓冲只用于建筑自身。
// 与 Lens 共用正交基，转动中也按每帧的实际角度投影。
uniform vec2 direction = vec2(1.,1.);
uniform vec2 extent;
uniform vec2 slot_size;
uniform vec2 anchor;
uniform int columns = 4;
uniform float bridge_slot;
uniform float snow;
uniform float evening;
uniform sampler2D names : filter_linear, repeat_disable;
uniform float name_count = 10.;
uniform bool sun_view = false;
uniform bool reflected = false;
uniform sampler2D sun_map : filter_nearest, repeat_disable;
uniform float sun_scale;
// 复用原有屋架高度图。xy 为世界平面斜率，z 固定为单位高度。
uniform vec3 SUN = vec3(0.,.26,1.);
uniform float direct = 1.;
varying vec3 world;
varying vec2 shadow_px;
varying flat vec3 wall_normal;
varying flat float kind;
varying flat float cell;

void vertex() {
	world = VERTEX;
	wall_normal = NORMAL;
	cell = floor(UV2.x+.5);
	kind = floor(UV2.y+.5);
	// 远栏随桥身一起绘制，近栏另占一格。水中倒影和日照投影共用完整桥体。
	if (cell==bridge_slot+1. && (reflected || sun_view || VERTEX.x*direction.y<0.)) {
		cell=bridge_slot;
	}
	vec2 tile = vec2(mod(cell,float(columns)),floor(cell/float(columns))) * slot_size;
	vec2 origin = tile + anchor;
	float depth = dot(VERTEX.xy,direction.yx);
	// 倒影批次会翻转纵轴，预先抵消地面纵深的反转，只有离地高度取反。
	float up = reflected ? -1. : 1.;
	vec2 p = origin+vec2(dot(VERTEX.xy,vec2(direction.x,-direction.y)),up*depth*.5-VERTEX.z);
	float cast_cell=cell==bridge_slot+1. ? bridge_slot : cell;
	vec2 cast_tile=vec2(mod(cast_cell,float(columns)),floor(cast_cell/float(columns)))*slot_size;
	shadow_px=cast_tile+slot_size*.5+(VERTEX.xy-SUN.xy*VERTEX.z)*sun_scale;
	if(sun_view) p=shadow_px;
	// Compatibility 使用写入纹理的视口，Y 与画布同向。
	vec2 clip = (p/extent-.5)*2.;
	float z = sun_view ? VERTEX.z : depth+up*VERTEX.z*.80;
	POSITION = vec4(clip, .50+z/900., 1.);
}

float seed(vec2 p) {
	vec3 r = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	r += dot(r,r.yzx+19.19);
	return fract((r.x+r.y)*r.z);
}

float rim(float value, float period) {
	float t = mod(value,period);
	return min(t,period-t);
}

void fragment() {
	if (sun_view) {
		ALBEDO=vec3((world.z+1.)/255.);
	} else {
	vec3 n = normalize(wall_normal);
	float sun = dot(n,normalize(SUN));
	float light = mix(.97,.81 + .38*floor(sun*7.+.5)/7.,direct);
	vec3 c = COLOR.rgb;
	float emission = 0.;
	int k = int(kind);
	vec2 uv = UV;
	float grain = seed(floor(uv/vec2(5.,3.))+cell);
	// 瓦垄顺坡而下，瓦当、筒瓦和板瓦各有自己的受光边。
	if(k == 1) {
		float course = floor(uv.y/6.);
		float rib = fract(uv.x/5.7);
		float v = mod(uv.y,6.);
		float patina = seed(vec2(floor(uv.x/5.7),course)+cell*7.);
		float curve = rib<.12 ? .64 : (rib<.34 ? 1.19 : (rib<.51 ? .92 : 1.));
		if(v<.83 && rib>.34) curve *= .78;
		if(v>=5.3 && rib>.34) curve *= 1.055;
		c *= curve * (.96+floor(patina*3.)*.038);
		if(uv.y<2.) c *= .77;
	} else if(k==2) {
		float row=floor(uv.y/7.);
		float u=uv.x+mod(row,2.)*8.;
		float tint=seed(vec2(floor(u/16.),row)+cell);
		c *= .88+floor(4.*tint)*.063;
		if(mod(u,16.)<.9 || mod(uv.y,7.)<.9) c*=.71;
		else if(mod(uv.y,7.)<1.8) c*=1.09;
	} else if(k==3) {
		float plank=floor(uv.x/8.);
		c *= .94+.1*seed(vec2(plank,cell));
		if(mod(uv.x,8.)<1.) c*=.68;
		else if(mod(uv.x,8.)<2.) c*=1.07;
		if(seed(floor(uv*vec2(.77,.062)))>.90) c*=.91;
	} else if(k==4 || k==5) {
		// 格心用明瓦，边框用回纹。光源来自窗内，日落后才透亮。
		vec2 st = mod(uv,vec2(10.,12.));
		bool trim = st.x < 1.35 || st.y < 1.25;
		if(k==4) trim = trim || (abs(st.x-5.)<.67 && (st.y<3.8 || st.y>8.2))
			|| (abs(st.y-6.)<.7 && (st.x<2.8 || st.x>7.2));
		else trim = rim(uv.x-uv.y,11.)<.65 || rim(uv.x+uv.y,11.)<.65;
		if(trim) c = vec3(.29,.152,.123);
		else {
			c *= .86+grain*.12;
			c = mix(c,vec3(1.,.74,.32),evening*.87);
			emission=.13+evening*.86;
		}
	} else if(k==6) {
		c *= .87 + .15*max(n.z,0.);
		c = mix(c,vec3(1.,.57,.14),evening*.54);
		emission=.48+evening*.5;
	} else if(k==7) {
		c *= .98+.027*floor(grain*2.);
		if(uv.y<4. && grain<.35)c*=.88;
	} else if(k==8) {
		float twist=abs(mod(uv.x,16.)-8.);
		float band=abs(uv.y-3.);
		if(abs(band+twist*.5-3.)<.65)c=vec3(.91,.63,.25);
		else if(twist<2. && band<1.5)c=vec3(.64,.87,.74);
		else if(band>2.2)c*=.63;
	} else if(k==9) {
		vec2 at=vec2(uv.x,(cell+1.-uv.y)/name_count);
		float ink=texture(names,at).a;
		c=mix(c,vec3(1.,.84,.46),smoothstep(.035,.48,ink));
		emission=.38;
	} else if(k==10) {
		emission=1.;
	} else if(k==11) {
		light*=.64;
	} else if(k==12) {
		float end = mod(uv.x,5.7);
		if(end<.84)c*=.44;
		else if(end<1.6)c*=1.24;
		if(uv.y<1.)c*=.73;
	} else if(k==13) {
		if(uv.x<1. || uv.y<1.) c*=.7;
		else if(rim(uv.x,4.)<.7 && mod(uv.y,5.)>1. && grain>.2) c*=.38;
	}
	if(k==14) {
		// 错缝青石和嵌铜回浪纹沿真实拱面铺设。
		vec2 st=world.xy;
		float course=floor((st.y+6.)/12.);
		float sx=st.x+mod(course,2.)*11.+11.;
		c*=.89+.13*seed(vec2(floor(sx/22.),course));
		float seam=min(mod(sx,22.),mod(st.y+6.,12.));
		if(seam<.95)c*=.71;
		else if(seam<1.8)c*=1.08;
		float side=abs(st.x);
		if(side>38. && side<44.) {
			c=vec3(.21,.36,.37);
			if(abs(side-41.-1.35*sin(st.y*.33))<.84)c=vec3(.84,.69,.40);
		} else if(abs(side-37.)<.8 || abs(side-45.)<.8)c=vec3(.88,.77,.54);
		float r=length(st);
		if(r<20.) {
			if(r>17. || abs(r-14.)<1.)c=vec3(.21,.39,.39);
			if(abs(r-16.)<1.)c=vec3(.94,.75,.44);
			if(r<13. && rim(st.y+2.*sin(st.x*.32),6.)<1.2)c=vec3(.22,.44,.42);
		}
	}
	float block = 0.;
	for (int j=0;j<4;j++) {
		vec2 st=shadow_px+vec2(float(j%2)-.5,float(j/2)-.5)*1.55;
		float height = texture(sun_map,st/extent).r*255.-1.;
		block += .25*smoothstep(3.,6.,height-world.z);
	}
	// 雪停留在朝上的构件上，取样跟随屋架。门窗、匾和檐下保持本色。
	if(snow>.001 && n.z>.25 && k!=6 && k!=10 && k!=11 && (block<.8 || k==1)) {
		vec2 patch=floor((world.xy+world.z*.31)/vec2(6.,5.));
		float flake=seed(patch)*.76+.24*seed(floor(world.xy/2.));
		if(flake<clamp((snow-.03)*1.2-(1.-n.z)*.42,0.,1.))
			c=mix(c,vec3(.78,.87,.93),k==1 ? .78 : .90);
	}
	vec3 lit=c*light*mix(vec3(1.),vec3(.63,.68,.79),block*direct);
	ALBEDO=clamp(mix(lit,c,emission),vec3(0.),vec3(1.));
	}
}
