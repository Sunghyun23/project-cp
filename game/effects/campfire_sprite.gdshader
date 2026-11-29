shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D atlas : source_color, filter_nearest;
uniform int frame = 0;
uniform float opacity : hint_range(0.0,1.0) = 1.0;
void vertex() {
 MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
float flame(vec4 c, vec2 uv) {
 return float(uv.y < 0.60 && c.r > 0.65 && c.g > 0.23 && c.b < c.g * 0.72 && c.r > c.b * 1.7);
}
void fragment() {
 vec4 base = texture(atlas, UV * 0.5);
 base.a *= 1.0 - flame(base, UV);
 vec2 cell = vec2(float(frame % 2), float(frame / 2));
 // Align the flame to frame zero. The stone ring and logs always sample frame zero.
 vec2 p = UV + vec2((frame % 2 == 1 ? -11.5 : 0.0) / 627.0, 0.0);
 vec4 moving = texture(atlas, (p + cell) * 0.5);
 moving.a *= flame(moving, p);
 vec4 c = mix(base, moving, moving.a);
 ALBEDO = c.rgb;
 ALPHA = c.a * opacity;
}
