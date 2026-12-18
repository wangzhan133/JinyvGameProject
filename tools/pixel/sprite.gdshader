shader_type canvas_item;
render_mode unshaded;

uniform sampler2D frost : source_color, filter_nearest, repeat_disable;
uniform sampler2D halls : source_color, filter_nearest, repeat_disable;
uniform sampler2D hall_shadows : filter_nearest, repeat_disable;
uniform sampler2D noise_map : filter_linear, repeat_enable;
uniform float snow_cover;
uniform float wind;
uniform float clock;
uniform int pass_id;
uniform float direct = 1.; // 天气与天时衰减，仍由同一批脚点投影。
uniform bool garden = false;
uniform vec2 plot_anchor;
uniform vec2 traveler;
uniform vec2 focus_target;
uniform float magnification = 1.;
varying flat vec4 box;
varying flat vec4 style;

void vertex() {
	// QuadMesh 的 +Y 朝上，CanvasItem 的屏幕纵轴朝下。仅修正网格取样，倒影由实例变换控制。
	UV.y = 1. - UV.y;
	box = INSTANCE_CUSTOM;
	style = COLOR;
	// 枝干不动。每簇有独立的根部相对坐标，沿同一条波由右向左依次经过。
	// 先在原画里走一格，再乘实例矩阵，影子和倒影天然跟随。
	if(style.r>.2 && style.r<.8) {
		float t = floor(clock*16.)/16.;
		float phase = style.g*6.2831853;
		float wave = t*3.25+phase;
		float gust = smoothstep(.63,.99,sin(t*.94+phase)) * (.82+abs(wind));
		vec2 move = vec2(cos(wave)*.78-2.*gust,sin(wave)*.72-.6*gust);
		VERTEX += round(move)*vec2(sign(style.r-.5),1.)/box.zw;
	}
	COLOR = vec4(1.);
}

void fragment() {
	// 非整数倍率下像素中心可能正好落到纹素边缘，固定选同一侧，防止平移时跳列。
	vec2 a = floor(UV*box.zw+.0005);
	if (style.r>.85) {
		float weight = (1.-UV.y)*(1.-UV.y);
		float push = sin(clock*1.85+style.g*6.28+floor(UV.y*16.)*.04)*.52 + wind*1.9;
		a.x += round(weight*style.r*push*2.4);
	}
	if(any(lessThan(a,vec2(0.))) || any(greaterThanEqual(a,box.zw))) discard;
	vec2 u = (box.xy+a+.5) * TEXTURE_PIXEL_SIZE;
	bool building = style.r>.06 && style.r<.19;
	vec4 c;
	if(building) {
		vec2 hx=(box.xy+a+.5)/vec2(textureSize(halls,0));
		c = pass_id==2 ? texture(hall_shadows,hx) : texture(halls,hx);
	} else c=texture(TEXTURE,u);
	if(c.a<.02) discard;
	if (pass_id==2) {
		float shade = style.r>.2 && style.r<.8 ? .115 : .265;
		c = vec4(.035,.078,.135,shade*direct*(garden ? .76 : 1.));
	} else {
		if (style.r>.2 && style.r<.8) {
			// 叶底偏蓝，叶缘才接受暖光。积雪在这层材质之后覆盖。
			float sun = smoothstep(.22,.73,c.g);
			c.rgb *= mix(vec3(.75,.86,1.06),vec3(1.12,1.,.81),sun);
			if (garden) c.rgb += vec3(.024,.077,.022)*(1.-sun);
		}
		if(snow_cover>.001 && !building) {
			float value = texture(noise_map, (floor((a+box.xy)*.5)*7.+style.g*122.)/512.).r;
			c = mix(c,texture(frost,u),step(1.04-snow_cover,value));
		}
		if(pass_id==1) {
			c.rgb *= vec3(.74,.82,.89);
			c.a *= .56+.41*UV.y;
		} else if(garden) {
			// 家园批次常驻。A 编码脚下深度，B 表示可挡住田格的树冠与房屋。
			vec2 px = floor(SCREEN_UV*vec2(640.,360.));
			if (style.a*360. > traveler.y+39.*magnification) {
				float d = length((px-traveler)/(vec2(42.,85.)*magnification));
				c.a *= mix(.08,1.,floor(6.*smoothstep(.44,1.,d)+.5)/6.);
			}
			if (style.b>.5) {
				float d = length((px-plot_anchor)/vec2(19.,23.));
				c.a *= mix(.10,1.,floor(5.*smoothstep(.40,1.,d)+.5)/5.);
			}
		} else if(style.a<.99 || style.b>.5) {
			// 分别淡出挡住旅人和精灵的像素，保留整座门楼的轮廓。
			vec2 px = floor(SCREEN_UV*vec2(640.,360.));
			vec2 q = (px-traveler)/(vec2(42.,85.)*magnification);
			float mask = smoothstep(.44,1.,length(q));
			float opacity = mix(style.a,1.,floor(mask*6.+.5)/6.);
			if (style.b>.5) {
				float open = smoothstep(.48,1.,length((px-focus_target)/(vec2(32.,46.)*magnification)));
				// 树冠下的锁定精灵也要能看见受击闪白和身体轮廓。
				opacity = min(opacity,mix(building ? .19 : .065,1.,floor(open*6.+.5)/6.));
			}
			c.a *= opacity;
		}
	}
	COLOR = c;
}
