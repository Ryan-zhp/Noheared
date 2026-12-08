shader_type canvas_item;
// Fixed emulsion grain, independent of playback, framerate and seek history.
void fragment() {
	vec3 p = fract(vec3(floor(FRAGCOORD.xy).xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	float grain = fract((p.x + p.y) * p.z);
	COLOR = vec4(vec3(step(0.5, grain)), abs(grain - 0.5) * 0.046);
}
