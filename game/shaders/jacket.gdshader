// Orange outside, dark lining inside (seen in the collar, sleeves and hem).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform vec3 lining_color : source_color = vec3(0.12, 0.12, 0.13);

void fragment() {
	ALBEDO = FRONT_FACING ? texture(albedo_texture, UV).rgb : lining_color;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}
