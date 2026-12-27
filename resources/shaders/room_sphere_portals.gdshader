shader_type spatial;
render_mode cull_front; // See inside of sphere

// Base material properties
uniform vec4 albedo_color : source_color = vec4(0.2, 0.8, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 emission_color : source_color = vec4(0.2, 0.8, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 2.0) = 0.15;
uniform float stone_coverage : hint_range(0.0, 1.0) = 0.34;

// Portal hole data - up to 8 portals per room
uniform bool beach = false;
uniform bool casino = false;
uniform int portal_count = 0;
uniform vec3 portal_positions[8]; // Positions in LOCAL space
uniform float portal_radii[8];    // Radius of each portal hole

// Sphere center (usually origin in local space)
uniform vec3 sphere_center = vec3(0.0, 0.0, 0.0);

varying vec3 local_vertex;

float moss_hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float moss_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(moss_hash(cell), moss_hash(cell + vec3(1,0,0)), f.x),
			mix(moss_hash(cell + vec3(0,1,0)), moss_hash(cell + vec3(1,1,0)), f.x), f.y),
		mix(mix(moss_hash(cell + vec3(0,0,1)), moss_hash(cell + vec3(1,0,1)), f.x),
			mix(moss_hash(cell + vec3(0,1,1)), moss_hash(cell + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	local_vertex = VERTEX;
}

// Mirror the non-tiling source at its edges. Use the unfolded gradients
// for mip selection so folds don't sparkle as the camera moves.
vec3 stone_sample(vec2 plane) {
	vec2 uv = plane / vec2(6.0, 3.27);
	vec2 mirrored = 1.0 - abs(mod(uv, 2.0) - 1.0);
	return textureGrad(albedo_texture, mirrored, dFdx(uv), dFdy(uv)).rgb;
}

void fragment() {
	vec3 p = local_vertex - sphere_center;
	// Triplanar projection avoids a longitude seam and pinched poles.
	vec3 weights = abs(normalize(p));
	weights *= weights;
	weights *= weights;
	weights /= dot(weights, vec3(1.0));
	vec3 q = p + vec3(1.7, 3.1, 2.4);
	vec3 stone = stone_sample(q.yz) * weights.x
		+ stone_sample(q.zx) * weights.y + stone_sample(q.xy) * weights.z;
	float pixel_size = length(fwidth(p));

	// Use the same cylindrical aperture as PortalDoor, on the near side only.
	for (int i = 0; i < portal_count && i < 8; i++) {
		vec3 axis = normalize(portal_positions[i] - sphere_center);
		float depth = dot(p, axis);
		vec3 radial = p - depth * axis;
		if (depth > 0.0 && dot(radial, radial) < portal_radii[i] * portal_radii[i]) {
			discard;
		}
	}

	if (casino) {
		vec2 tile = UV * vec2(48.,24.);
		vec2 d = abs(fract(tile) - .5);
		float check = mod(floor(tile.x)+floor(tile.y),2.);
		float diamond = d.x+d.y;
		vec3 velvet = mix(vec3(.067,.024,.14),vec3(.115,.042,.19),check);
		ALBEDO = mix(velvet,vec3(.44,.11,.28),1.-smoothstep(.008,.023,abs(diamond-.42)));
		EMISSION = vec3(.68,.22,.06)*(1.-smoothstep(.045,.07,diamond));
		ROUGHNESS = .82;
	} else if (beach) {
		// Continuous across the seam and poles of the inverted sphere.
		float dune = moss_noise(p*.36);
		float grain = mix(moss_noise(p*9.),.5,smoothstep(.035,.14,pixel_size));
		float edge = p.x*.19+p.z*.10+.62*sin(p.z*.42)+dune*.65;
		// Grain jitter stays narrower than the sand/water band below, so the
		// shoreline no longer speckles or jumps as grain fades with distance.
		float tide = sin(edge+.065*sin(TIME*1.7))+.09*(grain-.5);
		float ripple = sin(edge*9.+dune*4.);
		vec3 sand = mix(vec3(.65,.31,.095),vec3(.98,.68,.34),.66*dune+.34*grain);
		sand += .045*ripple + .12*smoothstep(.8,.94,grain);
		vec3 surf = mix(vec3(.03,.52,.62),vec3(.28,.91,.84),smoothstep(-1.,-.55,tide));
		// Thin foam trails ease back into the sea behind the moving shoreline.
		float wave = edge*4.0 + .6*sin(p.y*1.1+p.x*.45) + .65*sin(TIME*1.7);
		float glint = sin(p.x*2.+p.z*.82+TIME*.8)+sin(p.z*2.8+p.y+TIME*.63);
		surf += vec3(.22,.31,.26)*smoothstep(1.82,2.,glint)*(1.-smoothstep(.12,.32,pixel_size));
		surf += vec3(.09,.13,.12)*smoothstep(.93,.99,cos(wave))*(.3+.7*dune);
		// Shoreline readability, shader-only: a wet-sand band just above the
		// waterline and a wider sand/water blend, instead of one hard line.
		// Water is smoother than sand, so the sun picks it out by sheen alone.
		float shore_mix = smoothstep(-.74,-.46,tide);
		float wet = 1.0 - smoothstep(-.68,-.38,tide);
		sand *= 1.0 - .30*wet;
		sand = mix(sand, vec3(.52,.38,.22), .35*wet);
		vec3 shore = mix(surf,sand,shore_mix);
		// Main foam line, widened so it survives at distance, plus a fainter
		// second break further into the water to read water vs. sand at a glance.
		float foam = 1.0 - smoothstep(.05,.15,abs(tide+.64));
		float foam2 = (1.0 - smoothstep(.06,.18,abs(tide+.86))) * .4;
		ALBEDO = .69*mix(shore,vec3(.97,1.,.91),max(foam,foam2));
		EMISSION = ALBEDO*.14;
		ROUGHNESS = mix(.38,.9,shore_mix);
	} else {
	// Seamless object-space moss with fine detail filtered out below pixel scale.
	float cushions = moss_noise(p * 0.62);
	float broad = moss_noise(p * 0.19 + vec3(8.0));
	float grain = mix(moss_noise(p * 8.0), 0.5, smoothstep(0.055, 0.16, pixel_size));
	float flecks = moss_noise(p * 23.0);
	vec3 forest = mix(vec3(0.075, 0.17, 0.095), vec3(0.27, 0.43, 0.16),
		smoothstep(0.23, 0.78, cushions));
	forest = mix(forest, vec3(0.40, 0.52, 0.23), smoothstep(0.59, 0.83, broad) * 0.42);
	float exposed = 1.0 - smoothstep(0.25, 0.64, cushions * 0.65 + broad * 0.35);
	forest = mix(forest, stone, exposed * stone_coverage);
	forest *= 0.88 + grain * 0.23;
	// Tiny warm leaf litter and pale moss spores, kept sparse.
	float litter = smoothstep(0.79, 0.91, moss_noise(p * 3.8 + vec3(42.0)));
	forest = mix(forest, vec3(0.47, 0.32, 0.14), litter * 0.48);
	forest += vec3(0.12, 0.15, 0.06) * smoothstep(0.84, 0.96, flecks) * (1.0 - smoothstep(0.02, 0.06, pixel_size));
	ALBEDO = forest * albedo_color.rgb;
	ROUGHNESS = 0.94;
	EMISSION = ALBEDO * 0.035 + emission_color.rgb * emission_strength * 0.15;
	}
}
