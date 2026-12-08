shader_type canvas_item;
// Warm pool on the plan; bottom and outside corners fall into desk shadow.
void fragment() {
	float radius = length((UV - vec2(0.37, 0.35)) * vec2(1.1, 0.92));
	float shade = smoothstep(0.24, 0.83, radius);
	COLOR = vec4(mix(vec3(1.0, 0.71, 0.34), vec3(0.10, 0.067, 0.049), shade), mix(0.055, 0.22, shade));
}
