shader_type canvas_item;
// 教学案地面。只保留水磨石、混凝土本身的明暗和贴近墙脚的遮光。
uniform bool right_room;
uniform bool furniture;
uniform float exposure = 1.;
uniform bool grain = true;
uniform bool graphic = false;

float dust(vec2 p) {
	vec3 q = fract(vec3(floor(p).xyx) * .1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z) - .5;
}

void fragment() {
	vec2 p = UV;
	vec4 sample_color = texture(TEXTURE, furniture ? p : p*vec2(1.46,1.16));
	float y = dot(sample_color.rgb,vec3(.30,.59,.11));
	float focus = smoothstep(.66,1.,exposure);
	vec3 color;
	if (furniture) {
		vec3 base = mix(vec3(.088,.087,.076),vec3(.93,.828,.63),y);
		color = base + (sample_color.rgb-y)*.57;
	} else {
		vec2 d = min(p,1.-p);
		float falloff = min(d.x,d.y);
		float occlusion = .32*exp(-falloff*82.)+.19*exp(-falloff*14.);
		vec2 center = p-vec2(.48,.48);
		float soft = exp(-dot(center,center)*3.3);
		vec2 task = p-vec2(.153,.186);
		float lamp = right_room ? 0. : exp(-dot(task,task)*49.);
		vec3 albedo = right_room ? vec3(.458,.482,.448) : vec3(.49,.447,.35);
		if (graphic) {
			albedo = right_room ? vec3(.52,.542,.505) : vec3(.57,.536,.446);
		}
		float surface = (y - (right_room ? .53 : .43)) * (graphic ? .45 : .77);
		// 交接室旧水磨石：石屑、铜条分缝和墙根积灰。
		if (!right_room) {
			vec2 mm = p * vec2(380.,300.);
			vec2 gap = abs(fract(mm/60.+.25)-.5)*60.;
			float fleck = dust(mm*.92);
			surface = fleck*.085 + dust(mm*.33)*.038 + smoothstep(.394,.5,fleck)*.08;
			surface -= (1.-smoothstep(.16,.85,min(gap.x,gap.y)))*.093;
		} else {
			surface *= .64;
		}
		color = (albedo+surface)*(.85+.25*soft-occlusion);
		color += vec3(.34,.24,.092)*lamp;
	}
	// 远室退到石板灰，不隐去地面纹理和家具。
	float value = dot(color,vec3(.30,.59,.11));
	color = mix(mix(color,vec3(value),.47)*vec3(.66,.72,.76),color,focus);
	float speck = grain ? dust(FRAGCOORD.xy) : 0.;
	COLOR = vec4(color+speck*.022,sample_color.a);
}
