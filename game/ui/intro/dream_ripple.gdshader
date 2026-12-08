shader_type canvas_item;
// Dream ending: the projection room ripples like water and opens from the centre onto the game below.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7778;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float d = length(p);
	float swell = sin(progress * 3.14159);
	float wave = sin(d * 38.0 - progress * 26.0) * 0.02 * swell;
	vec2 q = p + normalize(p + vec2(1e-5)) * wave;
	float twist = progress * 0.5 * (1.0 - smoothstep(0.0, 1.1, d));
	q = mat2(vec2(cos(twist), sin(twist)), vec2(-sin(twist), cos(twist))) * q;
	vec2 uv = q / vec2(aspect, 1.0) + 0.5;
	float blur = 0.006 * swell;
	vec4 col = texture(TEXTURE, uv) * 0.4;
	col += texture(TEXTURE, uv + vec2(blur, 0.0)) * 0.15;
	col += texture(TEXTURE, uv - vec2(blur, 0.0)) * 0.15;
	col += texture(TEXTURE, uv + vec2(0.0, blur)) * 0.15;
	col += texture(TEXTURE, uv - vec2(0.0, blur)) * 0.15;
	col.rgb = mix(col.rgb, vec3(1.0, 0.95, 0.85), swell * 0.08);
	float radius = progress * 1.35;
	float edge = 0.16 + 0.05 * sin(atan(p.y, p.x) * 6.0 + progress * 10.0);
	float hole = 1.0 - smoothstep(radius - edge, radius, d + wave * 3.0);
	float ring = exp(-pow((d - radius + edge * 0.5) * 12.0, 2.0)) * swell;
	col.rgb += vec3(1.0, 0.92, 0.75) * ring * 0.25;
	col.a *= clamp(1.0 - hole + ring * 0.6, 0.0, 1.0);
	COLOR = col;
}
