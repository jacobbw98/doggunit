shader_type spatial;
render_mode unshaded, fog_disabled;
void fragment(){
	vec2 p = UV*2.-1.;
	float d = length(p);
	float phase = atan(p.y,p.x)*5.+d*16.+TIME*5.;
	vec3 ring = mix(vec3(.1,.8,.97),vec3(1.,.18,.5),.5+.5*cos(phase));
	ALBEDO = mix(vec3(.004,.001,.014),ring*2.,smoothstep(.52,.59,d));
	ALPHA = 1.-smoothstep(.62,1.,d);
}
