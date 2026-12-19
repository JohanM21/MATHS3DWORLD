shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool street_patrol = false;
varying float beacon;

void vertex(){
	beacon = 0.;
	if(street_patrol){
		// Blade vertices in generate_scout.py sit at two radii inside each duct.
		float wing = sign(VERTEX.x);
		vec2 hub = vec2(wing*.512,.124);
		vec2 p = VERTEX.xz-hub;
		float radius = length(p);
		if(VERTEX.y>.041 && VERTEX.y<.071 && abs(COLOR.r-.073)<.006 &&
				min(abs(radius-.04786),abs(radius-.17526))<.0005){
			float a = TIME*16.*wing;
			mat2 spin = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
			VERTEX.xz = hub+spin*p;
			NORMAL.xz = spin*NORMAL.xz;
		}
		beacon = smoothstep(.91,.995,sin(TIME*5.+MODEL_MATRIX[3].x*.19));
	}
}

void fragment() {
	// Reflect the chamber's ceiling strips and green reactor band without a probe.
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 v = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	n *= dot(n,v) < 0.0 ? -1.0 : 1.0;
	vec3 r = reflect(-v,n);
	float edge = pow(1.0-max(0.0,dot(n,v)),3.0);
	float strip = smoothstep(.91,.99,abs(r.x*.8+r.z*.6));
	float ceiling = smoothstep(.52,.89,r.y);
	float band = 1.0-smoothstep(.02,.23,abs(r.y-.15));
	float polish = smoothstep(.005,.09,COLOR.r);
	vec3 c = COLOR.rgb*(.64+.53*n.y+.24*n.x);
	vec3 env = vec3(.64,.79,1.)*(strip*.46+ceiling*.38+edge*.6)
	         + vec3(.06,.68,.39)*band*.54;
	if(street_patrol){
		env += mix(vec3(.02,.26,.56),vec3(.62,.026,.13),smoothstep(-.3,.3,r.x))*(band+edge);
	}
	c += env*(.13+.64*polish);
	if (COLOR.b > COLOR.r*4.0) {
		c = COLOR.g > .5 ? COLOR.rgb*2.2 : COLOR.rgb*.56+env*.8;
		if(street_patrol && COLOR.g>.5){
			c += vec3(.8,2.,3.)*beacon;
		}
	}
	ALBEDO = c;
}
