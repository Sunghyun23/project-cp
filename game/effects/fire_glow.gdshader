shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.45, 0.08, 0.3);
uniform float energy = 1.0;
void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float mask = pow(max(0.0, 1.0 - dot(p,p)), 2.2);
    ALBEDO = tint.rgb;
    EMISSION = tint.rgb * energy;
    ALPHA = tint.a * mask;
}
