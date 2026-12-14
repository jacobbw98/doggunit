shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normals : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color;
uniform vec3 shade : source_color;
uniform vec3 paper : source_color;
uniform float width;
uniform float bands;
uniform float saturation;
uniform float pattern;
uniform float pixels;
uniform float mix_tone;
uniform float outlines;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}
void fragment() {
	vec2 coord = floor(FRAGCOORD.xy / pixels)*pixels + .5*pixels;
	vec2 uv = coord / VIEWPORT_SIZE;
	vec3 rgb = sqrt(max(texture(scene,uv).rgb,vec3(0.)));
	float y = dot(rgb,vec3(.24,.64,.12));
	float z = texture(depths,uv).r;
	vec3 n = texture(normals,uv).xyz;
	float edge = 0.;
	for(int i=0;i<4;i++){
		vec2 delta = vec2(i==0?1.:(i==1?-1.:0.),i==2?1.:(i==3?-1.:0.));
		vec2 q = uv + delta * width / VIEWPORT_SIZE;
		float dz = (z-texture(depths,q).r)/max(.00001,z);
		float bend = distance(n,texture(normals,q).xyz);
		edge = max(edge,max(smoothstep(.018,.055,dz),.64*smoothstep(.31,.63,bend)));
	}
	vec2 grid = mat2(vec2(.8,.6),vec2(-.6,.8))*coord;
	float noise = fract(52.982 * fract(dot(coord,vec2(.06711,.00584))));
	float v = max(max(rgb.r,rgb.g),rgb.b);
	if(pattern==3.) v += (noise-.5)/bands;
	float level = v*bands;
	float value = (floor(level)+smoothstep(.43,.57,fract(level)))/bands;
	vec3 paint = mix(vec3(y),rgb,saturation) * mix(1.,value/max(v,.001),.91);
	vec3 toned = mix(shade,paper,clamp(value*.9,0.,1.));
	vec3 result = max(paint,vec3(.0));
	result = mix(result*result,toned,mix_tone);
	float darkness = 1.-smoothstep(.06,.78,y);
	float print_mask = 0.;
	if(pattern==1.) print_mask = 1.-smoothstep(.29*darkness,.29*darkness+.095,length(fract(grid/8.)-.5));
	if(pattern==2.) print_mask = step(.77,fract(grid.x/7.))*darkness + step(.83,fract(grid.y/7.))*darkness*darkness;
	if(pattern==4.) print_mask = step(.68,fract(coord.y/4.))*.3;
	if(pattern==5.) result *= .82 + .36*noise;
	if(pattern==6.) result += smoothstep(.72,1.,edge)*paper*.8;
	result = mix(result,ink,clamp(outlines*edge+print_mask*.66,0.,1.));
	ALBEDO = result;
}
