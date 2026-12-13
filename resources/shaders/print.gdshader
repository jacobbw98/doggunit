shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_map : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color = vec3(0.105,0.056,0.19);
void vertex(){
	POSITION = vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	vec2 uv = SCREEN_UV;
	vec2 pixel = 2.1 / VIEWPORT_SIZE;
	float z = texture(depth_map,uv).r;
	vec3 normal = texture(normal_map,uv).xyz;
	float edge = 0.;
	for(int i=0;i<4;i++){
		vec2 q = uv + pixel * vec2(i==0 ? 1. : (i==1 ? -1. : 0.), i==2 ? 1. : (i==3 ? -1. : 0.));
		float dz = (z-texture(depth_map,q).r)/max(z,0.00001);
		float bend = distance(normal,texture(normal_map,q).xyz);
		edge = max(edge,max(smoothstep(.025,.065,dz),.58*smoothstep(.36,.60,bend)));
	}
	vec3 rgb = max(texture(scene,uv).rgb,vec3(0.));
	float value = max(max(rgb.r,rgb.g),rgb.b);
	float level = sqrt(value)*6.;
	float band = (floor(level)+smoothstep(.43,.57,fract(level)))/6.;
	vec3 paint = mix(vec3(dot(rgb,vec3(.21,.72,.07))),rgb,1.15);
	paint *= mix(1.,band*band/max(.0001,value),.64);
	ALBEDO = mix(max(paint,vec3(.009,.006,.018)),ink,edge*.94);
}
