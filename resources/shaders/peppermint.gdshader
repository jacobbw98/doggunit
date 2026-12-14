shader_type spatial;
uniform vec3 paint : source_color;
uniform bool tile = false;
varying vec3 point;
void vertex(){ point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
	if(tile){
		vec2 p = point.xz / 2.;
		vec2 d = abs(fract(p)-.5);
		float check = mod(floor(p.x)+floor(p.y),2.);
		float grout = smoothstep(.478,.49,max(d.x,d.y));
		ALBEDO = mix(paint * (.8+.2*check),paint*.32,grout);
		if(d.x+d.y>.88){ ALBEDO = vec3(.88,.48,.13); }
	}else{
		vec3 p = normalize(VERTEX); // view direction used only for the rim
		vec3 n = normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
		float wave = n.y*18.+sin(n.x*12.)+sin(n.z*8.);
		float spots = sin(n.x*21.)*sin(n.z*21.)*sin(n.y*21.);
		ALBEDO = mix(paint,paint*.62,step(.5,sin(wave)));
		if(spots>.6){ ALBEDO = mix(paint,vec3(1.),.54); }
		EMISSION = paint * (.11+.44*pow(1.-abs(dot(p,NORMAL)),3.));
	}
	ROUGHNESS = .92;
}
void light(){
	float band = dot(NORMAL,LIGHT);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * (.10 + step(-.1,band)*.29 + step(.54,band)*.21) / PI;
}
