shader_type canvas_item;
uniform float snow_cover = 0.0;
uniform vec4 snow_tint : source_color;
uniform float breeze = 0.0;
uniform float environment_time = 0.0;
varying vec4 vertex_tint;
varying float local_y;
void vertex() {
	vertex_tint = COLOR;
	// The last sprig is a rotated crop. Work in upright world axes for
	// both snow caps and the bend so the foot of every stem stays put.
	vec2 offset = (MODEL_MATRIX * vec4(VERTEX, 0.0, 0.0)).xy;
	local_y = offset.y;
	// Skip the timber and stone cells of the decoration sheet.
	bool foliage = UV.y < 0.375 && (UV.x < 0.20 || UV.x > 0.49 || UV.y >= 0.25);
	if (breeze > 0.0 && foliage && local_y < 0.0) {
		float phase = dot(MODEL_MATRIX[3].xy, vec2(0.019, 0.035));
		float sway = sin(environment_time * 2.5 + phase) * breeze;
		VERTEX += vec2(MODEL_MATRIX[0].x, MODEL_MATRIX[1].x) * sway;
	}
}
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 base = tex * vertex_tint;
	float top = 1.0 - smoothstep(-10.0, 12.0, local_y);
	base.rgb = mix(base.rgb, snow_tint.rgb, snow_cover * (0.24 + top * 0.7));
	COLOR = base;
}
