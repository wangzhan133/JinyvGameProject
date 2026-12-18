shader_type canvas_item;
render_mode unshaded;
uniform int zone;
uniform int columns = 120;
uniform float tile = 16.; // 格心间距，世界单位。
uniform vec2 east;
uniform vec2 south;
uniform vec3 key_light; // xy 为转镜后的地面光向 / √2，z 为天时、天气衰减。
varying flat vec4 cell;

void vertex() {
	UV.y = 1. - UV.y;
	cell = INSTANCE_CUSTOM;
	vec2 center = (vec2(float(INSTANCE_ID%columns),float(INSTANCE_ID/columns))+.5)*tile;
	VERTEX += round(east*center.x+south*center.y);
}

void fragment() {
	vec2 v = floor(UV*vec2(32.,16.)+.0005)+.5;
	vec2 p = abs(v-vec2(16.,8.));
	float edge = p.x*.5+p.y;
	if(edge>8.) { discard; }
	vec4 tone = vec4(0.);
	if(cell.a>.64 && cell.b>.5) {
		tone = vec4(vec3(.29,.41,.45),.07*cell.r);
		if(edge>7.27) {
			float face = dot(sign(v-vec2(16.,8.)),key_light.xy);
			tone = mix(vec4(.22,.27,.29,.26),vec4(.96,.88,.69,.22),.5+.5*face);
			tone.a *= .32+.68*key_light.z;
		}
		if(zone==3 && abs(edge-4.)<.45 && cell.r>.81) {
			tone = vec4(.23,.76,.69,.42);
		}
	} else if(cell.a>.78 && cell.g>.7 && cell.r>.68) {
		// 两三笔草尖，密度由逻辑格心的种子决定，转动时保持直立。
		float s = fract(cell.r*13.);
		vec2 t = floor(v)-vec2(10.+floor(s*12.),6.+floor(fract(cell.r*9.)*5.));
		if ((t.y==0. && abs(t.x)<3.) || (t.y==-1. && abs(t.x)==1.) || (t.y==-2. && t.x==2.))
			tone = vec4(.16,.31,.11,.34);
		if (t.y==-2. && t.x==-2.) tone = vec4(.82,.85,.39,.57);
	}
	COLOR = tone;
}
