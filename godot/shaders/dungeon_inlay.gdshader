shader_type spatial;
render_mode cull_back;

// The whole bay shares one material. Instance data selects the finish and
// carries the local floor plane, even on the suspended stairways.
varying vec3 p;
varying vec3 n;
varying flat float finish;
varying flat vec3 ink;
varying float height;
varying vec2 local;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	ink = COLOR.rgb;
	finish = INSTANCE_CUSTOM.x;
	height = p.y - INSTANCE_CUSTOM.y;
	local = p.xz - INSTANCE_CUSTOM.zw;
}

float hash(vec2 v) {
	vec3 a = fract(v.xyx * vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float stone(vec2 v) {
	vec2 i = floor(v), f = fract(v);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}

void fragment() {
	vec3 N = normalize(n);
	vec2 uv = abs(N.y) > .65 ? p.xz : vec2(abs(N.x) > .65 ? p.z : p.x,p.y);
	float fres = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	vec3 c = ink;
	float shine = .0;
	float gloss = .62;
	if (finish < 2.5) {
		float clouds = stone(uv*.42)+.45*stone(uv*1.83);
		float vein = abs(sin(uv.x*1.5+uv.y*2.+clouds*6.));
		c *= .77+.26*clouds+.1*smoothstep(.88,1.,vein);
		if (finish > .5) {
			vec2 q = uv/vec2(2.4,1.2);
			if (finish < 1.5) {
				q.x += .5*mod(floor(q.y),2.);
			} else {
				q = vec2(uv.x+uv.y,uv.y-uv.x)/3.6;
				gloss = .29;
				c *= .56+.28*mod(floor(q.x)+floor(q.y),2.);
				// Pools of skylight, darkening under the outer colonnade.
				vec2 edge_uv = abs(UV-.5)*2.;
				float falloff = smoothstep(.49,1.,max(edge_uv.x,edge_uv.y));
				c *= 1.-.56*falloff;
				float stripe = sin((local.x+.54*local.y)*.65+clouds*.32);
				c *= .72+.34*smoothstep(-.4,.1,stripe);
			}
			vec2 edge = abs(fract(q)-.5);
			float seam = max(edge.x,edge.y);
			float fade = 1.-smoothstep(.012,.1,fwidth(seam));
			c *= 1.-.44*smoothstep(.485,.5,seam)*fade;
			c += vec3(.08,.042,.012)*smoothstep(.91,.97,edge.x+edge.y)*fade;
		}
	} else if (finish < 3.5) {
		// Burnished gold catches a warm horizon wherever the player looks.
		float band = reflect(-VIEW,NORMAL).y;
		shine = .12+fres*.58+.89*exp(-abs(band-.22)*9.);
		c *= .72+.22*sin(band*9.+1.);
		gloss = .24;
	} else if (finish < 4.5) {
		shine = 1.65+.42*sin(TIME*1.65+p.y*.63)+fres*1.5;
	} else if (finish < 5.5) {
		vec2 w = uv*.65;
		float wave = stone(w+TIME*.12)+stone(w*1.7-TIME*.16);
		float foam = pow(max(0.,1.-abs(wave-1.)*6.),3.);
		c = mix(c*.4,c*1.6,wave*.6);
		shine = .51+foam*1.5+fres;
		gloss = .16;
	} else if (finish < 6.5) {
		// Leaded lancets. UV stays attached to the pane on all four walls.
		vec2 q = (UV-.5)*vec2(2.,5.);
		float r = length(q);
		float petal = cos(atan(q.y,q.x)*10.+r*2.);
		float wheel = sin(11.*r+2.4*petal);
		c = mix(c,vec3(.99,.31,.095),smoothstep(.42,.91,petal*wheel));
		c *= .11+.89*smoothstep(.03,.16,abs(wheel));
		shine = .72;
	} else if (finish < 7.5) {
		// Drifting bands and a fine luminous atmosphere on the large globes.
		vec2 cloud = vec2(N.x*3.+TIME*.09+N.z,N.y*8.);
		float gas = stone(cloud)+.38*stone(cloud*3.);
		float storm = sin(N.y*23.+gas*4.);
		float phase = smoothstep(-.5,.9,dot(N,normalize(vec3(.8,.45,.3))));
		c = mix(c*.13,c,(.52+.42*storm)*.58+gas*.34)*(.34+.76*phase);
		c += ink*(.4+gas*.7)*pow(fres,.44);
		shine = 1.33;
	} else {
		float d = abs(UV.x-.5);
		float thread = abs(sin(72.*UV.y+3.*sin(25.*UV.x)));
		c *= .64+.23*thread;
		if (abs(d-.43)<.009 || abs(d-.465)<.004 || (d>.39 && d<.43 && thread>.83)) {
			c = vec3(.83,.46,.12);
		}
	}
	float bounce = .13+.14*max(N.y,0.)+.09*N.z;
	float ao = mix(.36,1.,max(smoothstep(.0,1.7,height),max(N.y,0.)));
	ALBEDO = c*ao;
	ROUGHNESS = gloss;
	EMISSION = c*(shine+ao*bounce);
}
