shader_type spatial;
render_mode unshaded;
varying flat vec4 finish;
varying vec3 pos;
varying vec2 deck;
varying flat vec3 face;
varying vec2 plate;

void vertex() {
	finish = INSTANCE_CUSTOM;
	plate = abs(UV-0.5)*2.0;
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	deck = pos.xz - MODEL_MATRIX[3].xz;
	face = abs(normalize(mat3(MODEL_MATRIX)*NORMAL));
}

void fragment() {
	vec3 hue = finish.rgb;
	vec2 uv = face.y > 0.7 ? pos.xz : vec2(face.x > 0.7 ? pos.z : pos.x,pos.y);
	vec3 col = vec3(0.018,0.023,0.064);
	if (finish.a > 2.5) {
		// Chamfered armour, recessed radiator slots and bright machined edges.
		float bevel = max(max(plate.x,plate.y),dot(plate,vec2(0.56)));
		float slat = smoothstep(0.1,0.6,sin(plate.y*58.0));
		float vent = step(plate.x,0.56)*step(plate.y,0.67);
		float fresnel = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
		col += vec3(0.12,0.16,0.27)*(0.35+face.y+fresnel);
		col *= 1.0-vent*(0.78-0.32*slat);
		col += hue*(0.18*slat*vent+0.65*step(0.86,bevel)*step(bevel,0.89));
		col *= 1.0-0.72*step(0.96,bevel);
	} else if (finish.a > 1.5) {
		float pulse = pow(max(0.0,cos(dot(pos,vec3(0.35,0.46,0.27))+TIME*2.0)),12.0);
		col = hue*(1.85+3.0*pulse)+vec3(0.48)*pulse;
	} else if (finish.a > 0.5) {
		vec2 panel = abs(fract(uv/3.0)-0.5)*3.0;
		float rim = max(panel.x,panel.y);
		float fade = 1.0-smoothstep(14.0,45.0,length(VERTEX));
		col += hue*(0.025+0.035*face.y);
		// Thin inset rails and broken status bars on the upright panels.
		if (face.y < 0.7) {
			float bars = step(0.0,sin(uv.y*29.0))*step(1.06,panel.x)*step(panel.x,1.22);
			col += hue*fade*(0.64*bars+0.12*panel.x);
			col *= 0.6+0.4*smoothstep(0.0,0.25,panel.y);
		}
		col *= 1.0-fade*smoothstep(1.44,1.49,rim)*0.84;
		col += hue*fade*(0.22*step(1.39,rim)*step(rim,1.42)+0.75*step(1.24,min(panel.x,panel.y))*step(rim,1.32));
		if (face.y > 0.7) {
			// Light pools at the perimeter and moving concentric scanner rings.
			vec2 local = deck;
			float radius = length(local);
			float edge = abs(max(abs(local.x),abs(local.y))-11.5);
			// Project the nearest neon uprights onto the glossy deck.
			vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
			vec2 travel = (sign(ray.xz)*12.0-local)/(ray.xz+vec2(0.00001));
			float dist = min(travel.x,travel.y);
			vec2 hit = abs(local+ray.xz*dist);
			float lane = min(hit.x,hit.y);
			float streak = min(abs(lane-3.45),min(abs(lane-4.39),abs(lane-5.33)));
			float blur = 0.14+0.04*dist;
			col += hue*exp(-streak/blur)*0.13/blur*step(dist*ray.y,24.0);
			float dial = step(abs(radius-4.95),0.16)*step(0.55,cos(atan(local.y,local.x+0.0001)*96.0));
			col += hue*dial*fade*0.7;
			col += hue*(0.36*exp(-edge)+0.2*exp(-radius*0.4));
			col += hue*fade*(1.4*step(abs(radius-4.3),0.045)+0.5*step(abs(radius-4.6),0.025));
			col += hue*0.24*exp(-5.0*abs(radius-mod(TIME*1.6,12.0)));
		}
	} else {
		col += hue*(0.12+0.24*face.y+0.18*face.x);
	}
	ALBEDO = col * (finish.a == 2.0 ? 0.85 : 0.24);
}
