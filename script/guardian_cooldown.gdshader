shader_type canvas_item;
render_mode unshaded;

// Atlas UVs are relative to the whole sheet. Only desaturate the unfilled
// part of this animal, preserving the transparent holes and the edge pixels.
uniform float remaining : hint_range(0.0, 1.0) = 0.0;
uniform vec2 vertical_bounds = vec2(0.0, 1.0);

void fragment() {
	if (remaining > 0.0 && UV.y < mix(vertical_bounds.x, vertical_bounds.y, remaining)) {
		float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
		COLOR.rgb = mix(vec3(0.03, 0.06, 0.11), vec3(0.92, 0.96, 1.0), luma);
		COLOR.a *= 0.58;
	}
}
