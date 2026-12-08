shader_type canvas_item;
// 暖灯只照图纸下面的桌面材质，不用暗角蒙层压暗房间或地图标注。
uniform sampler2D ground : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_ground = false;
uniform vec2 backdrop_origin = vec2(0.0);
uniform vec2 sheet_origin = vec2(0.0);
uniform vec2 sheet_size = vec2(1.0);
varying vec2 map_pos;

void vertex() {
	// UV spans the background rect, but its local origin is offset inside the map.
	map_pos = VERTEX + backdrop_origin;
}

void fragment() {
	vec2 plan_uv = (map_pos - sheet_origin) / sheet_size;
	float radius = length((plan_uv - vec2(0.18, -0.05)) * vec2(1.15, 1.0));
	float pool = 1.0 - smoothstep(0.05, 1.05, radius);
	float grain = 0.5;
	if (has_ground) {
		vec2 uv = 1.0 - abs(mod(map_pos / 200.0, 2.0) - 1.0);
		grain = dot(texture(ground, uv).rgb, vec3(0.299, 0.587, 0.114));
	}
	vec3 desk = mix(vec3(0.112, 0.084, 0.072), vec3(0.48, 0.335, 0.19), pool);
	COLOR = vec4(desk * (0.93 + 0.20 * grain), 1.0);
}
