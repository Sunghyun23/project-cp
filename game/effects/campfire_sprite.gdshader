shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D atlas : source_color, filter_nearest;
uniform float flame_time = 0.0;
uniform float opacity : hint_range(0.0,1.0) = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float flame(vec4 color, vec2 point) {
	return float(point.y < 0.60 && point.x > 0.36 && point.x < 0.71
		&& color.r > 0.65 && color.g > 0.23 && color.b < color.g * 0.72
		&& color.r > color.b * 1.7);
}

void fragment() {
	vec4 base = texture(atlas, UV * 0.5);
	base.a *= 1.0 - flame(base, UV);

	// Freeze the flame's root at the logs. The higher tips sway on a continuous loop.
	float height = 1.0 - smoothstep(0.24, 0.56, UV.y);
	float sway = sin(flame_time * TAU - height * 2.2) + 0.25 * sin(flame_time * TAU * 2.0);
	vec2 point = UV + vec2(sway * height * height * 0.034, 0.0);
	vec4 moving = texture(atlas, point * 0.5);
	moving.a *= flame(moving, point);

	float alpha = moving.a + base.a * (1.0 - moving.a);
	ALBEDO = (moving.rgb * moving.a + base.rgb * base.a * (1.0 - moving.a)) / max(alpha, 0.001);
	ALPHA = alpha * opacity;
}
