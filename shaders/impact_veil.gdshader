shader_type canvas_item;
render_mode unshaded;

// One translucent pass. No screen copy or sampling of the combat scene.
uniform bool defeat = false;
uniform vec2 focus = vec2(0.5);

void fragment() {
	vec2 p = (UV - focus) * 2.0;
	if (defeat) {
		// Keep the fallen actor clear, even when the duel camera is off-centre.
		float shade = smoothstep(0.22, 1.06, dot(p, p));
		COLOR.a *= 0.08 + 0.92 * shade;
	} else {
		float rim = smoothstep(0.45, 1.0, max(abs(p.x), abs(p.y)));
		COLOR.a *= 0.28 + 0.72 * rim;
	}
}
