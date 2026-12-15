shader_type canvas_item;
// 地图以外是低曝光的案件幕布。透明窗同时裁掉放大后超出画框的部分。
uniform vec4 aperture;
uniform bool grain = true;
uniform float flash;
void fragment() {
	vec2 p = UV;
	vec3 q = fract(vec3(floor(FRAGCOORD.xy).xyx)*.1031);
	q += dot(q,q.yzx+33.33);
	float speck = grain ? fract((q.x+q.y)*q.z)-.5 : 0.;
	float luma = dot(texture(TEXTURE,p).rgb,vec3(.30,.59,.11));
	float glow = .98 - .87*length(p-vec2(.27,.49));
	vec3 desk = vec3(.029,.031,.034) + vec3(.108,.112,.103)*glow*(.48+sqrt(luma)*1.18);
	// 只在画框左上角漏一点灯光，字幕和音轨下方保持冷黑。
	vec2 d = (p-vec2(.16,.08))*vec2(3.6,3.2);
	desk += vec3(.084,.047,.015)*exp(-dot(d,d))*(.28+sqrt(luma));
	float inside = step(aperture.x,p.x)*step(aperture.y,p.y)*step(p.x,aperture.z)*step(p.y,aperture.w);
	COLOR = mix(vec4(desk + speck*.028,1.),vec4(.98,.92,.74,flash),inside);
}
