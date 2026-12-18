// 土径、莲池和花海都按世界坐标取样，镜头转动时花斑留在原地。
vec3 meadow(vec2 p,vec3 base,vec4 data,float shade,float tint) {
	vec2 q=p-land_size*.5;
	float dist=length(q);
	float clouds_on_grass=field(p*.42)*.58+field(p*1.18+37.)*.42;
	float swath=field(p*.63+19.)*.65+field(p*1.53)*.35;
	vec3 sunny=vec3(1.19,1.15,.91);
	vec3 leaf=vec3(.56,.92,.91);
	base*=mix(leaf,sunny,floor(smoothstep(.30,.67,clouds_on_grass)*5.)/5.);
	base*=mix(vec3(1.),vec3(.93,1.09,1.15),.72);
	float trail=data.y+(field(p*2.13)-.5)*9.+(tint-.5)*4.;
	float shore=data.x+(field(p*2.1+7.)-.5)*5.;
	if(shore<12.) {
		vec3 sand=grain(p,vec2(1.,0.))*vec3(1.04,1.,.92);
		base=mix(sand,base,smoothstep(6.,12.,shore));
	} else if(trail<2.) {
		vec3 path=grain(p,vec2(1.,0.))*(.84+.36*shade);
		if(trail>-5.) path*=vec3(.86,.84,.76);
		if(abs(trail+7.)<1.5 && field(floor(p/8.))>.42) path*=1.12;
		if(tint>.9) path*=vec3(1.13,1.12,1.17);
		base=mix(path,base,smoothstep(-2.,2.,trail));
	} else {
		// 零散野花混入带状花丛，留出可供精灵活动的整块空草坪。
		vec2 grid=floor(p/vec2(11.,10.));
		vec2 st=mod(p,vec2(11.,10.));
		float random=hash21(grid+vec2(16.,71.));
		vec2 seed=vec2(hash21(grid),hash21(grid.yx+18.));
		vec2 a=st-floor(3.+seed*5.);
		float border=1.-smoothstep(3.,27.,trail);
		float flowers=smoothstep(.52,.68,swath)*.76+border*.36;
		if(random<.025+flowers*.59 && max(abs(a.x),abs(a.y))<2.1) {
			vec3 bloom=vec3(1.,.83,.38);
			float hue=field(p*.48+45.)+.12*seed.y;
			if(hue>.61) bloom=vec3(.99,.58,.66);
			else if(hue<.43) bloom=vec3(.74,.82,1.);
			else if(hue>.54) bloom=vec3(1.,.97,.81);
			if(a.y==2. || a.x==2.) base*=vec3(.52,.68,.72);
			else if(abs(a.x)+abs(a.y)<=1.5) base=a.y<0. ? bloom*1.16 : bloom;
		} else if(seed.x>.46 && abs(a.y)<2. && abs(a.x+a.y)<1.) {
			base*=a.y<0. ? vec3(1.22,1.22,1.02) : vec3(.68,.84,.63);
		}
	}
	// 中心石坪用五瓣桃花作徽，不与主城鲸尾纹混淆。
	if(dist<57.) {
		float angle=atan(q.y,q.x+.0001);
		base=grain(p,vec2(0.,1.))*vec3(1.46,1.29,1.09);
		if(min(mod(p.x,15.),mod(p.y,15.))<1.)base*=.86;
		if(dist>49. || (dist>39. && dist<45.))base*=vec3(.47,.65,.65);
		if(abs(dist-52.)<1.4 || abs(dist-40.)<1.2 || (dist>40. && dist<46. && cos(angle*20.)>.61))base=vec3(.96,.79,.47);
		float leaf_r=22.+10.*cos(5.*angle+1.57);
		if(dist<leaf_r)base=mix(vec3(.91,.40,.39),vec3(1.,.82,.68),dist/34.);
		if(abs(dist-leaf_r)<1.2)base=vec3(.34,.40,.33);
		if(dist<7.)base=vec3(1.,.79,.32);
	}
	return base;
}
