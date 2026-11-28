shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled;

instance uniform float fill = 1.0;

void vertex() {
	// Billboard: face the camera, keep world position.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec3 good = vec3(0.35, 0.85, 0.35);
	vec3 bad = vec3(0.95, 0.25, 0.2);
	vec3 c = UV.x < fill ? mix(bad, good, fill) : vec3(0.12, 0.12, 0.14);
	if (UV.y < 0.15 || UV.y > 0.85 || UV.x < 0.015 || UV.x > 0.985) {
		c = vec3(0.04);
	}
	ALBEDO = c;
}
