shader_type canvas_item;
render_mode unshaded;
#include "res://tools/pixel/surface.gdshaderinc"
#include "res://tools/pixel/meadow.gdshaderinc"

uniform bool placing = false;
uniform vec4 lots;
uniform float lot_size;

vec3 grass(vec2 p, float mass) {
	vec3 c = grain(p,vec2(0.));
	// 大块草色之间只留稀疏明暗簇，草尖由等距图块补上。
	c *= .82+floor(mass*5.)*.065;
	if(zone==2) c *= vec3(1.04,.99,1.02);
	c = mix(c,vec3(dot(c,vec3(.24,.66,.10))),.075);
	return c;
}

vec3 paving(vec2 p, float mass) {
	vec3 base = grain(p,vec2(0.,1.));
	base *= .91+floor(mass*4.)*.06;
	if(zone == 1) {
		float road = abs(p.x-960.);
		base = mix(base,vec3(.73,.67,.51),.38);
		if(road<101.) base += .053;
		if(abs(road-59.)<3. || abs(road-66.)<1.) base *= vec3(.73,.82,.81);
		if(abs(road-62.)<1.) base = vec3(.86,.75,.47);
		if(abs(abs(p.y-640.)-126.)<30. && road>150.) base *= 1.06;
		// 御街四向入口处的鲸尾铜纹与回浪镶边。
		vec2 r = (p-vec2(960.,640.))*.55;
		float d = length(r);
		if(d<54.) {
			if(d>43.) base *= vec3(.55,.69,.71);
			if(abs(d-51.)<1.25 || abs(d-44.)<1.25) base = vec3(.89,.77,.50);
			if(abs(d-47.)<1.6 && cos(atan(r.x,r.y)*20.)>.44) base = vec3(.64,.79,.73);
			vec2 f = vec2(abs(r.x),r.y);
			if(f.y>9. && f.y<25. && abs(f.y-16.-4.*sin(f.x*.21))<1.4) base = vec3(.36,.57,.56);
			if(f.y<17. && f.y>-24.) {
				float t = clamp(f.x/32.,0.,1.);
				float top = -7.-16.*sin(t*1.28)-2.*sin(t*4.);
				float bottom = 7.-14.*sqrt(t)-13.*pow(t,5.);
				if(f.x<32. && f.y>=top && f.y<=bottom) {
					base = mix(vec3(.19,.40,.42),vec3(.35,.58,.55),step(.48,(f.y-top)/(bottom+1.-top)));
					if(abs(top-f.y)<1.7) base=vec3(.95,.83,.59);
				}
				if(f.x < clamp(5.-f.y*.16,3.,8.) && f.y<13. && f.y>-8.)
					base = vec3(.22,.42,.45);
			}
		}
	}
	return base;
}

vec3 deck(vec2 p) {
	vec2 st = p-bridge.xy;
	float row = mod(st.x,8.);
	float knot = hash21(vec2(floor(st.x/8.),0.));
	vec3 c = mix(vec3(.49,.29,.19),vec3(.78,.54,.32),knot*.55+.32);
	c += floor(field(p*vec2(18.,2.5))*4.)*.019;
	if(row==0.) c *= .54;
	if(row==1.) c += .08;
	float inset = min(st.y,bridge.w-p.y);
	if(inset<4.) c *= .62;
	if(inset==3.) c = vec3(.86,.65,.36);
	if((inset==6. || inset==7.) && row==4.) c = vec3(.25,.16,.14);
	return c;
}

// 以同一高度和气候场绘制林下苔藓、热带阴地、沙脊和荒草。
// 大尺度分区叠加小片叶色，保持行走通道清楚。
vec3 wilderness(vec2 p, vec3 base, float mass) {
	vec4 climate = texture(field_map,(mod(p,land_size)+4.)/land_size);
	float wet = climate.g + (mass-.5)*.10;
	float heat = climate.b;
	float wood = smoothstep(.518,.577,wet);
	float humid = smoothstep(.49,.57,heat);
	float dry = (1.-smoothstep(.414,.465,wet))*smoothstep(.50,.55,heat);
	vec3 forest = mix(vec3(.86,.82,.71),vec3(.49,.82,.96),humid);
	base *= mix(vec3(1.06,1.,.95),forest,wood);
	// 从林冠之间照到苔面的光斑。大投影固定在地面上，风只会拨动叶缘。
	float branch = field(p*.36+32.)*.65+field(p*1.06)*.21;
	vec2 fringe = floor(p/2.)*2.;
	float leaf = field(fringe*5.4+vec2(-wind_travel*4.,0.))*.09 + field(fringe*14.3)*.05;
	float shaft = branch+leaf;
	float sunny = floor(smoothstep(.44,.64,shaft)*4.+.5)*.25;
	vec3 shade = mix(vec3(.34,.53,.80),vec3(.47,.58,.87),humid);
	vec3 key = mix(vec3(1.27,1.10,.94),vec3(.99,1.08,.96),clouds);
	base *= mix(vec3(1.),mix(shade,key,sunny),wood);
	if(shaft>.62 && leaf>.076) base += wood*vec3(.135,.074,.012)*(1.-clouds);
	if(shaft<.45) base *= mix(vec3(.89,.96,1.),vec3(.91,1.,1.07),wood);
	// 从渡口起步的弯曲土路，入林后断续隐没。
	float path = abs(p.y-30.*sin((p.x+227.)*.008)*smoothstep(-180.,40.,p.x))-12.;
	float fade = smoothstep(280.,680.,abs(p.x));
	if(path+(mass-.5)*28.+fade*36. < 0. && p.x > -860. && p.x<694.)
		base = grain(p,vec2(1.,0.))*vec3(.83,.76,.69)*(.94+mass*.15)*mix(1.,.58+.34*sunny,wood);
	if(dry>.01) {
		vec2 q = p*vec2(.35,.72);
		float h = field(q)*.90+field(q*3.)*.10;
		float shade = floor((h-.48)*6.)*.059;
		vec3 dune = grain(p,vec2(1.,0.))*vec3(1.12,.91,.69) + shade;
		float ridge = fract((p.y+field(p*.7)*99.+p.x*.28)/37.);
		if(ridge<.08 && h>.49) dune *= vec3(1.11,1.12,1.16);
		if(ridge>.83 && h>.49) dune *= vec3(.93,.88,.84);
		base = mix(base,dune,dry);
	}
	return base;
}

void fragment() {
	vec2 p = world(UV*vec2(640.,360.));
	vec4 data = features(p);
	float jitter = hash21(p)*.78+field(p*9.)*.22;
	float mass = field(p*.59)*.64+field(p*1.9)*.14+basin_at(p)*.22;
	vec3 col = grass(p,mass);
	if(zone==0) col = wilderness(p,col,mass);
	float edge = bounds(p);
	if(zone==4) col=meadow(p,col,data,mass,jitter);
	else if(zone>=2) {
		vec4 plan = texture(court_map,UV);
		col = mix(grass(floor(UV*vec2(640.,360.)),mass),plan.rgb,plan.a);
	} else if(data.b>.5) col = paving(p,mass);
	if(zone<2 && (data.y < (jitter-.5)*17. || edge<8.)) {
		col = grain(p,vec2(1.,0.))*(.95+floor(mass*4.)*.044);
		col *= .86+smoothstep(-2.,12.,data.x)*.14;
		if (data.y > -12. && jitter>.63) col *= vec3(.85,.84,.79);
	}
	// 天然岸线与皇城的白石台基分开采样，阻挡位置来自同一张碰撞表。
	if(zone==1 && data.x>1. && edge>0.) {
		float level = bank(p).r;
		if(level>.5) {
			vec3 stone = mix(vec3(.32,.39,.36),vec3(.47,.51,.44),mass);
			float joint = min(mod(p.x,12.),mod(p.y,12.));
			if(joint<1.) stone*=.83;
			vec2 u = vec2(4.,0.);
			float inset = min(min(bank(p+u.xy).r,bank(p-u.xy).r),min(bank(p+u.yx).r,bank(p-u.yx).r));
			if(inset < .5) stone = mix(vec3(.51,.49,.42),vec3(.91,.82,.62),step(.5,joint));
			col = stone;
		} else if(bank(p-axis_y*5.).r>.5) {
			col *= vec3(.57,.62,.69);
		}
	}
	if(data.x < 3.) {
		vec3 rock = gravel(p);
		vec3 bed = mix(vec3(.34,.35,.33),vec3(.49,.46,.37),rock.y);
		bed *= .78+rock.z*.65;
		if(rock.x>.48) bed *= .71;
		if(rock.x<.4 && rock.z>.55) bed += vec3(.09,.08,.055);
		if(data.x<0. || zone!=0 || rock.y>.78) col=bed;
		if(abs(data.x-2.)<.65 && (zone!=0 || rock.y>.78)) col *= .64;
	}
	if(zone==1 && p.y>=bridge.w-14.) {
		// 南岸的黄土官道由桥脚逐渐收窄，衔接旷野。桥外更远处随林地转弯。
		float along = max(0.,p.y-bridge.w);
		float bend = smoothstep(40.,245.,along);
		float offset = abs(p.x-(bridge.x+bridge.z)*.5-sin(along*.017)*54.*bend);
		float path = offset+(mass-.5)*16.+jitter*4.;
		float edge = mix(42.,21.,smoothstep(0.,145.,along));
		if(path<edge) {
			vec3 loam = grain(p,vec2(1.,0.))*(.75+mass*.31);
			if(abs(offset-edge*.53)<2.) loam*=.90;
			col=mix(loam,col,smoothstep(edge-8.,edge,path));
		}
	}
	if(on_bridge(p)) col = deck(p);
	else if(zone == 0 && p.x>bridge.x && p.x<bridge.z && p.y>=bridge.w && p.y<bridge.w+6.) col *= .61;
	// 湿石和木桥的细反光固定在铺装上。仅改变干地底色，不扩张积水、波纹或脚步区域。
	if(wet_stone>.001 && ((zone==1 && data.b>.5) || on_bridge(p))) {
		float sheen = field(p*vec2(1.62,14.4))*.74+mass*.26;
		float gleam = step(.622,sheen)*.054+step(.708,sheen)*.095;
		col = mix(col,col*vec3(.82,.89,.96)+vec3(.79,.91,1.)*gleam,wet_stone);
	}
	if(snow_cover>0.) {
		vec3 snow = grain(p,vec2(1.))*(.92+floor(mass*4.)*.04);
		float glaze = snow_mask(p);
		if(data.b>.5 || on_bridge(p)) snow = mix(col,snow,zone>=2 ? .70 : .83);
		if((zone==2 || zone==3) && data.a>.5) glaze *= .23;
		col = mix(col,snow,glaze);
	}
	// 只在建造时显示田界和格点，雨雪下仍能分清一格农田的大小。
	if (placing && all(greaterThanEqual(p,lots.xy)) && all(lessThan(p,lots.zw))) {
		vec2 local = mod(p-lots.xy,lot_size);
		if (min(local.x,local.y)<axis_x.x) col *= .89;
		if (max(local.x,local.y)<axis_x.x) col = mix(col,vec3(.98,.91,.58),.40);
	}
	COLOR=vec4(col,1.);
}
