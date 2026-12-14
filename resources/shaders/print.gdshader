shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec3 shade : source_color = vec3(.27843,.33333,.52157);
uniform vec3 paper : source_color = vec3(1.,.83137,.67059);
uniform float pulse;
uniform float hurt;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}

// Art Lab 17, Plush Toy. Keep the soft stepped shading and skip ink edges.
void fragment() {
	vec3 rgb = sqrt(max(texture(scene,SCREEN_UV).rgb,vec3(0.)));
	float y = dot(rgb,vec3(.24,.64,.12));
	float v = max(max(rgb.r,rgb.g),rgb.b);
	float level = v*18.;
	float value = (floor(level)+smoothstep(.43,.57,fract(level)))/18.;
	vec3 paint = mix(vec3(y),rgb,.97) * mix(1.,value/max(v,.001),.91);
	vec3 toned = mix(shade,paper,clamp(value*.9,0.,1.));
	vec3 result = mix(paint*paint,toned,.04)*(1.+.055*pulse);
	vec2 q = SCREEN_UV*2.-1.;
	float rays = pow(abs(sin(atan(q.y,q.x)*17.)),8.);
	ALBEDO = mix(result,vec3(1.,.21,.16),hurt*smoothstep(.68,1.2,length(q)+.14*rays));
}
