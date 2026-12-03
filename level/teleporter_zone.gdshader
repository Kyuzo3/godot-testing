// The teleporter's charge zone: a see-through sphere with a bright rim, and a glowing line
// where it cuts into the ground so the edge is easy to read from inside.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 zone_color : source_color = vec4(1.0, 0.4, 0.2, 1.0);
// Alpha of the sphere's face-on surface.
uniform float base_alpha : hint_range(0.0, 1.0) = 0.03;
// Alpha added toward the silhouette.
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.45;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
// Width in meters of the glow where the sphere meets the ground.
uniform float contact_width : hint_range(0.1, 10.0) = 1.5;
uniform float contact_alpha : hint_range(0.0, 1.0) = 0.8;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - facing, rim_power);

	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view_pos.xyz /= view_pos.w;
	float gap = abs(-view_pos.z - (-VERTEX.z));
	float contact = 1.0 - clamp(gap / contact_width, 0.0, 1.0);

	ALBEDO = zone_color.rgb * (1.0 + contact);
	ALPHA = clamp(base_alpha + rim * rim_alpha + contact * contact_alpha, 0.0, 1.0);
}
