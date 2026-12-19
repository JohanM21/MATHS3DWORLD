shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 charge;

float band(float x,float w,float aa){
	return 1.-smoothstep(w,w+aa,abs(x));
}

void fragment(){
	// Local dimensions in metres match the cassette lips in data_arena.gd.
	vec2 grid = UV*vec2(5.,2.);
	vec2 p = (fract(grid)-.5)*vec2(5.7,3.);
	vec2 q = abs(p);
	float id = floor(grid.x)+5.*floor(grid.y);
	float aa = max(.001,fwidth(UV.x)*28.5+fwidth(UV.y)*3.);
	vec3 copper = vec3(.52,.217,.078);
	vec3 silver = vec3(.46,.53,.69);
	vec3 neon = mix(vec3(1.65,.018,.95),charge,.38+.32*step(.5,fract(id*.37)));
	// Exposed PCB, offset traces, BGA packages, gold contacts and load LEDs.
	vec3 col = vec3(.005,.007,.016);
	float tr = q.x+min(.24,abs(q.y-.73));
	float fine = 1.-smoothstep(.007,.036,aa);
	col += copper*.34*band(fract(tr*27.)-.5,.07,.07)*fine;
	if(q.y>1.24 && q.x<2.34){
		float pin = fract(p.x*24.);
		col = mix(vec3(.012,.009,.021),copper*(.32+.67*pin),band(q.y-1.32,.039,aa)*mix(.53,step(.21,pin),fine));
	}
	if(q.x>2.31 && q.x<2.69){
		vec2 cell = vec2(q.x-2.5,mod(q.y,.295)-.1475);
		if(abs(cell.y)<.109) col = vec3(.021,.022,.042)+silver*.24*band(cell.y+.1,.006,aa);
		if(q.y>.85) col += neon*band(cell.x,.072,aa)*band(cell.y,.012,aa)*(.46+.36*sin(TIME*3.+id*6.+floor(q.y/.295)*7.));
	}
	vec2 f = vec2(q.x-1.09,p.y);
	float r = length(f);
	float a = atan(f.y,f.x);
	float oct = max(max(abs(f.x),abs(f.y)),dot(abs(f),vec2(.707107)));
	float shell = max(max(q.x-2.31,q.y-1.235),q.x+q.y-3.06);
	// Faceted gunmetal shroud with a moving studio highlight and milled seams.
	float light = dot(p,vec2(.83,.59))+VIEW.x*2.+VIEW.y;
	float shine = pow(.5+.5*cos(light*2.9),9.);
	if(shell<0.){
		col = silver*(.09+.35*shine+.07*cos(9.*light));
		col += silver*(band(shell+.035,.012,aa)+.45*band(shell+.083,.006,aa));
		col += copper*band(shell+.116,.008,aa);
		col *= .42+.58*step(.019,abs(q.y-.64-q.x*.85));
		col += silver*.47*band(q.y-.68-q.x*.85,.009,aa);
		col += neon*.32*band(q.y-.81-q.x*.85,.017,aa);
		if(oct<1.064){
			col = silver*(.14+.27*cos(a*3.+VIEW.x)+.31*shine);
			col += silver*band(oct-1.048,.013,aa);
			col += copper*band(oct-1.012,.009,aa);
			if(oct<.986) col = vec3(.005,.003,.014);
		}
	}
	// Curved moving blades, dark gaps, polished leading edges and hub spill.
	if(r<.975){
		float phase = (a+1.16*r*r-TIME*(.79+.026*id))*2.069014;
		float blade = fract(phase);
		float spec = pow(.5+.5*cos(a*2.+1.2*blade+VIEW.x*3.),6.);
		float face = smoothstep(.02,.12,blade)*(1.-smoothstep(.74,.82,blade));
		col = vec3(.004,.003,.014)+face*(vec3(.012,.011,.029)+silver*(.27*spec+.046*blade));
		col += silver*band(blade-.73,.009,.035)*(.08+.45*spec);
		col += neon*(.04+.56*spec)*exp(-5.*abs(r-.4))*(.2+.8*blade);
		col *= 1.-.86*smoothstep(.82,.98,r);
		if(r<.39){
			col = silver*(.19+.23*shine+.12*cos(a+2.));
			col += silver*band(r-.364,.012,aa)*(.63+.37*cos(a*76.));
			col += neon*(.12+band(r-.243,.011,aa)+.38*band(r-.217,.005,aa));
			col += neon*band(abs(f.x)+abs(f.y)-.154,.013,aa);
			col += vec3(1.,.55,.91)*band(f.y-.42*f.x,.021,aa)*step(r,.086);
		}
	}
	// Countersunk titanium fasteners at each clipped corner.
	vec2 screw = q-vec2(2.15,1.14);
	float d = length(screw);
	if(d<.071) col = silver*(.12+.54*band(d-.046,.007,aa))*(1.-band(screw.y+screw.x,.009,aa));
	ALBEDO = max(col,vec3(.001));
}
