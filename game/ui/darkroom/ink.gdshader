shader_type canvas_item;
// 只对底片进行双色套印，界面、字幕和纸面文字在本层之后绘制。
uniform sampler2D plate : hint_screen_texture, repeat_disable, filter_linear;
float density(vec2 at) {
	return dot(texture(plate,at).rgb,vec3(.30,.59,.11));
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dx = vec2(SCREEN_PIXEL_SIZE.x,0.)*1.32;
	vec2 dy = vec2(0.,SCREEN_PIXEL_SIZE.y)*1.32;
	vec3 source = texture(plate,uv).rgb;
	float v = density(uv);
	vec2 gradient = vec2(density(uv+dx)-density(uv-dx),density(uv+dy)-density(uv-dy));
	float stroke = smoothstep(.145,.34,length(gradient));
	vec3 ink = vec3(.057,.067,.074);
	vec3 paper = vec3(.929,.847,.68);
	float level = .155*smoothstep(.115,.15,v)+.21*smoothstep(.237,.26,v)+.27*smoothstep(.40,.433,v)+.28*smoothstep(.60,.652,v);
	vec3 shade = mix(ink,paper,level);
	shade = mix(shade,vec3(.255,.347,.347),.48*(1.-smoothstep(.27,.50,v))*smoothstep(.087,.22,v));
	float line = sin((FRAGCOORD.x+FRAGCOORD.y*1.45)*1.013);
	float hatch = smoothstep(.51,.95,line)*smoothstep(.09,.21,v)*(1.-smoothstep(.31,.5,v));
	shade = mix(shade,ink,.35*hatch+.68*stroke);
	// 发声标和工作灯保留朱砂色。
	float red = smoothstep(.19,.36,source.r-source.g);
	COLOR = vec4(mix(shade,vec3(.97,.277,.164),red),1.);
}
