shader_type canvas_item;
render_mode unshaded;

// Each hero is a strip of small pixel-art frames. Clamp the outline samples
// to the centers of the edge texels so the next pose never casts a shadow.
uniform vec4 frame_uv = vec4(0., 0., 1., 1.);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	vec2 x = vec2(TEXTURE_PIXEL_SIZE.x, 0.);
	vec2 y = vec2(0., TEXTURE_PIXEL_SIZE.y);
	vec2 lo = frame_uv.xy + TEXTURE_PIXEL_SIZE * .5;
	vec2 hi = frame_uv.zw - TEXTURE_PIXEL_SIZE * .5;
	float border = max(max(texture(TEXTURE, min(UV+x, hi)).a, texture(TEXTURE, max(UV-x, lo)).a),
		max(texture(TEXTURE, min(UV+y, hi)).a, texture(TEXTURE, max(UV-y, lo)).a));
	vec3 rose = mix(src.rgb * vec3(1., .65, .7), vec3(1., .36, .43), .39);
	vec4 pixel = src.a > .01 ? vec4(rose, src.a * .79) : vec4(1., .14, .27, .95 * border);
	COLOR = pixel * tint;
}
